package com.safezonear.services

import android.util.Log

/** Error logging on the device. Nothing is sent anywhere, and messages never include room contents. */
object AppLog {
    fun persistence(message: String, error: Throwable) = write("persistence", message, error)
    fun ar(message: String, error: Throwable? = null) = write("ar", message, error)
    fun emergency(message: String, error: Throwable) = write("emergency", message, error)
    fun purchases(message: String, error: Throwable? = null) = write("purchases", message, error)

    private fun write(area: String, message: String, error: Throwable?) {
        // `Log` isn't available in plain JVM tests.
        runCatching { Log.w("SafeZone.$area", message, error) }
    }
}
