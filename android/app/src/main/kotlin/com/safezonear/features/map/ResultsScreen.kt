package com.safezonear.features.map

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Checklist
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.GppGood
import androidx.compose.material.icons.rounded.GppMaybe
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Lightbulb
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.RemoveModerator
import androidx.compose.material.icons.rounded.SportsHandball
import androidx.compose.material.icons.rounded.ViewInAr
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.Settings
import com.safezonear.data.reassessed
import com.safezonear.data.removingHazard
import com.safezonear.data.removingPoint
import com.safezonear.features.learn.icon
import com.safezonear.features.pro.rememberQuakeLabGate
import com.safezonear.features.quake.HazardRow
import com.safezonear.features.quake.VerdictCard
import com.safezonear.features.review.MarkerKind
import com.safezonear.features.review.MarkerSheet
import com.safezonear.features.rooms.DeleteRoomDialog
import com.safezonear.features.rooms.RenameRoomSheet
import com.safezonear.model.HazardZone
import com.safezonear.model.ProtectionZone
import com.safezonear.model.ProtectionZoneType
import com.safezonear.model.SafetyTier
import com.safezonear.services.ArSupport
import com.safezonear.services.ProAccessPolicy
import com.safezonear.services.ProRoomSlots
import com.safezonear.services.QuakeLabAccess
import com.safezonear.services.ReviewMoment
import com.safezonear.services.ReviewPrompt
import com.safezonear.simulation.QuakeSummary
import com.safezonear.tr
import com.safezonear.trn
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.CircleButton
import com.safezonear.ui.DashboardCard
import com.safezonear.ui.DisclaimerCard
import com.safezonear.ui.FlowStepHeader
import com.safezonear.ui.HazardBadge
import com.safezonear.ui.IconBulletRow
import com.safezonear.ui.MenuAction
import com.safezonear.ui.MoreMenu
import com.safezonear.ui.PictogramRow
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.ProtectiveAction
import com.safezonear.ui.RoomThumbnail
import com.safezonear.ui.ScanFlowStep
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.SeismographLine
import com.safezonear.ui.Shapes
import com.safezonear.ui.Symbols
import com.safezonear.ui.TagChip
import com.safezonear.ui.ThinProgressBar
import com.safezonear.ui.TipCallout
import com.safezonear.ui.Type
import com.safezonear.ui.ZoneBadge
import com.safezonear.ui.ZoneNumberBadge
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.protectiveAction
import com.safezonear.ui.reveal
import com.safezonear.ui.semibold
import kotlinx.coroutines.flow.firstOrNull

