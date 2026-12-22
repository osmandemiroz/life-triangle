package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.model.DetectedSurface
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.safety.SpatialIntersectionEngine
import com.safezonear.services.Format
import com.safezonear.tr
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// Turns what the simulator saw into a ranked, explained hazard. The rubric follows FEMA E-74's
// approach, how likely something is to fail crossed with how bad it would be, but grounds the
// likelihood in the physics and publishes every factor, weight, and rule in the app.
//
//   score = 100 × √likelihood × consequence      (0–100, then bands)
//
// The square root keeps rare-but-dangerous objects from vanishing from the list. The band is the
// headline; the number is secondary, because its precision is not real.

/** Ordered from least to most serious. */
@Serializable
enum class HazardBand {
    @SerialName("low") Low,
    @SerialName("moderate") Moderate,
    @SerialName("high") High,
    @SerialName("severe") Severe;

    val displayName: String
        get() = when (this) {
            Low -> tr(R.string.low)
            Moderate -> tr(R.string.moderate)
            High -> tr(R.string.high)
            Severe -> tr(R.string.severe)
        }

    val actionText: String
        get() = when (this) {
            Low -> tr(R.string.no_action_needed)
            Moderate -> tr(R.string.worth_a_quick_cheap_fix)
            High -> tr(R.string.secure_it_its_likely_to_fall_and_could_hurt_some)
            Severe -> tr(R.string.secure_it_before_you_sleep_in_this_room_again)
        }

    /** Counts as a hazard worth listing. */
    val isHazard: Boolean get() = this != Low

    companion object {
        fun of(score: Int): HazardBand = when {
            score < 20 -> Low
            score < 45 -> Moderate
            score < 70 -> High
            else -> Severe
        }
    }
}

/** What an object would land on. */
@Serializable
enum class StrikeTarget {
    @SerialName("crib") Crib,
    @SerialName("bed") Bed,
    @SerialName("doorway") Doorway,
    @SerialName("seat") Seat,
}

/** The plain-language result for one object, from the simulator's verdict, never from thresholds alone. */
@Serializable
data class HazardVerdict(val kind: Kind, val target: StrikeTarget? = null) {
    @Serializable
    enum class Kind { Topples, MayTopple, FallsOff, MayFallOff, ComesOffWall, MayComeOffWall, SpillsContents, Walks, Rocks, Slides, StaysPut, HeldByAnchors, BuiltIn }

    val headline: String
        get() = when (kind) {
            Kind.Topples -> when (target) {
                StrikeTarget.Crib -> tr(R.string.topples_onto_the_crib)
                StrikeTarget.Bed -> tr(R.string.topples_onto_the_bed)
                StrikeTarget.Doorway -> tr(R.string.topples_across_the_doorway)
                StrikeTarget.Seat -> tr(R.string.topples_onto_a_seat)
                null -> tr(R.string.topples_over)
            }
            Kind.MayTopple -> when (target) {
                StrikeTarget.Crib -> tr(R.string.could_topple_onto_the_crib)
                StrikeTarget.Bed -> tr(R.string.could_topple_onto_the_bed)
                StrikeTarget.Doorway -> tr(R.string.could_topple_across_the_doorway)
                StrikeTarget.Seat -> tr(R.string.could_topple_onto_a_seat)
                null -> tr(R.string.could_topple_over)
            }
            Kind.FallsOff -> tr(R.string.slides_off_and_falls)
            Kind.MayFallOff -> tr(R.string.could_slide_off_and_fall)
            Kind.ComesOffWall -> tr(R.string.pulls_off_the_wall)
            Kind.MayComeOffWall -> tr(R.string.could_pull_off_the_wall)
            Kind.SpillsContents -> tr(R.string.doors_fly_open_and_contents_spill)
            Kind.Walks -> tr(R.string.walks_across_the_floor)
            Kind.Rocks -> tr(R.string.rocks_but_stays_standing)
            Kind.Slides -> tr(R.string.shifts_a_little)
            Kind.StaysPut -> tr(R.string.stays_put)
            Kind.HeldByAnchors -> tr(R.string.anchored_held_in_place)
            Kind.BuiltIn -> tr(R.string.built_in_nothing_to_do)
        }

