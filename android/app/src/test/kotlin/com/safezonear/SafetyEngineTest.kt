package com.safezonear

import com.safezonear.model.DetectedSurface
import com.safezonear.model.HazardKind
import com.safezonear.model.InteriorWallState
import com.safezonear.model.ManualHazard
import com.safezonear.model.ManualHazardKind
import com.safezonear.model.ProtectionWarning
import com.safezonear.model.ProtectionZoneType
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.model.Vec3
import com.safezonear.model.VerificationMap
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.safety.HazardAssessmentEngine
import com.safezonear.safety.SafetyAssessmentEngine
import com.safezonear.safety.SafetyAssessmentInput
import com.safezonear.safety.SafetyHeuristics
import com.safezonear.safety.SpatialIntersectionEngine
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SafetyEngineTest {
    private fun sturdy(id: String): VerificationMap =
        mapOf(id to mapOf(VerificationQuestionKind.SturdyTable to VerificationState.Confirmed, VerificationQuestionKind.NotGlassOrFolding to VerificationState.Confirmed))

    private val table = Fixtures.table()
    private fun assess(input: SafetyAssessmentInput) = SafetyAssessmentEngine.assess(input)
    private fun offersTable(input: SafetyAssessmentInput) = assess(input).protectionZones.any { it.relatedObjectId == table.id }

    // Protection spots

    @Test fun confirmedTableInAClearAreaIsRecommended() {
        val result = assess(SafetyAssessmentInput(listOf(table), verifications = sturdy(table.id)))
        assertTrue(result.protectionZones.any { it.type == ProtectionZoneType.VerifiedSturdyTable && it.relatedObjectId == table.id })
    }

    @Test fun tableNextToAWindowIsRejected() =
        assertFalse(offersTable(SafetyAssessmentInput(listOf(table), listOf(Fixtures.window(0.3f, 0f)), verifications = sturdy(table.id))))

    @Test fun tableNextToATallUnanchoredCabinetIsRejected() =
        assertFalse(offersTable(SafetyAssessmentInput(listOf(table, Fixtures.cabinet(0.9f, 0f)), verifications = sturdy(table.id))))

    @Test fun glassTableIsNeverVerifiedCover() {
        val answers = mapOf(table.id to mapOf(VerificationQuestionKind.SturdyTable to VerificationState.Confirmed, VerificationQuestionKind.NotGlassOrFolding to VerificationState.Rejected))
        assertFalse(assess(SafetyAssessmentInput(listOf(table), verifications = answers)).protectionZones.any { it.type == ProtectionZoneType.VerifiedSturdyTable })
    }

    @Test fun unknownTableStrengthNeedsVerification() =
        assertEquals(ProtectionZoneType.ProbableTableNeedsVerification, assess(SafetyAssessmentInput(listOf(table))).protectionZones.first { it.relatedObjectId == table.id }.type)

    @Test fun lowConfidenceTableIsNeverTreatedAsConfirmed() {
        val uncertain = Fixtures.table(confidence = ScanConfidence.Low)
        val zone = assess(SafetyAssessmentInput(listOf(uncertain), verifications = sturdy(uncertain.id))).protectionZones.firstOrNull { it.relatedObjectId == uncertain.id }
        assertNotEquals(ProtectionZoneType.VerifiedSturdyTable, zone?.type)
    }

    @Test fun stairsAndDoorwaysAreNeverProtection() {
        val stairs = assess(SafetyAssessmentInput(listOf(Fixtures.stairs(0f, 0f))))
        assertTrue(stairs.protectionZones.isEmpty())
        assertTrue(stairs.hazardZones.any { it.kind == HazardKind.Stairs })
        val door = DetectedSurface(kind = RoomSurfaceKind.Door, confidence = ScanConfidence.High, footprint = Fixtures.rect(w = 1f, d = 0.1f, maxY = 2.1f))
        assertTrue(assess(SafetyAssessmentInput(surfaces = listOf(door))).protectionZones.isEmpty())
    }

    @Test fun anEmptyRoomFabricatesNothing() = assertTrue(assess(SafetyAssessmentInput()).foundNoProtectionZone)

    @Test fun windowClearanceIsOneMetre() {
        // The table's front edge is at z = 0.32; the window's hazard area reaches 1 m in front of it.
        assertTrue(offersTable(SafetyAssessmentInput(listOf(table), listOf(Fixtures.window(0f, 2f)), verifications = sturdy(table.id))))
        assertFalse(offersTable(SafetyAssessmentInput(listOf(table), listOf(Fixtures.window(0f, 0.32f + 0.8f + 0.05f)), verifications = sturdy(table.id))))
    }

    @Test fun heavyDecorationAboveATableDisqualifiesIt() {
        val decor = ManualHazard(kind = ManualHazardKind.HeavyWallDecoration, position = Vec3(0f, 2f, 0f))
        assertFalse(offersTable(SafetyAssessmentInput(listOf(table), manualHazards = listOf(decor), verifications = sturdy(table.id))))
    }

    @Test fun mirrorNearbyWarnsWithoutDisqualifying() {
        val mirror = ManualHazard(kind = ManualHazardKind.Mirror, position = Vec3(1f, 1.7f, 0f))
        val zone = assess(SafetyAssessmentInput(listOf(table), manualHazards = listOf(mirror), verifications = sturdy(table.id))).protectionZones.first { it.relatedObjectId == table.id }
        assertEquals(ProtectionZoneType.VerifiedSturdyTable, zone.type)
        assertTrue(ProtectionWarning.NearUnknownHangingObject in zone.warnings)
    }

    // Interior walls

    @Test fun clearInteriorWallIsOneContinuousZone() {
        val zones = assess(SafetyAssessmentInput(surfaces = listOf(Fixtures.interiorWall(0f, -2f)))).protectionZones.filter { it.type == ProtectionZoneType.LowHazardInteriorArea }
        assertEquals(1, zones.size)
        assertEquals(2f, zones[0].footprint.halfWidth, 0.01f)
    }

    @Test fun interiorWallWithAWindowAtOneEndOffersTheClearPart() {
        val wall = Fixtures.interiorWall(0f, -2f)
        val result = assess(SafetyAssessmentInput(surfaces = listOf(wall, Fixtures.window(2f, -1.2f, 1f, HALF_PI))))
        val zones = result.protectionZones.filter { it.type == ProtectionZoneType.LowHazardInteriorArea }
        assertTrue(zones.isNotEmpty())
        val hazard = result.hazardZones.first { it.kind == HazardKind.Window }
        for (zone in zones) {
            assertFalse(SpatialIntersectionEngine.footprintsOverlap(zone.footprint, hazard.footprint))
            assertTrue(zone.footprint.halfWidth < wall.footprint.halfWidth)
        }
    }

    @Test fun unconfirmedWallIsNeverOffered() =
        assertTrue(assess(SafetyAssessmentInput(surfaces = listOf(Fixtures.interiorWall(0f, -2f).copy(interiorState = InteriorWallState.Unknown)))).protectionZones.isEmpty())

    // Hazards

    private fun hazards(input: SafetyAssessmentInput) = assess(input).hazardZones

    @Test fun anchoringReducesButNeverRemovesTheTippingArea() {
        val cabinet = Fixtures.cabinet(0f, 0f)
        fun margin(answers: VerificationMap) = hazards(SafetyAssessmentInput(listOf(cabinet), verifications = answers)).first().footprint.halfWidth - cabinet.footprint.halfWidth
        val anchored = margin(mapOf(cabinet.id to mapOf(VerificationQuestionKind.FurnitureAnchored to VerificationState.Confirmed)))
        assertTrue(anchored > 0)
        assertTrue(anchored < margin(emptyMap()))
    }

    @Test fun tallerFurnitureReachesFarther() {
        val tall = Fixtures.cabinet(0f, 0f, height = 2f)
        val low = Fixtures.cabinet(5f, 0f, height = 0.9f)
        val zones = hazards(SafetyAssessmentInput(listOf(tall, low)))
        fun margin(id: String) = zones.first { it.relatedObjectId == id }.footprint.halfWidth - tall.footprint.halfWidth
        assertTrue(margin(tall.id) > margin(low.id))
    }

    @Test fun tipReachIsBounded() {
        assertEquals(SafetyHeuristics.TIPPING_MARGIN, HazardAssessmentEngine.tippingReach(0.2f), 0f)
        assertEquals(SafetyHeuristics.MAXIMUM_TIPPING_REACH, HazardAssessmentEngine.tippingReach(10f), 0f)
        assertEquals(1.2f, HazardAssessmentEngine.tippingReach(1.6f), 0.001f)
    }

    @Test fun onlyASecurelyMountedTelevisionIsNotAHazard() {
        val tv = Fixtures.television(0f, 0f)
        assertTrue(hazards(SafetyAssessmentInput(listOf(tv))).any { it.kind == HazardKind.Television })
        val mounted = mapOf(tv.id to mapOf(VerificationQuestionKind.TelevisionMounted to VerificationState.Confirmed))
        assertFalse(hazards(SafetyAssessmentInput(listOf(tv), verifications = mounted)).any { it.kind == HazardKind.Television })
    }

    @Test fun manualHazardKeepsItsKind() =
        assertTrue(hazards(SafetyAssessmentInput(manualHazards = listOf(ManualHazard(kind = ManualHazardKind.Mirror, position = Vec3(1f, 1f, 1f))))).any { it.kind == HazardKind.ManualMirror })

    // Geometry

    @Test fun distancesAndOverlaps() {
        assertTrue(SpatialIntersectionEngine.rectanglesIntersect(Fixtures.rect(w = 2f, d = 2f), Fixtures.rect(0.5f, 0.5f, 2f, 2f)))
        assertFalse(SpatialIntersectionEngine.rectanglesIntersect(Fixtures.rect(), Fixtures.rect(10f, 10f)))
        assertTrue(SpatialIntersectionEngine.rectanglesIntersect(Fixtures.rect(w = 2f, d = 0.2f), Fixtures.rect(w = 2f, d = 0.2f, yaw = HALF_PI)))
        assertFalse(SpatialIntersectionEngine.rectanglesIntersect(Fixtures.rect(maxY = 0.5f), Fixtures.rect(minY = 2f, maxY = 2.5f)))
        assertEquals(2f, SpatialIntersectionEngine.horizontalDistance(Fixtures.rect(), Fixtures.rect(3f)), 0.01f)
        assertEquals(0f, SpatialIntersectionEngine.horizontalDistance(Fixtures.rect(w = 2f, d = 2f), Fixtures.rect(0.2f, 0.2f, 2f, 2f)), 0f)
        assertEquals(1f, Fixtures.rect().expanded(0.5f).halfWidth, 0.001f)
    }
}
