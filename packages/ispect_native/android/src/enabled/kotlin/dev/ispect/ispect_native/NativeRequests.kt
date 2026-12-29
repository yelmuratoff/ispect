package dev.ispect.ispect_native

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicLong

internal class BodyLimits(val request: Long, val response: Long)

internal object NativeRequests {
    private const val MAX_EVENTS = 256
    private const val MAX_BYTES = 4L * 1024 * 1024

    private val ids = AtomicLong()
    private val main by lazy { Handler(Looper.getMainLooper()) }
    private val lock = Any()
    private val queue = ArrayDeque<Map<String, Any?>>()
    private var bytes = 0L
    private var dropped = 0
    private var scheduled = false
    private var inFlight = false
    private var generation = 0L
    private var channel: MethodChannel? = null

    @Volatile
    var limits: BodyLimits? = null
        private set

    fun nextId(): String = "okhttp-${ids.incrementAndGet()}"

    fun attach(messenger: BinaryMessenger): MethodChannel {
        val attached = MethodChannel(messenger, "ispect_native/requests")
        attached.setMethodCallHandler { call, result ->
            if (call.method == "listen") {
                listen(attached, call)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        return attached
    }

    fun detach(detached: MethodChannel) {
        detached.setMethodCallHandler(null)
        synchronized(lock) {
            if (channel !== detached) return
            channel = null
            limits = null
            reset()
        }
    }

    fun emit(build: () -> Map<String, Any?>) {
        val event = try {
            build()
        } catch (_: Throwable) {
            null
        }
        synchronized(lock) {
            if (limits == null) return
            if (event == null) {
                dropped++
                return
            }
            queue.addLast(event)
            bytes += size(event)
            while (queue.size > MAX_EVENTS || bytes > MAX_BYTES) {
                bytes -= size(queue.removeFirst())
                dropped++
            }
        }
        schedule()
    }

    private fun listen(listener: MethodChannel, call: MethodCall) {
        synchronized(lock) {
            channel = listener
            limits = BodyLimits(
                limit(call, "requestBodyBytes"),
                limit(call, "responseBodyBytes"),
            )
            reset()
        }
    }

    private fun limit(call: MethodCall, name: String): Long =
        (call.argument<Number>(name)?.toLong() ?: 0L).coerceIn(0L, MAX_BYTES)

    private fun reset() {
        queue.clear()
        bytes = 0
        dropped = 0
        inFlight = false
        generation++
    }

    private fun size(event: Map<String, Any?>): Int = (event["body"] as? ByteArray)?.size ?: 0

    private fun schedule() {
        synchronized(lock) {
            if (scheduled || inFlight || queue.isEmpty()) return
            scheduled = true
        }
        main.post(::flush)
    }

    private fun flush() {
        val target: MethodChannel
        val batch: List<Map<String, Any?>>
        val lost: Int
        val sent: Long
        synchronized(lock) {
            scheduled = false
            if (inFlight || queue.isEmpty()) return
            target = channel ?: return
            batch = queue.toList()
            lost = dropped
            sent = generation
            queue.clear()
            bytes = 0
            dropped = 0
            inFlight = true
        }
        val reply = object : MethodChannel.Result {
            override fun success(result: Any?) = answered(sent, 0)

            override fun error(code: String, message: String?, details: Any?) =
                answered(sent, batch.size + lost)

            override fun notImplemented() = answered(sent, batch.size + lost)
        }
        try {
            target.invokeMethod("events", mapOf("events" to batch, "dropped" to lost), reply)
        } catch (_: Throwable) {
            answered(sent, batch.size + lost)
        }
    }

    private fun answered(sent: Long, lost: Int) {
        synchronized(lock) {
            if (sent != generation) return
            inFlight = false
            dropped += lost
        }
        schedule()
    }
}