/** A room's safety map: where to take cover, what to stay away from, and what to do about it. */
@Composable
fun ResultsScreen(spaceId: String) {
    val router = LocalRouter.current
    val store = Services.rooms
    val space = store.space(spaceId) ?: return
    val zones = space.protectionZones
    val hazards = space.sortedHazardZones
    val isInFlow = router.isInScanFlow(spaceId)
    val openQuakeLab = rememberQuakeLabGate { room -> router.present(Cover.QuakeLab(room)) }

    var filter by rememberSaveable { mutableStateOf(SafetyMapFilter.All) }
    var selection by remember { mutableStateOf<ZoneSelection?>(null) }
    var marker by rememberSaveable { mutableStateOf<MarkerKind?>(null) }
    var isRenaming by rememberSaveable { mutableStateOf(false) }
    var isDeleting by rememberSaveable { mutableStateOf(false) }

    LaunchedEffect(spaceId) {
        ReviewPrompt.countOnce(ReviewMoment.RoomAnalyzed, spaceId)
        // Rooms saved by an earlier version are checked again with the current rules once per visit.
        store.update(spaceId) { it.reassessed(touch = false) }
    }

    Screen(
        title = space.name, subtitle = tr(R.string.safety_map), spacing = 18.dp,
        actions = {
            MoreMenu(
                listOf(
                    MenuAction(tr(R.string.rename_room), Icons.Rounded.Edit) { isRenaming = true },
                    MenuAction(tr(R.string.review_scanned_objects), Icons.AutoMirrored.Rounded.FormatListBulleted) { router.push(Route.Review(spaceId)) },
                    if (space.isDrawnByHand || !ArSupport.canScanRooms) MenuAction(tr(R.string.draw_again), Icons.Rounded.DesignServices) { router.push(Route.DrawRoom) }
                    else MenuAction(tr(R.string.scan_again), Icons.Rounded.Refresh) { router.push(Route.ScanSetup) },
                    MenuAction(tr(R.string.delete_room), Icons.Rounded.Delete, isDestructive = true) { isDeleting = true },
                ),
            )
        },
    ) {
        if (isInFlow) FlowStepHeader(ScanFlowStep.Results) else if (space.hasCoverPhoto) RoomHeroHeader(space)

        VerdictCard(space, zones.firstOrNull(), Modifier.reveal(1)) { router.showVerify(spaceId) }

        val access = ProAccessPolicy.access(spaceId, Services.pro.isPro, ProRoomSlots.freeRoomId, ProRoomSlots.earnedRoomId, Settings.drillCount, store.doneFixCount)
        QuakeTestCard(space, access == QuakeLabAccess.NeedsPro, Modifier.reveal(2), { openQuakeLab(spaceId) }) { router.push(Route.FixItPlan) }

        Card(Modifier.reveal(3)) {
            ChipPicker(SafetyMapFilter.entries, filter, { filter = it }, segmented = true) { it.title }
            FloorPlan(
                remember(space) { FloorPlanContent.of(space) }, Modifier.fillMaxWidth().height(320.dp).background(colors.muted, Shapes.inner),
                filter, selection = selection, onSelect = { selection = it },
            )
            FloorPlanLegend()
            Text(tr(R.string.tap_a_colored_area_for_details), style = Type.caption, color = colors.secondary)
        }

        if (zones.isNotEmpty()) {
            SectionTitle(tr(R.string.where_to_take_cover))
            zones.forEachIndexed { index, zone -> ProtectionZoneRow(index + 1, zone) { selection = ZoneSelection(zone.id, isHazard = false) } }
        }
        if (hazards.isNotEmpty()) {
            SectionTitle(tr(R.string.stay_away_from))
            hazards.forEach { hazard -> HazardRow(hazard) { selection = ZoneSelection(hazard.id, isHazard = true) } }
        }

        MarkersSection(space)
        SectionTitle(tr(R.string.improve_this_map))
        ImproveCards(space, { router.showVerify(spaceId) }, { marker = it }) { router.push(Route.Checklist) }

        if (ArSupport.canScanRooms && space.sortedWalls.isNotEmpty()) {
            PillButton(tr(R.string.see_it_in_your_room_ar), { router.present(Cover.ArSafety(spaceId)) }, kind = PillKind.Secondary, icon = Icons.Rounded.ViewInAr)
            Text(tr(R.string.stand_in_this_room_and_point_at_two_of_its_corne), style = Type.footnote, color = colors.secondary)
        }

        DisclaimerCard()
        if (isInFlow) PillButton(tr(R.string.done), router::popToRoot)
    }

    selection?.let { chosen -> ExplanationSheet(space, chosen) { selection = null } }
    marker?.let { kind -> MarkerSheet(space, kind) { marker = null } }
    if (isRenaming) RenameRoomSheet(space) { isRenaming = false }
    if (isDeleting) DeleteRoomDialog(space, { isDeleting = false }) {
        router.forget(spaceId)
        store.delete(spaceId)
    }
}

/** What the app concluded, in one card. */
@Composable
private fun VerdictCard(space: ScannedSpace, best: ProtectionZone?, modifier: Modifier = Modifier, onAnswer: () -> Unit) {
    val unanswered = space.unansweredQuestionCount
    val isRecommended = best?.type?.tier == SafetyTier.Recommended
    val tint = if (isRecommended) colors.emerald else colors.amber

    @Composable
    fun status(text: String, icon: ImageVector) = Row(
        Modifier.background(tint.copy(alpha = 0.14f), CircleShape).padding(horizontal = 12.dp, vertical = 7.dp).semantics(mergeDescendants = true) { heading() },
        horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, Modifier.size(18.dp), tint)
        Text(text, style = Type.subheadline.semibold, color = tint)
    }

    @Composable
    fun headline(zone: ProtectionZone) = Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        ZoneNumberBadge(1, colors.tint(zone.type.tier), 34.dp)
        Text(zone.type.shortInstruction, Modifier.weight(1f), style = Type.title2)
    }

    @Composable
    fun guidance(type: ProtectionZoneType) {
        val action = type.protectiveAction
        if (action != null) PictogramRow(action, detail = type.guidance) else Text(type.guidance, style = Type.subheadline, color = colors.secondary)
    }

    Column(
        modifier.fillMaxWidth().clip(Shapes.card).background(colors.card).background(Brush.verticalGradient(0f to tint.copy(alpha = 0.16f), 0.5f to tint.copy(alpha = 0f)))
            .border(0.5.dp, colors.hairline, Shapes.card).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        when {
            best != null && isRecommended -> {
                status(tr(R.string.you_have_a_protection_spot), Icons.Rounded.GppGood)
                headline(best)
                guidance(best.type)
            }
            best != null && unanswered > 0 -> {
                status(tr(R.string.almost_there), Icons.Rounded.GppMaybe)
                headline(best)
                Text(tr(R.string.answer_the_remaining_questions_to_confirm_whethe), style = Type.subheadline, color = colors.secondary)
                PillButton(trn(R.plurals.answer_questions, unanswered), onAnswer)
            }
            best != null -> {
                status(tr(R.string.best_available_spot), Icons.Rounded.GppMaybe)
                headline(best)
                guidance(best.type)
            }
            else -> {
                status(tr(R.string.no_protection_spot_found), Icons.Rounded.RemoveModerator)
                Text(tr(R.string.no_recommended_protection_location_could_be_iden), style = Type.headline)
                PictogramRow(ProtectiveAction.CoverByInteriorWall, detail = tr(R.string.in_this_room_drop_cover_and_hold_on_wherever_you))
                if (unanswered > 0) PillButton(trn(R.plurals.answer_questions, unanswered), onAnswer)
                else TipCallout(tr(R.string.tip_confirming_an_interior_wall_on_the_verify_sc), Icons.Rounded.Lightbulb)
            }
        }
    }
}

