package com.safezonear.features.scan

import android.view.HapticFeedbackConstants
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.CenterFocusWeak
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Colorize
import androidx.compose.material.icons.rounded.Crop
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Height
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material.icons.rounded.Window
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.features.draw.FurnitureCatalog
import com.safezonear.features.draw.FurnitureKind
import com.safezonear.features.draw.LengthStepper
import com.safezonear.features.draw.OpeningKind
import com.safezonear.features.draw.OpeningRow
import com.safezonear.features.rooms.NameRoomSheet
import com.safezonear.model.Vec3
import com.safezonear.services.Format
import com.safezonear.services.findActivity
import com.safezonear.tr
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.Card
import com.safezonear.ui.CircleButton
import com.safezonear.ui.ConfirmDialog
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.SeismographLine
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold
import kotlin.math.max
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private enum class Sheet { Openings, Furniture }

/** Measures a room with the camera: corners first, then windows, doors, and furniture. */
@Composable
fun ScanScreen() {
    val router = LocalRouter.current
    val scope = rememberCoroutineScope()
    val view = LocalView.current
    val context = LocalContext.current
    val density = LocalDensity.current.density
    val model = remember { ScanModel(context.applicationContext, density) }
    val permission = rememberCameraPermission()
    var sheet by remember { mutableStateOf<Sheet?>(null) }
    var isConfirmingCancel by remember { mutableStateOf(false) }
    DisposableEffect(model) { onDispose { model.close() } }

    val hasMarks = model.draft.corners.isNotEmpty()
    fun leave() {
        if (hasMarks) isConfirmingCancel = true else router.pop()
    }
    fun mark() {
        val isMarked = model.mark()
        view.performHapticFeedback(if (isMarked) HapticFeedbackConstants.VIRTUAL_KEY else HapticFeedbackConstants.CLOCK_TICK)
    }
    BackHandler(hasMarks) { if (model.selectedId != null) model.deselect() else if (model.phase == ScanModel.Phase.Marking) isConfirmingCancel = true }

    CameraColors {
        Box(Modifier.fillMaxSize().background(Color.Black)) {
            if (permission.isGranted) {
                ArCameraView(model.controller, Modifier.fillMaxSize().pointerInput(model) { detectTapGestures { model.select(it.x, it.y) } })
                if (model.phase == ScanModel.Phase.Marking && model.controller.status == ArStatus.Tracking) MarkLabels(model)
            }
            Column(Modifier.fillMaxSize().safeDrawingPadding().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Row(Modifier.widthIn(max = 560.dp).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                    CircleButton(Icons.Rounded.Close, tr(R.string.cancel), ::leave, size = 46.dp, background = Color(0xB8141416), tint = Color.White)
                    if (permission.isGranted && model.phase == ScanModel.Phase.Marking) Instruction(model, Modifier.weight(1f))
                }
                if (model.recorder.count > 0 && model.phase == ScanModel.Phase.Marking) CaptureCount(model.recorder.count)
                Spacer(Modifier.weight(1f))
                Box(Modifier.widthIn(max = 560.dp)) {
                    if (!permission.isGranted) {
                        if (permission.isBlocked) CameraBlockedCard() else Card(spacing = 12.dp) {
                            Text(tr(R.string.safezone_ar_needs_the_camera_to_see_your_room_vi), style = Type.subheadline)
                            PillButton(tr(R.string.allow_camera_start_scanning), permission.request, kind = PillKind.Brand, icon = Icons.Rounded.CameraAlt)
                        }
                    } else Controls(model, ::mark, { sheet = it }, { scope.launch { model.finish() } }) { router.pop(); router.push(Route.DrawRoom) }
                }
            }
        }
    }

    when (sheet) {
        Sheet.Openings -> BottomSheet({ sheet = null }, tr(R.string.windows_doors)) {
            OpeningKind.entries.forEach { kind -> OpeningRow(kind) { sheet = null; model.add(kind) } }
        }
        Sheet.Furniture -> BottomSheet({ sheet = null }, tr(R.string.furniture)) {
            Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) { FurnitureCatalog(FurnitureKind.entries) { sheet = null; model.add(it) } }
        }
        null -> Unit
    }
    if (isConfirmingCancel) ConfirmDialog(
        tr(R.string.stop_scanning), tr(R.string.this_scan_wont_be_saved), tr(R.string.discard_scan), onConfirm = { isConfirmingCancel = false; router.pop() }, onDismiss = { isConfirmingCancel = false },
        isDestructive = true, dismiss = tr(R.string.keep_scanning),
    )
    if (model.phase == ScanModel.Phase.Naming) NameRoomSheet(tr(R.string.scan_complete), { isConfirmingCancel = true }, suggested = model.suggestedName) { name ->
        scope.launch { model.save(name)?.let(router::showNewScan) }
    }
}

