package com.safezonear.features.review

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.SpaceDashboard
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.answering
import com.safezonear.data.settingWall
import com.safezonear.features.learn.icon
import com.safezonear.features.map.FloorPlan
import com.safezonear.features.map.FloorPlanContent
import com.safezonear.features.map.MarkerCards
import com.safezonear.features.quake.tint
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.InteriorWallState
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.AnswerPicker
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.FlowStepHeader
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.ScanFlowStep
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Symbols
import com.safezonear.ui.ThinProgressBar
import com.safezonear.ui.TipCallout
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold

/** The few questions only the user can answer: is the table sturdy, is the bookcase anchored, which walls are interior. */
@Composable
fun VerifyScreen(spaceId: String) {
    val router = LocalRouter.current
    val store = Services.rooms
    val space = store.space(spaceId) ?: return
    val content = remember(space.surfaces, space.objects) { FloorPlanContent.of(space) }
    var marker by rememberSaveable { mutableStateOf<MarkerKind?>(null) }
    val intro = tr(R.string.your_phone_can_see_objects_but_cant_tell_how_stu)

    Screen(tr(R.string.verify_hazards), subtitle = tr(R.string.a_few_quick_questions), spacing = 18.dp) {
        if (router.isInScanFlow(spaceId)) FlowStepHeader(ScanFlowStep.Verify, subtitle = intro) else Text(intro, style = Type.subheadline, color = colors.secondary)
        if (space.totalQuestionCount > 0) ProgressSummary(space)

        val objects = space.objectsNeedingVerification
        if (objects.isEmpty()) {
            TipCallout(tr(R.string.no_tables_tall_furniture_or_tvs_were_found_so_th), Icons.Rounded.CheckCircle, colors.emerald)
        } else {
            SectionTitle(tr(R.string.furniture))
            objects.forEach { item ->
                key(item.id) { ObjectQuestions(space, item, content) { question, answer -> store.update(spaceId) { it.answering(item.id, question, answer) } } }
            }
        }
        Walls(space, content) { wall, state -> store.update(spaceId) { it.settingWall(wall, state) } }

        SectionTitle(if (space.isDrawnByHand) tr(R.string.anything_else_to_add) else tr(R.string.anything_the_scan_missed))
        MarkerCards { marker = it }
        Text(tr(R.string.youll_mark_them_on_the_floor_plan), style = Type.footnote, color = colors.secondary)

        PillButton(tr(R.string.see_my_safety_map), { router.showResults(spaceId) })
        if (space.unansweredQuestionCount > 0) {
            Text(tr(R.string.you_can_skip_questions_and_come_back_later_unans), Modifier.fillMaxWidth(), style = Type.footnote, color = colors.secondary, textAlign = TextAlign.Center)
        }
    }
    marker?.let { kind -> MarkerSheet(space, kind) { marker = null } }
}

@Composable
private fun ProgressSummary(space: ScannedSpace) {
    val total = space.totalQuestionCount
    val answered = total - space.unansweredQuestionCount
    val isDone = answered == total
    val progress by animateFloatAsState(answered.toFloat() / total.coerceAtLeast(1), Motion.lively())
    Column(Modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(tr(R.string.of_answered, answered, total), Modifier.weight(1f), style = Type.subheadline.semibold)
            AnimatedVisibility(isDone) {
                Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.CheckCircle, null, Modifier.size(18.dp), colors.emerald)
                    Text(tr(R.string.all_done), style = Type.subheadline.semibold, color = colors.emerald)
                }
            }
        }
        ThinProgressBar(progress, tint = if (isDone) colors.emerald else colors.ink)
    }
}