@Composable
private fun RoomHeroHeader(space: ScannedSpace) = Box(Modifier.fillMaxWidth().height(210.dp).clip(Shapes.card).clearAndSetSemantics {}) {
    RoomThumbnail(space, Modifier.fillMaxWidth().height(210.dp), 26.dp)
    Column(
        Modifier.align(Alignment.BottomStart).fillMaxWidth().background(Brush.verticalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.55f)))).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        TagChip(space.sourceLabel, Color.White)
        Text(space.name, style = Type.title2, color = Color.White)
    }
}

/** The earthquake simulator's place on a room's results: an invitation, or the last run's findings. */
@Composable
private fun QuakeTestCard(space: ScannedSpace, needsPro: Boolean, modifier: Modifier = Modifier, onSimulate: () -> Unit, onOpenPlan: () -> Unit) = Card(modifier) {
    val summary = space.quakeSummary
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(34.dp).background(colors.actionRed, CircleShape), Alignment.Center) { Icon(Symbols.earthquake, null, Modifier.size(20.dp), Color.White) }
        Text(tr(R.string.earthquake_test), Modifier.weight(1f, fill = false).semantics { heading() }, style = Type.headline)
        if (needsPro) {
            val spoken = tr(R.string.needs_safezone_pro)
            TagChip(tr(R.string.pro), colors.actionOrange, Modifier.semantics { contentDescription = spoken })
        }
        Box(Modifier.weight(0.01f))
        val band = summary?.worstBand
        if (band != null && summary.hazardCount > 0) HazardBadge(band)
    }
    if (summary != null) {
        QuakeSummaryRows(summary)
        PillButton(tr(R.string.shake_again), onSimulate, icon = Icons.Rounded.PlayArrow)
    } else {
        Text(tr(R.string.watch_a_simulated_earthquake_shake_this_rooms_fu), style = Type.subheadline, color = colors.secondary)
        SeismographLine(Modifier.fillMaxWidth().height(36.dp), colors.red.copy(alpha = 0.7f), 1.8.dp)
        PillButton(tr(R.string.simulate_an_earthquake), onSimulate, kind = PillKind.Danger, icon = Icons.Rounded.PlayArrow)
    }
    if (space.fixItTasks.isNotEmpty()) {
        val done = space.fixItTasks.count { it.isDone }
        Column(Modifier.fillMaxWidth().pressable(onClick = onOpenPlan).background(colors.muted, RoundedCornerShape(16.dp)).padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.Handyman, null, Modifier.size(18.dp))
                Text(tr(R.string.fix_it_plan_2), Modifier.weight(1f), style = Type.subheadline.semibold)
                Text(tr(R.string.of_done, done, space.fixItTasks.size), style = Type.subheadline, color = colors.secondary)
                Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(15.dp), colors.tertiary)
            }
            ThinProgressBar(done.toFloat() / space.fixItTasks.size)
        }
    }
}

