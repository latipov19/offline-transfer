package com.offlinetransfer.offline_transfer

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.provider.OpenableColumns
import android.system.Os
import android.util.Log
import com.google.android.gms.nearby.Nearby
import com.google.android.gms.nearby.connection.ConnectionsClient
import com.google.android.gms.nearby.connection.Payload
import com.google.android.gms.nearby.connection.PayloadCallback
import com.google.android.gms.nearby.connection.PayloadTransferUpdate
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.RandomAccessFile
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

/**
 * Native data plane for transfers.
 *
 * The nearby_connections plugin still handles advertising, discovery and the
 * connection lifecycle; this engine accepts connections with its own
 * [PayloadCallback] so file data can travel as STREAM payloads, sealed with
 * hardware-accelerated AES-GCM, without crossing the Flutter channel byte by byte.
 */
class TransferEngine(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val main = Handler(Looper.getMainLooper())
    private val io: ExecutorService = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "transfer-io").apply { isDaemon = true }
    }
    private val methods = MethodChannel(messenger, "offline_transfer/engine")
    private val events = EventChannel(messenger, "offline_transfer/engine/events")
    @Volatile private var sink: EventChannel.EventSink? = null
    private val context: Context get() = activity.applicationContext
    private val client: ConnectionsClient get() = Nearby.getConnectionsClient(activity)

    private val sends = ConcurrentHashMap<String, SendJob>()
    private val lock = Any()
    private var receive: ReceiveJob? = null
    private var unclaimedStream: Payload? = null
    private var pendingPick: MethodChannel.Result? = null

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    // ── Channels ────────────────────────────────────────────────────────────

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    private fun emit(event: Map<String, Any?>) {
        main.post { sink?.success(event) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "accept" -> accept(call.require("endpointId"), result)
                "sendBytes" -> sendBytes(call.require("endpointId"), call.require("data"), result)
                "startSend" -> {
                    startSend(call)
                    result.success(null)
                }
                "pauseSend" -> {
                    sends[call.require<String>("transferId")]?.control?.pause()
                    result.success(null)
                }
                "resumeSend" -> {
                    sends[call.require<String>("transferId")]?.control?.resume()
                    result.success(null)
                }
                "cancelSend" -> {
                    val job = sends[call.require<String>("transferId")]
                    job?.cancel()
                    // Reply once the job has fully stopped, so a retry never overlaps it.
                    io.execute {
                        job?.awaitFinished()
                        main.post { result.success(null) }
                    }
                }
                "armReceive" -> armReceive(call, result)
                "cancelReceive" -> {
                    val transferId = call.require<String>("transferId")
                    val job = synchronized(lock) { receive?.takeIf { it.transferId == transferId } }
                    job?.cancel()
                    // Reply after the job wrote its final checkpoint, so a retry resumes from it.
                    io.execute {
                        job?.awaitFinished()
                        main.post { result.success(null) }
                    }
                }
                "reset" -> {
                    cancelAll()
                    result.success(null)
                }
                "pickFiles" -> pickFiles(call.argument<List<String>>("mimeTypes"), result)
                "statSource" -> io.execute {
                    val info = statSource(call.require("source"))
                    main.post { result.success(info) }
                }
                "releaseSource" -> {
                    releaseSource(call.require("source"))
                    result.success(null)
                }
                "isWifiEnabled" -> result.success(isWifiEnabled())
                "freeSpace" -> result.success(File(call.require<String>("path")).usableSpace)
                "scanFile" -> {
                    MediaScannerConnection.scanFile(context, arrayOf(call.require<String>("path")), null, null)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("ENGINE", e.message ?: e.toString(), null)
        }
    }

    private fun <T> MethodCall.require(name: String): T =
        argument<T>(name) ?: throw IllegalArgumentException("Missing argument: $name")

    private fun MethodCall.long(name: String): Long =
        (argument<Number>(name) ?: throw IllegalArgumentException("Missing argument: $name")).toLong()

    // ── Connection + control bytes ──────────────────────────────────────────

    private fun accept(endpointId: String, result: MethodChannel.Result) {
        client.acceptConnection(endpointId, payloadCallback)
            .addOnSuccessListener {
                Log.i(TAG, "accepted $endpointId")
                result.success(true)
            }
            .addOnFailureListener { e ->
                Log.w(TAG, "accept $endpointId failed: ${e.message}")
                result.error("ACCEPT", e.message, null)
            }
    }

    private fun sendBytes(endpointId: String, data: ByteArray, result: MethodChannel.Result) {
        client.sendPayload(endpointId, Payload.fromBytes(data))
            .addOnSuccessListener { result.success(null) }
            .addOnFailureListener { e ->
                Log.w(TAG, "control message (${data.size} B) failed: ${e.message}")
                result.error("SEND", e.message, null)
            }
    }

    private val payloadCallback = object : PayloadCallback() {
        override fun onPayloadReceived(endpointId: String, payload: Payload) {
            when (payload.type) {
                Payload.Type.BYTES -> payload.asBytes()?.let { bytes ->
                    emit(mapOf("type" to "bytes", "endpointId" to endpointId, "data" to bytes))
                }
                Payload.Type.STREAM -> {
                    Log.i(TAG, "incoming stream ${payload.id}")
                    claimStream(payload)
                }
                else -> client.cancelPayload(payload.id)
            }
        }

        override fun onPayloadTransferUpdate(endpointId: String, update: PayloadTransferUpdate) {
            val status = update.status
            if (status != PayloadTransferUpdate.Status.FAILURE &&
                status != PayloadTransferUpdate.Status.CANCELED
            ) {
                return
            }
            val id = update.payloadId
            val send = sends.values.firstOrNull { it.payloadId == id }
            val recv = synchronized(lock) { receive?.takeIf { it.payloadId == id } }
            if (send == null && recv == null) return
            val what = if (status == PayloadTransferUpdate.Status.FAILURE) "failed" else "was cancelled"
            // Keep "Connection lost" first: Dart classifies by it.
            val reason = "Connection lost: Nearby stream $id $what after " +
                "${update.bytesTransferred} of ${update.totalBytes} bytes"
            Log.w(TAG, reason)
            send?.control?.abort(reason)
            recv?.control?.abort(reason)
        }
    }

    // ── Progress ────────────────────────────────────────────────────────────

    private fun progressReporter(transferId: String, direction: String, total: Long): (Long) -> Unit {
        var lastEvent = 0L
        var lastNotification = 0L
        return { bytes ->
            val now = SystemClock.elapsedRealtime()
            if (now - lastEvent >= PROGRESS_INTERVAL_MS || bytes >= total) {
                lastEvent = now
                emit(
                    mapOf(
                        "type" to "progress",
                        "transferId" to transferId,
                        "direction" to direction,
                        "bytes" to bytes,
                    ),
                )
            }
            if (now - lastNotification >= 1000) {
                lastNotification = now
                TransferForegroundService.publishProgress(
                    context,
                    direction == "send",
                    bytes,
                    total,
                )
            }
        }
    }

    // ── Sending ─────────────────────────────────────────────────────────────

    private fun startSend(call: MethodCall) {
        val transferId = call.require<String>("transferId")
        val job = SendJob(
            transferId = transferId,
            endpointId = call.require("endpointId"),
            key = call.require("key"),
            source = call.require("source"),
            size = call.long("size"),
            offset = call.long("offset"),
        )
        sends.put(transferId, job)?.cancel()
        io.execute(job::run)
    }

    private inner class SendJob(
        val transferId: String,
        private val endpointId: String,
        private val key: ByteArray,
        private val source: String,
        private val size: Long,
        private val offset: Long,
    ) {
        val control = StreamControl(progressReporter(transferId, "send", size))
        @Volatile var payloadId: Long = NO_PAYLOAD
        private val finished = CountDownLatch(1)

        fun cancel() {
            control.abort(StreamControl.CANCELLED)
            val id = payloadId
            if (id != NO_PAYLOAD) client.cancelPayload(id)
        }

        fun awaitFinished() {
            finished.await(JOB_STOP_TIMEOUT_S, TimeUnit.SECONDS)
        }

        fun run() {
            var pipe: Array<ParcelFileDescriptor>? = null
            var handedOff = false
            Log.i(TAG, "send $transferId: $size bytes from offset $offset")
            val startedAt = SystemClock.elapsedRealtime()
            try {
                val actualSize = sourceSize(source)
                if (actualSize >= 0 && actualSize != size) {
                    throw IOException("The file changed after it was selected")
                }
                val input = openSource(source)
                control.closeOnAbort(input)
                pipe = ParcelFileDescriptor.createPipe()
                enlargePipe(pipe[1])
                val output = ParcelFileDescriptor.AutoCloseOutputStream(pipe[1])
                control.closeOnAbort(output)
                val readSide = pipe[0]
                val payload = Payload.fromStream(readSide)
                payloadId = payload.id
                handedOff = true
                // Nearby owns the read side from here on: it keeps reading this very
                // descriptor after sendPayload() completes and closes it when the
                // payload ends, which is what wakes a blocked write with EPIPE.
                // Closing it ourselves killed every stream at byte 0.
                client.sendPayload(endpointId, payload)
                    .addOnSuccessListener { Log.i(TAG, "send $transferId: stream $payloadId accepted") }
                    .addOnFailureListener { e ->
                        Log.w(TAG, "send $transferId: Nearby refused stream: ${e.message}")
                        runCatching { readSide.close() }
                        control.abort("Could not start the stream: ${e.message}")
                    }
                val digest = input.use {
                    StreamSender(key, transferId, size, offset, control).run(it, output)
                }
                output.close()
                Log.i(TAG, "send $transferId: all records written, ${rate(size - offset, startedAt)}")
                emit(
                    mapOf(
                        "type" to "sendDone",
                        "transferId" to transferId,
                        "sha256" to digest,
                        "bytes" to size,
                    ),
                )
            } catch (e: Exception) {
                val id = payloadId
                if (id != NO_PAYLOAD) runCatching { client.cancelPayload(id) }
                val message = control.abortReason ?: describe(e)
                Log.w(TAG, "send $transferId failed: $message", e)
                emit(
                    mapOf(
                        "type" to "sendError",
                        "transferId" to transferId,
                        "message" to message,
                        "cancelled" to (control.abortReason == StreamControl.CANCELLED),
                    ),
                )
            } finally {
                pipe?.let {
                    runCatching { it[1].close() }
                    if (!handedOff) runCatching { it[0].close() }
                }
                sends.remove(transferId, this)
                finished.countDown()
            }
        }
    }

    // ── Receiving ───────────────────────────────────────────────────────────

    private fun armReceive(call: MethodCall, result: MethodChannel.Result) {
        val partPath = call.require<String>("partPath")
        val offset = call.long("offset")
        val size = call.long("size")
        // Refuse before the sender is told to start, so no data moves at all.
        val folder = File(partPath).parentFile
        folder?.mkdirs()
        val needed = size - offset
        val free = folder?.usableSpace ?: Long.MAX_VALUE
        if (needed > 0 && free < needed + SPACE_MARGIN) {
            result.error("NO_SPACE", "Not enough storage space", mapOf("needed" to needed, "available" to free))
            return
        }
        val job = ReceiveJob(
            transferId = call.require("transferId"),
            key = call.require("key"),
            partPath = partPath,
            offset = offset,
            size = size,
        )
        // Detach any earlier attempt first: streams arriving meanwhile wait as
        // unclaimed instead of reaching a job that is shutting down.
        val previous = synchronized(lock) {
            val old = receive
            receive = null
            old
        }
        previous?.cancel()
        io.execute {
            // Never let two attempts touch the same partial file at once.
            previous?.awaitFinished()
            synchronized(lock) {
                receive = job
                unclaimedStream?.let {
                    job.offer(it)
                    unclaimedStream = null
                }
            }
            job.run()
        }
        result.success(null)
    }

    private fun claimStream(payload: Payload) {
        synchronized(lock) {
            val job = receive
            if (job != null) {
                job.offer(payload)
                return
            }
            unclaimedStream?.let { client.cancelPayload(it.id) }
            unclaimedStream = payload
        }
    }

    private inner class ReceiveJob(
        val transferId: String,
        private val key: ByteArray,
        private val partPath: String,
        private val offset: Long,
        private val size: Long,
    ) {
        val control = StreamControl(progressReporter(transferId, "recv", size))
        @Volatile var payloadId: Long = NO_PAYLOAD
        private val streams = LinkedBlockingQueue<Payload>()
        private val finished = CountDownLatch(1)

        fun offer(payload: Payload) {
            streams.offer(payload)
        }

        fun cancel() {
            control.abort(StreamControl.CANCELLED)
            val id = payloadId
            if (id != NO_PAYLOAD) client.cancelPayload(id)
        }

        fun awaitFinished() {
            finished.await(JOB_STOP_TIMEOUT_S, TimeUnit.SECONDS)
        }

        fun run() {
            var file: RandomAccessFile? = null
            var receiver: StreamReceiver? = null
            Log.i(TAG, "receive $transferId: $size bytes from offset $offset")
            try {
                val part = File(partPath)
                part.parentFile?.mkdirs()
                val needed = size - offset
                val free = part.parentFile?.usableSpace ?: Long.MAX_VALUE
                if (needed > 0 && free < needed + SPACE_MARGIN) {
                    throw NoSpaceException(needed, free)
                }
                // Deliberately not closed on abort: the receiver still needs it to
                // fsync and checkpoint what it verified (closing the stream is enough
                // to wake a blocked read).
                file = RandomAccessFile(part, "rw")
                val activeReceiver = StreamReceiver(key, transferId, size, offset, control) {
                    writeCheckpoint(partPath, it)
                }
                receiver = activeReceiver
                while (true) {
                    control.ensureActive()
                    val payload = streams.poll(500, TimeUnit.MILLISECONDS) ?: continue
                    val incoming = payload.asStream()?.asInputStream()
                    if (incoming == null) {
                        client.cancelPayload(payload.id)
                        continue
                    }
                    // Keep the network draining while we decrypt, write and fsync.
                    val stream = ReadAheadInputStream(incoming)
                    val startedAt = SystemClock.elapsedRealtime()
                    payloadId = payload.id
                    control.closeOnAbort(stream)
                    val input = StreamReceiver.dataInput(stream)
                    val header = try {
                        activeReceiver.readHeader(input)
                    } catch (e: ProtocolException) {
                        // A stale stream from an earlier attempt; wait for the right one.
                        Log.w(TAG, "receive $transferId: ignoring stream ${payload.id}: ${e.message}")
                        runCatching { stream.close() }
                        client.cancelPayload(payload.id)
                        continue
                    }
                    val digest = activeReceiver.run(input, header, file)
                    runCatching { stream.close() }
                    file.close()
                    Log.i(TAG, "receive $transferId: complete, ${rate(size - offset, startedAt)}")
                    emit(
                        mapOf(
                            "type" to "recvDone",
                            "transferId" to transferId,
                            "sha256" to digest,
                            "bytes" to size,
                        ),
                    )
                    return
                }
            } catch (e: Exception) {
                val message = control.abortReason ?: describe(e)
                val saved = receiver?.durableBytes ?: offset
                Log.w(TAG, "receive $transferId failed after saving $saved bytes: $message", e)
                val event = mutableMapOf<String, Any?>(
                    "type" to "recvError",
                    "transferId" to transferId,
                    "message" to message,
                    "cancelled" to (control.abortReason == StreamControl.CANCELLED),
                    "checkpoint" to saved,
                )
                if (e is NoSpaceException) {
                    event["code"] = "noSpace"
                    event["needed"] = e.needed
                    event["available"] = e.available
                }
                emit(event)
            } finally {
                runCatching { file?.close() }
                synchronized(lock) { if (receive === this) receive = null }
                finished.countDown()
            }
        }
    }

    private class NoSpaceException(val needed: Long, val available: Long) :
        IOException("Not enough storage space")

    private fun writeCheckpoint(partPath: String, bytes: Long) {
        val target = File("$partPath.ckpt")
        val temp = File("$partPath.ckpt.tmp")
        FileOutputStream(temp).use {
            it.write(bytes.toString().toByteArray(Charsets.US_ASCII))
            it.fd.sync()
        }
        if (!temp.renameTo(target)) {
            target.delete()
            if (!temp.renameTo(target)) throw IOException("Could not save resume checkpoint")
        }
    }

    // ── Sources (picked files) ──────────────────────────────────────────────

    private fun isContent(source: String) =
        source.startsWith("content://") || source.startsWith("file://")

    private fun openSource(source: String): InputStream =
        if (isContent(source)) {
            context.contentResolver.openInputStream(Uri.parse(source))
                ?: throw FileNotFoundException("The selected file is no longer available")
        } else {
            FileInputStream(source)
        }

    /** Size in bytes, -1 if the provider cannot tell; throws if the file is gone. */
    private fun sourceSize(source: String): Long {
        if (!isContent(source)) {
            val file = File(source)
            if (!file.exists()) throw FileNotFoundException("The selected file is no longer available")
            return file.length()
        }
        val uri = Uri.parse(source)
        val fromDescriptor = runCatching {
            context.contentResolver.openFileDescriptor(uri, "r")?.use { it.statSize }
        }.getOrNull()
        if (fromDescriptor != null && fromDescriptor >= 0) return fromDescriptor
        return queryMeta(uri).second
    }

    private fun queryMeta(uri: Uri): Pair<String?, Long> {
        var name: String? = null
        var size = -1L
        context.contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (nameIndex >= 0 && !cursor.isNull(nameIndex)) name = cursor.getString(nameIndex)
                val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) size = cursor.getLong(sizeIndex)
            }
        }
        return name to size
    }

    private fun statSource(source: String): Map<String, Any?> = try {
        mapOf("exists" to true, "size" to sourceSize(source))
    } catch (e: Exception) {
        mapOf("exists" to false, "size" to -1L)
    }

    private fun releaseSource(source: String) {
        if (!source.startsWith("content://")) return
        runCatching {
            context.contentResolver.releasePersistableUriPermission(
                Uri.parse(source),
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        }
    }

    private fun pickFiles(mimeTypes: List<String>?, result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("BUSY", "The file picker is already open", null)
            return
        }
        val types = mimeTypes?.filter { it.isNotBlank() }.orEmpty()
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = if (types.size == 1) types[0] else "*/*"
            if (types.size > 1) putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        pendingPick = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST_PICK)
        } catch (e: Exception) {
            pendingPick = null
            result.error("PICKER", e.message, null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_PICK) return false
        val result = pendingPick ?: return true
        pendingPick = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(emptyList<Any>())
            return true
        }
        val uris = mutableListOf<Uri>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let(uris::add)
        } else {
            data.data?.let(uris::add)
        }
        io.execute {
            val files = uris.distinct().map(::describe)
            main.post { result.success(files) }
        }
        return true
    }

    private fun describe(uri: Uri): Map<String, Any?> {
        val resolver = context.contentResolver
        runCatching { resolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
        val (name, querySize) = runCatching { queryMeta(uri) }.getOrDefault(null to -1L)
        var size = querySize
        if (size < 0) {
            size = runCatching { resolver.openFileDescriptor(uri, "r")?.use { it.statSize } }
                .getOrNull() ?: -1L
        }
        return mapOf(
            "uri" to uri.toString(),
            "name" to (name ?: uri.lastPathSegment?.substringAfterLast('/') ?: "file"),
            "size" to size,
            "mimeType" to runCatching { resolver.getType(uri) }.getOrNull(),
        )
    }

    private fun isWifiEnabled(): Boolean = runCatching {
        (context.getSystemService(Context.WIFI_SERVICE) as WifiManager).isWifiEnabled
    }.getOrDefault(true)

    private fun enlargePipe(pfd: ParcelFileDescriptor) {
        // A 1 MiB pipe lets the next record be sealed while Nearby drains the last one.
        runCatching { Os.fcntlInt(pfd.fileDescriptor, F_SETPIPE_SZ, SecureStream.RECORD_SIZE) }
    }

    // ── Lifecycle ───────────────────────────────────────────────────────────

    private fun cancelAll() {
        sends.values.forEach { it.cancel() }
        synchronized(lock) {
            receive?.cancel()
            unclaimedStream?.let { client.cancelPayload(it.id) }
            unclaimedStream = null
        }
    }

    fun dispose() {
        cancelAll()
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        pendingPick?.success(emptyList<Any>())
        pendingPick = null
        io.shutdown()
    }

    companion object {
        private const val REQUEST_PICK = 0x4F54
        private const val NO_PAYLOAD = Long.MIN_VALUE
        private const val PROGRESS_INTERVAL_MS = 200L
        private const val SPACE_MARGIN = 32L shl 20
        private const val F_SETPIPE_SZ = 1031
        private const val JOB_STOP_TIMEOUT_S = 5L
        private const val TAG = "OTEngine"

        private fun rate(bytes: Long, since: Long): String {
            val seconds = (SystemClock.elapsedRealtime() - since).coerceAtLeast(1) / 1000.0
            return "%d bytes in %.1f s = %.2f MB/s".format(bytes, seconds, bytes / seconds / (1 shl 20))
        }

        /** Readable cause; a truncated stream is reported as a lost connection. */
        private fun describe(error: Exception): String = when (error) {
            is java.io.EOFException -> "Connection closed before the file was complete"
            else -> "${error.javaClass.simpleName}: ${error.message ?: "no details"}"
        }
    }
}