@Composable
private fun Instruction(model: ScanModel, modifier: Modifier) {
    val status = model.controller.status
    // Problems show only once they last, so sweeping past something doesn't make the text flicker.
    val problem by remember { derivedStateOf { model.aim?.takeIf { it.result == null }?.problem } }
    var lasting by remember { mutableStateOf<ScanProblem?>(null) }
    LaunchedEffect(problem, model.step) {
        if (problem != null) delay(700)
        lasting = problem
    }
    val hint = status.hint
    when {
        status is ArStatus.Failed -> Unit
        hint != null -> InstructionBar(hint, Icons.Rounded.CenterFocusWeak, modifier, isWarning = status is ArStatus.Searching)
        else -> InstructionBar(lasting?.text ?: model.step.instruction(model.draft), Icons.Rounded.CenterFocusStrong, modifier, isWarning = lasting != null)
    }
}

private fun ScanStep.instruction(draft: ScanDraft): String = when (this) {
    ScanStep.Corners -> when {
        draft.corners.isEmpty() -> tr(R.string.point_at_a_corner_of_the_room_where_two_walls_me)
        draft.corners.size < 3 -> tr(R.string.now_the_next_corner_go_around_the_room_in_order)
        else -> tr(R.string.mark_every_corner_end_at_the_first_one_to_close)
    }
    ScanStep.Ceiling -> tr(R.string.point_at_where_a_wall_meets_the_ceiling_to_measu)
    ScanStep.Ready -> if (draft.openings.isEmpty() && draft.items.isEmpty()) tr(R.string.the_walls_are_done_add_the_windows_doors_and_fur) else tr(R.string.add_whats_left_or_tap_something_you_marked_to_ch)
    is ScanStep.Opening -> if (first == null) tr(R.string.point_at_one_of_its_corners_and_tap_mark) else tr(R.string.now_point_at_the_opposite_corner)
    is ScanStep.Hanging -> if (first == null) tr(R.string.point_at_one_of_its_corners_and_tap_mark) else tr(R.string.now_point_at_the_opposite_corner)
    is ScanStep.Single -> if (kind.placement == FurnitureKind.Placement.Ceiling) tr(R.string.point_at_it_on_the_ceiling_and_tap_mark) else tr(R.string.point_at_the_floor_where_it_stands_and_tap_mark)
    is ScanStep.Standing -> when {
        first == null -> tr(R.string.point_at_the_floor_at_one_end_of_its_front_and_t)
        item == null -> tr(R.string.now_the_floor_at_the_other_end_of_its_front)
        else -> tr(R.string.point_at_its_top_edge_to_measure_how_tall_it_is)
    }
}

private val ScanProblem.text: String
    get() = when (this) {
        ScanProblem.PointAtFloor -> tr(R.string.point_at_the_floor)
        ScanProblem.PointAtWall -> tr(R.string.point_at_one_of_the_walls_you_marked)
        ScanProblem.PointAtCeiling -> tr(R.string.point_higher_where_the_wall_meets_the_ceiling)
        ScanProblem.TooFar -> tr(R.string.move_closer_for_an_exact_mark)
        ScanProblem.TooShort -> tr(R.string.move_further_from_the_last_mark)
        ScanProblem.CrossesWall -> tr(R.string.this_wall_would_cross_another_one)
        ScanProblem.OutsideRoom -> tr(R.string.thats_outside_the_walls_you_marked)
    }

@Composable
private fun CaptureCount(count: Int) = Row(
    Modifier.cameraGlass(CircleShape).padding(horizontal = 12.dp, vertical = 7.dp).semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
) {
    Icon(Icons.Rounded.Colorize, null, Modifier.size(15.dp), colors.brand)
    Text(tr(R.string.capturing_colors_views, count), style = Type.caption.semibold)
}

/** Lengths of the walls and names of the pieces, floating where they are. */
@Composable
private fun MarkLabels(model: ScanModel) {
    val draft = model.draft
    val view = { model.controller.view }
    if (!draft.isClosed || model.step == ScanStep.Ceiling) for (wall in draft.walls) key(wall) {
        val middle = wall.point(wall.length / 2)
        ArLabel(Vec3(middle.x, 0.02f, middle.y), view) { FloatingText(Format.length(wall.length)) }
    }
    for (item in draft.items) key(item.id) {
        val rect = item.footprint
        ArLabel(Vec3(rect.centerX, if (item.kind.placement == FurnitureKind.Placement.Ceiling) rect.minY - 0.12f else rect.maxY + 0.1f, rect.centerZ), view) { FloatingText(item.kind.displayName, item.kind.icon) }
    }
    for (opening in draft.openings) key(opening.id) {
        val at = draft.walls.getOrNull(opening.wall)?.point((opening.from + opening.to) / 2)
        if (at != null) ArLabel(Vec3(at.x, (opening.bottom + opening.top) / 2, at.y), view) { FloatingText(opening.kind.displayName, opening.kind.icon) }
    }
}

