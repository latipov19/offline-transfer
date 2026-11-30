package com.offlinetransfer.offline_transfer

import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.Closeable
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock
import javax.crypto.Cipher
import kotlin.concurrent.withLock
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * File-data wire format (protocol v3). Pure JVM so it can be unit tested.
 *
 * Header (plaintext; every field is bound into each record's AAD or checked
 * against values the receiver already learned over the authenticated control
 * channel):
 *   "OTS3" | u8 tidLen | tid | i64 offset | i64 fileSize | 8B nonce | i32 recordSize
 *
 * Records, one per [RECORD_SIZE] bytes of plaintext (the last may be shorter):
 *   i32 sealedLen | AES-256-GCM(plaintext) || 16B tag
 *   IV  = nonce(8) || u32 absoluteRecordIndex
 *   AAD = tid || i64 absoluteRecordIndex || i64 fileSize
 *
 * The stream ends after the record that completes the file. Resuming starts at
 * a record boundary, so the receiver keeps every byte it already verified.
 */
object SecureStream {
    const val RECORD_SIZE = 1 shl 20
    const val TAG_BYTES = 16
    /// fsync + checkpoint spacing. Errors still checkpoint up to the last verified
    /// record, so this only bounds the loss if the process dies outright.
    const val CHECKPOINT_INTERVAL = 64L shl 20
    private val MAGIC = byteArrayOf(0x4F, 0x54, 0x53, 0x33) // "OTS3"
    private const val KEY_LABEL = "offline-transfer/stream/v3"

    /** Separate key for file data so it never shares a key with control HMACs. */
    fun deriveKey(sessionKey: ByteArray): SecretKeySpec {
        require(sessionKey.size == 32) { "Session key must be 32 bytes" }
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(sessionKey, "HmacSHA256"))
        return SecretKeySpec(mac.doFinal(KEY_LABEL.toByteArray(Charsets.US_ASCII)), "AES")
    }

    fun isValidOffset(offset: Long, fileSize: Long): Boolean =
        offset in 0..fileSize && (offset % RECORD_SIZE == 0L || offset == fileSize)

    internal fun iv(nonce: ByteArray, index: Long): ByteArray =
        ByteBuffer.allocate(12).put(nonce).putInt(index.toInt()).array()

    internal fun aad(tid: ByteArray, index: Long, fileSize: Long): ByteArray =
        ByteBuffer.allocate(tid.size + 16).put(tid).putLong(index).putLong(fileSize).array()

    fun hex(bytes: ByteArray): String {
        val chars = CharArray(bytes.size * 2)
        val digits = "0123456789abcdef"
        for (i in bytes.indices) {
            val v = bytes[i].toInt() and 0xFF
            chars[i * 2] = digits[v ushr 4]
            chars[i * 2 + 1] = digits[v and 0x0F]
        }
        return String(chars)
    }

    data class Header(
        val transferId: String,
        val offset: Long,
        val fileSize: Long,
        val nonce: ByteArray,
        val recordSize: Int,
    )

    fun writeHeader(out: DataOutputStream, header: Header) {
        val tid = header.transferId.toByteArray(Charsets.US_ASCII)
        require(tid.size in 1..64) { "Invalid transfer id" }
        out.write(MAGIC)
        out.writeByte(tid.size)
        out.write(tid)
        out.writeLong(header.offset)
        out.writeLong(header.fileSize)
        out.write(header.nonce)
        out.writeInt(header.recordSize)
    }

    fun readHeader(input: DataInputStream): Header {
        val magic = ByteArray(4)
        input.readFully(magic)
        if (!magic.contentEquals(MAGIC)) throw ProtocolException("Not an Offline Transfer stream")
        val tidLength = input.readUnsignedByte()
        if (tidLength !in 1..64) throw ProtocolException("Invalid transfer id")
        val tid = ByteArray(tidLength)
        input.readFully(tid)
        val offset = input.readLong()
        val fileSize = input.readLong()
        val nonce = ByteArray(8)
        input.readFully(nonce)
        val recordSize = input.readInt()
        return Header(String(tid, Charsets.US_ASCII), offset, fileSize, nonce, recordSize)
    }
}

