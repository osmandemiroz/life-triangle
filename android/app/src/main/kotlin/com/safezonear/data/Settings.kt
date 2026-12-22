package com.safezonear.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/** The stored settings screens react to. Each change is saved and shown at once. */
object Settings {
    var hasCompletedOnboarding by Flag(Prefs.HAS_COMPLETED_ONBOARDING, false)
    var hideGettingStarted by Flag(Prefs.HIDE_GETTING_STARTED, false)
    var hapticsEnabled by Flag(Prefs.HAPTICS_ENABLED, true)

    private val changes = mutableStateOf(0)

    val drillCount: Int get() = changes.value.let { Prefs.store.int(Prefs.DRILL_COUNT) }

    /** When the last drill was finished, in milliseconds, or null. */
    val lastDrillDate: Long? get() = changes.value.let { Prefs.store.long(Prefs.LAST_DRILL_DATE) }

    fun recordDrill(now: Long = System.currentTimeMillis()) {
        Prefs.store.set(Prefs.DRILL_COUNT, Prefs.store.int(Prefs.DRILL_COUNT) + 1)
        Prefs.store.set(Prefs.LAST_DRILL_DATE, now)
        changes.value++
    }

    /** Reads everything again, after the stored values were swapped or erased. */
    fun reload() {
        Registry.flags.forEach { it.reload() }
        changes.value++
    }

    private class Flag(private val key: String, private val default: Boolean) {
        private var value by mutableStateOf(Prefs.store.boolean(key, default))

        init {
            Registry.flags += this
        }

        operator fun getValue(owner: Any?, property: Any?): Boolean = value
        operator fun setValue(owner: Any?, property: Any?, new: Boolean) {
            value = new
            Prefs.store.set(key, new)
        }

        fun reload() {
            value = Prefs.store.boolean(key, default)
        }
    }

    private object Registry {
        val flags = mutableListOf<Flag>()
    }
}
