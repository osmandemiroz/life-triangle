package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.tr
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * Practical ways to make an object safer, from FEMA E-74, FEMA P-530, and AFAD's advice. Each fix
 * states what it changes physically, so the simulator can re-run the object with the fix applied and
 * report an honest "after this fix" result.
 */
@Serializable
enum class FixKind(val minutes: Int, val cost: CostTier, val difficulty: Difficulty) {
    @SerialName("anchorToWall") AnchorToWall(30, CostTier.Low, Difficulty.BasicTools),
    @SerialName("antiTipKit") AntiTipKit(20, CostTier.Low, Difficulty.BasicTools),
    @SerialName("heavyItemsLow") HeavyItemsLow(20, CostTier.Free, Difficulty.Easy),
    @SerialName("cabinetLatches") CabinetLatches(30, CostTier.Low, Difficulty.BasicTools),
    @SerialName("glassFilm") GlassFilm(40, CostTier.Medium, Difficulty.BasicTools),
    @SerialName("tvStraps") TvStraps(15, CostTier.Low, Difficulty.BasicTools),
    @SerialName("studMount") StudMount(30, CostTier.Low, Difficulty.BasicTools),
    @SerialName("applianceStraps") ApplianceStraps(30, CostTier.Medium, Difficulty.BasicTools),
    @SerialName("rangeAntiTip") RangeAntiTip(30, CostTier.Medium, Difficulty.BasicTools),
    @SerialName("waterHeaterStraps") WaterHeaterStraps(60, CostTier.Professional, Difficulty.Professional),
    @SerialName("quakePutty") QuakePutty(5, CostTier.Low, Difficulty.Easy),
    @SerialName("nonSlipPads") NonSlipPads(10, CostTier.Low, Difficulty.Easy),
    @SerialName("lockCastors") LockCastors(5, CostTier.Free, Difficulty.Easy),
    @SerialName("moveAwayFromBed") MoveAwayFromBed(20, CostTier.Free, Difficulty.Easy),
    @SerialName("clearTheExit") ClearTheExit(15, CostTier.Free, Difficulty.Easy);

    enum class CostTier {
        Free, Low, Medium, Professional;

        val displayName: String
            get() = when (this) {
                Free -> tr(R.string.free)
                Low -> tr(R.string.low_cost)
                Medium -> tr(R.string.medium_cost)
                Professional -> tr(R.string.pro_install)
            }
    }

    enum class Difficulty {
        Easy, BasicTools, Professional;

        val displayName: String
            get() = when (this) {
                Easy -> tr(R.string.no_tools)
                BasicTools -> tr(R.string.basic_tools)
                Professional -> tr(R.string.professional)
            }
    }

    val title: String
        get() = when (this) {
            AnchorToWall -> tr(R.string.anchor_it_to_the_wall)
            AntiTipKit -> tr(R.string.fit_an_anti_tip_kit)
            HeavyItemsLow -> tr(R.string.put_heavy_things_on_the_bottom_shelves)
            CabinetLatches -> tr(R.string.add_latches_that_stay_shut)
            GlassFilm -> tr(R.string.put_safety_film_on_the_glass)
            TvStraps -> tr(R.string.strap_the_tv_down)
            StudMount -> tr(R.string.check_the_wall_mount_is_fixed_into_the_wall)
            ApplianceStraps -> tr(R.string.strap_the_appliance_to_the_wall)
            RangeAntiTip -> tr(R.string.fit_the_stoves_anti_tip_bracket)
            WaterHeaterStraps -> tr(R.string.strap_the_water_heater)
            QuakePutty -> tr(R.string.use_earthquake_putty_underneath)
            NonSlipPads -> tr(R.string.put_non_slip_pads_under_the_feet)
            LockCastors -> tr(R.string.lock_the_wheels)
            MoveAwayFromBed -> tr(R.string.move_it_away_from_the_bed)
            ClearTheExit -> tr(R.string.keep_it_clear_of_the_door)
        }

    val instructions: String
        get() = when (this) {
            AnchorToWall -> tr(R.string.fix_two_l_brackets_or_furniture_straps_near_the)
            AntiTipKit -> tr(R.string.most_chests_of_drawers_come_with_an_anti_tip_str)
            HeavyItemsLow -> tr(R.string.move_books_files_and_anything_heavy_to_the_lowes)
            CabinetLatches -> tr(R.string.ordinary_magnetic_catches_pop_open_in_shaking_fi)
            GlassFilm -> tr(R.string.clear_safety_film_holds_broken_glass_together_ap)
            TvStraps -> tr(R.string.thread_two_tv_safety_straps_through_the_mounting)
            StudMount -> tr(R.string.the_mounts_screws_should_go_into_a_stud_brick_or)
            ApplianceStraps -> tr(R.string.fix_an_appliance_strap_kit_around_the_upper_part)
            RangeAntiTip -> tr(R.string.freestanding_stoves_ship_with_an_anti_tip_bracke)
            WaterHeaterStraps -> tr(R.string.wrap_two_heavy_gauge_metal_straps_around_the_tan)
            QuakePutty -> tr(R.string.a_pea_sized_ball_of_museum_putty_or_quake_gel_un)
            NonSlipPads -> tr(R.string.rubber_or_silicone_pads_under_the_feet_stop_it_w)
            LockCastors -> tr(R.string.lock_the_wheels_or_replace_them_with_fixed_feet)
            MoveAwayFromBed -> tr(R.string.move_it_so_that_if_it_falls_it_cant_reach_the_be)
            ClearTheExit -> tr(R.string.move_it_so_that_if_it_falls_it_cant_block_the_do)
        }