class ProtocolException(message: String) : IOException(message)

class CancelledException : IOException("Cancelled")

/**
 * Pause / cancel / progress hooks shared by the sender and receiver loops.
 * Cancelling closes registered streams so blocked I/O wakes up immediately.
 */
class StreamControl(private val progress: (Long) -> Unit = {}) {
    private val lock = ReentrantLock()
    private val changed = lock.newCondition()
    private val closeables = CopyOnWriteArrayList<Closeable>()

    @Volatile var paused = false
        private set
    @Volatile var abortReason: String? = null
        private set

    val isAborted: Boolean get() = abortReason != null

    fun closeOnAbort(closeable: Closeable) {
        closeables.add(closeable)
        if (isAborted) runCatching { closeable.close() }
    }

    fun pause() = lock.withLock { paused = true }

    fun resume() = lock.withLock {
        paused = false
        changed.signalAll()
    }

    fun abort(reason: String) {
        lock.withLock {
            if (abortReason == null) abortReason = reason
            changed.signalAll()
        }
        for (closeable in closeables) runCatching { closeable.close() }
    }

    fun ensureActive() {
        val reason = abortReason ?: return
        throw if (reason == CANCELLED) CancelledException() else IOException(reason)
    }

    /** Blocks while paused; throws once aborted. */
    fun awaitIfPaused() {
        lock.withLock {
            while (paused && !isAborted) changed.await(500, TimeUnit.MILLISECONDS)
        }
        ensureActive()
    }

    fun onProgress(bytes: Long) = progress(bytes)

    companion object {
        const val CANCELLED = "Cancelled"
    }
}

/** Reads the source, hashes it, seals it into records and writes the stream. */
class StreamSender(
    sessionKey: ByteArray,
    private val transferId: String,
    private val fileSize: Long,
    private val offset: Long,
    private val control: StreamControl,
    private val random: SecureRandom = SecureRandom(),
) {
    private val key = SecureStream.deriveKey(sessionKey)

    init {
        require(SecureStream.isValidOffset(offset, fileSize)) { "Invalid resume offset" }
        require(fileSize / SecureStream.RECORD_SIZE < 0xFFFFFFFFL) { "File too large" }
    }

    /** Returns the SHA-256 (hex) of the whole file, prefix included. */
    fun run(source: InputStream, sink: OutputStream): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val plain = ByteArray(SecureStream.RECORD_SIZE)
        val sealed = ByteArray(SecureStream.RECORD_SIZE + SecureStream.TAG_BYTES)

        // The receiver already holds [0, offset); hash it so the digest covers the whole file.
        var prefix = offset
        while (prefix > 0) {
            control.ensureActive()
            val n = source.read(plain, 0, minOf(plain.size.toLong(), prefix).toInt())
            if (n < 0) throw IOException("Source file is shorter than expected")
            digest.update(plain, 0, n)
            prefix -= n
        }

        val tid = transferId.toByteArray(Charsets.US_ASCII)
        val nonce = ByteArray(8).also(random::nextBytes)
        val out = DataOutputStream(BufferedOutputStream(sink, 64 * 1024))
        SecureStream.writeHeader(
            out,
            SecureStream.Header(transferId, offset, fileSize, nonce, SecureStream.RECORD_SIZE),
        )
        out.flush()

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        var position = offset
        var index = offset / SecureStream.RECORD_SIZE
        while (position < fileSize) {
            control.awaitIfPaused()
            val length = minOf(SecureStream.RECORD_SIZE.toLong(), fileSize - position).toInt()
            readFully(source, plain, length)
            digest.update(plain, 0, length)
            cipher.init(
                Cipher.ENCRYPT_MODE,
                key,
                GCMParameterSpec(SecureStream.TAG_BYTES * 8, SecureStream.iv(nonce, index)),
            )
            cipher.updateAAD(SecureStream.aad(tid, index, fileSize))
            val sealedLength = cipher.doFinal(plain, 0, length, sealed, 0)
            out.writeInt(sealedLength)
            out.write(sealed, 0, sealedLength)
            out.flush()
            position += length
            index++
            control.onProgress(position)
        }
        out.flush()
        return SecureStream.hex(digest.digest())
    }

    private fun readFully(input: InputStream, buffer: ByteArray, length: Int) {
        var read = 0
        while (read < length) {
            val n = input.read(buffer, read, length - read)
            if (n < 0) throw IOException("Source file changed during transfer")
            read += n
        }
    }
}

