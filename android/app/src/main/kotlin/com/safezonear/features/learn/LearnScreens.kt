package com.safezonear.features.learn

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.Apps
import androidx.compose.material.icons.rounded.Bed
import androidx.compose.material.icons.rounded.ChangeHistory
import androidx.compose.material.icons.rounded.CollectionsBookmark
import androidx.compose.material.icons.rounded.Dangerous
import androidx.compose.material.icons.rounded.Dashboard
import androidx.compose.material.icons.rounded.FormatListNumbered
import androidx.compose.material.icons.rounded.Functions
import androidx.compose.material.icons.rounded.GppGood
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Light
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.Sick
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.features.review.Disclosure
import com.safezonear.model.SafetyTier
import com.safezonear.services.ArSupport
import com.safezonear.simulation.DemoRoom
import com.safezonear.tr
import com.safezonear.ui.ActionTile
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.Card
import com.safezonear.ui.DashboardCard
import com.safezonear.ui.IconBulletRow
import com.safezonear.ui.Motion
import com.safezonear.ui.NumberedStepRow
import com.safezonear.ui.PictogramRow
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.ProtectiveAction
import com.safezonear.ui.ProtectiveActionPictogram
import com.safezonear.ui.SafetyCard
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.SeismographLine
import com.safezonear.ui.Symbols
import com.safezonear.ui.TagChip
import com.safezonear.ui.TileRow
import com.safezonear.ui.Type
import com.safezonear.ui.ZoneBadge
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.reveal
import com.safezonear.ui.semibold

/** The Learn tab: try the simulator, then read why. */
@Composable
fun LearnScreen() {
    val router = LocalRouter.current
    Screen(tr(R.string.learn), subtitle = tr(R.string.know_what_to_do_and_why), hasDock = true) {
        Card(Modifier.reveal(0).semantics(mergeDescendants = true) {}, padding = 20.dp, spacing = 10.dp) {
            TagChip(tr(R.string.earthquake_simulator), colors.brand)
            Text(tr(R.string.see_what_falls_before_it_happens), style = Type.title2)
            Text(tr(R.string.shake_a_room_in_3d_at_the_strength_you_choose_ev), style = Type.subheadline, color = colors.secondary)
            SeismographLine(Modifier.fillMaxWidth().padding(top = 4.dp).height(46.dp), colors.brand, 2.dp)
        }
        TileRow(Modifier.reveal(1)) { tile ->
            DemoRoom.entries.forEach { demo ->
                ActionTile(demo.title, demo.subtitle, demo.icon, tile, colors.brand) { router.present(Cover.QuakeLab(demo = demo)) }
            }
        }
        SectionTitle(tr(R.string.guides), Modifier.reveal(2))
        DashboardCard(tr(R.string.life_triangle_or_drop_cover_hold_on), tr(R.string.what_to_do_during_shaking_and_why), Icons.Rounded.ChangeHistory, colors.blue, Modifier.reveal(3)) { router.push(Route.LifeTriangleGuide) }
        DashboardCard(tr(R.string.how_to_use_safezone_ar), tr(R.string.a_step_by_step_guide), Icons.AutoMirrored.Rounded.MenuBook, colors.teal, Modifier.reveal(4)) { router.push(Route.HowToUse) }
        DashboardCard(tr(R.string.how_the_simulation_works), tr(R.string.the_physics_behind_the_earthquake_test), Icons.Rounded.Functions, colors.indigo, Modifier.reveal(5)) { router.push(Route.QuakeMethod) }
        DashboardCard(tr(R.string.sources), tr(R.string.afad_fema_the_red_cross_and_the_earthquake_count), Icons.Rounded.CollectionsBookmark, colors.brandText, Modifier.reveal(6)) { router.push(Route.Sources) }
        DashboardCard(tr(R.string.privacy), tr(R.string.your_rooms_stay_on_your_phone), Icons.Rounded.Lock, colors.emerald, Modifier.reveal(7)) { router.push(Route.Privacy) }
    }
}

val DemoRoom.icon: ImageVector
    get() = when (this) {
        DemoRoom.Bedroom -> Icons.Rounded.Bed
        DemoRoom.LivingRoom -> Icons.Rounded.Weekend
    }

