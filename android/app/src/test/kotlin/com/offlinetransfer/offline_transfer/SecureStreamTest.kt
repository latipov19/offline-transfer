package com.offlinetransfer.offline_transfer

import org.junit.After
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Before
import org.junit.Test
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.PipedInputStream
import java.io.PipedOutputStream
import java.io.RandomAccessFile
import java.nio.file.Files
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.concurrent.atomic.AtomicLong
import kotlin.concurrent.thread

class SecureStreamTest {
    private val key = ByteArray(32).also(SecureRandom()::nextBytes)
    private val tid = "4f1c2d3e-aaaa-bbbb-cccc-0123456789ab"
    private lateinit var dir: File

    @Before
    fun setUp() {
        dir = Files.createTempDirectory("secure-stream").toFile()
    }

    @After
    fun tearDown() {
        dir.deleteRecursively()
    }

    private fun data(size: Int) = ByteArray(size) { ((it * 31 + 7) % 251).toByte() }

    private fun sha(bytes: ByteArray) =
        SecureStream.hex(MessageDigest.getInstance("SHA-256").digest(bytes))

    private fun encode(
        source: ByteArray,
        offset: Long = 0,
        sessionKey: ByteArray = key,
        control: StreamControl = StreamControl(),
    ): Pair<ByteArray, String> {
        val out = ByteArrayOutputStream()
        val digest = StreamSender(sessionKey, tid, source.size.toLong(), offset, control)
            .run(ByteArrayInputStream(source), out)
        return out.toByteArray() to digest
    }

    private class Received(val digest: String?, val error: Exception?, val durable: Long, val checkpoints: List<Long>)

    private fun decode(
        wire: ByteArray,
        size: Long,
        part: File,
        offset: Long = 0,
        sessionKey: ByteArray = key,
        checkpointInterval: Long = SecureStream.CHECKPOINT_INTERVAL,
        readAhead: Boolean = false,
    ): Received {
        val checkpoints = mutableListOf<Long>()
        val receiver = StreamReceiver(sessionKey, tid, size, offset, StreamControl(), checkpointInterval) {
            checkpoints += it
        }
        return RandomAccessFile(part, "rw").use { file ->
            try {
                val raw = ByteArrayInputStream(wire)
                val input = StreamReceiver.dataInput(if (readAhead) ReadAheadInputStream(raw, chunkSize = 4096) else raw)
                val header = receiver.readHeader(input)
                Received(receiver.run(input, header, file), null, receiver.durableBytes, checkpoints)
            } catch (e: Exception) {
                Received(null, e, receiver.durableBytes, checkpoints)
            }
        }
    }

    @Test
    fun roundTripsMultiRecordFileAndHashesIt() {
        val source = data(3 * SecureStream.RECORD_SIZE + 17)
        val (wire, sentDigest) = encode(source)
        val part = File(dir, "a.part")
        val result = decode(wire, source.size.toLong(), part)
        assertEquals(null, result.error)
        assertEquals(sha(source), sentDigest)
        assertEquals(sentDigest, result.digest)
        assertArrayEquals(source, part.readBytes())
    }

    @Test
    fun emptyFileProducesHeaderOnly() {
        val (wire, digest) = encode(ByteArray(0))
        val part = File(dir, "empty.part")
        val result = decode(wire, 0, part)
        assertEquals(sha(ByteArray(0)), digest)
        assertEquals(digest, result.digest)
        assertEquals(0L, part.length())
    }

    @Test
    fun resumesFromCheckpointAndDigestCoversWholeFile() {
        val source = data(4 * SecureStream.RECORD_SIZE + 99)
        val offset = 2L * SecureStream.RECORD_SIZE
        val part = File(dir, "resume.part")
        // The receiver already holds the verified prefix (plus junk past the checkpoint).
        part.writeBytes(source.copyOfRange(0, offset.toInt()) + ByteArray(5000) { 1 })
        val (wire, digest) = encode(source, offset)
        val result = decode(wire, source.size.toLong(), part, offset)
        assertEquals(null, result.error)
        assertEquals(sha(source), digest)
        assertEquals(digest, result.digest)
        assertArrayEquals(source, part.readBytes())
    }