    /** Hardware to buy, as shopping-list lines. */
    val hardware: List<String>
        get() = when (this) {
            AnchorToWall -> listOf(tr(R.string.t_2_steel_l_brackets_or_furniture_straps), tr(R.string.screws_or_wall_plugs_rated_for_your_wall))
            AntiTipKit -> listOf(tr(R.string.furniture_anti_tip_strap_kit))
            CabinetLatches -> listOf(tr(R.string.positive_locking_cabinet_latches))
            GlassFilm -> listOf(tr(R.string.clear_safety_window_film))
            TvStraps -> listOf(tr(R.string.tv_anti_tip_safety_straps_pair))
            StudMount -> listOf(tr(R.string.screws_or_anchors_rated_for_your_wall))
            ApplianceStraps -> listOf(tr(R.string.appliance_strap_kit))
            RangeAntiTip -> listOf(tr(R.string.stove_anti_tip_bracket))
            WaterHeaterStraps -> listOf(tr(R.string.water_heater_strap_kit), tr(R.string.flexible_water_connectors))
            QuakePutty -> listOf(tr(R.string.museum_putty_or_quake_gel))
            NonSlipPads -> listOf(tr(R.string.non_slip_furniture_pads))
            LockCastors -> listOf(tr(R.string.castor_cups))
            HeavyItemsLow, MoveAwayFromBed, ClearTheExit -> emptyList()
        }

    val source: String
        get() = when (this) {
            WaterHeaterStraps -> tr(R.string.fema_e_74_fema_p_530_plumbing_codes)
            RangeAntiTip -> tr(R.string.fema_p_530_stove_makers_instructions)
            AntiTipKit -> tr(R.string.fema_p_530_afad)
            else -> tr(R.string.fema_e_74_fema_p_530_afad)
        }

    companion object {
        /** Fixes that fasten the object to the building, which the simulator treats as anchored. */
        val anchoringFixes = setOf(AnchorToWall, AntiTipKit, TvStraps, StudMount, ApplianceStraps, RangeAntiTip, WaterHeaterStraps)
    }
}

object FixCatalog {
    /** The fixes that apply to a body in its situation, most effective first, including any already done. */
    fun fixes(body: QuakeBody, assessment: HazardAssessment): List<FixKind> {
        if (!body.isSimulated) return emptyList()
        // A fix only belongs on the list if there's something for it to fix.
        if (assessment.band == HazardBand.Low && body.appliedFixes.isEmpty() && assessment.floorRule == null) return emptyList()

        return buildList {
            when (body.archetype) {
                ObjectArchetype.Bookcase, ObjectArchetype.LightShelf -> addAll(listOf(FixKind.AnchorToWall, FixKind.HeavyItemsLow))
                ObjectArchetype.DisplayCabinet -> addAll(listOf(FixKind.AnchorToWall, FixKind.CabinetLatches, FixKind.GlassFilm, FixKind.HeavyItemsLow))
                ObjectArchetype.Wardrobe -> add(FixKind.AnchorToWall)
                ObjectArchetype.Dresser -> add(FixKind.AntiTipKit)
                ObjectArchetype.Cabinet -> addAll(listOf(FixKind.AnchorToWall, FixKind.CabinetLatches, FixKind.HeavyItemsLow))
                ObjectArchetype.TvStand -> addAll(listOf(FixKind.AnchorToWall, FixKind.NonSlipPads))
                ObjectArchetype.WallCabinet -> add(FixKind.CabinetLatches)
                ObjectArchetype.Refrigerator -> add(FixKind.ApplianceStraps)
                ObjectArchetype.Washer -> addAll(listOf(FixKind.ApplianceStraps, FixKind.NonSlipPads))
                ObjectArchetype.Range -> add(FixKind.RangeAntiTip)
                ObjectArchetype.WaterHeater -> add(FixKind.WaterHeaterStraps)
                ObjectArchetype.Piano -> addAll(listOf(FixKind.LockCastors, FixKind.AnchorToWall))
                ObjectArchetype.Television -> add(FixKind.TvStraps)
                ObjectArchetype.WallTelevision -> add(FixKind.StudMount)
                ObjectArchetype.OfficeChair -> add(FixKind.LockCastors)
                ObjectArchetype.UnknownObject ->
                    if (body.hostId != null || body.placement == Placement.Raised) add(if (body.mass.kg <= 5) FixKind.QuakePutty else FixKind.AnchorToWall)
                    else if (body.slenderness > 2) add(FixKind.AnchorToWall)
                else -> Unit
            }
            if (assessment.strikesSleepingArea || assessment.floorRule == FloorRule.AboveBed) add(FixKind.MoveAwayFromBed)
            if (assessment.blocksExit) add(FixKind.ClearTheExit)
        }
    }
}
