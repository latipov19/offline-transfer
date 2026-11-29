package com.offlinetransfer.offline_transfer

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/** Keeps the CPU and Wi-Fi radio awake while a transfer runs, with live progress. */
class TransferForegroundService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null

    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, labels.channel, NotificationManager.IMPORTANCE_LOW),
            )
        }
        startForeground(NOTIFICATION_ID, buildNotification(this, labels.preparing, null))
        running = true
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "$packageName:transfer").apply {
            setReferenceCounted(false)
            acquire(6 * 60 * 60 * 1000L)
        }
        wifiLock = runCatching {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            @Suppress("DEPRECATION")
            wifi.createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "$packageName:transfer").apply {
                setReferenceCounted(false)
                acquire()
            }
        }.getOrNull()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_NOT_STICKY

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        running = false
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
        wifiLock?.let { if (it.isHeld) it.release() }
        wifiLock = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "active_transfer"
        private const val NOTIFICATION_ID = 101

        @Volatile private var running = false

        /** Notification text in the app's language (it may differ from the system's). */
        data class Labels(
            val preparing: String = "Preparing transfer",
            val sending: String = "Sending files",
            val receiving: String = "Receiving files",
            val progress: String = "{p}% complete",
            val channel: String = "File transfers",
        )

        @Volatile var labels = Labels()
            private set

        fun applyLabels(values: Map<*, *>) {
            val defaults = Labels()
            fun text(key: String, fallback: String) = (values[key] as? String)?.takeIf { it.isNotBlank() } ?: fallback
            labels = Labels(
                preparing = text("preparing", defaults.preparing),
                sending = text("sending", defaults.sending),
                receiving = text("receiving", defaults.receiving),
                progress = text("progress", defaults.progress),
                channel = text("channel", defaults.channel),
            )
        }

        fun publishProgress(context: Context, sending: Boolean, done: Long, total: Long) {
            if (!running) return
            val percent = if (total > 0) ((done * 100) / total).toInt().coerceIn(0, 100) else 100
            val title = if (sending) labels.sending else labels.receiving
            runCatching {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.notify(NOTIFICATION_ID, buildNotification(context, title, percent))
            }
        }

        private fun buildNotification(context: Context, title: String, percent: Int?): Notification {
            val openApp = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            return builder
                .setSmallIcon(android.R.drawable.stat_sys_upload)
                .setContentTitle(title)
                .setContentText(if (percent == null) "Offline Transfer" else labels.progress.replace("{p}", percent.toString()))
                .setProgress(100, percent ?: 0, percent == null)
                .setContentIntent(openApp)
                .setOnlyAlertOnce(true)
                .setOngoing(true)
                .build()
        }
    }
}
