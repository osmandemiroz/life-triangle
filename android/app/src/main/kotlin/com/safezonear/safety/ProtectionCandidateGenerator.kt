package com.safezonear.safety

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.InteriorWallState
import com.safezonear.model.ManualProtectionPoint
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.ProtectionReason
import com.safezonear.model.ProtectionWarning
import com.safezonear.model.ProtectionZoneType
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.model.Vec2
import com.safezonear.model.VerificationMap
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import kotlin.math.min

/** Proposes protection zones before hazards are considered. A table is never verified cover until the user confirms it. */
object ProtectionCandidateGenerator {

    data class Candidate(
        val type: ProtectionZoneType,
        val footprint: OrientedRect2D,
        val relatedObjectId: String?,
        val reasons: List<ProtectionReason>,
        val warnings: List<ProtectionWarning>,
    )

    fun generateCandidates(
        objects: List<DetectedRoomObject>,
        surfaces: List<DetectedSurface>,
        verifications: VerificationMap,
        manualProtectionPoints: List<ManualProtectionPoint>,
    ): List<Candidate> = buildList {
        for (item in objects) {
            if (item.category.isPotentialCoverSurface) tableCandidate(item, verifications[item.id].orEmpty())?.let(::add)
        }
        // Interior walls are only a fallback, when no verified table exists anywhere in the room.
        if (none { it.type == ProtectionZoneType.VerifiedSturdyTable }) addAll(interiorWallCandidates(surfaces))

        for (point in manualProtectionPoints) {
            add(Candidate(ProtectionZoneType.ManualProtectionPoint, point.footprint, point.id, listOf(ProtectionReason.ManuallyConfirmedByUser), emptyList()))
        }
    }

    private fun tableCandidate(item: DetectedRoomObject, answers: Map<VerificationQuestionKind, VerificationState>): Candidate? {
        val sturdy = answers[VerificationQuestionKind.SturdyTable] ?: VerificationState.Unknown
        val solid = answers[VerificationQuestionKind.NotGlassOrFolding] ?: VerificationState.Unknown

        // Either "no" disqualifies the table outright; it is never downgraded to "potential".
        if (sturdy == VerificationState.Rejected || solid == VerificationState.Rejected) return null

        val footprint = item.footprint.inset(SafetyHeuristics.TABLE_FOOTPRINT_INSET)
        if (footprint.footprintAreaSquareMeters < SafetyHeuristics.MINIMUM_COVER_FLOOR_AREA) return null
        if (footprint.verticalExtent < SafetyHeuristics.MINIMUM_COVER_HEADROOM) return null

        if (sturdy == VerificationState.Confirmed && solid == VerificationState.Confirmed && item.confidence != ScanConfidence.Low) {
            return Candidate(
                ProtectionZoneType.VerifiedSturdyTable, footprint, item.id,
                listOf(ProtectionReason.VerifiedSturdyCover, ProtectionReason.OverheadCoverProvided, ProtectionReason.SufficientFloorSpace),
                emptyList(),
            )
        }

        return Candidate(
            ProtectionZoneType.ProbableTableNeedsVerification, footprint, item.id,
            listOf(ProtectionReason.OverheadCoverProvided, ProtectionReason.SufficientFloorSpace),
            buildList {
                add(ProtectionWarning.UnverifiedFurnitureStrength)
                if (item.confidence == ScanConfidence.Low) add(ProtectionWarning.LowDetectionConfidence)
            },
        )
    }

    private fun interiorWallCandidates(surfaces: List<DetectedSurface>): List<Candidate> {
        val walls = surfaces.filter { it.kind == RoomSurfaceKind.Wall }
        if (walls.isEmpty()) return emptyList()
        val centroid = walls.fold(Vec2.Zero) { sum, wall -> sum + wall.footprint.center2 } / walls.size.toFloat()

        return walls.filter { it.interiorState == InteriorWallState.ConfirmedInterior }.mapNotNull { wall ->
            val strip = wallAdjacentStrip(wall.footprint, RoomOutline.inward(wall.footprint, walls.map { it.footprint }, centroid))
            if (strip.footprintAreaSquareMeters < SafetyHeuristics.MINIMUM_COVER_FLOOR_AREA) return@mapNotNull null
            Candidate(
                ProtectionZoneType.LowHazardInteriorArea, strip, wall.id,
                listOf(ProtectionReason.ConfirmedInteriorWall), listOf(ProtectionWarning.LimitedFloorSpace),
            )
        }
    }

    /** A shallow strip of floor along the room-facing side of a confirmed interior wall. */
    private fun wallAdjacentStrip(wall: OrientedRect2D, inward: Vec2): OrientedRect2D {
        val depth = SafetyHeuristics.WALL_STRIP_DEPTH
        val offset = inward * (depth / 2)
        return OrientedRect2D.of(
            wall.centerX + offset.x, wall.centerZ + offset.y, wall.halfWidth, depth / 2, wall.yaw,
            wall.minY, min(wall.minY + 1.2f, wall.maxY),
        )
    }
}