@Composable
fun HowToUseScreen() {
    val router = LocalRouter.current
    Screen(tr(R.string.how_to_use), spacing = 18.dp) {
        Text(tr(R.string.safezone_ar_helps_you_find_the_safer_places_to_t), style = Type.body, color = colors.secondary)
        SafetyCard(tr(R.string.step_by_step), Icons.Rounded.FormatListNumbered) {
            Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
                NumberedStepRow(1, tr(R.string.scan_a_room), if (ArSupport.canScanRooms) tr(R.string.tap_scan_a_room_on_the_home_screen_point_the_cam) else tr(R.string.tap_draw_a_room_on_the_home_screen_set_the_rooms))
                NumberedStepRow(2, tr(R.string.check_what_was_found), tr(R.string.make_sure_tables_cabinets_and_tvs_were_recognize))
                NumberedStepRow(3, tr(R.string.answer_a_few_questions), tr(R.string.tell_the_app_whether_tables_are_sturdy_and_wheth))
                NumberedStepRow(4, tr(R.string.read_your_safety_map), tr(R.string.numbered_green_areas_are_where_to_take_cover_red))
                NumberedStepRow(5, tr(R.string.practice_and_prepare), tr(R.string.run_the_drill_with_your_family_and_work_through))
            }
        }
        SafetyCard(tr(R.string.what_the_colors_mean), Icons.Rounded.Palette) {
            listOf(SafetyTier.Recommended, SafetyTier.Potential, SafetyTier.Avoid).forEach { tier ->
                Column(Modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    ZoneBadge(tier)
                    Text(tier.legendText, style = Type.subheadline, color = colors.secondary)
                }
            }
        }
        SafetyCard(tr(R.string.in_an_earthquake), Icons.Rounded.Warning) {
            IconBulletRow(Icons.Rounded.TouchApp, tr(R.string.tap_earthquake_now_on_the_home_screen), tr(R.string.it_works_offline_and_doesnt_need_a_scan), colors.red)
            IconBulletRow(Icons.Rounded.Apps, tr(R.string.or_press_and_hold_the_app_icon), tr(R.string.choose_earthquake_mode_to_skip_the_home_screen), colors.red)
            IconBulletRow(Icons.Rounded.Dashboard, tr(R.string.or_use_quick_settings), tr(R.string.swipe_down_edit_your_tiles_and_add_earthquake_mo), colors.red)
        }
        SectionTitle(tr(R.string.questions))
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Question(tr(R.string.my_phone_cant_scan_rooms), tr(R.string.room_scanning_needs_a_phone_that_supports_google))
            Question(tr(R.string.why_wasnt_a_protection_spot_found), tr(R.string.a_spot_is_only_recommended_when_its_clear_of_win))
            Question(tr(R.string.the_ar_view_isnt_showing_anything), tr(R.string.stand_in_the_room_you_scanned_turn_on_the_lights))
            Question(tr(R.string.does_a_green_spot_mean_ill_be_safe), tr(R.string.no_app_can_promise_that_green_spots_avoid_visibl))
            Question(tr(R.string.is_my_data_uploaded), tr(R.string.no_scans_and_answers_stay_on_this_phone_theres_n))
        }
        PillButton(tr(R.string.life_triangle_or_drop_cover_hold_on), { router.push(Route.LifeTriangleGuide) }, kind = PillKind.Secondary, icon = Icons.Rounded.ChangeHistory)
    }
}

@Composable
private fun Question(question: String, answer: String) {
    var isOpen by rememberSaveable { mutableStateOf(false) }
    Card(Modifier.animateContentSize(Motion.lively()), shape = RoundedCornerShape(22.dp), padding = 14.dp, spacing = 6.dp) {
        Disclosure(question, isOpen, { isOpen = !isOpen })
        if (isOpen) Text(answer, style = Type.subheadline, color = colors.secondary)
    }
}

