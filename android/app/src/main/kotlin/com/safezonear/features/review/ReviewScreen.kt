package com.safezonear.features.review

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.Colorize
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.SpaceDashboard
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.features.learn.icon
import com.safezonear.features.map.FloorPlan
import com.safezonear.features.map.FloorPlanContent
import com.safezonear.features.quake.Dollhouse
import com.safezonear.features.quake.PosedStageView
import com.safezonear.features.quake.RoomStageView
import com.safezonear.features.quake.StageLabel
import com.safezonear.features.quake.rememberRoomStage
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.RGBColor
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.services.Format
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.CircleButton
import com.safezonear.ui.FlowStepHeader
import com.safezonear.ui.IconWell
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.ScanFlowStep
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Shapes
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.rememberRoomPhoto
import com.safezonear.ui.reveal
import com.safezonear.ui.semibold
import kotlin.math.roundToInt
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.launch

/** "1.2 m × 0.8 m" — enough to tell two tables apart. */
val DetectedRoomObject.sizeDescription: String get() = "${Format.meters(footprint.halfWidth * 2.0, 1)} × ${Format.meters(footprint.halfDepth * 2.0, 1)}"

private enum class ViewMode { Compare, Model, Plan }

/** What the scan found, as a photo beside the model, a 3D model, and a plan, with every object open to correction. */
@Composable
fun ReviewScreen(spaceId: String) {
    val router = LocalRouter.current
    val space = Services.rooms.space(spaceId) ?: return
    val hasPhoto = space.hasCoverPhoto && space.coverPhotoPose != null
    val modes = if (hasPhoto) ViewMode.entries else listOf(ViewMode.Model, ViewMode.Plan)
    var chosenMode by rememberSaveable { mutableStateOf<ViewMode?>(null) }
    val mode = chosenMode ?: modes.first()
    val input = remember(space.objects, space.surfaces, space.archetypeOverrides) { space.quakeInput() }
    val intro = if (space.isDrawnByHand) tr(R.string.heres_the_room_you_drew_tap_anything_to_change_w)
    else tr(R.string.make_sure_the_furniture_was_recognized_correctly)

    Screen(space.name, subtitle = if (space.isDrawnByHand) tr(R.string.review_the_drawing) else tr(R.string.review_the_scan), spacing = 18.dp) {
        if (router.isInScanFlow(spaceId)) FlowStepHeader(ScanFlowStep.Review, title = if (space.isDrawnByHand) tr(R.string.check_your_room) else ScanFlowStep.Review.title, subtitle = intro)
        else Text(intro, style = Type.subheadline, color = colors.secondary)

        if (!space.isDrawnByHand && space.scanQuality.suggestsRescan) Card {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(Icons.Rounded.Warning, null, Modifier.size(22.dp), colors.amber)
                Text(tr(R.string.this_scan_captured_only_part_of_the_room), style = Type.headline, color = colors.amber)
            }
            Text(tr(R.string.results_may_miss_hazards_for_a_better_map_scan_a), style = Type.subheadline, color = colors.secondary)
            PillButton(tr(R.string.scan_again), { router.push(Route.ScanSetup) }, kind = PillKind.Secondary, compact = true)
        }

        Card(padding = 10.dp, spacing = 12.dp) {
            ChipPicker(modes, mode, { chosenMode = it }, segmented = true) {
                when (it) {
                    ViewMode.Compare -> tr(R.string.photo_vs_3d)
                    ViewMode.Model -> tr(R.string.t_3d_model)
                    ViewMode.Plan -> tr(R.string.floor_plan)
                }
            }
            AnimatedContent(mode, transitionSpec = { fadeIn(tween(240)) togetherWith fadeOut(tween(180)) }, label = "view") { shown ->
                when (shown) {
                    ViewMode.Compare -> PhotoComparison(space, input)
                    ViewMode.Model -> Dollhouse(input, Modifier.fillMaxWidth().height(320.dp))
                    ViewMode.Plan -> FloorPlan(remember(space) { FloorPlanContent.of(space) }, Modifier.fillMaxWidth().height(300.dp).background(colors.muted, Shapes.inner), showsZones = false)
                }
            }
        }

        MeasuredColors(space)

        Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            if (space.isDrawnByHand) SummaryStat(tr(R.string.source), space.sourceLabel, Icons.Rounded.DesignServices) else SummaryStat(tr(R.string.quality), space.scanQuality.displayName, Icons.Rounded.Verified)
            SummaryStat(tr(R.string.walls), Format.integer(space.sortedWalls.size), Icons.Rounded.SpaceDashboard)
            SummaryStat(tr(R.string.objects), Format.integer(space.objects.size), Icons.Rounded.Weekend)
        }

        SectionTitle(if (space.isDrawnByHand) tr(R.string.furniture) else tr(R.string.detected_objects), trailing = if (space.objects.isEmpty()) null else Format.integer(space.objects.size))
        if (space.objects.isEmpty()) Text(tr(R.string.no_furniture_was_recognized_thats_fine_for_an_em), style = Type.subheadline, color = colors.secondary)
        space.objects.sortedBy { it.category.displayName }.forEachIndexed { index, item ->
            ObjectRow(item, Modifier.reveal(index)) { router.push(Route.ObjectDetail(spaceId, item.id)) }
        }
        PillButton(tr(R.string.looks_right_continue), { router.showVerify(spaceId) }, trailingIcon = Icons.AutoMirrored.Rounded.ArrowForward)
    }
}

