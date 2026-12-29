package dev.ispect.ispect_native

import okhttp3.Interceptor
import okhttp3.Response

/** Does nothing: this build has no `ISPECT_ENABLED`. */
class ISpectOkHttpInterceptor : Interceptor {
    override fun intercept(chain: Interceptor.Chain): Response = chain.proceed(chain.request())
}