@Composable
fun LifeTriangleGuideScreen() {
    val router = LocalRouter.current
    Screen(tr(R.string.life_triangle), subtitle = tr(R.string.or_drop_cover_hold_on), spacing = 18.dp) {
        Text(tr(R.string.you_may_have_heard_that_during_an_earthquake_you), style = Type.body, color = colors.secondary)
        ShortAnswer()
        SafetyCard(tr(R.string.what_is_the_life_triangle), Icons.Rounded.ChangeHistory) {
            Text(tr(R.string.the_idea_is_that_if_a_building_collapses_the_cei), style = Type.subheadline, color = colors.secondary)
        }
        SafetyCard(tr(R.string.why_it_isnt_recommended), Icons.Rounded.Dangerous) {
            IconBulletRow(Icons.AutoMirrored.Rounded.Help, tr(R.string.no_one_can_predict_where_empty_spaces_will_form), tr(R.string.whether_a_space_survives_depends_on_how_a_buildi), colors.amber)
            IconBulletRow(Icons.Rounded.Sick, tr(R.string.moving_during_shaking_causes_injuries), tr(R.string.strong_shaking_can_throw_you_to_the_ground_cross), colors.amber)
            IconBulletRow(Icons.Rounded.Light, tr(R.string.falling_objects_are_a_major_danger), tr(R.string.many_earthquake_injuries_are_caused_by_falling_o), colors.amber)
            IconBulletRow(Symbols.table, tr(R.string.a_sturdy_table_adds_protection), tr(R.string.getting_under_it_shields_you_from_falling_object), colors.amber)
        }
        SafetyCard(tr(R.string.what_to_do_wherever_you_are), Icons.Rounded.Place) {
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                PictogramRow(ProtectiveAction.HoldOn, tr(R.string.indoors_near_a_sturdy_table), tr(R.string.get_under_it_hold_on_to_a_leg_and_cover_your_hea))
                PictogramRow(ProtectiveAction.CoverByInteriorWall, tr(R.string.indoors_with_no_table_nearby), tr(R.string.drop_next_to_an_interior_wall_away_from_windows))
                PictogramRow(ProtectiveAction.StayInBed, tr(R.string.in_bed), tr(R.string.stay_there_turn_face_down_and_cover_your_head_an))
                PictogramRow(ProtectiveAction.SitAndCover, tr(R.string.if_you_cant_get_down_to_the_floor), tr(R.string.sit_on_a_chair_or_bed_bend_forward_and_cover_you))
                PictogramRow(ProtectiveAction.CoverInWheelchair, tr(R.string.using_a_wheelchair_or_walker), tr(R.string.lock_your_wheels_with_a_walker_carefully_get_as))
                PictogramRow(ProtectiveAction.MoveToOpenArea, tr(R.string.outdoors), tr(R.string.move_away_from_buildings_trees_streetlights_and))
                PictogramRow(ProtectiveAction.PullOverAndStop, tr(R.string.driving), tr(R.string.pull_over_away_from_bridges_overpasses_and_power))
                PictogramRow(ProtectiveAction.MoveToHigherGround, tr(R.string.near_the_coast), tr(R.string.after_strong_shaking_stops_move_to_higher_ground))
            }
        }
        SafetyCard(tr(R.string.common_mistakes), Icons.Rounded.WarningAmber) {
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                PictogramRow(ProtectiveAction.RunningOutside, tr(R.string.running_outside_during_shaking), tr(R.string.falling_glass_and_debris_near_the_outside_of_bui))
                PictogramRow(ProtectiveAction.Doorway, tr(R.string.standing_in_a_doorway), tr(R.string.in_modern_homes_doorways_arent_stronger_than_oth))
                PictogramRow(ProtectiveAction.Elevator, tr(R.string.using_stairs_or_elevators), tr(R.string.wait_until_the_shaking_stops_never_use_an_elevat))
            }
        }
        SafetyCard(tr(R.string.how_safezone_ar_uses_this), Icons.Rounded.Home) {
            Text(tr(R.string.the_numbered_green_spots_on_your_safety_map_are), style = Type.subheadline)
            Text(tr(R.string.theyre_chosen_by_avoiding_hazards_the_camera_can), style = Type.subheadline, color = colors.secondary)
            Text(tr(R.string.knowing_your_spots_in_advance_means_you_dont_hav), style = Type.subheadline.semibold, color = colors.emerald)
        }
        Text(tr(R.string.illustrations_follow_the_official_drop_cover_and), style = Type.footnote, color = colors.secondary)
        PillButton(tr(R.string.safety_guidance_sources), { router.push(Route.Sources) }, kind = PillKind.Secondary, icon = Icons.Rounded.CollectionsBookmark)
    }
}

@Composable
private fun ShortAnswer() = Column(Modifier.fillMaxWidth().background(colors.emerald.copy(alpha = 0.12f), RoundedCornerShape(22.dp)).padding(18.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
    Row(Modifier.semantics(mergeDescendants = true) { heading() }, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Rounded.GppGood, null, Modifier.size(22.dp), colors.emerald)
        Text(tr(R.string.the_short_answer), style = Type.headline, color = colors.emerald)
    }
    Text(tr(R.string.drop_cover_and_hold_on_its_the_protective_action), style = Type.subheadline.semibold)
    // Equal-height tiles even when one description wraps to fewer lines.
    Row(Modifier.height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        listOf(
            Triple(ProtectiveAction.Drop, tr(R.string.drop), tr(R.string.get_down_on_your_hands_and_knees)),
            Triple(ProtectiveAction.Cover, tr(R.string.cover), tr(R.string.protect_your_head_and_neck)),
            Triple(ProtectiveAction.HoldOn, tr(R.string.hold_on), tr(R.string.hold_on_until_the_shaking_stops)),
        ).forEach { (action, title, detail) ->
            Column(
                Modifier.weight(1f).fillMaxHeight().background(colors.card, RoundedCornerShape(18.dp)).padding(start = 6.dp, end = 6.dp, top = 6.dp, bottom = 12.dp).semantics(mergeDescendants = true) {},
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                ProtectiveActionPictogram(action, Modifier.fillMaxWidth().clearAndSetSemantics {})
                AutoSizeText(title, Type.caption.bold)
                Text(detail, style = Type.caption2, color = colors.secondary, textAlign = TextAlign.Center)
            }
        }
    }
}
