package com.safezonear.features.home

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.ChangeHistory
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Checklist
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.rounded.QuestionMark
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.SportsHandball
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.AppState
import com.safezonear.app.AppTab
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Router
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.Settings as AppSettings
import com.safezonear.services.ArSupport
import com.safezonear.services.Format
import com.safezonear.services.ProAccessPolicy
import com.safezonear.services.ProRoomSlots
import com.safezonear.services.QuakeLabAccess
import com.safezonear.simulation.DemoRoom
import com.safezonear.tr
import com.safezonear.ui.ActionTile
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.Card
import com.safezonear.ui.CircleButton
import com.safezonear.ui.DashboardCard
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Metrics
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.ProgressRing
import com.safezonear.ui.RoomTile
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.SeismographLine
import com.safezonear.ui.Symbols
import com.safezonear.ui.TileRow
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.isTextLarge
import com.safezonear.ui.pressable
import com.safezonear.ui.reveal
import com.safezonear.ui.semibold
import kotlinx.coroutines.flow.firstOrNull

@Composable
fun HomeScreen() {
    val router = LocalRouter.current
    val spaces = Services.rooms.spaces
    val hasAnsweredQuestions = spaces.any { it.unansweredQuestionCount == 0 }
    val hasPracticed = AppSettings.lastDrillDate != null
    var isChoosingDemo by rememberSaveable { mutableStateOf(false) }

    Screen(
        title = tr(R.string.app_name), subtitle = tr(R.string.be_ready_before_it_shakes), hasDock = true,
        leading = { CircleButton(Icons.Rounded.QuestionMark, tr(R.string.how_to_use), { router.push(Route.HowToUse) }) },
        actions = { CircleButton(Icons.Rounded.Settings, tr(R.string.settings), { router.push(Route.Settings) }) },
    ) {
        EarthquakeHeroCard(Modifier.reveal(0)) { AppState.openEarthquakeMode() }

        AnimatedVisibility(!AppSettings.hideGettingStarted && !(hasAnsweredQuestions && hasPracticed), exit = fadeOut() + shrinkVertically()) {
            GettingStartedCard(spaces.firstOrNull { it.unansweredQuestionCount > 0 } ?: spaces.firstOrNull(), hasAnsweredQuestions, hasPracticed, router)
        }

        TileRow(Modifier.reveal(2)) { tile ->
            if (ArSupport.canScanRooms) ActionTile(tr(R.string.scan_room), tr(R.string.walk_around_with_your_camera), Icons.Rounded.CenterFocusStrong, tile, colors.brand, router::startScan)
            else ActionTile(tr(R.string.draw_room), tr(R.string.just_tap_and_drag_about_2_minutes), Icons.Rounded.DesignServices, tile, colors.brand, router::startScan)
            ActionTile(tr(R.string.shake_test), tr(R.string.watch_a_demo_room_shake), Symbols.earthquake, tile, colors.red) { isChoosingDemo = true }
        }

        if (spaces.isNotEmpty()) RoomsSection(spaces, router)
        PrepareSection(spaces, router)

        SectionTitle(tr(R.string.learn))
        DashboardCard(tr(R.string.life_triangle_or_drop_cover_hold_on), tr(R.string.what_to_do_during_shaking_and_why), Icons.Rounded.ChangeHistory, colors.blue) { router.push(Route.LifeTriangleGuide) }
        DashboardCard(tr(R.string.how_to_use_safezone_ar), tr(R.string.a_step_by_step_guide), Symbols.books, colors.teal) { router.push(Route.HowToUse) }
    }

    if (isChoosingDemo) DemoPicker(onDismiss = { isChoosingDemo = false }) { demo ->
        isChoosingDemo = false
        router.present(Cover.QuakeLab(demo = demo))
    }
}

@Composable
private fun RoomsSection(spaces: List<ScannedSpace>, router: Router) {
    SectionTitle(tr(R.string.my_rooms), Modifier.reveal(3), actionTitle = tr(R.string.see_all)) { router.selectedTab = AppTab.Rooms }
    val state = rememberLazyListState()
    LazyRow(
        // Runs edge to edge, past the screen's margins.
        Modifier.reveal(4).layout { measurable, constraints ->
            val extra = Metrics.screenPadding.roundToPx() * 2
            val placeable = measurable.measure(constraints.copy(minWidth = constraints.maxWidth + extra, maxWidth = constraints.maxWidth + extra))
            layout(constraints.maxWidth, placeable.height) { placeable.place(-extra / 2, 0) }
        },
        state, contentPadding = PaddingValues(horizontal = Metrics.screenPadding), horizontalArrangement = Arrangement.spacedBy(12.dp),
        flingBehavior = rememberSnapFlingBehavior(state),
    ) {
        items(spaces.take(6), key = { it.id }) { space -> RoomTile(space, Modifier.animateItem()) { router.push(Route.Results(space.id)) } }
    }

    if (hasRoomWaitingForPro(spaces)) {
        DashboardCard(
            tr(R.string.test_your_other_rooms),
            Services.pro.featuredTrialDuration?.let { tr(R.string.try_safezone_pro_free_for, it) } ?: tr(R.string.safezone_pro_brings_the_earthquake_simulator_to),
            Symbols.earthquake, colors.brand,
        ) { router.present(Cover.Paywall()) }
    }
}

