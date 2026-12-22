package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.model.RoomObjectCategory
import com.safezonear.tr
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// The few facts about a building that change how its floors shake and that a scan cannot see.

@Serializable
enum class StructureType {
    @SerialName("reinforcedConcrete") ReinforcedConcrete,
    @SerialName("masonry") Masonry,
    @SerialName("woodFrame") WoodFrame,
    @SerialName("steelFrame") SteelFrame,
    @SerialName("notSure") NotSure;

    val displayName: String
        get() = when (this) {
            ReinforcedConcrete -> tr(R.string.reinforced_concrete)
            Masonry -> tr(R.string.brick_or_stone)
            WoodFrame -> tr(R.string.wood_frame)
            SteelFrame -> tr(R.string.steel_frame)
            NotSure -> tr(R.string.not_sure)
        }

    /** ASCE 7-22 Eq. 12.8-7 in SI units: `T_a = C_t · h_n^x`. */
    internal val ct: Double get() = when (this) { ReinforcedConcrete -> 0.0466; SteelFrame -> 0.0724; else -> 0.0488 }
    internal val exponent: Double get() = when (this) { ReinforcedConcrete -> 0.9; SteelFrame -> 0.8; else -> 0.75 }
}

@Serializable
enum class FloorFinish {
    @SerialName("carpet") Carpet,
    @SerialName("wood") Wood,
    @SerialName("laminate") Laminate,
    @SerialName("tile") Tile,
    @SerialName("concrete") Concrete;

    val displayName: String
        get() = when (this) {
            Carpet -> tr(R.string.carpet_or_rug)
            Wood -> tr(R.string.wood_or_parquet)
            Laminate -> tr(R.string.laminate_or_vinyl)
            Tile -> tr(R.string.tile_or_stone)
            Concrete -> tr(R.string.concrete)
        }
}

/**
 * Ground conditions, which shape the frequency content and length of the shaking. Clough–Penzien
 * filter parameters follow Der Kiureghian & Neuenhofer (1992).
 */
@Serializable
enum class SoilClass(internal val filterOmega: Double, internal val filterDamping: Double) {
    @SerialName("rock") Rock(15.0, 0.6),
    @SerialName("stiff") Stiff(10.0, 0.4),
    @SerialName("soft") Soft(5.0, 0.2);

    val displayName: String
        get() = when (this) {
            Rock -> tr(R.string.rock_or_very_firm_ground)
            Stiff -> tr(R.string.firm_soil_most_homes)
            Soft -> tr(R.string.soft_soil_or_fill)
        }

    val detail: String
        get() = when (this) {
            Rock -> tr(R.string.short_sharp_shaking)
            Stiff -> tr(R.string.the_typical_case_choose_this_if_youre_not_sure)
            Soft -> tr(R.string.slower_longer_rolling_shaking_common_near_rivers)
        }

    /** Soft ground shakes for longer. */
    val durationFactor: Double get() = if (this == Soft) 1.3 else 1.0
}

@Serializable
enum class RoomUse {
    @SerialName("bedroom") Bedroom,
    @SerialName("childRoom") ChildRoom,
    @SerialName("livingRoom") LivingRoom,
    @SerialName("kitchen") Kitchen,
    @SerialName("office") Office,
    @SerialName("other") Other;

    val displayName: String
        get() = when (this) {
            Bedroom -> tr(R.string.bedroom)
            ChildRoom -> tr(R.string.childs_room)
            LivingRoom -> tr(R.string.living_room)
            Kitchen -> tr(R.string.kitchen)
            Office -> tr(R.string.office)
            Other -> tr(R.string.other_room)
        }
}

@Serializable
data class BuildingProfile(
    /** The floor the room is on, counted from the ground floor (0). */
    val floorLevel: Int = 0,
    /** Storeys above ground, at least 1. */
    val storeys: Int = 1,
    val structure: StructureType = StructureType.NotSure,
    val floorFinish: FloorFinish = FloorFinish.Laminate,
    val soil: SoilClass = SoilClass.Stiff,
    val roomUse: RoomUse = RoomUse.Other,
) {
    /** Keeps the floor inside the building after either value changes. */
    fun normalized(): BuildingProfile {
        val s = storeys.coerceIn(1, MAXIMUM_STOREYS)
        return copy(storeys = s, floorLevel = floorLevel.coerceIn(0, s - 1))
    }

    /** Height of the room's floor as a fraction of the building's height, `z/h` in ASCE 7. */
    val heightRatio: Double get() = normalized().let { it.floorLevel.toDouble() / it.storeys }

    val floorDescription: String
        get() {
            val profile = normalized()
            return when {
                profile.floorLevel == 0 && profile.storeys == 1 -> tr(R.string.single_storey_building)
                profile.floorLevel == 0 -> tr(R.string.ground_floor_of_storeys, profile.storeys)
                else -> tr(R.string.floor_of_storeys, profile.floorLevel, profile.storeys)
            }
        }

    companion object {
        const val MAXIMUM_STOREYS = 60

        /** A best guess at the room's use from its furniture, for the user to confirm. */
        fun suggestedRoomUse(categories: Collection<RoomObjectCategory>): RoomUse = when {
            RoomObjectCategory.Bed in categories -> RoomUse.Bedroom
            categories.any { it == RoomObjectCategory.Stove || it == RoomObjectCategory.Oven || it == RoomObjectCategory.Refrigerator || it == RoomObjectCategory.Dishwasher } -> RoomUse.Kitchen
            RoomObjectCategory.Sofa in categories || RoomObjectCategory.Television in categories -> RoomUse.LivingRoom
            else -> RoomUse.Other
        }
    }
}

/**
 * How much harder a building's upper floors shake than the ground. ASCE 7-22 §13.3.1.1:
 * `H_f = 1 + a1·(z/h) + a2·(z/h)^10`, `a1 = min(1/T_a, 2.5)`, `a2 = max(1 − (0.4/T_a)², 0)`.
 * The design reduction factor `R_p` is deliberately never applied: it is a ductility allowance for
 * sizing hardware, and dividing by it would understate real floor motion.
 */
object FloorAmplification {
    /** Assumed residential storey height, m. */
    private const val STOREY_HEIGHT = 3.0

    fun approximatePeriod(building: BuildingProfile): Double {
        val profile = building.normalized()
        return profile.structure.ct * (profile.storeys * STOREY_HEIGHT).pow(profile.structure.exponent)
    }

    fun factor(building: BuildingProfile): Double {
        val ratio = building.heightRatio
        if (ratio <= 0) return 1.0
        val period = max(approximatePeriod(building), 0.05)
        val a1 = min(1 / period, 2.5)
        val a2 = max(1 - (0.4 / period).pow(2), 0.0)
        return 1 + a1 * ratio + a2 * ratio.pow(10)
    }
}
