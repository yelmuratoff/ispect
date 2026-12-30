package dev.ispect.ispect_native

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicLong

internal class BodyLimits(val request: Long, val response: Long)

internal object NativeRequests {
    private const val MAX_EVENTS = 256
    private const val MAX_BYTES = 4L * 1024 * 1024

    private val ids = AtomicLong()
    private val lock = Any()
    private val queue = EventQueue<Map<String, Any?>>(
        MAX_EVENTS,
        MAX_BYTES,
        MAX_EVENTS,
        ::size,
        ::send,
    )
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
            queue.close()
        }
    }

    fun emit(build: () -> Map<String, Any?>) {
        val event = try {
            build()
        } catch (_: Throwable) {
            null
        }
        if (event == null) queue.drop() else queue.add(event)
    }

    private fun listen(listener: MethodChannel, call: MethodCall) {
        synchronized(lock) {
            channel = listener
            queue.open(call.argument<String>("session") ?: "")
            limits = BodyLimits(
                limit(call, "requestBodyBytes"),
                limit(call, "responseBodyBytes"),
            )
        }
    }

    private fun limit(call: MethodCall, name: String): Long =
        (call.argument<Number>(name)?.toLong() ?: 0L).coerceIn(0L, MAX_BYTES)

    private fun size(event: Map<String, Any?>): Int = (event["body"] as? ByteArray)?.size ?: 0

    private fun send(
        batch: EventQueue.Batch<Map<String, Any?>>,
        reply: (delivered: Boolean) -> Unit,
    ) {
        val target = synchronized(lock) { channel } ?: return reply(false)
        val arguments = mapOf(
            "session" to batch.session,
            "events" to batch.events,
            "dropped" to batch.dropped,
        )
        target.invokeMethod(
            "events",
            arguments,
            object : MethodChannel.Result {
                override fun success(result: Any?) = reply(true)

                override fun error(code: String, message: String?, details: Any?) = reply(false)

                override fun notImplemented() = reply(false)
            },
        )
    }
}
