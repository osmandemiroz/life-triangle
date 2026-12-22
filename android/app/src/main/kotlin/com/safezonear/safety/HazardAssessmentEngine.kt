package com.safezonear.safety

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.HazardKind
import com.safezonear.model.ManualHazard
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.VerificationMap
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import kotlin.math.max
import kotlin.math.min

/**
 * Generates hazard volumes from windows, tip-prone furniture, TVs, mirrors, wall items, ceiling
 * fixtures, tall lamps, stoves, stairs, and hazards the user marked.
 */
object HazardAssessmentEngine {

    data class GeneratedHazard(val kind: HazardKind, val footprint: OrientedRect2D, val relatedObjectId: String?)

    fun generateHazards(
        objects: List<DetectedRoomObject>,
        surfaces: List<DetectedSurface>,
        manualHazards: List<ManualHazard>,
        verifications: VerificationMap,
    ): List<GeneratedHazard> = buildList {
        for (surface in surfaces) {
            if (surface.kind != RoomSurfaceKind.Window) continue
            add(GeneratedHazard(HazardKind.Window, surface.footprint.expanded(SafetyHeuristics.WINDOW_CLEARANCE), surface.id))
        }

        for (item in objects) {
            if (!item.category.isPotentialTippingHazard) continue
            val anchored = verifications[item.id]?.get(VerificationQuestionKind.FurnitureAnchored)
            // Anchoring reduces the envelope but never removes it: the app can't confirm the
            // anchoring is adequate for strong shaking.
            val reach = tippingReach(item.footprint.verticalExtent)
            val margin = if (anchored == VerificationState.Confirmed) reach / 2 else reach
            val kind = if (item.category == RoomObjectCategory.Storage) HazardKind.StorageShelving else HazardKind.TallFurnitureTipping
            add(GeneratedHazard(kind, item.footprint.expanded(margin), item.id))
        }

        for (item in objects) {
            if (item.category != RoomObjectCategory.Television) continue
            if (verifications[item.id]?.get(VerificationQuestionKind.TelevisionMounted) == VerificationState.Confirmed) continue
            add(GeneratedHazard(HazardKind.Television, item.footprint.expanded(SafetyHeuristics.TIPPING_MARGIN), item.id))
        }

        // Mirrors, wall items, and ceiling fixtures fall down and out, so their envelope reaches the
        // floor below them, where a person would crouch.
        val floorY = floorLevel(objects, surfaces)
        for (item in objects) {
            val kind = when (item.category) {
                RoomObjectCategory.Mirror -> HazardKind.ManualMirror
                RoomObjectCategory.WallMounted -> {
                    val faceWidth = max(item.footprint.halfWidth, item.footprint.halfDepth) * 2
                    if (faceWidth * item.footprint.verticalExtent < SafetyHeuristics.MINIMUM_WALL_ITEM_AREA) continue
                    HazardKind.ManualHeavyDecor
                }
                RoomObjectCategory.CeilingFixture -> HazardKind.ManualHangingObject
                else -> continue
            }
            val footprint = item.footprint.expanded(SafetyHeuristics.FALLING_OBJECT_CLEARANCE)
            add(GeneratedHazard(kind, footprint.copy(minY = min(footprint.minY, floorY)), item.id))
        }

        for (item in objects) {
            if (item.category != RoomObjectCategory.Lamp || item.footprint.verticalExtent < SafetyHeuristics.TALL_LAMP_HEIGHT) continue
            add(GeneratedHazard(HazardKind.TallFurnitureTipping, item.footprint.expanded(tippingReach(item.footprint.verticalExtent)), item.id))
        }

        for (item in objects) {
            if (item.category != RoomObjectCategory.Stove && item.category != RoomObjectCategory.Oven && item.category != RoomObjectCategory.Fireplace) continue
            add(GeneratedHazard(HazardKind.StoveOvenFireplace, item.footprint.expanded(SafetyHeuristics.STOVE_FIREPLACE_CLEARANCE), item.id))
        }

        // Stairs are never a protection location; as a hazard they reject any overlapping candidate.
        for (item in objects) {
            if (item.category == RoomObjectCategory.Stairs) add(GeneratedHazard(HazardKind.Stairs, item.footprint, item.id))
        }

        for (manual in manualHazards) add(GeneratedHazard(manual.kind.hazardKind, manual.footprint, manual.id))
    }

    /** The bottom of the walls and floor, else of the lowest object. */
    fun floorLevel(objects: List<DetectedRoomObject>, surfaces: List<DetectedSurface>): Float =
        surfaces.filter { it.kind == RoomSurfaceKind.Wall || it.kind == RoomSurfaceKind.Floor }.minOfOrNull { it.footprint.minY }
            ?: objects.minOfOrNull { it.footprint.minY } ?: 0f

    /** How far beyond its footprint a tip-prone object is treated as able to reach, on every side. */
    fun tippingReach(height: Float): Float =
        (height * SafetyHeuristics.TIPPING_HEIGHT_FACTOR).coerceIn(SafetyHeuristics.TIPPING_MARGIN, SafetyHeuristics.MAXIMUM_TIPPING_REACH)
}
