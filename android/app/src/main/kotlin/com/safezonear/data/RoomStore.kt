package com.safezonear.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.safezonear.services.AppLog
import com.safezonear.services.ProRoomSlots
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json

/**
 * The user's rooms, kept on the device only.
 *
 * Screens read [spaces] as Compose state and change a room with [update]. The change shows at once and
 * is written to the database in order, off the main thread, so no tap ever waits for storage.
 */
class RoomStore(private val database: AppDatabase, val photos: RoomPhotos) {
    var spaces: List<ScannedSpace> by mutableStateOf(emptyList())
        private set

    /** False until the saved rooms have been read, so screens don't flash their empty state. */
    var isLoaded: Boolean by mutableStateOf(false)
        private set

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val writes = Channel<suspend () -> Unit>(Channel.UNLIMITED)

    init {
        scope.launch {
            for (write in writes) {
                try {
                    write()
                } catch (error: Exception) {
                    AppLog.persistence("Could not save", error)
                }
            }
        }
    }

    /**
     * Reads the saved rooms. Earthquake Mode must work even if they can't be loaded, so a failure
     * leaves the list empty instead of stopping the app; an unreadable room is skipped and kept.
     */
    suspend fun load() {
        val saved = withContext(Dispatchers.IO) {
            try {
                database.spaces().all().mapNotNull { row ->
                    runCatching { json.decodeFromString<ScannedSpace>(row.payload) }.onFailure { AppLog.persistence("Unreadable room", it) }.getOrNull()
                }
            } catch (error: Exception) {
                AppLog.persistence("Could not read the saved rooms", error)
                null
            }
        }
        val added = spaces.map { it.id }.toSet()
        spaces = sorted(spaces + saved.orEmpty().filter { it.id !in added })
        isLoaded = true
        // Free the SafeZone Pro slots of rooms that no longer exist, so the free room can be chosen again.
        if (saved != null) ProRoomSlots.keepOnly(spaces.map { it.id }.toSet())
    }

    fun space(id: String): ScannedSpace? = spaces.firstOrNull { it.id == id }

    fun add(space: ScannedSpace) {
        spaces = sorted(spaces + space)
        save(space)
    }

    /** Changes one room, on screen now and in the database next. Returns the changed room. */
    fun update(id: String, change: (ScannedSpace) -> ScannedSpace): ScannedSpace? {
        val current = space(id) ?: return null
        val changed = change(current)
        if (changed == current) return current
        spaces = sorted(spaces.map { if (it.id == id) changed else it })
        save(changed)
        return changed
    }

    fun delete(id: String) {
        ProRoomSlots.release(setOf(id))
        spaces = spaces.filterNot { it.id == id }
        writes.trySend {
            database.spaces().delete(id)
            photos.delete(id)
        }
    }

    fun deleteAll() {
        ProRoomSlots.release(spaces.map { it.id }.toSet())
        spaces = emptyList()
        writes.trySend {
            database.spaces().deleteAll()
            photos.deleteAll()
        }
    }

    /** Fixes marked done across every room; part of earning a second room without SafeZone Pro. */
    val doneFixCount: Int get() = spaces.sumOf { space -> space.fixItTasks.count { it.isDone } }

    /** Waits until everything changed so far is written. */
    suspend fun flush() {
        val done = Channel<Unit>(1)
        writes.send { done.send(Unit) }
        done.receive()
    }

    private fun save(space: ScannedSpace) {
        writes.trySend { database.spaces().save(SpaceRow(space.id, space.name, space.updatedAt, json.encodeToString(space))) }
    }

    private fun sorted(list: List<ScannedSpace>) = list.sortedByDescending { it.updatedAt }

    companion object {
        /** Tolerates fields and values from other versions of the app. */
        val json = Json {
            ignoreUnknownKeys = true
            coerceInputValues = true
        }
    }
}
