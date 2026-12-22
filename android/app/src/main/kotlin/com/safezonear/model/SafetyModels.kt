package com.safezonear.model

import com.safezonear.R
import com.safezonear.tr
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// Output of the safety and hazard engines. Every recommendation carries an explicit list of
// reasons and warnings so it stays explainable, never a bare boolean.

/** A recommended protection location, never framed as "guaranteed safe". */
@Serializable
enum class ProtectionZoneType {
    // Declared in display order: the most confident recommendation first.
    @SerialName("verifiedSturdyTable") VerifiedSturdyTable,
    @SerialName("manualProtectionPoint") ManualProtectionPoint,
    @SerialName("probableTableNeedsVerification") ProbableTableNeedsVerification,
    @SerialName("lowHazardInteriorArea") LowHazardInteriorArea;

    val displayName: String
        get() = when (this) {
            VerifiedSturdyTable -> tr(R.string.recommended_protection_zone)
            ProbableTableNeedsVerification -> tr(R.string.potential_cover)
            LowHazardInteriorArea -> tr(R.string.lower_hazard_area)
            ManualProtectionPoint -> tr(R.string.manually_marked_location)
        }

    /** Drives color and iconography. Never mapped to a percentage. */
    val tier: SafetyTier
        get() = when (this) {
            VerifiedSturdyTable, ManualProtectionPoint -> SafetyTier.Recommended
            ProbableTableNeedsVerification, LowHazardInteriorArea -> SafetyTier.Potential
        }

    val subtitle: String
        get() = when (this) {
            VerifiedSturdyTable -> tr(R.string.verified_sturdy_table)
            ProbableTableNeedsVerification -> tr(R.string.verify_this_location_first)
            LowHazardInteriorArea -> tr(R.string.based_on_visible_room_hazards_only)
            ManualProtectionPoint -> tr(R.string.manually_confirmed_by_you)
        }

    /** A few words naming the spot, short enough for Earthquake Mode. */
    val shortInstruction: String
        get() = when (this) {
            VerifiedSturdyTable -> tr(R.string.under_the_sturdy_table)
            ProbableTableNeedsVerification -> tr(R.string.under_the_table_not_yet_verified)
            LowHazardInteriorArea -> tr(R.string.beside_the_interior_wall_away_from_windows)
            ManualProtectionPoint -> tr(R.string.the_spot_you_marked)
        }

    /** What to physically do at this spot: always a Drop, Cover, Hold On variant. */
    val guidance: String
        get() = when (this) {
            VerifiedSturdyTable, ProbableTableNeedsVerification ->
                tr(R.string.drop_to_your_hands_and_knees_crawl_under_the_tab)
            LowHazardInteriorArea ->
                tr(R.string.drop_to_your_knees_beside_the_wall_away_from_win)
            ManualProtectionPoint ->
                tr(R.string.drop_cover_and_hold_on_here_get_low_protect_your)
        }
}

/** Coarse, categorical confidence. Never a fabricated survival percentage. */
enum class SafetyTier {
    Recommended, Potential, NeedsReview, Avoid;

    val displayName: String
        get() = when (this) {
            Recommended -> tr(R.string.recommended)
            Potential -> tr(R.string.potential)
            NeedsReview -> tr(R.string.needs_review)
            Avoid -> tr(R.string.avoid)
        }

    /** One-line meaning, used in legends and the How to Use guide. */
    val legendText: String
        get() = when (this) {
            Recommended -> tr(R.string.best_place_to_drop_cover_and_hold_on)
            Potential -> tr(R.string.could_work_confirm_it_first)
            NeedsReview -> tr(R.string.the_app_needs_more_information)
            Avoid -> tr(R.string.stay_away_from_here_during_shaking)
        }
}

@Serializable
enum class ProtectionReason {
    @SerialName("verifiedSturdyCover") VerifiedSturdyCover,
    @SerialName("clearOfWindowHazard") ClearOfWindowHazard,
    @SerialName("clearOfTallFurniture") ClearOfTallFurniture,
    @SerialName("clearOfStoveOrFireplace") ClearOfStoveOrFireplace,
    @SerialName("sufficientFloorSpace") SufficientFloorSpace,
    @SerialName("confirmedInteriorWall") ConfirmedInteriorWall,
    @SerialName("overheadCoverProvided") OverheadCoverProvided,
    @SerialName("manuallyConfirmedByUser") ManuallyConfirmedByUser;

    val displayText: String
        get() = when (this) {
            VerifiedSturdyCover -> tr(R.string.sturdy_table_confirmed_by_you)
            ClearOfWindowHazard -> tr(R.string.no_detected_window_immediately_adjacent)
            ClearOfTallFurniture -> tr(R.string.outside_recognized_tall_furniture_tip_zone)
            ClearOfStoveOrFireplace -> tr(R.string.clear_of_stove_oven_and_fireplace_hazard_areas)
            SufficientFloorSpace -> tr(R.string.clear_floor_area)
            ConfirmedInteriorWall -> tr(R.string.adjacent_to_a_confirmed_interior_wall)
            OverheadCoverProvided -> tr(R.string.provides_overhead_cover)
            ManuallyConfirmedByUser -> tr(R.string.manually_marked_and_confirmed_by_you)
        }
}