@Composable
private fun QuakeSummaryRows(summary: QuakeSummary) {
    Text(if (summary.hazardCount == 0) tr(R.string.at_nothing_in_this_room_falls, summary.scenario.title) else tr(R.string.at_hazards, summary.scenario.title, summary.hazardCount), style = Type.subheadline.semibold)
    summary.entries.take(3).forEach { entry ->
        Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Symbols.of(entry.archetype), null, Modifier.size(24.dp), colors.tint(entry.band))
            Column(Modifier.weight(1f)) {
                Text(entry.archetype.displayName, style = Type.subheadline.semibold)
                Text(entry.verdict.headline, style = Type.caption, color = colors.secondary)
            }
            HazardBadge(entry.band, entry.score)
        }
    }
}

@Composable
private fun ProtectionZoneRow(number: Int, zone: ProtectionZone, onClick: () -> Unit) {
    val spoken = tr(R.string.spot, number, zone.type.shortInstruction, zone.type.displayName)
    InfoRow(spoken, tr(R.string.shows_why_this_spot_was_chosen), onClick, badge = { ZoneNumberBadge(number, colors.tint(zone.type.tier), 30.dp) }) {
        val tint = colors.tint(zone.type.tier)
        Text(zone.type.shortInstruction, style = Type.subheadline.semibold)
        Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Symbols.of(zone.type.tier), null, Modifier.size(14.dp), tint)
            Text(zone.type.displayName, style = Type.caption.semibold, color = tint)
        }
        if (zone.warnings.isNotEmpty()) Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.WarningAmber, null, Modifier.size(14.dp), colors.secondary)
            Text(trn(R.plurals.things_to_keep_in_mind, zone.warnings.size), style = Type.caption, color = colors.secondary)
        }
    }
}

@Composable
private fun HazardRow(hazard: HazardZone, onClick: () -> Unit) = InfoRow(
    null, tr(R.string.shows_how_to_make_this_safer), onClick,
    badge = { Box(Modifier.size(30.dp).background(colors.red, CircleShape), Alignment.Center) { Icon(Symbols.of(hazard.kind), null, Modifier.size(17.dp), Color.White) } },
) {
    Text(hazard.kind.displayName, style = Type.subheadline.semibold)
    Text(hazard.kind.explanation, style = Type.caption, color = colors.secondary)
}

@Composable
private fun InfoRow(spoken: String?, hint: String, onClick: () -> Unit, badge: @Composable () -> Unit, content: @Composable ColumnScope.() -> Unit) = Row(
    Modifier.fillMaxWidth().pressable(label = hint, onClick = onClick).then(if (spoken != null) Modifier.semantics { contentDescription = spoken } else Modifier)
        .clip(RoundedCornerShape(22.dp)).background(colors.card).border(0.5.dp, colors.hairline, RoundedCornerShape(22.dp)).padding(14.dp),
    horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
) {
    badge()
    Column(if (spoken != null) Modifier.weight(1f).clearAndSetSemantics {} else Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp), content = content)
    Icon(Icons.Rounded.Info, null, Modifier.size(20.dp), colors.tertiary)
}

@Composable
private fun MarkersSection(space: ScannedSpace) {
    if (space.manualHazards.isEmpty() && space.manualProtectionPoints.isEmpty()) return
    SectionTitle(tr(R.string.your_markers))
    Card {
        space.manualProtectionPoints.sortedBy { it.createdAt }.forEach { point ->
            MarkerRow(tr(R.string.safe_spot_you_marked), point.note, Icons.Rounded.Place, colors.emerald) { Services.rooms.update(space.id) { it.removingPoint(point.id) } }
        }
        space.manualHazards.sortedBy { it.createdAt }.forEach { hazard ->
            MarkerRow(hazard.kind.displayName, hazard.note, Symbols.of(hazard.kind), colors.red) { Services.rooms.update(space.id) { it.removingHazard(hazard.id) } }
        }
    }
}

@Composable
private fun MarkerRow(title: String, detail: String, icon: ImageVector, tint: Color, onRemove: () -> Unit) = Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
    Icon(icon, null, Modifier.size(24.dp), tint)
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(title, style = Type.subheadline.semibold)
        if (detail.isNotEmpty()) Text(detail, style = Type.caption, color = colors.secondary)
    }
    CircleButton(Icons.Rounded.Delete, tr(R.string.remove_2), onRemove, size = 38.dp, background = colors.muted, tint = colors.red)
}

@Composable
private fun ImproveCards(space: ScannedSpace, onVerify: () -> Unit, onMark: (MarkerKind) -> Unit, onChecklist: () -> Unit) {
    val unanswered = space.unansweredQuestionCount
    DashboardCard(
        if (unanswered > 0) trn(R.plurals.answer_questions, unanswered) else tr(R.string.review_your_answers), tr(R.string.confirm_tables_anchored_furniture_and_interior_w),
        Icons.Rounded.Checklist, if (unanswered > 0) colors.amber else colors.emerald, onClick = onVerify,
    )
    MarkerCards(onMark)
    DashboardCard(tr(R.string.make_the_room_safer), tr(R.string.anchoring_furniture_removes_hazards_from_this_ma), Icons.Rounded.Handyman, colors.indigo, onClick = onChecklist)
}