@Composable
private fun FloatingText(text: String, icon: ImageVector? = null) = Row(
    Modifier.background(Color(0xC7141416), CircleShape).padding(horizontal = 10.dp, vertical = 5.dp).widthIn(max = 180.dp).semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically,
) {
    if (icon != null) Icon(icon, null, Modifier.size(14.dp), Color.White)
    Text(text, style = Type.caption.semibold, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
}

@Composable
private fun Controls(model: ScanModel, onMark: () -> Unit, onAdd: (Sheet) -> Unit, onFinish: () -> Unit, onDraw: () -> Unit) {
    val status = model.controller.status
    val panel = when {
        status is ArStatus.Failed -> "failed"
        model.phase != ScanModel.Phase.Marking -> "processing"
        model.selectedId != null -> "selected"
        model.step == ScanStep.Ready -> "ready"
        else -> "marking"
    }
    Box(Modifier.fillMaxWidth().cameraGlass(RoundedCornerShape(30.dp)).animateContentSize(Motion.lively()).padding(16.dp)) {
        AnimatedContent(panel, transitionSpec = { fadeIn(tween(200, 60)) togetherWith fadeOut(tween(90)) using SizeTransform(clip = false) { _, _ -> snap() } }, label = "controls") { shown ->
            Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                when (shown) {
                    "failed" -> FailedPanel((status as? ArStatus.Failed)?.message.orEmpty(), model, onDraw)
                    "processing" -> ProcessingPanel()
                    "selected" -> SelectedPanel(model)
                    "ready" -> ReadyPanel(model, onAdd, onFinish)
                    else -> MarkingPanel(model, onMark)
                }
            }
        }
    }
}

@Composable
private fun MarkingPanel(model: ScanModel, onMark: () -> Unit) {
    val step = model.step
    val (icon, name) = when (step) {
        is ScanStep.Opening -> step.kind.icon to step.kind.displayName
        is ScanStep.Standing -> step.kind.icon to step.kind.displayName
        is ScanStep.Single -> step.kind.icon to step.kind.displayName
        is ScanStep.Hanging -> step.kind.icon to step.kind.displayName
        ScanStep.Ceiling -> Icons.Rounded.Height to tr(R.string.ceiling_height)
        else -> Icons.Rounded.Crop to tr(R.string.walls)
    }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Icon(icon, null, Modifier.size(18.dp), colors.brand)
        Text(name, style = Type.subheadline.semibold)
        // The live measurement changes with every frame, so only this text follows it.
        val length by remember { derivedStateOf { model.aim?.length?.let(Format::length) } }
        length?.let { Text(it, style = Type.headline.copy(fontFeatureSettings = "tnum"), color = colors.brand) }
    }
    val canMark by remember { derivedStateOf { model.aim?.result != null } }
    val closes by remember { derivedStateOf { model.aim?.closesRoom == true } }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterStart) {
            if (model.canUndo) SideAction(tr(R.string.undo), Icons.AutoMirrored.Rounded.Undo, model::undo)
        }
        MarkButton(if (closes) tr(R.string.close_the_room) else tr(R.string.mark), if (closes) Icons.Rounded.Check else Icons.Rounded.Add, canMark, onMark)
        Box(Modifier.weight(1f), contentAlignment = Alignment.CenterEnd) {
            if (step == ScanStep.Ceiling) SideAction(tr(R.string.skip), Icons.Rounded.SkipNext, model::skipCeiling)
            else if (step != ScanStep.Corners) SideAction(tr(R.string.cancel), Icons.Rounded.Close, model::stopAdding)
        }
    }
}

@Composable
private fun SideAction(title: String, icon: ImageVector, onClick: () -> Unit) = Column(
    Modifier.pressable(onClick = onClick).widthIn(min = 64.dp).padding(6.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp),
) {
    Icon(icon, null, Modifier.size(24.dp))
    Text(title, style = Type.caption.semibold, maxLines = 1, overflow = TextOverflow.Ellipsis)
}

/** The big round button under the thumb. It stays pressable: a mark that isn't possible explains itself above. */
@Composable
internal fun MarkButton(title: String, icon: ImageVector, isReady: Boolean, onClick: () -> Unit) = Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
    val fill by animateColorAsState(if (isReady) colors.actionOrange else Color(0xFF55524E), tween(160), label = "mark")
    Box(
        Modifier.size(76.dp).pressable(pressedScale = 0.92f, onClick = onClick).semantics { contentDescription = title }.border(3.dp, Color.White, CircleShape).padding(6.dp).background(fill, CircleShape),
        contentAlignment = Alignment.Center,
    ) { Icon(icon, null, Modifier.size(32.dp), Color.White) }
    Text(title, Modifier.clearAndSetSemantics {}, style = Type.caption.semibold)
}