/**
 * Verifies and writes records into the partial file. Every [SecureStream.CHECKPOINT_INTERVAL]
 * bytes the data is fsynced and [checkpoint] records the durable offset, so a dropped
 * connection resumes without re-sending verified data.
 */
class StreamReceiver(
    sessionKey: ByteArray,
    private val transferId: String,
    private val fileSize: Long,
    private val offset: Long,
    private val control: StreamControl,
    private val checkpointInterval: Long = SecureStream.CHECKPOINT_INTERVAL,
    private val checkpoint: (Long) -> Unit,
) {
    private val key = SecureStream.deriveKey(sessionKey)

    /** Bytes durably written and recorded by [checkpoint]. */
    @Volatile var durableBytes: Long = offset
        private set

    init {
        require(SecureStream.isValidOffset(offset, fileSize)) { "Invalid resume offset" }
    }

    /** Reads and validates the header; a mismatch means the stream is not ours. */
    fun readHeader(input: DataInputStream): SecureStream.Header {
        val header = SecureStream.readHeader(input)
        if (header.transferId != transferId) throw ProtocolException("Stream belongs to another transfer")
        if (header.offset != offset) throw ProtocolException("Unexpected resume offset")
        if (header.fileSize != fileSize) throw ProtocolException("File size mismatch")
        if (header.recordSize != SecureStream.RECORD_SIZE) throw ProtocolException("Unsupported record size")
        return header
    }

    /** Returns the SHA-256 (hex) of the complete file. */
    fun run(input: DataInputStream, header: SecureStream.Header, file: RandomAccessFile): String {
        val channel = file.channel
        val digest = MessageDigest.getInstance("SHA-256")
        val plain = ByteArray(SecureStream.RECORD_SIZE + SecureStream.TAG_BYTES)
        val sealed = ByteArray(SecureStream.RECORD_SIZE + SecureStream.TAG_BYTES)

        // Hash the verified prefix already on disk.
        file.setLength(offset)
        var hashed = 0L
        channel.position(0)
        while (hashed < offset) {
            control.ensureActive()
            val n = file.read(plain, 0, minOf(plain.size.toLong(), offset - hashed).toInt())
            if (n < 0) throw IOException("Partial file is shorter than its checkpoint")
            digest.update(plain, 0, n)
            hashed += n
        }
        channel.position(offset)

        val tid = transferId.toByteArray(Charsets.US_ASCII)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        var position = offset
        var index = offset / SecureStream.RECORD_SIZE
        try {
            while (position < fileSize) {
                control.ensureActive()
                val expected = minOf(SecureStream.RECORD_SIZE.toLong(), fileSize - position).toInt()
                val sealedLength = try {
                    input.readInt()
                } catch (e: EOFException) {
                    throw IOException("Connection closed before the file was complete")
                }
                if (sealedLength != expected + SecureStream.TAG_BYTES) {
                    throw ProtocolException("Corrupted record length")
                }
                input.readFully(sealed, 0, sealedLength)
                cipher.init(
                    Cipher.DECRYPT_MODE,
                    key,
                    GCMParameterSpec(SecureStream.TAG_BYTES * 8, SecureStream.iv(header.nonce, index)),
                )
                cipher.updateAAD(SecureStream.aad(tid, index, fileSize))
                val length = try {
                    cipher.doFinal(sealed, 0, sealedLength, plain, 0)
                } catch (e: javax.crypto.AEADBadTagException) {
                    throw ProtocolException("Integrity check failed: data was corrupted or tampered with")
                }
                if (length != expected) throw ProtocolException("Record length mismatch")
                val buffer = ByteBuffer.wrap(plain, 0, length)
                while (buffer.hasRemaining()) channel.write(buffer)
                digest.update(plain, 0, length)
                position += length
                index++
                control.onProgress(position)
                if (position < fileSize && position - durableBytes >= checkpointInterval) {
                    persist(channel, position)
                }
            }
            channel.force(true)
            durableBytes = position
            return SecureStream.hex(digest.digest())
        } catch (e: Exception) {
            // Everything up to [position] is authenticated; keep it for resuming.
            if (position > durableBytes) runCatching { persist(channel, position) }
            throw e
        }
    }

    private fun persist(channel: java.nio.channels.FileChannel, position: Long) {
        channel.force(false)
        checkpoint(position)
        durableBytes = position
    }

    companion object {
        fun dataInput(input: InputStream): DataInputStream =
            DataInputStream(BufferedInputStream(input, 256 * 1024))
    }
}