    val isFailure: Boolean get() = kind == Kind.Topples || kind == Kind.FallsOff || kind == Kind.ComesOffWall
}

data class ConsequenceFactor(val kind: Kind, /** 0–1. */ val value: Double, val detail: String) {
    enum class Kind(val weight: Double) {
        ImpactEnergy(0.35), PeopleNearby(0.25), ExitBlocking(0.10), HeadHeight(0.10), Glass(0.10), SecondaryHazard(0.10);

        val title: String
            get() = when (this) {
                ImpactEnergy -> tr(R.string.impact_energy)
                PeopleNearby -> tr(R.string.whos_in_reach)
                ExitBlocking -> tr(R.string.blocks_the_way_out)
                HeadHeight -> tr(R.string.height)
                Glass -> tr(R.string.glass)
                SecondaryHazard -> tr(R.string.gas_water_or_electricity)
            }
    }

    val points: Double get() = kind.weight * value * 100
}

/** A minimum score regardless of the simulation, for hazards FEMA, AFAD, or building codes call out. */
enum class FloorRule(val minimumScore: Int) {
    AboveBed(75), WaterHeater(55), ChildRoomFurniture(60);

    val explanation: String
        get() = when (this) {
            AboveBed -> tr(R.string.its_above_a_bed_nothing_heavy_should_hang_or_sta)
            WaterHeater -> tr(R.string.unstrapped_water_heaters_are_a_leading_cause_of)
            ChildRoomFurniture -> tr(R.string.tall_furniture_that_isnt_anchored_is_a_known_tip)
        }
}

enum class ScoreAdjustment {
    Anchored, SleepingRoom, ChildRoom;

    val explanation: String
        get() = when (this) {
            Anchored -> tr(R.string.anchored_the_chance_it_falls_is_cut_by_95_fixing)
            SleepingRoom -> tr(R.string.bedroom_consequences_count_10_more_because_peopl)
            ChildRoom -> tr(R.string.childs_room_consequences_count_25_more)
        }
}

data class HazardAssessment(
    val likelihood: Double,
    val consequence: Double,
    val score: Int,
    val band: HazardBand,
    val verdict: HazardVerdict,
    val factors: List<ConsequenceFactor> = emptyList(),
    val adjustments: List<ScoreAdjustment> = emptyList(),
    val floorRule: FloorRule? = null,
    val strikeTarget: StrikeTarget? = null,
    val blocksExit: Boolean = false,
) {
    val strikesSleepingArea: Boolean get() = strikeTarget == StrikeTarget.Bed || strikeTarget == StrikeTarget.Crib

    companion object {
        val NotSimulated = HazardAssessment(0.0, 0.0, 0, HazardBand.Low, HazardVerdict(HazardVerdict.Kind.BuiltIn))
    }
}

/** The room around an object: who might be nearby and where the exits are. */
class HazardContext(val bodies: List<QuakeBody>, surfaces: List<DetectedSurface>, val building: BuildingProfile) {
    val exits: List<OrientedRect2D> = surfaces.filter { it.kind.isDoor || it.kind == RoomSurfaceKind.Opening }.map { it.footprint.expanded(0.4f) }
}

object HazardScorer {
    /** Walking across the floor counts for less than falling: it can crush feet and block a path. */
    private const val WALKING_WEIGHT = 0.3

    /** Wall cabinets spilling their contents count for a little more than half. */
    private const val SPILL_WEIGHT = 0.6
    private const val ANCHORED_FACTOR = 0.05

    private val seats = setOf(ObjectArchetype.Sofa, ObjectArchetype.Chair, ObjectArchetype.OfficeChair, ObjectArchetype.Desk, ObjectArchetype.DiningTable)
    private val childRoomHazards = setOf(
        ObjectArchetype.Dresser, ObjectArchetype.Wardrobe, ObjectArchetype.Bookcase, ObjectArchetype.LightShelf,
        ObjectArchetype.DisplayCabinet, ObjectArchetype.Cabinet, ObjectArchetype.TvStand,
    )

