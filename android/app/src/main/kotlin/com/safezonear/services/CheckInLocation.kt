package com.safezonear.services

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Looper
import androidx.core.content.ContextCompat
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.withTimeoutOrNull

/** Reads the phone's location once, for a check-in text. Uses the system's own providers, so no other service sees it. */
object CheckInLocation {
    val permissions = arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)

    /** Precise enough to stop looking, m. */
    private const val GOOD_ENOUGH = 30f

    fun isAllowed(context: Context): Boolean = permissions.any { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }

    /** The best fix found within [timeoutMs], or null when permission is missing or no fix arrives. */
    @SuppressLint("MissingPermission")
    suspend fun current(context: Context, timeoutMs: Long = 12_000): Location? {
        if (!isAllowed(context)) return null
        val manager = context.getSystemService(LocationManager::class.java) ?: return null
        var best: Location? = null
        withTimeoutOrNull(timeoutMs) {
            callbackFlow {
                val listener = object : LocationListener {
                    override fun onLocationChanged(location: Location) {
                        trySend(location)
                    }

                    // Abstract before Android 11, so older phones crash without them.
                    override fun onProviderEnabled(provider: String) = Unit
                    override fun onProviderDisabled(provider: String) = Unit

                    @Deprecated("Called only by old Android versions")
                    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
                }
                val providers = buildList {
                    if (Build.VERSION.SDK_INT >= 31) add(LocationManager.FUSED_PROVIDER)
                    add(LocationManager.GPS_PROVIDER)
                    add(LocationManager.NETWORK_PROVIDER)
                }
                val started = providers.count { provider ->
                    // GPS needs the precise permission; the others still answer without it.
                    runCatching { manager.requestLocationUpdates(provider, 500L, 0f, listener, Looper.getMainLooper()) }.isSuccess
                }
                if (started == 0) close()
                awaitClose { manager.removeUpdates(listener) }
            }.onEach { fix ->
                val known = best
                if (fix.hasAccuracy() && (known == null || fix.accuracy < known.accuracy)) best = fix
            }.firstOrNull { it.hasAccuracy() && it.accuracy <= GOOD_ENOUGH }
        }
        return best
    }
}
