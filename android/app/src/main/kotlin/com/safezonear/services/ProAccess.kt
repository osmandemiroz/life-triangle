package com.safezonear.services

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import com.safezonear.data.Prefs

/** What happens when someone opens the earthquake simulator for a room. */
enum class QuakeLabAccess {
    Open,

    /** No free room is chosen yet: offer this one. */
    ClaimFreeRoom,

    /** The free room is taken but a second room has been earned: offer this one. */
    ClaimEarnedRoom,

    /** Show the SafeZone Pro screen. */
    NeedsPro,
}

/**
 * Who can use the simulator for which room. Safety guidance is always free; the simulator is free for
 * one room, and for a second once the user has practiced the drill and fixed three things.
 */
object ProAccessPolicy {
    const val DRILLS_TO_EARN_ROOM = 1
    const val FIXES_TO_EARN_ROOM = 3

    fun access(roomId: String, isPro: Boolean, freeRoomId: String?, earnedRoomId: String?, drillCount: Int, doneFixCount: Int): QuakeLabAccess = when {
        isPro || roomId == freeRoomId || roomId == earnedRoomId -> QuakeLabAccess.Open
        freeRoomId == null -> QuakeLabAccess.ClaimFreeRoom
        earnedRoomId == null && hasEarnedRoom(drillCount, doneFixCount) -> QuakeLabAccess.ClaimEarnedRoom
        else -> QuakeLabAccess.NeedsPro
    }

    fun hasEarnedRoom(drillCount: Int, doneFixCount: Int): Boolean = drillCount >= DRILLS_TO_EARN_ROOM && doneFixCount >= FIXES_TO_EARN_ROOM
}

/** The rooms unlocked without SafeZone Pro. */
object ProRoomSlots {
    private const val FREE = "proFreeRoomID"
    private const val EARNED = "proEarnedRoomID"

    /** Lets Compose notice a change to a slot. */
    private var version by mutableIntStateOf(0)

    var freeRoomId: String?
        get() = version.let { Prefs.store.string(FREE) }
        set(value) = store(FREE, value)

    var earnedRoomId: String?
        get() = version.let { Prefs.store.string(EARNED) }
        set(value) = store(EARNED, value)

    /** Frees any slot held by these rooms. */
    fun release(ids: Set<String>) {
        if (freeRoomId in ids) freeRoomId = null
        if (earnedRoomId in ids) earnedRoomId = null
    }

    /** Frees slots held by rooms that no longer exist. */
    fun keepOnly(existing: Set<String>) = release(setOfNotNull(freeRoomId, earnedRoomId) - existing)

    private fun store(key: String, value: String?) {
        Prefs.store.set(key, value)
        version++
    }
}
