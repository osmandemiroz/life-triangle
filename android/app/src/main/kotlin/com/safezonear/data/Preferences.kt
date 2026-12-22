package com.safezonear.data

import android.content.Context
import android.content.SharedPreferences
import androidx.core.content.edit

/** Small settings and counters. Unit tests swap in [InMemory]. */
interface KeyValueStore {
    fun string(key: String): String?
    fun set(key: String, value: String?)

    fun boolean(key: String, default: Boolean = false): Boolean = string(key)?.toBooleanStrictOrNull() ?: default
    fun set(key: String, value: Boolean) = set(key, value.toString())
    fun int(key: String): Int = string(key)?.toIntOrNull() ?: 0
    fun set(key: String, value: Int) = set(key, value.toString())
    fun long(key: String): Long? = string(key)?.toLongOrNull()
    fun set(key: String, value: Long) = set(key, value.toString())

    class InMemory : KeyValueStore {
        private val values = mutableMapOf<String, String>()
        override fun string(key: String) = values[key]
        override fun set(key: String, value: String?) {
            if (value == null) values.remove(key) else values[key] = value
        }
    }

    class Shared(context: Context) : KeyValueStore {
        private val preferences: SharedPreferences = context.getSharedPreferences("safezone", Context.MODE_PRIVATE)
        override fun string(key: String) = preferences.getString(key, null)
        override fun set(key: String, value: String?) = preferences.edit { if (value == null) remove(key) else putString(key, value) }
        fun clear() = preferences.edit { clear() }
    }
}

/** The app's preferences. Replaced with the stored ones when the app starts. */
object Prefs {
    @Volatile
    var store: KeyValueStore = KeyValueStore.InMemory()

    const val HAS_COMPLETED_ONBOARDING = "hasCompletedOnboarding"
    const val LAST_DRILL_DATE = "lastDrillDate"
    const val DRILL_COUNT = "drillCount"
    const val HIDE_GETTING_STARTED = "hideGettingStarted"
    const val HAPTICS_ENABLED = "hapticsEnabled"
}