/** Adding what the app couldn't see: a hazard, or a place the user knows is clear. */
@Composable
fun MarkerCards(onMark: (MarkerKind) -> Unit) {
    DashboardCard(tr(R.string.mark_a_safe_spot_yourself), tr(R.string.a_place_you_know_is_clear_of_hazards), Icons.Rounded.Place, colors.emerald) { onMark(MarkerKind.SafeSpot) }
    DashboardCard(tr(R.string.add_a_missing_hazard), tr(R.string.mirrors_glass_furniture_hanging_lamps_heavy_fram), Icons.Rounded.Warning, colors.red) { onMark(MarkerKind.Hazard) }
}

/** Why a spot was chosen or an area should be avoided, and what the app can't tell. */
@Composable
fun ExplanationSheet(space: ScannedSpace, selection: ZoneSelection, onDismiss: () -> Unit) {
    val zoneIndex = space.protectionZones.indexOfFirst { it.id == selection.id }
    val zone = space.protectionZones.getOrNull(zoneIndex)
    val hazard = space.hazardZones.firstOrNull { it.id == selection.id }
    if (zone == null && hazard == null) return
    BottomSheet(onDismiss, if (zone != null) tr(R.string.why_this_location) else tr(R.string.why_avoid_this_area)) {
        if (zone != null) ProtectionExplanation(zone, zoneIndex + 1) else if (hazard != null) HazardExplanation(hazard)
        HorizontalDivider(color = colors.hairline)
        Column(Modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(tr(R.string.limitations), style = Type.caption.bold, color = colors.secondary)
            Text(tr(R.string.the_app_evaluates_visible_room_hazards_it_cannot), style = Type.subheadline, color = colors.secondary)
        }
    }
}

@Composable
private fun ExplanationSection(title: String, icon: ImageVector, tint: Color, content: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
    Row(Modifier.semantics(mergeDescendants = true) { heading() }, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(20.dp), tint)
        Text(title, style = Type.headline, color = tint)
    }
    content()
}

@Composable
private fun CheckLine(text: String, icon: ImageVector, tint: Color) = Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
    Icon(icon, null, Modifier.padding(top = 1.dp).size(17.dp), tint)
    Text(text, style = Type.subheadline, color = tint)
}

@Composable
private fun ColumnScope.ProtectionExplanation(zone: ProtectionZone, number: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        ZoneNumberBadge(number, colors.tint(zone.type.tier), 34.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(zone.type.shortInstruction, style = Type.title3)
            ZoneBadge(zone.type.tier)
        }
    }
    ExplanationSection(tr(R.string.what_to_do_here), Icons.Rounded.SportsHandball, colors.emerald) {
        val action = zone.type.protectiveAction
        if (action != null) PictogramRow(action, detail = zone.type.guidance) else Text(zone.type.guidance, style = Type.subheadline)
    }
    if (zone.reasons.isNotEmpty()) ExplanationSection(tr(R.string.why_this_spot), Icons.Rounded.GppGood, colors.emerald) { zone.reasons.forEach { CheckLine(it.displayText, Icons.Rounded.Check, colors.emerald) } }
    if (zone.warnings.isNotEmpty()) ExplanationSection(tr(R.string.keep_in_mind), Icons.Rounded.Warning, colors.amber) { zone.warnings.forEach { CheckLine(it.displayText, Icons.Rounded.WarningAmber, colors.amber) } }
    TipCallout(tr(R.string.only_go_to_this_spot_if_you_can_reach_it_in_a_fe), Icons.Rounded.Info)
}

@Composable
private fun ColumnScope.HazardExplanation(hazard: HazardZone) {
    IconBulletRow(Symbols.of(hazard.kind), hazard.kind.displayName, tint = colors.red)
    ExplanationSection(tr(R.string.why_avoid_it), Icons.Rounded.Warning, colors.red) {
        Text(hazard.kind.explanation, style = Type.subheadline)
        Text(tr(R.string.the_shaded_area_on_the_map_includes_a_safety_mar), style = Type.footnote, color = colors.secondary)
    }
    ExplanationSection(tr(R.string.how_to_make_it_safer), Icons.Rounded.Handyman, colors.indigo) { Text(hazard.kind.mitigation, style = Type.subheadline) }
}