    fun assess(body: QuakeBody, outcome: EnsembleOutcome, context: HazardContext): HazardAssessment {
        if (!body.isSimulated) return HazardAssessment.NotSimulated

        val fixes = body.appliedFixes
        val others = context.bodies.filter { it.id != body.id }
        val zones = body.strikeZones
        val traits = body.archetype.traits

        // Who and what is in reach.
        val ignoresBeds = FixKind.MoveAwayFromBed in fixes
        fun reaches(archetypes: Set<ObjectArchetype>) = others.any { other ->
            other.archetype in archetypes && zones.any { SpatialIntersectionEngine.footprintsOverlap(it, other.footprint) }
        }
        // Only something big enough to obstruct a person counts as blocking the way out.
        val canObstruct = body.height >= 1.0 || body.mass.kg >= 30
        val blocksExit = canObstruct && FixKind.ClearTheExit !in fixes &&
            context.exits.any { exit -> zones.any { SpatialIntersectionEngine.footprintsOverlap(it, exit) } }
        val target = when {
            !ignoresBeds && reaches(setOf(ObjectArchetype.Crib)) -> StrikeTarget.Crib
            !ignoresBeds && reaches(setOf(ObjectArchetype.Bed)) -> StrikeTarget.Bed
            blocksExit -> StrikeTarget.Doorway
            reaches(seats) -> StrikeTarget.Seat
            else -> null
        }

        // Likelihood, from the ensemble.
        val latched = FixKind.CabinetLatches in fixes
        val isWallMounted = body.placement == Placement.WallMounted
        val canSpill = isWallMounted && traits.holdsContents && !latched
        var likelihood = if (isWallMounted) {
            max(outcome.probabilityMountFailure, if (canSpill) SPILL_WEIGHT * outcome.probabilitySpill else 0.0)
        } else {
            maxOf(outcome.probabilityTopple, outcome.probabilityFallOff, WALKING_WEIGHT * outcome.probabilityWalk)
        }
        val adjustments = mutableListOf<ScoreAdjustment>()
        if (body.isAnchored && !isWallMounted) {
            likelihood *= ANCHORED_FACTOR
            adjustments += ScoreAdjustment.Anchored
        }

        // Consequence, if it does fail.
        val energy = if (canSpill) min(body.mass.kg * 0.3, 10.0) * Seismic.G * (body.baseHeight + body.height / 2) else body.failureEnergy
        val energyValue = (log10(max(energy, 1.0) / 10) / 2).coerceIn(0.0, 1.0)
        val (peopleValue, peopleDetail) = when (target) {
            StrikeTarget.Crib -> 1.0 to tr(R.string.it_can_reach_the_crib)
            StrikeTarget.Bed -> 1.0 to tr(R.string.it_can_reach_the_bed_where_someone_asleep_cant_g)
            StrikeTarget.Seat -> 0.7 to tr(R.string.it_can_reach_a_place_where_people_sit)
            StrikeTarget.Doorway, null -> 0.25 to tr(R.string.no_bed_or_seat_in_reach_but_someone_could_be_wal)
        }
        val headValue = ((body.topHeight - 0.5) / 1.5).coerceIn(0.0, 1.0)
        val glassValue = traits.glassSeverity * if (FixKind.GlassFilm in fixes) 0.3 else 1.0

        val factors = listOf(
            ConsequenceFactor(ConsequenceFactor.Kind.ImpactEnergy, energyValue, tr(R.string.about_j_if_it_falls_a_bicycle_helmet_is_tested_t, Format.number(energy, 0))),
            ConsequenceFactor(ConsequenceFactor.Kind.PeopleNearby, peopleValue, peopleDetail),
            ConsequenceFactor(ConsequenceFactor.Kind.ExitBlocking, if (blocksExit) 1.0 else 0.0, if (blocksExit) tr(R.string.it_can_fall_across_a_doorway) else tr(R.string.it_cant_reach_a_doorway)),
            ConsequenceFactor(ConsequenceFactor.Kind.HeadHeight, headValue, tr(R.string.its_top_is_above_the_floor, Format.meters(body.topHeight, 1))),
            ConsequenceFactor(ConsequenceFactor.Kind.Glass, glassValue, if (glassValue > 0) tr(R.string.it_has_glass_that_can_break) else tr(R.string.no_glass)),
            ConsequenceFactor(ConsequenceFactor.Kind.SecondaryHazard, traits.secondaryHazard.severity, secondaryDetail(traits.secondaryHazard)),
        )
        var consequence = factors.sumOf { it.kind.weight * it.value }
        if (context.building.roomUse == RoomUse.Bedroom) {
            consequence *= 1.10
            adjustments += ScoreAdjustment.SleepingRoom
        } else if (context.building.roomUse == RoomUse.ChildRoom) {
            consequence *= 1.25
            adjustments += ScoreAdjustment.ChildRoom
        }
        consequence = consequence.coerceIn(0.0, 1.0)

        var score = (100 * sqrt(likelihood) * consequence).roundToInt().coerceIn(0, 100)

        // Rules that set a minimum.
        val isAboveBed = body.placement != Placement.Floor && !ignoresBeds && others.any { bed ->
            (bed.archetype == ObjectArchetype.Bed || bed.archetype == ObjectArchetype.Crib) &&
                SpatialIntersectionEngine.footprintsOverlap(body.footprint, bed.footprint) && body.baseHeight >= bed.topHeight - 0.05
        }
        val floorRule = when {
            isAboveBed -> FloorRule.AboveBed
            body.archetype == ObjectArchetype.WaterHeater && !body.isAnchored -> FloorRule.WaterHeater
            context.building.roomUse == RoomUse.ChildRoom && !body.isAnchored && body.height >= 0.69 && body.archetype in childRoomHazards -> FloorRule.ChildRoomFurniture
            else -> null
        }
        if (floorRule != null) {
            score = max(score, if (body.isAnchored && floorRule == FloorRule.AboveBed) 50 else floorRule.minimumScore)
        }

        return HazardAssessment(
            likelihood, consequence, score, HazardBand.of(score), verdict(body, outcome, target, latched),
            factors, adjustments, floorRule, target, blocksExit,
        )
    }

