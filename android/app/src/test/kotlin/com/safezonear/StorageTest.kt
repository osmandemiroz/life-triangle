package com.safezonear

import com.safezonear.data.KeyValueStore
import com.safezonear.data.Prefs
import com.safezonear.data.PreparednessTask
import com.safezonear.data.RoomSource
import com.safezonear.data.RoomStore
import com.safezonear.data.ScannedSpace
import com.safezonear.data.adding
import com.safezonear.data.addingFix
import com.safezonear.data.answering
import com.safezonear.data.newSpace
import com.safezonear.data.recategorizing
import com.safezonear.data.settingFix
import com.safezonear.data.showsProtectionPoint
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.ManualProtectionPoint
import com.safezonear.model.ProtectionZoneType
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.Vec3
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.services.ProAccessPolicy
import com.safezonear.services.ProRoomSlots
import com.safezonear.services.QuakeLabAccess
import com.safezonear.simulation.DemoRoom
import com.safezonear.simulation.FixKind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class StorageTest {
    @Before fun freshPreferences() {
        Prefs.store = KeyValueStore.InMemory()
    }

    private fun room(objects: List<DetectedRoomObject>, surfaces: List<DetectedSurface> = emptyList()): ScannedSpace = newSpace("Test", RoomSource.Drawing, surfaces, objects)

    @Test fun answersUpdateTheMapAndTheQuestionCount() {
        val table = Fixtures.table()
        val cabinet = Fixtures.cabinet(3f, 0f)
        var space = room(listOf(table, cabinet))
        assertEquals(3, space.totalQuestionCount)
        assertEquals(3, space.unansweredQuestionCount)
        space = space.answering(table.id, VerificationQuestionKind.SturdyTable, VerificationState.Confirmed)
            .answering(table.id, VerificationQuestionKind.NotGlassOrFolding, VerificationState.Confirmed)
            // "Not Sure" is a deliberate answer, not a skipped question.
            .answering(cabinet.id, VerificationQuestionKind.FurnitureAnchored, VerificationState.Unknown)
        assertEquals(0, space.unansweredQuestionCount)
        assertEquals(ProtectionZoneType.VerifiedSturdyTable, space.bestProtectionZone?.type)
        assertEquals(1, space.protectionZones.count { it.relatedObjectId == table.id })
    }

    @Test fun changingAnObjectsTypeClearsItsOldAnswers() {
        val table = Fixtures.table()
        val space = room(listOf(table)).answering(table.id, VerificationQuestionKind.SturdyTable, VerificationState.Confirmed).recategorizing(table.id, RoomObjectCategory.Storage)
        assertTrue(space.verifications.isEmpty())
        assertTrue(space.objects.first().userCorrectedCategory)
    }

    @Test fun markedSpotsInsideAHazardAreaAreKeptButNotShown() {
        val blocked = ManualProtectionPoint(position = Vec3(0f, 0f, 0.3f))
        val space = room(emptyList(), listOf(Fixtures.window(0f, 0f))).adding(blocked)
        assertFalse(space.showsProtectionPoint(blocked.id))
        assertEquals(1, space.manualProtectionPoints.size)
        val clear = ManualProtectionPoint(position = Vec3(0f, 0f, 0f))
        assertTrue(room(emptyList()).adding(clear).showsProtectionPoint(clear.id))
    }

    @Test fun finishingAnAnchoringFixAnswersTheAnchoredQuestionAndUndoingTakesItBack() {
        val cabinet = Fixtures.cabinet(0f, 0f)
        val question = VerificationQuestionKind.FurnitureAnchored
        val planned = room(listOf(cabinet)).addingFix(cabinet.id, FixKind.AnchorToWall)
        val task = planned.fixItTasks.single()
        val done = planned.settingFix(task.id, true)
        assertEquals(VerificationState.Confirmed, done.answer(cabinet.id, question))
        assertEquals(setOf(FixKind.AnchorToWall), done.quakeInput().completedFixes[cabinet.id])
        assertEquals(VerificationState.Unknown, done.settingFix(task.id, false).answer(cabinet.id, question))

        // An answer the user gave themselves is never taken back.
        val answered = planned.answering(cabinet.id, question, VerificationState.Confirmed).settingFix(task.id, true).settingFix(task.id, false)
        assertEquals(VerificationState.Confirmed, answered.answer(cabinet.id, question))
    }

    @Test fun aRoomSurvivesBeingSavedAndRead() {
        val demo = DemoRoom.Bedroom.input
        val space = room(demo.objects, demo.surfaces).addingFix(demo.objects[1].id, FixKind.AnchorToWall)
        val text = RoomStore.json.encodeToString(space)
        assertEquals(space, RoomStore.json.decodeFromString<ScannedSpace>(text))
        // A field from a newer version of the app is ignored.
        assertEquals(space, RoomStore.json.decodeFromString<ScannedSpace>(text.dropLast(1) + ",\"later\":1}"))
    }

    @Test fun checklistKeysAreUnique() = assertEquals(PreparednessTask.catalog.size, PreparednessTask.catalog.map { it.id }.toSet().size)

    // SafeZone Pro access

    private fun access(room: String, isPro: Boolean = false, free: String? = null, earned: String? = null, drills: Int = 0, fixes: Int = 0) =
        ProAccessPolicy.access(room, isPro, free, earned, drills, fixes)

    @Test fun simulatorAccess() {
        assertEquals(QuakeLabAccess.Open, access("kitchen", isPro = true, free = "bedroom"))
        assertEquals(QuakeLabAccess.ClaimFreeRoom, access("bedroom"))
        assertEquals(QuakeLabAccess.Open, access("bedroom", free = "bedroom"))
        assertEquals(QuakeLabAccess.NeedsPro, access("kitchen", free = "bedroom", drills = 1, fixes = 2))
        assertEquals(QuakeLabAccess.NeedsPro, access("kitchen", free = "bedroom", drills = 0, fixes = 5))
        assertEquals(QuakeLabAccess.ClaimEarnedRoom, access("kitchen", free = "bedroom", drills = 1, fixes = 3))
        assertEquals(QuakeLabAccess.Open, access("kitchen", free = "bedroom", earned = "kitchen"))
        assertEquals(QuakeLabAccess.NeedsPro, access("hallway", free = "bedroom", earned = "kitchen", drills = 5, fixes = 20))
    }

    @Test fun deletedRoomsFreeOnlyTheirSlot() {
        ProRoomSlots.freeRoomId = "bedroom"
        ProRoomSlots.earnedRoomId = "kitchen"
        ProRoomSlots.release(setOf("bedroom", "hallway"))
        assertNull(ProRoomSlots.freeRoomId)
        assertEquals("kitchen", ProRoomSlots.earnedRoomId)
        ProRoomSlots.keepOnly(emptySet())
        assertNull(ProRoomSlots.earnedRoomId)
    }
}
