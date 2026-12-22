package com.safezonear.safety

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.HazardKind
import com.safezonear.model.HazardZone
import com.safezonear.model.ManualHazard
import com.safezonear.model.ManualProtectionPoint
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.ProtectionReason
import com.safezonear.model.ProtectionWarning
import com.safezonear.model.ProtectionZone
import com.safezonear.model.ProtectionZoneType
import com.safezonear.model.VerificationMap

data class SafetyAssessmentInput(
    val objects: List<DetectedRoomObject> = emptyList(),
    val surfaces: List<DetectedSurface> = emptyList(),
    val manualHazards: List<ManualHazard> = emptyList(),
    val manualProtectionPoints: List<ManualProtectionPoint> = emptyList(),
    val verifications: VerificationMap = emptyMap(),
)

/** A candidate the engine considered but rejected, with why. Shown only in the developer view. */
data class RejectedCandidate(val type: ProtectionZoneType, val footprint: OrientedRect2D, val reason: String)

data class SafetyAssessmentResult(
    val protectionZones: List<ProtectionZone>,
    val hazardZones: List<HazardZone>,
    val rejectedCandidates: List<RejectedCandidate>,
) {
    /** No candidate survived: the app says so instead of drawing a made-up green zone. */
    val foundNoProtectionZone: Boolean get() = protectionZones.isEmpty()
}

/**
 * Combines candidate protection zones with generated hazards. Deterministic and free of Android
 * types. This is the only entry point the rest of the app should call.
 */
object SafetyAssessmentEngine {

    fun assess(input: SafetyAssessmentInput): SafetyAssessmentResult {
        val hazards = HazardAssessmentEngine.generateHazards(input.objects, input.surfaces, input.manualHazards, input.verifications)
        val candidates = ProtectionCandidateGenerator.generateCandidates(input.objects, input.surfaces, input.verifications, input.manualProtectionPoints)

        val zones = mutableListOf<ProtectionZone>()
        val rejected = mutableListOf<RejectedCandidate>()
        for (candidate in candidates) {
            when (val evaluation = evaluate(candidate.footprint, candidate.warnings, hazards)) {
                is Evaluation.Accepted -> zones += makeZone(candidate, candidate.footprint, evaluation.warnings)
                is Evaluation.Rejected -> {
                    // A wall strip is long; a window near one end shouldn't discard the parts that
                    // are genuinely clear of it.
                    val pieces = if (candidate.type == ProtectionZoneType.LowHazardInteriorArea) clearWallSegments(candidate, hazards) else emptyList()
                    if (pieces.isEmpty()) rejected += RejectedCandidate(candidate.type, candidate.footprint, evaluation.reason) else zones += pieces
                }
            }
        }
        return SafetyAssessmentResult(zones, hazards.map { HazardZone(kind = it.kind, footprint = it.footprint, relatedObjectId = it.relatedObjectId) }, rejected)
    }

    private sealed interface Evaluation {
        data class Accepted(val warnings: List<ProtectionWarning>) : Evaluation
        data class Rejected(val reason: String) : Evaluation
    }

    /**
     * Checks one footprint against every hazard. Hazard volumes already include their clearance, so
     * overlapping one is what disqualifies a candidate; the clearance is never applied twice.
     */
    private fun evaluate(footprint: OrientedRect2D, initial: List<ProtectionWarning>, hazards: List<HazardAssessmentEngine.GeneratedHazard>): Evaluation {
        var warnings = initial
        for (hazard in hazards) {
            when (hazard.kind) {
                // These can fall, tip, shatter, or burn onto whatever is beneath or beside them, so
                // overlap on the ground plane disqualifies regardless of height.
                HazardKind.Window, HazardKind.TallFurnitureTipping, HazardKind.StorageShelving, HazardKind.Television,
                HazardKind.StoveOvenFireplace, HazardKind.Stairs, HazardKind.ManualGlass, HazardKind.ManualHeavyDecor,
                -> if (SpatialIntersectionEngine.footprintsOverlap(footprint, hazard.footprint)) {
                    return Evaluation.Rejected("Overlaps ${hazard.kind.displayName} hazard area")
                }

                // Flagged for attention rather than disqualifying; only a direct 3D overlap rules
                // the spot out.
                HazardKind.ManualMirror, HazardKind.ManualHangingObject, HazardKind.ManualOther -> {
                    if (SpatialIntersectionEngine.rectanglesIntersect(footprint, hazard.footprint)) {
                        return Evaluation.Rejected("Overlaps ${hazard.kind.displayName} marker")
                    }
                    if (ProtectionWarning.NearUnknownHangingObject !in warnings &&
                        SpatialIntersectionEngine.isWithinClearance(footprint, hazard.footprint, SafetyHeuristics.WALKING_CLEARANCE)
                    ) {
                        warnings = warnings + ProtectionWarning.NearUnknownHangingObject
                    }
                }
            }
        }
        return Evaluation.Accepted(warnings)
    }

    private fun makeZone(candidate: ProtectionCandidateGenerator.Candidate, footprint: OrientedRect2D, warnings: List<ProtectionWarning>) = ProtectionZone(
        type = candidate.type,
        footprint = footprint,
        relatedObjectId = candidate.relatedObjectId,
        reasons = (candidate.reasons + listOf(ProtectionReason.ClearOfWindowHazard, ProtectionReason.ClearOfTallFurniture, ProtectionReason.ClearOfStoveOrFireplace)).distinct(),
        warnings = warnings,
    )

    /** Splits a rejected wall strip into pieces, keeps the clear ones, and merges neighbours back together. */
    private fun clearWallSegments(candidate: ProtectionCandidateGenerator.Candidate, hazards: List<HazardAssessmentEngine.GeneratedHazard>): List<ProtectionZone> {
        val strip = candidate.footprint
        val length = strip.halfWidth * 2
        val count = (length / SafetyHeuristics.WALL_SEGMENT_LENGTH).toInt()
        if (count < 2) return emptyList()
        val pieceLength = length / count

        val zones = mutableListOf<ProtectionZone>()
        var runStart = -1
        var runWarnings = emptyList<ProtectionWarning>()
        for (index in 0..count) {
            val evaluation = if (index < count) evaluate(segment(strip, index * pieceLength, pieceLength), candidate.warnings, hazards) else null
            if (evaluation is Evaluation.Accepted) {
                if (runStart < 0) runStart = index
                runWarnings = (runWarnings + evaluation.warnings).distinct()
            } else if (runStart >= 0) {
                val merged = segment(strip, runStart * pieceLength, (index - runStart) * pieceLength)
                if (merged.footprintAreaSquareMeters >= SafetyHeuristics.MINIMUM_COVER_FLOOR_AREA) zones += makeZone(candidate, merged, runWarnings)
                runStart = -1
                runWarnings = emptyList()
            }
        }
        return zones
    }

    /** A piece of [strip] along its local X axis, starting [offset] metres from its left end. */
    private fun segment(strip: OrientedRect2D, offset: Float, length: Float): OrientedRect2D {
        val along = -strip.halfWidth + offset + length / 2
        val center = strip.center2 + strip.axisX * along
        return strip.copy(centerX = center.x, centerZ = center.y, halfWidth = length / 2)
    }
}