    @Test
    fun tamperedRecordIsRejectedAndVerifiedPrefixIsKept() {
        val source = data(3 * SecureStream.RECORD_SIZE)
        val (wire, _) = encode(source)
        // Flip one byte inside the second record's ciphertext.
        val headerLength = 4 + 1 + tid.length + 8 + 8 + 8 + 4
        val secondRecord = headerLength + 4 + SecureStream.RECORD_SIZE + SecureStream.TAG_BYTES + 4
        wire[secondRecord + 100] = (wire[secondRecord + 100].toInt() xor 1).toByte()
        val result = decode(wire, source.size.toLong(), File(dir, "t.part"))
        assertTrue(result.error is ProtocolException)
        assertEquals(SecureStream.RECORD_SIZE.toLong(), result.durable)
        assertEquals(listOf(SecureStream.RECORD_SIZE.toLong()), result.checkpoints)
    }

    @Test
    fun wrongKeyFailsAuthentication() {
        val source = data(1000)
        val (wire, _) = encode(source)
        val other = ByteArray(32).also(SecureRandom()::nextBytes)
        val result = decode(wire, source.size.toLong(), File(dir, "k.part"), sessionKey = other)
        assertTrue(result.error is ProtocolException)
        assertEquals(0L, result.durable)
    }

    @Test
    fun truncatedStreamReportsIncompleteAndCheckpointsCompletedRecords() {
        val source = data(5 * SecureStream.RECORD_SIZE)
        val (wire, _) = encode(source)
        val cut = wire.copyOfRange(0, wire.size - SecureStream.RECORD_SIZE - 50)
        val part = File(dir, "cut.part")
        val result = decode(wire = cut, size = source.size.toLong(), part = part)
        assertTrue(result.error is IOException)
        assertEquals(3L * SecureStream.RECORD_SIZE, result.durable)
        assertArrayEquals(
            source.copyOfRange(0, 3 * SecureStream.RECORD_SIZE),
            part.readBytes().copyOfRange(0, 3 * SecureStream.RECORD_SIZE),
        )
    }

    @Test
    fun checkpointsAreWrittenPeriodicallyForLargeFiles() {
        val source = data(40 * SecureStream.RECORD_SIZE + 3)
        val (wire, digest) = encode(source)
        val result = decode(
            wire,
            source.size.toLong(),
            File(dir, "big.part"),
            checkpointInterval = 16L shl 20,
        )
        assertEquals(digest, result.digest)
        assertEquals(listOf(16L shl 20, 32L shl 20), result.checkpoints)
    }

    @Test
    fun headerForAnotherTransferIsRejected() {
        val source = data(10)
        val out = ByteArrayOutputStream()
        StreamSender(key, "other-transfer", 10, 0, StreamControl()).run(ByteArrayInputStream(source), out)
        val receiver = StreamReceiver(key, tid, 10, 0, StreamControl()) {}
        try {
            receiver.readHeader(StreamReceiver.dataInput(ByteArrayInputStream(out.toByteArray())))
            fail("Expected ProtocolException")
        } catch (e: ProtocolException) {
            // expected
        }
    }

