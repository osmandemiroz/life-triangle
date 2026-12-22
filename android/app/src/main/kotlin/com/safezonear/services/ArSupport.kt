package com.safezonear.services

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import com.google.ar.core.ArCoreApk
import com.safezonear.R
import com.safezonear.data.Prefs
import com.safezonear.tr
import kotlinx.coroutines.delay

/** Whether this phone can measure a room with the camera. Phones without ARCore draw rooms instead. */
object ArSupport {
    private const val KEY = "arSupported"

    /** The last known answer, so the first frame already offers the right way to add a room. */
    var canScanRooms: Boolean by mutableStateOf(false)
        private set

    suspend fun refresh(context: Context, forced: Boolean? = null) {
        if (forced != null) {
            canScanRooms = forced
            return
        }
        canScanRooms = Prefs.store.boolean(KEY)
        repeat(20) {
            val availability = runCatching { ArCoreApk.getInstance().checkAvailability(context) }.getOrDefault(ArCoreApk.Availability.UNKNOWN_ERROR)
            if (!availability.isTransient) {
                // A failed check (offline, say) keeps the last answer.
                if (!availability.isUnknown) {
                    canScanRooms = availability.isSupported
                    Prefs.store.set(KEY, availability.isSupported)
                }
                return
            }
            delay(250)
        }
    }

    fun hasCamera(context: Context) = ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

    val addRoomTitle: String get() = if (canScanRooms) tr(R.string.scan_a_room_2) else tr(R.string.draw_a_room_2)
}
