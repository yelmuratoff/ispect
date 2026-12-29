package dev.ispect.ispect_native

import okhttp3.Headers
import okhttp3.Interceptor
import okhttp3.MediaType
import okhttp3.MediaType.Companion.toMediaTypeOrNull
import okhttp3.Request
import okhttp3.RequestBody
import okhttp3.Response
import okhttp3.ResponseBody
import okio.Buffer
import okio.BufferedSink
import okio.BufferedSource
import okio.ForwardingSink
import okio.ForwardingSource
import okio.buffer
import java.io.IOException
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Logs the requests of an OkHttp client to ISpect. Add it as the last application
 * interceptor of the client.
 */
class ISpectOkHttpInterceptor : Interceptor {
    override fun intercept(chain: Interceptor.Chain): Response {
        val request = chain.request()
        val limits = NativeRequests.limits ?: return chain.proceed(request)
        val exchange = Exchange(NativeRequests.nextId(), request)
        val body = request.body
        val sent = if (body == null || body.isDuplex()) {
            exchange.sendRequest(null)
            request
        } else {
            val tee = TeeRequestBody(body, request.declaredType(), limits.request, exchange::sendRequest)
            request.newBuilder().method(request.method, tee).build()
        }

        val response = try {
            chain.proceed(sent)
        } catch (error: Throwable) {
            exchange.sendRequest(null)
            exchange.sendFailure(error, null)
            throw error
        }
        exchange.sendRequest(null)

        val shown = if (sent === request) {
            response
        } else {
            runCatching { response.showing(sent, request) }.getOrDefault(response)
        }
        val received = response.body
        if (received == null || response.code == 101) {
            exchange.sendResponse(response, null, true)
            return shown
        }
        val tee = TeeResponseBody(received, limits.response) { copy, complete, error ->
            if (error == null) {
                exchange.sendResponse(response, copy, complete)
            } else {
                exchange.sendFailure(error, response.code)
            }
        }
        return shown.newBuilder().body(tee).build()
    }
}

private fun Request.declaredType(): MediaType? = header("Content-Type")?.toMediaTypeOrNull()

private fun Response.showing(sent: Request, original: Request): Response {
    val current = request
    val restored = when {
        current === sent -> original
        current.body === sent.body -> current.newBuilder().method(current.method, original.body).build()
        else -> current
    }
    val builder = newBuilder().request(restored)
    networkResponse?.let { builder.networkResponse(it.showing(sent, original)) }
    priorResponse?.let { builder.priorResponse(it.showing(sent, original)) }
    return builder.build()
}

private class Exchange(private val id: String, private val request: Request) {
    private val started = System.nanoTime()
    private var requestSent = false

    fun sendRequest(copy: BodyCopy?) {
        if (requestSent) return
        requestSent = true
        NativeRequests.emit {
            val body = request.body
            val type = body?.let { runCatching { it.contentType() }.getOrNull() ?: request.declaredType() }
            val length = copy?.length
                ?: body?.let { runCatching { it.contentLength() }.getOrDefault(-1L) }
                ?: 0L
            mapOf(
                "event" to "request",
                "id" to id,
                "source" to "okhttp",
                "method" to request.method,
                "url" to request.url.toString(),
                "headers" to pairs(request.headers),
                "contentType" to type?.toString(),
                "body" to copy?.bytes(),
                "overflowed" to (copy?.truncated ?: false),
                "length" to length,
            )
        }
    }

    fun sendResponse(response: Response, copy: BodyCopy?, complete: Boolean) {
        val micros = elapsedMicros()
        NativeRequests.emit {
            mapOf(
                "event" to "response",
                "id" to id,
                "status" to response.code,
                "message" to response.message,
                "headers" to pairs(response.headers),
                "contentType" to response.body?.contentType()?.toString(),
                "body" to if (complete) copy?.bytes() else null,
                "overflowed" to (copy?.truncated ?: false),
                "length" to (copy?.length ?: 0L),
                "complete" to complete,
                "micros" to micros,
            )
        }
    }

    fun sendFailure(error: Throwable, status: Int?) {
        val micros = elapsedMicros()
        NativeRequests.emit {
            mapOf(
                "event" to "failure",
                "id" to id,
                "status" to status,
                "error" to error.javaClass.name,
                "message" to error.message,
                "micros" to micros,
            )
        }
    }

    private fun elapsedMicros() = (System.nanoTime() - started) / 1000

    private fun pairs(headers: Headers) = headers.map { listOf(it.first, it.second) }
}

private class TeeRequestBody(
    private val delegate: RequestBody,
    private val declaredType: MediaType?,
    private val limit: Long,
    private val onWritten: (BodyCopy) -> Unit,
) : RequestBody() {
    override fun contentType() = delegate.contentType()

    override fun contentLength() = delegate.contentLength()

    override fun isOneShot() = delegate.isOneShot()

    override fun writeTo(sink: BufferedSink) {
        val copy = BodyCopy(delegate.contentType() ?: declaredType, limit)
        val tee = object : ForwardingSink(sink) {
            override fun write(source: Buffer, byteCount: Long) {
                copy.add(source, 0, byteCount)
                super.write(source, byteCount)
            }
        }.buffer()
        delegate.writeTo(tee)
        if (tee.isOpen()) tee.emit()
        onWritten(copy)
    }
}

private class TeeResponseBody(
    private val delegate: ResponseBody,
    limit: Long,
    private val onEnd: (BodyCopy, Boolean, IOException?) -> Unit,
) : ResponseBody() {
    private val copy = BodyCopy(delegate.contentType(), limit)
    private val ended = AtomicBoolean()

    private val tee: BufferedSource = object : ForwardingSource(delegate.source()) {
        override fun read(sink: Buffer, byteCount: Long): Long {
            val read = try {
                super.read(sink, byteCount)
            } catch (error: IOException) {
                end(false, error)
                throw error
            }
            if (read == -1L) end(true) else copy.add(sink, sink.size - read, read)
            return read
        }

        override fun close() {
            end(this@TeeResponseBody.contentLength() == copy.length)
            super.close()
        }
    }.buffer()

    override fun contentType() = delegate.contentType()

    override fun contentLength() = delegate.contentLength()

    override fun source() = tee

    private fun end(complete: Boolean, error: IOException? = null) {
        if (ended.compareAndSet(false, true)) onEnd(copy, complete, error)
    }
}