@Composable
private fun ReadyPanel(model: ScanModel, onAdd: (Sheet) -> Unit, onFinish: () -> Unit) {
    val draft = model.draft
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        StatPill(tr(R.string.walls), draft.walls.size, Icons.Rounded.Crop, Modifier.weight(1f))
        StatPill(tr(R.string.windows), draft.windowCount, Icons.Rounded.Window, Modifier.weight(1f))
        StatPill(tr(R.string.objects), draft.items.size, Icons.Rounded.Weekend, Modifier.weight(1f))
    }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        PillButton(tr(R.string.windows_doors), { onAdd(Sheet.Openings) }, Modifier.weight(1f), PillKind.Tonal, icon = Icons.Rounded.Window)
        PillButton(tr(R.string.furniture), { onAdd(Sheet.Furniture) }, Modifier.weight(1f), PillKind.Tonal, icon = Icons.Rounded.Weekend)
    }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        CircleButton(Icons.AutoMirrored.Rounded.Undo, tr(R.string.undo), model::undo, size = 54.dp, background = colors.muted, tint = Color.White, enabled = model.canUndo)
        PillButton(tr(R.string.finish_scan), onFinish, Modifier.weight(1f), PillKind.Brand, icon = Icons.Rounded.Check)
    }
}

@Composable
private fun StatPill(title: String, count: Int, icon: ImageVector, modifier: Modifier) = Column(
    modifier.background(Color(0x14FFFFFF), RoundedCornerShape(16.dp)).padding(vertical = 8.dp).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp),
) {
    Icon(icon, null, Modifier.size(15.dp), colors.brand)
    AnimatedContent(count, transitionSpec = { (slideInVertically { it / 2 } + fadeIn()) togetherWith (slideOutVertically { -it / 2 } + fadeOut()) }, label = "count") { Text(Format.integer(it), style = Type.title3.bold) }
    Text(title, style = Type.caption, color = colors.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
}

/** Fine-tunes a piece that was marked, or removes it. */
@Composable
private fun SelectedPanel(model: ScanModel) {
    val item = model.selectedItem
    val opening = model.selectedOpening
    val icon = item?.kind?.icon ?: opening?.kind?.icon ?: return
    val name = item?.kind?.displayName ?: opening?.kind?.displayName ?: return
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(22.dp), colors.brand)
        Text(name, Modifier.weight(1f).semantics { heading() }, style = Type.headline)
        CircleButton(Icons.Rounded.DeleteOutline, tr(R.string.delete), { model.remove(item?.id ?: opening?.id.orEmpty()) }, background = colors.red.copy(alpha = 0.18f), tint = colors.red)
        PillButton(tr(R.string.done), model::deselect, kind = PillKind.Primary, compact = true)
    }
    if (item != null) Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        val rect = item.footprint
        LengthStepper(tr(R.string.width), rect.halfWidth * 2, 0.1f..5f, 0.05f) { model.resize(item.id, width = it) }
        if (item.kind.hasAdjustableDepth) LengthStepper(tr(R.string.depth), rect.halfDepth * 2, 0.1f..3f, 0.05f) { model.resize(item.id, depth = it) }
        LengthStepper(tr(R.string.height), rect.verticalExtent, 0.1f..max(model.draft.ceilingHeight - if (item.kind.placement == FurnitureKind.Placement.Wall) rect.minY else 0f, 0.1f), 0.05f) { model.resize(item.id, height = it) }
    }
}

@Composable
private fun ProcessingPanel() = Column(Modifier.fillMaxWidth().padding(vertical = 6.dp).semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
    SeismographLine(Modifier.fillMaxWidth().height(34.dp), colors.brand)
    Text(tr(R.string.building_your_room_model), style = Type.headline, textAlign = TextAlign.Center)
    Text(tr(R.string.shapes_from_the_scan_colors_from_the_camera), style = Type.footnote, color = colors.secondary, textAlign = TextAlign.Center)
}

@Composable
private fun FailedPanel(message: String, model: ScanModel, onDraw: () -> Unit) {
    val context = LocalContext.current
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Rounded.WarningAmber, null, Modifier.size(22.dp), colors.amber)
        Text(tr(R.string.the_scan_didnt_finish), style = Type.headline, color = colors.amber)
    }
    Text(message, style = Type.footnote, textAlign = TextAlign.Center)
    PillButton(tr(R.string.try_again), { context.findActivity()?.let(model.controller::resume) }, kind = PillKind.Brand, icon = Icons.Rounded.Refresh)
    PillButton(tr(R.string.draw_the_room_instead), onDraw, kind = PillKind.Tonal, icon = Icons.Rounded.DesignServices)
}
