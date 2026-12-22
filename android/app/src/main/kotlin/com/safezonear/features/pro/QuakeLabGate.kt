package com.safezonear.features.pro

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Services
import com.safezonear.data.Settings
import com.safezonear.services.ProAccessPolicy
import com.safezonear.services.ProRoomSlots
import com.safezonear.services.QuakeLabAccess
import com.safezonear.tr
import com.safezonear.ui.ConfirmDialog

private class Claim(val roomId: String, val roomName: String, val isEarned: Boolean)

/**
 * Settles who may simulate a room before opening it: the simulator is free for one room, and for a
 * second one earned by practicing. Returns the function to call when the user asks for a room.
 */
@Composable
fun rememberQuakeLabGate(onOpen: (String) -> Unit): (String) -> Unit {
    val router = LocalRouter.current
    val store = Services.rooms
    val open by rememberUpdatedState(onOpen)
    var claim by remember { mutableStateOf<Claim?>(null) }

    claim?.let { current ->
        ConfirmDialog(
            if (current.isEarned) tr(R.string.youve_earned_a_second_room) else tr(R.string.make_your_free_room, current.roomName),
            if (current.isEarned) tr(R.string.you_practiced_the_drill_and_finished_fixes_use_y, ProAccessPolicy.FIXES_TO_EARN_ROOM, current.roomName)
            else tr(R.string.the_earthquake_simulator_fix_it_plan_and_pdf_rep),
            tr(R.string.use_this_room),
            {
                if (current.isEarned) ProRoomSlots.earnedRoomId = current.roomId else ProRoomSlots.freeRoomId = current.roomId
                claim = null
                open(current.roomId)
            },
            { claim = null }, dismiss = tr(R.string.not_now),
        )
    }

    return remember(router, store) {
        { roomId ->
            val name = store.space(roomId)?.name.orEmpty()
            when (ProAccessPolicy.access(roomId, Services.pro.isPro, ProRoomSlots.freeRoomId, ProRoomSlots.earnedRoomId, Settings.drillCount, store.doneFixCount)) {
                QuakeLabAccess.Open -> open(roomId)
                QuakeLabAccess.ClaimFreeRoom -> claim = Claim(roomId, name, isEarned = false)
                QuakeLabAccess.ClaimEarnedRoom -> claim = Claim(roomId, name, isEarned = true)
                // Buying SafeZone Pro there opens this room as the screen closes.
                QuakeLabAccess.NeedsPro -> router.present(Cover.Paywall(roomId))
            }
        }
    }
}