/**
 * Keeps draining [source] on its own thread into a bounded buffer, so the
 * consumer's slow moments (decrypting, writing, fsync) never stop the network.
 * Data read before a failure is still delivered; the error surfaces after it.
 */
class ReadAheadInputStream(
    private val source: InputStream,
    private val chunkSize: Int = 256 * 1024,
    capacity: Int = 32,
) : InputStream() {
    private val queue = java.util.concurrent.ArrayBlockingQueue<ByteArray>(capacity)
    @Volatile private var failure: IOException? = null
    @Volatile private var closed = false
    private var current: ByteArray? = null
    private var position = 0
    private val pump = Thread(::drain, "read-ahead").apply {
        isDaemon = true
        start()
    }

    private fun drain() {
        try {
            while (!closed) {
                val buffer = ByteArray(chunkSize)
                val n = source.read(buffer, 0, chunkSize)
                if (n < 0) break
                if (n > 0) put(if (n == chunkSize) buffer else buffer.copyOf(n))
            }
        } catch (e: IOException) {
            failure = e
        } catch (e: InterruptedException) {
            failure = IOException("Interrupted")
        } finally {
            put(EOF)
        }
    }

    private fun put(chunk: ByteArray) {
        while (!closed) {
            if (queue.offer(chunk, 100, java.util.concurrent.TimeUnit.MILLISECONDS)) return
        }
    }

    private fun next(): ByteArray {
        while (true) {
            if (closed) throw IOException("Stream closed")
            queue.poll(100, java.util.concurrent.TimeUnit.MILLISECONDS)?.let { return it }
        }
    }

    override fun read(): Int {
        val one = ByteArray(1)
        return if (read(one, 0, 1) < 0) -1 else one[0].toInt() and 0xFF
    }

    override fun read(b: ByteArray, off: Int, len: Int): Int {
        if (len == 0) return 0
        var chunk = current
        while (chunk == null || (chunk !== EOF && position >= chunk.size)) {
            chunk = next()
            current = chunk
            position = 0
        }
        if (chunk === EOF) {
            failure?.let { throw it }
            return -1
        }
        val n = minOf(len, chunk.size - position)
        System.arraycopy(chunk, position, b, off, n)
        position += n
        return n
    }

    override fun available(): Int {
        val chunk = current
        return if (chunk == null || chunk === EOF) 0 else chunk.size - position
    }

    override fun close() {
        if (closed) return
        closed = true
        runCatching { source.close() }
        queue.clear()
        pump.interrupt()
    }

    private companion object {
        val EOF = ByteArray(0)
    }
}