    fun verdict(body: QuakeBody, outcome: EnsembleOutcome, target: StrikeTarget?, latched: Boolean): HazardVerdict {
        if (!body.isSimulated) return HazardVerdict(HazardVerdict.Kind.BuiltIn)
        if (body.isAnchored && body.placement != Placement.WallMounted) return HazardVerdict(HazardVerdict.Kind.HeldByAnchors)

        val modes = listOf(
            Triple(outcome.probabilityTopple, HazardVerdict(HazardVerdict.Kind.Topples, target), HazardVerdict(HazardVerdict.Kind.MayTopple, target)),
            Triple(outcome.probabilityFallOff, HazardVerdict(HazardVerdict.Kind.FallsOff), HazardVerdict(HazardVerdict.Kind.MayFallOff)),
            Triple(outcome.probabilityMountFailure, HazardVerdict(HazardVerdict.Kind.ComesOffWall), HazardVerdict(HazardVerdict.Kind.MayComeOffWall)),
        )
        val worst = modes.maxBy { it.first }
        if (worst.first >= 0.15) return if (worst.first >= 0.5) worst.second else worst.third
        val kind = when {
            body.archetype.traits.holdsContents && body.placement == Placement.WallMounted && !latched && outcome.probabilitySpill >= 0.5 -> HazardVerdict.Kind.SpillsContents
            outcome.probabilityWalk >= 0.5 -> HazardVerdict.Kind.Walks
            outcome.fraction(outcome.rocked) >= 0.5 -> HazardVerdict.Kind.Rocks
            outcome.fraction(outcome.slid) >= 0.5 -> HazardVerdict.Kind.Slides
            else -> HazardVerdict.Kind.StaysPut
        }
        return HazardVerdict(kind)
    }

    private fun secondaryDetail(hazard: SecondaryHazard): String = when (hazard) {
        SecondaryHazard.None -> tr(R.string.nothing_else_to_worry_about)
        SecondaryHazard.Gas -> tr(R.string.it_may_be_connected_to_gas_a_broken_gas_line_can)
        SecondaryHazard.Water -> tr(R.string.its_connected_to_water_and_can_flood_the_room)
        SecondaryHazard.Electrical -> tr(R.string.its_plugged_in_and_can_damage_wiring_as_it_falls)
    }
}