@Composable
private fun RowScope.SummaryStat(title: String, value: String, icon: ImageVector) = Column(
    Modifier.weight(1f).fillMaxHeight().heightIn(min = 96.dp).clip(RoundedCornerShape(22.dp)).background(colors.card).border(0.5.dp, colors.hairline, RoundedCornerShape(22.dp)).padding(14.dp).semantics(mergeDescendants = true) {},
    verticalArrangement = Arrangement.spacedBy(6.dp),
) {
    Icon(icon, null, Modifier.size(20.dp), colors.brand)
    Text(value, style = Type.subheadline.semibold)
    Text(title, style = Type.caption, color = colors.secondary)
}

@Composable
private fun ObjectRow(item: DetectedRoomObject, modifier: Modifier, onClick: () -> Unit) = Row(
    modifier.fillMaxWidth().pressable(label = tr(R.string.opens_details_where_you_can_change_the_type), onClick = onClick).clip(RoundedCornerShape(22.dp)).background(colors.card)
        .border(0.5.dp, colors.hairline, RoundedCornerShape(22.dp)).padding(12.dp),
    horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
) {
    Box {
        IconWell(Symbols.of(item.category), size = 46.dp)
        val color = item.appearance?.let { it.body ?: it.top ?: it.soft ?: it.front }
        if (color != null) Box(Modifier.align(Alignment.BottomEnd).offset(3.dp, 3.dp).size(18.dp).background(colors.card, CircleShape).padding(2.5.dp).background(color.compose, CircleShape))
    }
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(item.category.displayName, style = Type.subheadline.semibold)
        Text(item.sizeDescription, style = Type.caption, color = colors.secondary)
    }
    if (item.confidence == ScanConfidence.Low) {
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.AutoMirrored.Rounded.Help, null, Modifier.size(15.dp), colors.amber)
            Text(tr(R.string.check_this), style = Type.caption.semibold, color = colors.amber)
        }
    } else if (item.userCorrectedCategory) Icon(Icons.Rounded.Edit, tr(R.string.corrected_by_you), Modifier.size(18.dp), colors.secondary)
    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), colors.tertiary)
}

val RGBColor.compose: Color get() = Color(r, g, b)
val Color.rgb: RGBColor get() = RGBColor(red, green, blue)

/** The colors read from the camera, so the user can see why the 3D room looks the way it does. */
@Composable
private fun MeasuredColors(space: ScannedSpace) {
    // Only colors that really came from this room's camera; sample rooms have authored ones.
    if (!space.isScanned) return
    val wall = space.surfaces.firstOrNull { it.kind == RoomSurfaceKind.Wall && it.color != null }?.color
    val floor = space.surfaces.firstOrNull { it.kind == RoomSurfaceKind.Floor && it.color != null }?.color
    val swatches = listOfNotNull(wall?.let { tr(R.string.walls) to it }, floor?.let { tr(R.string.floor) to it }) +
        space.objects.filter { (it.appearance?.sampleCount ?: 0) > 0 }.sortedByDescending { it.footprint.footprintAreaSquareMeters * it.footprint.verticalExtent }.take(6)
            .mapNotNull { item -> item.appearance?.let { it.body ?: it.top ?: it.soft ?: it.front }?.let { item.category.displayName to it } }
    if (swatches.isEmpty()) return
    Card {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(tr(R.string.colors_from_your_scan), style = Type.headline)
                Text(tr(R.string.read_from_the_camera_so_the_3d_room_looks_like_y), style = Type.footnote, color = colors.secondary)
            }
            Icon(Icons.Rounded.Colorize, null, Modifier.size(22.dp), colors.brand)
        }
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            swatches.forEach { (name, color) ->
                Column(Modifier.width(64.dp).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(Modifier.size(44.dp).background(color.compose, CircleShape).border(1.dp, colors.hairline, CircleShape))
                    Text(name, style = Type.caption2, color = colors.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
            }
        }
    }
}