@Serializable
enum class ProtectionWarning {
    @SerialName("nearUnknownHangingObject") NearUnknownHangingObject,
    @SerialName("unverifiedFurnitureStrength") UnverifiedFurnitureStrength,
    @SerialName("limitedFloorSpace") LimitedFloorSpace,
    @SerialName("lowDetectionConfidence") LowDetectionConfidence;

    val displayText: String
        get() = when (this) {
            NearUnknownHangingObject -> tr(R.string.an_unconfirmed_hanging_object_is_nearby)
            UnverifiedFurnitureStrength -> tr(R.string.furniture_sturdiness_has_not_been_confirmed)
            LimitedFloorSpace -> tr(R.string.floor_space_here_is_limited)
            LowDetectionConfidence -> tr(R.string.detection_confidence_for_this_area_is_low)
        }
}

@Serializable
enum class HazardKind {
    @SerialName("window") Window,
    @SerialName("tallFurnitureTipping") TallFurnitureTipping,
    @SerialName("storageShelving") StorageShelving,
    @SerialName("television") Television,
    @SerialName("stoveOvenFireplace") StoveOvenFireplace,
    @SerialName("stairs") Stairs,
    @SerialName("manualGlass") ManualGlass,
    @SerialName("manualMirror") ManualMirror,
    @SerialName("manualHangingObject") ManualHangingObject,
    @SerialName("manualHeavyDecor") ManualHeavyDecor,
    @SerialName("manualOther") ManualOther;

    val displayName: String
        get() = when (this) {
            Window -> tr(R.string.window)
            TallFurnitureTipping -> tr(R.string.tall_furniture)
            StorageShelving -> tr(R.string.storage_shelving)
            Television -> tr(R.string.television)
            StoveOvenFireplace -> tr(R.string.stove_oven_or_fireplace)
            Stairs -> tr(R.string.stairs)
            ManualGlass -> tr(R.string.glass_furniture)
            ManualMirror -> tr(R.string.mirror)
            ManualHangingObject -> tr(R.string.hanging_object)
            ManualHeavyDecor -> tr(R.string.heavy_wall_decoration)
            ManualOther -> tr(R.string.marked_hazard)
        }

    val explanation: String
        get() = when (this) {
            Window -> tr(R.string.large_window_nearby_possible_falling_glass)
            TallFurnitureTipping -> tr(R.string.tall_furniture_may_tip_during_strong_shaking)
            StorageShelving -> tr(R.string.storage_furniture_may_tip_or_spill_its_contents)
            Television -> tr(R.string.an_unsecured_television_may_fall_during_strong_s)
            StoveOvenFireplace -> tr(R.string.this_area_is_near_a_stove_oven_or_fireplace)
            Stairs -> tr(R.string.stairs_are_never_recommended_as_a_protection_loc)
            ManualGlass -> tr(R.string.glass_furniture_may_shatter_during_strong_shakin)
            ManualMirror -> tr(R.string.this_mirrors_mounting_has_not_been_confirmed)
            ManualHangingObject -> tr(R.string.a_hanging_object_may_fall_during_strong_shaking)
            ManualHeavyDecor -> tr(R.string.heavy_wall_decoration_may_fall_during_strong_sha)
            ManualOther -> tr(R.string.you_marked_this_location_as_a_hazard)
        }

    /** An established hazard-reduction action, never structural-engineering advice. */
    val mitigation: String
        get() = when (this) {
            Window -> tr(R.string.dont_shelter_near_windows_move_beds_sofas_and_de)
            TallFurnitureTipping, StorageShelving -> tr(R.string.anchor_it_to_a_wall_stud_with_furniture_straps_o)
            Television -> tr(R.string.mount_it_to_the_wall_or_secure_it_to_its_stand_w)
            StoveOvenFireplace -> tr(R.string.dont_shelter_here_know_how_to_turn_off_your_gas)
            Stairs -> tr(R.string.never_try_to_use_stairs_while_the_ground_is_shak)
            ManualGlass -> tr(R.string.replace_glass_tops_with_safer_materials_or_apply)
            ManualMirror -> tr(R.string.screw_or_bolt_mirrors_to_the_wall_and_avoid_hang)
            ManualHangingObject -> tr(R.string.use_closed_hooks_for_hanging_lamps_and_plants_an)
            ManualHeavyDecor -> tr(R.string.secure_frames_with_closed_hooks_or_earthquake_pu)
            ManualOther -> tr(R.string.secure_or_move_this_object_so_it_cannot_fall_on)
        }
}

/** A computed protection zone, saved with the room. */
@Serializable
data class ProtectionZone(
    val id: String = newId(),
    val type: ProtectionZoneType,
    val footprint: OrientedRect2D,
    val relatedObjectId: String? = null,
    val reasons: List<ProtectionReason> = emptyList(),
    val warnings: List<ProtectionWarning> = emptyList(),
)

/** A computed hazard zone, saved with the room. */
@Serializable
data class HazardZone(
    val id: String = newId(),
    val kind: HazardKind,
    val footprint: OrientedRect2D,
    val relatedObjectId: String? = null,
)