/** True once the free room is used and another room needs Pro: the moment Pro has something concrete to offer. */
private fun hasRoomWaitingForPro(spaces: List<ScannedSpace>): Boolean = !Services.pro.isPro && spaces.any {
    ProAccessPolicy.access(it.id, false, ProRoomSlots.freeRoomId, ProRoomSlots.earnedRoomId, AppSettings.drillCount, Services.rooms.doneFixCount) == QuakeLabAccess.NeedsPro
}

@Composable
private fun PrepareSection(spaces: List<ScannedSpace>, router: Router) {
    SectionTitle(tr(R.string.be_prepared), Modifier.reveal(5))
    val lastDrill = AppSettings.lastDrillDate
    DashboardCard(
        tr(R.string.practice), if (lastDrill == null) tr(R.string.drop_cover_hold_on_drill_never_practiced) else tr(R.string.last_practiced, Format.relativeDay(lastDrill)),
        Icons.Rounded.SportsHandball, colors.brand, Modifier.reveal(6),
    ) { router.push(Route.Practice) }

    val fixes = spaces.flatMap { it.fixItTasks }
    if (fixes.isNotEmpty()) {
        val done = fixes.count { it.isDone }
        DashboardCard(tr(R.string.fix_it_plan), tr(R.string.of_fixes_done, done, fixes.size), Icons.Rounded.Handyman, colors.orange, progress = done.toFloat() / fixes.size) { router.push(Route.FixItPlan) }
    }
    val checklist = Services.checklist
    DashboardCard(
        tr(R.string.prepare_home), tr(R.string.of_steps_done, checklist.doneCount, checklist.total),
        Icons.Rounded.Checklist, colors.indigo, Modifier.reveal(7), checklist.doneCount.toFloat() / checklist.total,
    ) { router.push(Route.Checklist) }
    DashboardCard(tr(R.string.emergency_plan), Services.plan.summary, Icons.Rounded.Groups, colors.emerald) { router.push(Route.EmergencyPlan) }
}

/** The biggest thing on the screen: what to do if the ground is shaking right now. */
@Composable
private fun EarthquakeHeroCard(modifier: Modifier = Modifier, onClick: () -> Unit) {
    val pulse by rememberInfiniteTransition(label = "breathe").animateFloat(1f, if (LocalReduceMotion.current) 1f else 1.09f, infiniteRepeatable(tween(1400), RepeatMode.Reverse), label = "scale")
    val glass = Color.White.copy(alpha = 0.18f)
    Box(
        modifier.fillMaxWidth().padding(top = 4.dp).pressable(label = tr(R.string.opens_drop_cover_hold_on_guidance), onClick = onClick)
            .clip(RoundedCornerShape(30.dp)).background(Brush.linearGradient(listOf(Color(0xFFE03D29), Color(0xFF9E1417)))),
    ) {
        Box(Modifier.matchParentSize(), Alignment.Center) { SeismographLine(Modifier.fillMaxWidth().height(70.dp).offset(y = (-6).dp), Color.White.copy(alpha = 0.22f), 2.5.dp) }
        Column(Modifier.fillMaxWidth().heightIn(min = 196.dp).padding(20.dp), verticalArrangement = Arrangement.SpaceBetween) {
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                Box(Modifier.size(48.dp).background(glass, CircleShape), Alignment.Center) {
                    Icon(Icons.Rounded.Warning, null, Modifier.size(27.dp).graphicsLayer { scaleX = pulse; scaleY = pulse }, Color.White)
                }
                Text(tr(R.string.works_offline), Modifier.background(glass, CircleShape).padding(horizontal = 10.dp, vertical = 5.dp), Color.White, style = Type.caption.semibold)
            }
            Spacer(Modifier.height(18.dp))
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(tr(R.string.earthquake_now), color = Color.White, style = Type.title)
                    Text(tr(R.string.drop_cover_hold_on_guidance_in_one_tap), color = Color.White.copy(alpha = 0.9f), style = Type.subheadline)
                }
                Box(Modifier.size(44.dp).background(Color.White, CircleShape), Alignment.Center) { Icon(Symbols.openArrow, null, Modifier.size(22.dp), Color(0xFFB31F1A)) }
            }
        }
    }
}

