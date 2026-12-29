package dev.ispect.ispect_native

import android.os.Handler
import android.os.Looper

internal class EventQueue<T>(
    private val maxEvents: Int,
    private val maxBytes: Long,
    private val batchSize: Int,
    private val sizeOf: (T) -> Int,
    private val send: (Batch<T>, reply: (delivered: Boolean) -> Unit) -> Unit,
) {
    class Batch<T>(val session: String, val events: List<T>, val dropped: Int)

    private val main by lazy { Handler(Looper.getMainLooper()) }
    private val lock = Any()
    private val queue = ArrayDeque<T>()
    private var bytes = 0L
    private var dropped = 0
    private var scheduled = false
    private var inFlight = false
    private var generation = 0L
    private var session: String? = null

    fun open(session: String) {
        synchronized(lock) {
            reset()
            this.session = session
        }
    }

    fun close() {
        synchronized(lock) {
            reset()
            session = null
        }
    }

    fun add(event: T) {
        synchronized(lock) {
            if (session == null) return
            queue.addLast(event)
            bytes += sizeOf(event)
            while (queue.size > maxEvents || bytes > maxBytes) {
                bytes -= sizeOf(queue.removeFirst())
                dropped++
            }
        }
        schedule()
    }

    fun drop() {
        synchronized(lock) {
            if (session != null) dropped++
        }
    }

    private fun reset() {
        queue.clear()
        bytes = 0
        dropped = 0
        inFlight = false
        generation++
    }

    private fun schedule() {
        synchronized(lock) {
            if (scheduled || inFlight || queue.isEmpty()) return
            scheduled = true
        }
        main.post(::flush)
    }

    private fun flush() {
        val batch: Batch<T>
        val sent: Long
        synchronized(lock) {
            scheduled = false
            val current = session ?: return
            if (inFlight || queue.isEmpty()) return
            val events = List(minOf(batchSize, queue.size)) { queue.removeFirst() }
            events.forEach { bytes -= sizeOf(it) }
            batch = Batch(current, events, dropped)
            sent = generation
            dropped = 0
            inFlight = true
        }
        val lost = batch.events.size + batch.dropped
        try {
            send(batch) { delivered -> answered(sent, if (delivered) 0 else lost) }
        } catch (_: Throwable) {
            answered(sent, lost)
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