    @Test
    fun invalidResumeOffsetIsRejected() {
        try {
            StreamSender(key, tid, 10L * SecureStream.RECORD_SIZE, 1234, StreamControl())
            fail("Expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            // expected
        }
    }

    @Test
    fun cancelUnblocksAWriterStuckOnAFullPipe() {
        val source = data(8 * SecureStream.RECORD_SIZE)
        val control = StreamControl()
        val sink = PipedOutputStream()
        val reader = PipedInputStream(sink, 1024) // nobody reads: the writer blocks
        control.closeOnAbort(sink)
        control.closeOnAbort(reader)
        var error: Exception? = null
        val worker = thread {
            try {
                StreamSender(key, tid, source.size.toLong(), 0, control).run(ByteArrayInputStream(source), sink)
            } catch (e: Exception) {
                error = e
            }
        }
        Thread.sleep(200)
        control.abort(StreamControl.CANCELLED)
        worker.join(5000)
        assertTrue("writer must stop", !worker.isAlive)
        assertTrue(error is IOException)
    }

    @Test
    fun codecIsFarFasterThanAnyRadioLink() {
        val source = data(64 * SecureStream.RECORD_SIZE)
        val warmup = source.copyOfRange(0, 16 * SecureStream.RECORD_SIZE)
        repeat(4) {
            val (wire, _) = encode(warmup)
            decode(wire, warmup.size.toLong(), File(dir, "warm.part"))
        }
        val sealStart = System.nanoTime()
        val (wire, digest) = encode(source)
        val sealSeconds = (System.nanoTime() - sealStart) / 1e9
        val openStart = System.nanoTime()
        val result = decode(wire, source.size.toLong(), File(dir, "speed.part"))
        val openSeconds = (System.nanoTime() - openStart) / 1e9
        val mb = source.size.toDouble() / (1 shl 20)
        println(
            "SecureStream on this JVM: seal+hash ${"%.0f".format(mb / sealSeconds)} MB/s, " +
                "open+hash+write ${"%.0f".format(mb / openSeconds)} MB/s",
        )
        assertEquals(digest, result.digest)
        // Android uses Conscrypt/BoringSSL with ARMv8 AES; this desktop JVM floor only
        // guards against accidental quadratic work in the codec itself.
        assertTrue(mb / sealSeconds > 20 && mb / openSeconds > 20)
    }

    @Test
    fun readAheadDeliversEveryByteThroughTheFullPipeline() {
        val source = data(3 * SecureStream.RECORD_SIZE + 4321)
        val (wire, digest) = encode(source)
        val part = File(dir, "ahead.part")
        val result = decode(wire, source.size.toLong(), part, readAhead = true)
        assertEquals(null, result.error)
        assertEquals(digest, result.digest)
        assertArrayEquals(source, part.readBytes())
    }

    @Test
    fun readAheadDeliversDataBeforeReportingTheFailure() {
        val payload = data(50_000)
        val failing = object : java.io.InputStream() {
            private var position = 0
            override fun read(): Int = throw UnsupportedOperationException()
            override fun read(b: ByteArray, off: Int, len: Int): Int {
                if (position >= payload.size) throw IOException("Connection lost")
                val n = minOf(len, 777, payload.size - position)
                System.arraycopy(payload, position, b, off, n)
                position += n
                return n
            }
        }
        val ahead = ReadAheadInputStream(failing, chunkSize = 1024, capacity = 4)
        val received = ByteArrayOutputStream()
        val buffer = ByteArray(3000)
        try {
            while (true) {
                val n = ahead.read(buffer, 0, buffer.size)
                if (n < 0) break
                received.write(buffer, 0, n)
            }
            fail("Expected the source failure")
        } catch (e: IOException) {
            assertEquals("Connection lost", e.message)
        }
        assertArrayEquals(payload, received.toByteArray())
    }

    @Test
    fun closingReadAheadUnblocksAStalledSource() {
        val writer = PipedOutputStream()
        val stalled = PipedInputStream(writer) // nothing is ever written
        val ahead = ReadAheadInputStream(stalled)
        var error: Exception? = null
        val consumer = thread {
            try {
                ahead.read(ByteArray(10), 0, 10)
            } catch (e: Exception) {
                error = e
            }
        }
        Thread.sleep(200)
        ahead.close()
        consumer.join(3000)
        assertTrue("reader must stop", !consumer.isAlive)
        assertTrue(error is IOException)
    }

    @Test
    fun pauseHoldsTheSenderUntilResume() {
        val source = data(6 * SecureStream.RECORD_SIZE)
        val sent = AtomicLong()
        val control = StreamControl { sent.set(it) }
        control.pause()
        val out = ByteArrayOutputStream()
        val worker = thread {
            StreamSender(key, tid, source.size.toLong(), 0, control).run(ByteArrayInputStream(source), out)
        }
        Thread.sleep(300)
        assertEquals(0L, sent.get())
        control.resume()
        worker.join(5000)
        assertEquals(source.size.toLong(), sent.get())
    }
}
