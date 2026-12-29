package dev.ispect.ispect_native

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedInputStream
import java.io.DataInputStream
import java.io.IOException
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import kotlin.concurrent.thread
import android.os.Process as AndroidProcess

private const val PREFIX_BYTES = 4
private const val MIN_HEADER_BYTES = 20
private const val MAX_ENTRY_BYTES = 64 * 1024
private const val NANOS_PER_SECOND = 1_000_000_000L

internal class LogcatEntry(
    val nanos: Long,
    val priority: Int,
    val tag: String,
    val message: String,
    val bytes: Int,
)

internal fun readLogcat(input: InputStream, onEntry: (LogcatEntry) -> Unit) {
    val stream = DataInputStream(input)
    val prefix = ByteArray(PREFIX_BYTES)
    while (true) {
        val first = stream.read()
        if (first < 0) return
        prefix[0] = first.toByte()
        stream.readFully(prefix, 1, PREFIX_BYTES - 1)
        val lengths = ByteBuffer.wrap(prefix).order(ByteOrder.LITTLE_ENDIAN)
        val length = lengths.short.toInt() and 0xffff
        val header = lengths.short.toInt() and 0xffff
        if (header < MIN_HEADER_BYTES || header + length > MAX_ENTRY_BYTES) {
            throw IOException("Invalid log entry")
        }
        val rest = ByteArray(header - PREFIX_BYTES)
        stream.readFully(rest)
        val payload = ByteArray(length)
        stream.readFully(payload)
        val fields = ByteBuffer.wrap(rest).order(ByteOrder.LITTLE_ENDIAN)
        val seconds = fields.getInt(8).toLong() and 0xffffffffL
        val nanos = fields.getInt(12).toLong() and 0xffffffffL
        parse(seconds * NANOS_PER_SECOND + nanos, payload)?.let(onEntry)
    }
}

private fun parse(nanos: Long, payload: ByteArray): LogcatEntry? {
    if (payload.isEmpty()) return null
    val tagEnd = zeroAfter(payload, 1)
    if (tagEnd == payload.size) return null
    val messageEnd = zeroAfter(payload, tagEnd + 1)
    return LogcatEntry(
        nanos,
        payload[0].toInt(),
        String(payload, 1, tagEnd - 1, Charsets.UTF_8),
        String(payload, tagEnd + 1, messageEnd - tagEnd - 1, Charsets.UTF_8).trimEnd('\n', '\r'),
        payload.size,
    )
}

private fun zeroAfter(bytes: ByteArray, start: Int): Int {
    var index = start
    while (index < bytes.size && bytes[index] != 0.toByte()) index++
    return index
}

internal object NativeLogs {
    private const val MAX_EVENTS = 1000
    private const val MAX_BYTES = 1L * 1024 * 1024
    private const val BATCH_SIZE = 100
    private const val MAX_CHARS = 16_384
    private const val SKIPPED_TAG = "flutter"

    private class Entry(val values: List<Any>, val bytes: Int)

    private class Run(val target: MethodChannel, val session: String, val after: Long?) {
        var process: Process? = null
    }

    private val main by lazy { Handler(Looper.getMainLooper()) }
    private val lock = Any()
    private val queue = EventQueue<Entry>(MAX_EVENTS, MAX_BYTES, BATCH_SIZE, { it.bytes }, ::send)
    private var owner: MethodChannel? = null
    private var current: Run? = null
    private var last: Long? = null

    fun attach(messenger: BinaryMessenger): MethodChannel {
        val attached = MethodChannel(messenger, "ispect_native/logs")
        attached.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> start(attached, call.argument<String>("session") ?: "", result)
                "stop" -> {
                    stop(attached)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        return attached
    }

    fun detach(detached: MethodChannel) {
        detached.setMethodCallHandler(null)
        stop(detached)
    }

    private fun start(target: MethodChannel, session: String, result: MethodChannel.Result) {
        val run: Run
        synchronized(lock) {
            run = Run(target, session, if (current == null) last else null)
            end()
            owner = target
            current = run
            queue.open(session)
        }
        try {
            thread(isDaemon = true, name = "ispect-native-logs") { follow(run, result) }
        } catch (error: Throwable) {
            fail(run, result, error)
        }
    }

    private fun stop(target: MethodChannel) {
        synchronized(lock) {
            if (owner !== target) return
            owner = null
            end()
        }
    }

    private fun end() {
        current?.process?.destroy()
        current = null
        queue.close()
    }

    private fun follow(run: Run, result: MethodChannel.Result) {
        val process = try {
            ProcessBuilder(command(run.after)).start()
        } catch (error: Throwable) {
            fail(run, result, error)
            return
        }
        val isCurrent = synchronized(lock) {
            run.process = process
            current === run
        }
        main.post { result.success(null) }
        if (!isCurrent) {
            process.destroy()
            return
        }
        try {
            process.outputStream.close()
            readLogcat(BufferedInputStream(process.inputStream)) { accept(run, it) }
        } catch (_: Throwable) {
        }
        ended(run)
    }

    private fun command(after: Long?): List<String> {
        val command = listOf("logcat", "-B", "--pid=${AndroidProcess.myPid()}")
        if (after == null) return command
        val time = String.format(
            Locale.US,
            "%d.%09d",
            after / NANOS_PER_SECOND,
            after % NANOS_PER_SECOND,
        )
        return command + listOf("-T", time)
    }

    private fun fail(run: Run, result: MethodChannel.Result, error: Throwable) {
        synchronized(lock) {
            if (current === run) end()
        }
        main.post { result.error("unavailable", error.javaClass.simpleName, null) }
    }

    private fun accept(run: Run, entry: LogcatEntry) {
        synchronized(lock) {
            if (current !== run) return
            if (run.after != null && entry.nanos <= run.after) return
            last = maxOf(entry.nanos, last ?: entry.nanos)
            if (entry.tag == SKIPPED_TAG || entry.message.isEmpty()) return
            val level = level(entry.priority) ?: return
            queue.add(
                Entry(
                    listOf(entry.nanos / 1000, level, entry.tag, cut(entry.message)),
                    entry.bytes,
                ),
            )
        }
    }

    private fun level(priority: Int): String? = when (priority) {
        2 -> "verbose"
        3 -> "debug"
        4 -> "info"
        5 -> "warning"
        6 -> "error"
        7 -> "critical"
        else -> null
    }

    private fun cut(message: String): String {
        if (message.length <= MAX_CHARS) return message
        val end = if (message[MAX_CHARS - 1].isHighSurrogate()) MAX_CHARS - 1 else MAX_CHARS
        return message.substring(0, end)
    }

    private fun ended(run: Run) {
        synchronized(lock) {
            if (current !== run) return
            current = null
            queue.finish { stopped(run) }
        }
        run.process?.destroy()
    }

    private fun stopped(run: Run) {
        try {
            run.target.invokeMethod("stopped", mapOf("session" to run.session))
        } catch (_: Throwable) {
        }
    }

    private fun send(batch: EventQueue.Batch<Entry>, reply: (delivered: Boolean) -> Unit) {
        val target = synchronized(lock) { owner } ?: return reply(false)
        val arguments = mapOf(
            "session" to batch.session,
            "entries" to batch.events.map { it.values },
            "dropped" to batch.dropped,
        )
        target.invokeMethod(
            "entries",
            arguments,
            object : MethodChannel.Result {
                override fun success(result: Any?) = reply(true)

                override fun error(code: String, message: String?, details: Any?) = reply(false)

                override fun notImplemented() = reply(false)
            },
        )
    }
}