@Composable
private fun ObjectQuestions(space: ScannedSpace, item: DetectedRoomObject, content: FloorPlanContent, onAnswer: (VerificationQuestionKind, VerificationState) -> Unit) = Card {
    Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        PlanThumbnail(content, item.id, 96.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Symbols.of(item.category), null, Modifier.size(20.dp))
                Text(item.category.displayName, style = Type.headline)
            }
            Text(item.sizeDescription, style = Type.subheadline, color = colors.secondary)
            Text(tr(R.string.shown_in_blue_on_the_plan), style = Type.caption, color = colors.blue)
        }
    }
    space.verificationQuestions(item).forEach { question ->
        var showsHelp by rememberSaveable(question) { mutableStateOf(false) }
        Column(Modifier.animateContentSize(Motion.lively()), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(question.questionText, style = Type.subheadline.semibold)
            AnswerPicker(space.answer(item.id, question), { onAnswer(question, it) })
            Disclosure(tr(R.string.how_do_i_check), showsHelp, { showsHelp = !showsHelp }, style = Type.footnote.semibold, tint = colors.blue)
            if (showsHelp) Text(question.helpText, style = Type.footnote, color = colors.secondary)
        }
    }
}

@Composable
fun PlanThumbnail(content: FloorPlanContent, highlightedId: String, size: Dp) =
    FloorPlan(content, Modifier.size(size).background(colors.muted, RoundedCornerShape(16.dp)).clearAndSetSemantics {}, highlightedId = highlightedId, showsZones = false, showsLabels = false)

/** A line that opens and closes what is under it. */
@Composable
fun Disclosure(title: String, isOpen: Boolean, onToggle: () -> Unit, modifier: Modifier = Modifier, style: TextStyle = Type.subheadline.semibold, tint: Color = colors.text, icon: ImageVector? = null) {
    val turn by animateFloatAsState(if (isOpen) 180f else 0f, Motion.lively())
    val state = if (isOpen) tr(R.string.expanded) else tr(R.string.collapsed)
    Row(
        modifier.fillMaxWidth().clip(RoundedCornerShape(10.dp)).clickable(onClick = onToggle).semantics { stateDescription = state }.padding(vertical = 6.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) Icon(icon, null, Modifier.size(20.dp), tint)
        Text(title, Modifier.weight(1f), style = style, color = tint)
        Icon(Icons.Rounded.ExpandMore, null, Modifier.size(20.dp).graphicsLayer { rotationZ = turn }, tint)
    }
}

@Composable
private fun Walls(space: ScannedSpace, content: FloorPlanContent, onSelect: (String, InteriorWallState) -> Unit) {
    val walls = space.sortedWalls
    if (walls.isEmpty()) return
    var isOpen by rememberSaveable { mutableStateOf(false) }
    SectionTitle(tr(R.string.walls_optional))
    Card(Modifier.animateContentSize(Motion.lively())) {
        Disclosure(tr(R.string.which_walls_are_interior_walls), isOpen, { isOpen = !isOpen }, icon = Icons.Rounded.SpaceDashboard)
        if (!isOpen) return@Card
        Text(tr(R.string.an_interior_wall_has_another_room_of_your_home_o), style = Type.subheadline, color = colors.secondary)
        walls.forEachIndexed { index, wall ->
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                PlanThumbnail(content, wall.id, 84.dp)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(tr(R.string.wall_2, index + 1), style = Type.subheadline.semibold)
                        Text(Format.meters(wall.footprint.halfWidth * 2.0, 1), style = Type.caption, color = colors.secondary)
                    }
                    ChipPicker(listOf(InteriorWallState.ConfirmedInterior, InteriorWallState.ConfirmedExterior, InteriorWallState.Unknown), wall.interiorState, { onSelect(wall.id, it) }, segmented = true) { state ->
                        when (state) {
                            InteriorWallState.ConfirmedInterior -> tr(R.string.interior)
                            InteriorWallState.ConfirmedExterior -> tr(R.string.exterior)
                            InteriorWallState.Unknown -> tr(R.string.not_sure_2)
                        }
                    }
                }
            }
        }
    }
}