/** The three things that make the app useful, until they're done or hidden. */
@Composable
private fun GettingStartedCard(roomToVerify: ScannedSpace?, hasAnsweredQuestions: Boolean, hasPracticed: Boolean, router: Router) = Card(spacing = 14.dp) {
    val done = listOf(roomToVerify != null, hasAnsweredQuestions, hasPracticed).count { it }
    // Large text gets the card's full width instead of the space between the ring and the button.
    val text = @Composable { modifier: Modifier ->
        Column(modifier, verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(tr(R.string.getting_started), Modifier.semantics { heading() }, style = Type.headline)
            Text(tr(R.string.three_steps_to_be_ready_tap_a_step_to_begin), style = Type.footnote, color = colors.secondary)
        }
    }
    if (isTextLarge) text(Modifier)
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        ProgressRing(done / 3f, Modifier.size(44.dp).clearAndSetSemantics {}) { AutoSizeText("${Format.integer(done)}/${Format.integer(3)}", Type.caption.bold.copy(color = colors.text), Modifier.padding(horizontal = 8.dp)) }
        if (isTextLarge) Spacer(Modifier.weight(1f)) else text(Modifier.weight(1f))
        PillButton(tr(R.string.hide), { AppSettings.hideGettingStarted = true }, kind = PillKind.Tonal, compact = true)
    }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        GettingStartedStep(1, if (ArSupport.canScanRooms) tr(R.string.scan_a_room) else tr(R.string.draw_a_room), roomToVerify != null, router::startScan)
        GettingStartedStep(2, tr(R.string.answer_the_safety_questions), hasAnsweredQuestions) { if (roomToVerify != null) router.push(Route.Verify(roomToVerify.id)) else router.startScan() }
        GettingStartedStep(3, tr(R.string.practice_drop_cover_hold_on), hasPracticed) { router.push(Route.Practice) }
    }
}

@Composable
private fun GettingStartedStep(number: Int, title: String, isDone: Boolean, onClick: () -> Unit) {
    val status = if (isDone) tr(R.string.done) else tr(R.string.not_done)
    Row(
        Modifier.fillMaxWidth().pressable(onClick = onClick).background(colors.muted.copy(alpha = if (isDone) 0.5f else 1f), RoundedCornerShape(16.dp))
            .padding(horizontal = 12.dp, vertical = 10.dp).semantics { stateDescription = status },
        horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(30.dp).background(if (isDone) colors.ink else colors.card, CircleShape).border(1.dp, if (isDone) Color.Transparent else colors.hairline, CircleShape).clearAndSetSemantics {}, Alignment.Center) {
            if (isDone) Icon(Icons.Rounded.Check, null, Modifier.size(17.dp), colors.onInk) else Text(Format.integer(number), style = Type.subheadline.bold, color = colors.secondary)
        }
        Text(title, Modifier.weight(1f), style = Type.subheadline.semibold, color = if (isDone) colors.secondary else colors.text, textDecoration = if (isDone) TextDecoration.LineThrough else null)
        if (!isDone) Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(16.dp), colors.tertiary)
    }
}

/** Offers the two built-in rooms, so the simulator can be tried before adding one. */
@Composable
fun DemoPicker(onDismiss: () -> Unit, onPick: (DemoRoom) -> Unit) = BottomSheet(onDismiss) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(tr(R.string.try_the_earthquake_simulator), Modifier.semantics { heading() }, style = Type.title3)
        Text(
            if (ArSupport.canScanRooms) tr(R.string.shake_a_demo_room_no_scan_needed_scan_your_own_r) else tr(R.string.shake_a_demo_room_no_scan_needed_draw_your_own_r),
            style = Type.subheadline, color = colors.secondary,
        )
    }
    TileRow { tile ->
        ActionTile(DemoRoom.Bedroom.title, DemoRoom.Bedroom.subtitle, Symbols.of(com.safezonear.simulation.RoomUse.Bedroom), tile, colors.brand) { onPick(DemoRoom.Bedroom) }
        ActionTile(DemoRoom.LivingRoom.title, DemoRoom.LivingRoom.subtitle, Symbols.of(com.safezonear.simulation.RoomUse.LivingRoom), tile, colors.brand) { onPick(DemoRoom.LivingRoom) }
    }
}
