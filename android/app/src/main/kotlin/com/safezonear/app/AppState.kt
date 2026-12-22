package com.safezonear.app

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.safezonear.data.CheckInStatus

/** Whether the guidance is for the shaking itself or for what comes after. */
enum class EarthquakeModePhase { During, After }

/**
 * App-wide state that isn't tied to one tab. A single instance, so widgets, shortcuts, and the quick
 * settings tile reach the same one the screens observe.
 */
object AppState {
    var isEarthquakeModePresented: Boolean by mutableStateOf(false)
        private set

    /** The phase Earthquake Mode shows next. It clears this once it has switched. */
    var requestedPhase: EarthquakeModePhase? by mutableStateOf(null)
        private set

    /** A check-in text the After tab writes as soon as it's on screen, asked for from the widget. */
    var requestedCheckIn: CheckInStatus? by mutableStateOf(null)
        private set

    /** Opens Earthquake Mode on [phase], or switches to it if already open. A check-in that hasn't started is dropped. */
    fun openEarthquakeMode(phase: EarthquakeModePhase = EarthquakeModePhase.During) {
        requestedPhase = phase
        requestedCheckIn = null
        isEarthquakeModePresented = true
    }

    /** Opens the After tab and writes the check-in text there. The user checks it and sends it. */
    fun startCheckIn(status: CheckInStatus) {
        openEarthquakeMode(EarthquakeModePhase.After)
        requestedCheckIn = status
    }

    fun closeEarthquakeMode() {
        isEarthquakeModePresented = false
        requestedPhase = null
        requestedCheckIn = null
    }

    fun takeRequestedPhase(): EarthquakeModePhase? = requestedPhase.also { requestedPhase = null }
    fun takeRequestedCheckIn(): CheckInStatus? = requestedCheckIn.also { requestedCheckIn = null }
}
