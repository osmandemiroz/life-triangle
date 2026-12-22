package com.safezonear

import com.safezonear.features.draw.FurnitureKind
import com.safezonear.features.draw.RoomDraft
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.safety.SafetyAssessmentEngine
import com.safezonear.safety.SafetyAssessmentInput
import com.safezonear.simulation.QuakeBodyBuilder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs

class RoomDraftTest {
    private fun RoomDraft.touchesWall(item: RoomDraft.Item) =
        abs(item.minX + width / 2) < 0.001f || abs(item.maxX - width / 2) < 0.001f || abs(item.minZ + length / 2) < 0.001f || abs(item.maxZ - length / 2) < 0.001f

    private fun RoomDraft.encloses(item: RoomDraft.Item) =
        item.minX >= -width / 2 - 0.001f && item.maxX <= width / 2 + 0.001f && item.minZ >= -length / 2 - 0.001f && item.maxZ <= length / 2 + 0.001f

    @Test fun starterRoomHasFourWallsAFloorAWindowAndADoor() {
        val kinds = RoomDraft.Starter.surfaces().map { it.kind }
        assertEquals(4, kinds.count { it == RoomSurfaceKind.Wall })
        assertTrue(RoomSurfaceKind.Floor in kinds && RoomSurfaceKind.Window in kinds && kinds.any { it.isDoor })
    }

    @Test fun wallsEncloseTheDrawnSize() {
        val walls = RoomDraft().resizing(5f, 3f, 2.8f).surfaces().filter { it.kind == RoomSurfaceKind.Wall }
        assertEquals(listOf(3f, 3f, 5f, 5f), walls.map { it.footprint.halfWidth * 2 }.sorted())
        assertTrue(walls.all { it.footprint.maxY == 2.8f })
    }

    @Test fun drawnObjectsAreNeverHighConfidence() {
        val draft = RoomDraft.Starter.adding(FurnitureKind.Wardrobe).first.adding(FurnitureKind.DiningTable).first
        assertTrue(draft.objects().all { it.confidence == ScanConfidence.Medium })
        assertTrue(draft.surfaces().all { it.confidence == ScanConfidence.Medium })
    }

    @Test fun wallFurnitureIsPlacedFlushAgainstAWallAndInsideTheRoom() {
        val (draft, id) = RoomDraft.Starter.adding(FurnitureKind.Wardrobe)
        assertTrue(draft.touchesWall(draft.item(id)!!) && draft.encloses(draft.item(id)!!))
    }

    @Test fun newFurnitureDoesNotLandOnTopOfExistingFurniture() {
        val kinds = listOf(FurnitureKind.Bed, FurnitureKind.Wardrobe, FurnitureKind.Bookcase, FurnitureKind.Dresser, FurnitureKind.Desk, FurnitureKind.DiningTable, FurnitureKind.Chair)
        val items = kinds.fold(RoomDraft.Starter) { draft, kind -> draft.adding(kind).first }.items
        for ((index, item) in items.withIndex()) for (other in items.drop(index + 1)) assertFalse("${item.kind} overlaps ${other.kind}", item.overlaps(other))
    }

    @Test fun movingKeepsFurnitureInsideTheWalls() {
        val (draft, id) = RoomDraft().adding(FurnitureKind.Sofa)
        val moved = draft.movingItem(id, 50f, -50f, snapping = false)
        assertTrue(moved.encloses(moved.item(id)!!))
    }

    @Test fun droppingNearAWallSnapsFlush() {
        val (draft, id) = RoomDraft().adding(FurnitureKind.DiningTable)
        val moved = draft.movingItem(id, draft.width / 2 - draft.item(id)!!.planWidth / 2 - 0.1f, 0f, snapping = true)
        assertEquals(draft.width / 2, moved.item(id)!!.maxX, 0.001f)
    }

    @Test fun wallFurnitureDroppedOnAWallTurnsItsBackToIt() {
        val (draft, id) = RoomDraft().adding(FurnitureKind.Wardrobe)
        val item = draft.movingItem(id, draft.width / 2 - 0.3f, 0f, snapping = true).item(id)!!
        assertEquals(RoomDraft.quarterTurns(RoomDraft.WallSide.Right), item.quarterTurns)
        assertEquals(draft.width / 2, item.maxX, 0.001f)
        assertTrue("its long side runs along the wall", item.planDepth > item.planWidth)
    }

    @Test fun rotatingSwapsTheFootprintOnThePlan() {
        val (draft, id) = RoomDraft().adding(FurnitureKind.Bookcase)
        val before = draft.item(id)!!
        val after = draft.rotatingItem(id).item(id)!!
        assertTrue(before.planWidth == after.planDepth && before.planDepth == after.planWidth)
    }

    @Test fun wallPiecesHangOnAWallAboveTheFloor() {
        val (draft, id) = RoomDraft().adding(FurnitureKind.Mirror)
        val moved = draft.movingItem(id, 0.2f, 0.1f, snapping = false)
        assertTrue(moved.objects().single { it.id == id }.footprint.minY > 0.5f)
        assertTrue(moved.touchesWall(moved.item(id)!!))
    }

    @Test fun tvOnAStandBecomesAStandWithATvStandingOnIt() {
        val objects = RoomDraft().adding(FurnitureKind.TvOnStand).first.objects()
        val stand = objects.single { it.category == RoomObjectCategory.Storage }
        val tv = objects.single { it.category == RoomObjectCategory.Television }
        assertEquals(stand.footprint.maxY, tv.footprint.minY, 0.01f)
        assertTrue(stand.footprint.containsPoint(tv.footprint.centerX, tv.footprint.centerZ))
        assertEquals(stand.id, QuakeBodyBuilder.support(tv, objects, 0f)?.id)
    }

    @Test fun shrinkingTheRoomKeepsOpeningsAndFurnitureInside() {
        val (draft, id) = RoomDraft.Starter.adding(FurnitureKind.Wardrobe)
        val small = draft.resizing(2f, 2f)
        assertTrue(small.encloses(small.item(id)!!))
        for (opening in small.openings) {
            assertTrue(opening.offset - opening.width / 2 >= 0)
            assertTrue(opening.offset + opening.width / 2 <= small.wallLength(opening.wall))
        }
    }

    @Test fun ceilingFittingsHangBelowTheCeiling() {
        val (draft, id) = RoomDraft().resizing(ceilingHeight = 2.5f).adding(FurnitureKind.CeilingLight)
        val rect = draft.objects().single { it.id == id }.footprint
        assertTrue(rect.maxY < 2.5f && rect.minY > 1.8f)
    }

    @Test fun aDrawnRoomFeedsTheSafetyEngine() {
        val (withBookcase, bookcase) = RoomDraft.Starter.adding(FurnitureKind.Bookcase)
        val (withTable, table) = withBookcase.adding(FurnitureKind.DiningTable)
        val draft = withTable.movingItem(table, 1f, 0.9f, snapping = false)
        val result = SafetyAssessmentEngine.assess(SafetyAssessmentInput(objects = draft.objects(), surfaces = draft.surfaces()))
        assertTrue(result.hazardZones.any { it.relatedObjectId == bookcase })
        assertTrue(result.protectionZones.any { it.relatedObjectId == table })
    }
}
