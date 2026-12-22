package com.safezonear.data

import android.location.Location
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.safezonear.R
import com.safezonear.model.newId
import com.safezonear.services.AppLog
import com.safezonear.services.Format
import com.safezonear.tr
import java.util.Locale
import kotlin.math.roundToInt
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** Someone to text or call after an earthquake. */
@Serializable
data class EmergencyContact(val name: String, val phone: String, val id: String = newId()) {
    /** The number as the phone app takes it: digits, with a leading plus kept. */
    val dialableNumber: String
        get() {
            val trimmed = phone.trim()
            val digits = trimmed.filter { it in '0'..'9' }
            return if (trimmed.startsWith("+")) "+$digits" else digits
        }

    val callUri: Uri? get() = dialableNumber.takeIf { it.isNotEmpty() }?.let { Uri.fromParts("tel", it, null) }

    /** The first name, for short labels like "Call Mom". */
    val shortName: String get() = name.trim().substringBefore(' ').ifEmpty { phone }
}

/** Who to text and where to meet, kept on the device only. */
class EmergencyPlan(private val store: KeyValueStore) {
    var contacts: List<EmergencyContact> by mutableStateOf(emptyList())
        private set

    /** Two places to reconnect if the family is separated. */
    var meetingPoints: List<String> by mutableStateOf(listOf("", ""))
        private set

    /** Adds the sender's location to check-in messages. Read only at the moment one is sent. */
    var sharesLocation: Boolean by mutableStateOf(false)
        private set

    init {
        reload()
    }

    val canAddContact: Boolean get() = contacts.size < MAX_CONTACTS

    /** Meeting points the user has filled in. */
    val namedMeetingPoints: List<String> get() = meetingPoints.map { it.trim() }.filter { it.isNotEmpty() }

    val isEmpty: Boolean get() = contacts.isEmpty() && namedMeetingPoints.isEmpty()

    /** One line for the plan's card: what's set up, or what to do. */
    val summary: String
        get() = if (isEmpty) tr(R.string.add_who_to_text_and_where_to_meet)
        else tr(R.string.contacts_meeting_points, contacts.size, namedMeetingPoints.size)

    fun add(contact: EmergencyContact) {
        if (!canAddContact || contact.dialableNumber.isEmpty()) return
        // The same number twice would send the message twice.
        if (contacts.any { it.dialableNumber == contact.dialableNumber }) return
        contacts = contacts + contact
        save()
    }

    fun remove(contact: EmergencyContact) {
        contacts = contacts.filterNot { it.id == contact.id }
        save()
    }

    fun setMeetingPoint(index: Int, text: String) {
        meetingPoints = meetingPoints.mapIndexed { i, old -> if (i == index) text else old }
        save()
    }

    fun updateSharesLocation(on: Boolean) {
        sharesLocation = on
        save()
    }

    fun reload() {
        val stored = store.string(KEY)?.let { text ->
            runCatching { json.decodeFromString<Stored>(text) }.onFailure { AppLog.persistence("Unreadable emergency plan", it) }.getOrNull()
        } ?: Stored()
        contacts = stored.contacts
        meetingPoints = (stored.meetingPoints + listOf("", "")).take(2)
        sharesLocation = stored.sharesLocation
    }

    private fun save() = store.set(KEY, json.encodeToString(Stored(contacts, meetingPoints, sharesLocation)))

    @Serializable
    private data class Stored(val contacts: List<EmergencyContact> = emptyList(), val meetingPoints: List<String> = emptyList(), val sharesLocation: Boolean = false)

    companion object {
        /** Few enough to fit one group message. */
        const val MAX_CONTACTS = 5
        private const val KEY = "emergencyPlan"
        private val json = Json { ignoreUnknownKeys = true }
    }
}

/** What a check-in text says. */
enum class CheckInStatus {
    Safe, NeedHelp;

    val headline: String get() = if (this == Safe) tr(R.string.im_safe) else tr(R.string.i_need_help)

    fun message(location: Location?): String =
        if (location == null) headline else headline + "\n" + tr(R.string.my_location, describe(location.latitude, location.longitude, location.accuracy))

    companion object {
        /** Coordinates anyone can paste into a map, how precise they are, and a map link. */
        fun describe(latitude: Double, longitude: Double, accuracyMeters: Float): String {
            val lat = "%.5f".format(Locale.ROOT, latitude)
            val lng = "%.5f".format(Locale.ROOT, longitude)
            return "$lat, $lng (±${Format.meters(accuracyMeters.roundToInt().toDouble(), 0)})\nhttps://maps.google.com/?q=$lat,$lng"
        }
    }
}
