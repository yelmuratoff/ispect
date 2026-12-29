package dev.ispect.ispect_native

import okhttp3.MediaType
import okio.Buffer

internal class BodyCopy(type: MediaType?, private val limit: Long) {
    private val buffer = Buffer()
    private var keeping = limit > 0 && isReadable(type)

    var length = 0L
        private set

    var truncated = false
        private set

    fun add(source: Buffer, offset: Long, count: Long) {
        length += count
        if (!keeping) return
        if (length > limit) {
            truncated = true
            discard()
            return
        }
        try {
            source.copyTo(buffer, offset, count)
        } catch (_: Throwable) {
            discard()
        }
    }

    fun bytes(): ByteArray? = if (keeping) buffer.snapshot().toByteArray() else null

    private fun discard() {
        keeping = false
        buffer.clear()
    }

    private fun isReadable(type: MediaType?): Boolean {
        if (type == null) return false
        val subtype = type.subtype
        return type.type == "text" ||
            subtype == "json" || subtype.endsWith("+json") ||
            subtype == "xml" || subtype.endsWith("+xml") ||
            (type.type == "application" && subtype == "x-www-form-urlencoded")
    }
}
