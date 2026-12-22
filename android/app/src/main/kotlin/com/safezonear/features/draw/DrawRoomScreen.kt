package com.safezonear.features.draw

import android.view.HapticFeedbackConstants
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.RotateRight
import androidx.compose.material.icons.rounded.AddCircle
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.LibraryAdd
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.room.Room
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Services
import com.safezonear.data.RoomSource
import com.safezonear.data.adding
import com.safezonear.data.newSpace
import com.safezonear.features.learn.icon
import com.safezonear.features.quake.StepperRow
import com.safezonear.features.quake.tint
import com.safezonear.features.rooms.NameRoomSheet
import com.safezonear.services.ArSupport
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.CircleButton
import com.safezonear.ui.ConfirmDialog
import com.safezonear.ui.FixedScreen
import com.safezonear.ui.IconWell
import com.safezonear.ui.LocalBack
import com.safezonear.ui.Metrics
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Shapes
import com.safezonear.ui.TipCallout
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json

private enum class Panel {
    Furniture, Room;

    val title: String get() = if (this == Furniture) tr(R.string.furniture) else tr(R.string.room)
}

/** Draw a room by hand: set its size, add windows and doors, and drag furniture to where it stands. */
@Composable
fun DrawRoomScreen() {
    val router = LocalRouter.current
    val back = LocalBack.current
    val scope = rememberCoroutineScope()
    val view = LocalView.current
    var draft by rememberSaveable(stateSaver = DraftSaver) { mutableStateOf(RoomDraft.Starter) }
    var selection by rememberSaveable { mutableStateOf<String?>(null) }
    var justAdded by remember { mutableStateOf<String?>(null) }
    var panel by rememberSaveable { mutableStateOf(Panel.Furniture) }
    var isNaming by rememberSaveable { mutableStateOf(false) }
    var isConfirmingDiscard by rememberSaveable { mutableStateOf(false) }

    fun leave() {
        if (draft.isEmpty) back?.invoke() ?: router.pop() else isConfirmingDiscard = true
    }

    /** Points out the piece that was just added. */
    fun add(change: Pair<RoomDraft, String>) {
        draft = change.first
        justAdded = change.second
        view.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        scope.launch {
            delay(1200)
            if (justAdded == change.second) justAdded = null
        }
    }

    fun select(id: String?) {
        if (id != selection) view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
        selection = id
    }

    BackHandler(!draft.isEmpty) { if (selection != null) selection = null else isConfirmingDiscard = true }

    FixedScreen(
        tr(R.string.draw_a_room_2), tr(R.string.no_scanning_needed_about_2_minutes), onBack = ::leave,
        bottomBar = { PillButton(tr(R.string.save_room), { isNaming = true }, kind = PillKind.Brand, icon = Icons.Rounded.Check, enabled = !draft.isEmpty) },
    ) {
        BoxWithConstraints(Modifier.weight(1f).widthIn(max = Metrics.maxContentWidth)) {
            // The plan keeps its room's shape, but always leaves space for the furniture below it.
            val aspect = (draft.width + 0.9f) / (draft.length + 0.9f)
            val height by animateDpAsState(((maxWidth - 60.dp) / aspect).coerceIn(200.dp, (maxHeight * 0.48f).coerceIn(200.dp, 380.dp)), Motion.lively())
            Column {
                Box(Modifier.padding(horizontal = Metrics.screenPadding).padding(top = 8.dp).fillMaxWidth().background(colors.card, Shapes.card).padding(6.dp)) {
                    DraftPlanCanvas(draft, selection, justAdded, Modifier.fillMaxWidth().height(height), onSelect = ::select) { draft = it }
                }
                AnimatedContent(
                    selection to panel, Modifier.weight(1f),
                    transitionSpec = { fadeIn(tween(220, 60)) togetherWith fadeOut(tween(120)) }, label = "panel",
                ) { (selected, shown) ->
                    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = Metrics.screenPadding).padding(top = 14.dp, bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                        val item = selected?.let(draft::item)
                        val opening = selected?.let(draft::opening)
                        when {
                            item != null -> ItemInspector(draft, item, { draft = it }, { add(it) }) { select(null) }
                            opening != null -> OpeningInspector(draft, opening, { draft = it }) { select(null) }
                            else -> {
                                ChipPicker(Panel.entries, shown, { panel = it }, segmented = true) { it.title }
                                if (shown == Panel.Furniture) FurniturePanel { add(draft.adding(it)) } else RoomPanel(draft, { draft = it }) { add(draft.adding(it)) }
                            }
                        }
                    }
                }
            }
        }
    }

    if (isNaming) NameRoomSheet(tr(R.string.name_your_room), { isNaming = false }) { name ->
        val space = newSpace(name, RoomSource.Drawing, draft.surfaces(), draft.objects())
        Services.rooms.add(space)
        isNaming = false
        router.showNewScan(space.id)
    }
    if (isConfirmingDiscard) ConfirmDialog(
        tr(R.string.discard_this_drawing), null, tr(R.string.discard_drawing), onConfirm = { isConfirmingDiscard = false; router.pop() }, onDismiss = { isConfirmingDiscard = false },
        isDestructive = true, dismiss = tr(R.string.keep_drawing),
    )
}