/** The room's photo over its 3D model, with a divider to drag between them. */
@Composable
fun PhotoComparison(space: ScannedSpace, input: QuakeRoomInput, modifier: Modifier = Modifier) {
    val pose = space.coverPhotoPose ?: return
    val photo = rememberRoomPhoto(space, 1400)
    val stage = rememberRoomStage(input, cutsAwayWalls = false)
    val split = remember { Animatable(0.5f) }
    val scope = rememberCoroutineScope()
    val reduceMotion = LocalReduceMotion.current
    val label = tr(R.string.photo_of_the_room_compared_with_its_3d_model)
    val percent = tr(R.string.percent_photo, (split.value * 100).roundToInt())

    // A short sweep shows that the divider moves.
    LaunchedEffect(photo != null && stage != null) {
        if (photo == null || stage == null || reduceMotion) return@LaunchedEffect
        delay(450)
        split.animateTo(0.38f, spring(0.6f, Spring.StiffnessLow))
        split.animateTo(0.5f, spring(0.7f, Spring.StiffnessLow))
    }
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(
            modifier.fillMaxWidth().aspectRatio(pose.aspectRatio).clip(Shapes.inner).background(Color(0xFFEDEDED))
                .clearAndSetSemantics {
                    contentDescription = label
                    stateDescription = percent
                    progressBarRangeInfo = ProgressBarRangeInfo(split.value, 0f..1f, 9)
                    setProgress { value -> scope.launch { split.snapTo(value.coerceIn(0f, 1f)) }; true }
                }
                .pointerInput(Unit) { detectTapGestures { tap -> scope.launch { split.animateTo((tap.x / size.width).coerceIn(0f, 1f), Motion.lively()) } } },
        ) {
            val width = constraints.maxWidth
            if (stage != null) PosedStageView(stage, pose, Modifier.fillMaxSize())
            if (photo != null) Image(
                photo, null,
                Modifier.fillMaxSize().drawWithContent { clipRect(right = size.width * split.value) { this@drawWithContent.drawContent() } },
                contentScale = ContentScale.Crop,
            )
            Box(
                Modifier.fillMaxHeight().width(44.dp).offset { IntOffset((width * split.value).roundToInt() - 22.dp.roundToPx(), 0) }
                    // Only the divider drags, so the rest of the picture still scrolls the screen.
                    .draggable(rememberDraggableState { delta -> scope.launch { split.snapTo((split.value + delta / width).coerceIn(0f, 1f)) } }, Orientation.Horizontal),
                Alignment.Center,
            ) {
                Box(Modifier.width(2.5.dp).fillMaxHeight().background(Color.White))
                Box(Modifier.size(40.dp).shadow(6.dp, CircleShape).background(colors.brand, CircleShape).border(2.5.dp, Color.White, CircleShape), Alignment.Center) { Icon(Icons.Rounded.Code, null, Modifier.size(20.dp), Color.White) }
            }
            StageLabel(tr(R.string.photo), Modifier.align(Alignment.BottomStart))
            StageLabel(tr(R.string.t_3d_model_2), Modifier.align(Alignment.BottomEnd))
        }
    }
}

/** The room's 3D model, full screen. */
@Composable
fun ModelScreen(spaceId: String) {
    val space = Services.rooms.space(spaceId) ?: return
    val router = LocalRouter.current
    val stage = rememberRoomStage(remember(space.objects, space.surfaces, space.archetypeOverrides) { space.quakeInput() })
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(colors.stageTop, colors.stageBottom)))) {
        if (stage != null) RoomStageView(stage, Modifier.fillMaxSize(), aimBelow = 0f, margin = 1.1f)
        CircleButton(Icons.Rounded.Close, tr(R.string.close), router::dismissCover, Modifier.align(Alignment.TopStart).systemBarsPadding().padding(16.dp))
        StageLabel(tr(R.string.drag_to_rotate), Modifier.align(Alignment.BottomCenter).systemBarsPadding(), Icons.Rounded.TouchApp)
    }
}