/** Keeps the drawing when Android stops the app in the background. */
private val DraftSaver = Saver<RoomDraft, String>(save = { Json.encodeToString(it) }, restore = { runCatching { Json.decodeFromString<RoomDraft>(it) }.getOrNull() })

@Composable
private fun FurniturePanel(onAdd: (FurnitureKind) -> Unit) {
    TipCallout(
        if (ArSupport.canScanRooms) tr(R.string.add_each_piece_of_furniture_then_drag_it_to_wher)
        else tr(R.string.this_phone_doesnt_support_ar_scanning_so_draw_th),
        Icons.Rounded.DesignServices,
    )
    FurnitureCatalog(FurnitureKind.entries, onAdd)
    Text(tr(R.string.orange_pieces_are_tall_and_can_tip_over_add_ever), style = Type.footnote, color = colors.secondary)
}

/** A grid of furniture to add. Tall pieces are orange. */
@Composable
fun FurnitureCatalog(kinds: List<FurnitureKind>, onAdd: (FurnitureKind) -> Unit) = BoxWithConstraints {
    val columns = ((maxWidth + 10.dp) / 108.dp).toInt().coerceAtLeast(2)
    val hint = tr(R.string.adds_it_to_the_plan)
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        kinds.chunked(columns).forEach { row ->
            Row(Modifier.height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                row.forEach { kind ->
                    Column(
                        Modifier.weight(1f).fillMaxHeight().pressable(label = hint) { onAdd(kind) }.background(colors.card, Shapes.inner).padding(horizontal = 6.dp, vertical = 12.dp).semantics(mergeDescendants = true) {},
                        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        IconWell(kind.icon, if (kind.isTall) colors.brand else colors.ink, 42.dp)
                        Text(kind.displayName, style = Type.caption.semibold, textAlign = TextAlign.Center, minLines = 2, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    }
                }
                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun RoomPanel(draft: RoomDraft, onChange: (RoomDraft) -> Unit, onAdd: (OpeningKind) -> Unit) {
    SectionTitle(tr(R.string.room_size))
    Card(shape = Shapes.inner, padding = 14.dp, spacing = 10.dp) {
        LengthStepper(tr(R.string.width), draft.width, RoomDraft.SIZE_RANGE, 0.1f) { onChange(draft.resizing(width = it)) }
        LengthStepper(tr(R.string.length), draft.length, RoomDraft.SIZE_RANGE, 0.1f) { onChange(draft.resizing(length = it)) }
        LengthStepper(tr(R.string.ceiling_height), draft.ceilingHeight, RoomDraft.CEILING_RANGE, 0.05f) { onChange(draft.resizing(ceilingHeight = it)) }
    }
    TipCallout(tr(R.string.no_tape_measure_walk_along_each_wall_and_count_y), Icons.AutoMirrored.Rounded.DirectionsWalk)
    SectionTitle(tr(R.string.windows_doors), Modifier.padding(top = 6.dp))
    OpeningKind.entries.forEach { kind -> OpeningRow(kind) { onAdd(kind) } }
    Text(tr(R.string.drag_windows_and_doors_along_the_walls_to_where), style = Type.footnote, color = colors.secondary)
}

@Composable
fun OpeningRow(kind: OpeningKind, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().pressable(onClick = onClick).background(colors.card, Shapes.inner).padding(14.dp).semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically,
) {
    IconWell(kind.icon, if (kind.isGlass) colors.blue else colors.ink, 44.dp)
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(tr(R.string.add, kind.displayName), style = Type.headline)
        Text(kind.detail, style = Type.footnote, color = colors.secondary)
    }
    Icon(Icons.Rounded.AddCircle, null, Modifier.size(24.dp), colors.brand)
}

/** A length with minus and plus. Holding a button keeps changing it. */
@Composable
fun LengthStepper(title: String, value: Float, range: ClosedFloatingPointRange<Float>, step: Float, onChange: (Float) -> Unit) =
    StepperRow(title, Format.length(value), canDecrease = value > range.start + 0.001f, canIncrease = value < range.endInclusive - 0.001f) { direction ->
        onChange((((value + direction * step) / step).roundToInt() * step).coerceIn(range))
    }

@Composable
private fun InspectorHeader(title: String, icon: ImageVector, tint: Color, onDone: () -> Unit) = Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
    IconWell(icon, tint, 40.dp)
    Text(title, Modifier.weight(1f).semantics { heading() }, style = Type.headline)
    PillButton(tr(R.string.done), onDone, kind = PillKind.Primary, compact = true)
}

@Composable
private fun ItemInspector(draft: RoomDraft, item: RoomDraft.Item, onChange: (RoomDraft) -> Unit, onAdd: (Pair<RoomDraft, String>) -> Unit, onDone: () -> Unit) {
    InspectorHeader(item.kind.displayName, item.kind.icon, if (item.kind.isTall) colors.brand else colors.ink, onDone)
    Card(shape = Shapes.inner, padding = 14.dp, spacing = 10.dp) {
        LengthStepper(tr(R.string.width), item.width, 0.2f..max(draft.width, draft.length), 0.05f) { onChange(draft.resizingItem(item.id, width = it)) }
        if (item.kind.hasAdjustableDepth) LengthStepper(tr(R.string.depth), item.depth, 0.2f..3f, 0.05f) { onChange(draft.resizingItem(item.id, depth = it)) }
        LengthStepper(tr(R.string.height), item.height, 0.1f..max(draft.maxHeight(item), 0.1f), 0.05f) { onChange(draft.resizingItem(item.id, height = it)) }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        if (item.kind.placement != FurnitureKind.Placement.Wall) PillButton(tr(R.string.turn), { onChange(draft.rotatingItem(item.id)) }, kind = PillKind.Secondary, compact = true, icon = Icons.AutoMirrored.Rounded.RotateRight)
        PillButton(tr(R.string.add_another), {
            val (added, id) = draft.adding(item.kind)
            onAdd(added.resizingItem(id, item.width, item.depth, item.height) to id)
        }, kind = PillKind.Secondary, compact = true, icon = Icons.Rounded.LibraryAdd)
        Spacer(Modifier.weight(1f))
        DeleteButton(tr(R.string.delete_2, item.kind.displayName)) { onChange(draft.removing(item.id)); onDone() }
    }
    Text(tr(R.string.drag_it_on_the_plan_to_where_it_stands_it_snaps), style = Type.footnote, color = colors.secondary)
}

@Composable
private fun OpeningInspector(draft: RoomDraft, opening: RoomDraft.Opening, onChange: (RoomDraft) -> Unit, onDone: () -> Unit) {
    InspectorHeader(opening.kind.displayName, opening.kind.icon, if (opening.kind.isGlass) colors.blue else colors.ink, onDone)
    Card(shape = Shapes.inner, padding = 14.dp) {
        LengthStepper(tr(R.string.width), opening.width, 0.4f..max(draft.wallLength(opening.wall) - 0.1f, 0.4f), 0.05f) { onChange(draft.resizingOpening(opening.id, it)) }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(tr(R.string.drag_it_along_the_walls_to_where_it_is), Modifier.weight(1f), style = Type.footnote, color = colors.secondary)
        DeleteButton(tr(R.string.delete_2, opening.kind.displayName)) { onChange(draft.removing(opening.id)); onDone() }
    }
}

@Composable
private fun DeleteButton(description: String, onClick: () -> Unit) = CircleButton(Icons.Rounded.DeleteOutline, description, onClick, background = colors.red.copy(alpha = 0.12f), tint = colors.red)
