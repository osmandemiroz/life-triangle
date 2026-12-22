package com.safezonear.features.draw

import androidx.compose.animation.core.animateOffsetAsState
import androidx.compose.animation.core.snap
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.max
import androidx.compose.ui.unit.min
import com.safezonear.R
import com.safezonear.data.with
import com.safezonear.features.learn.icon
import com.safezonear.model.Vec2
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Motion
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Where a room lies on the canvas: as large as fits, with a margin for the wall lengths. */
private class PlanLayout(draft: RoomDraft, val width: Float, val height: Float, val margin: Float) {
    val scale = min(max(width - margin * 2, 1f) / draft.width, max(height - margin * 2, 1f) / draft.length)
    fun point(x: Float, z: Float) = Offset(width / 2 + x * scale, height / 2 + z * scale)
}

/** The room from above, with furniture, windows, and doors to drag around. */
@Composable
internal fun DraftPlanCanvas(draft: RoomDraft, selection: String?, highlighted: String?, modifier: Modifier, onSelect: (String?) -> Unit, onChange: (RoomDraft) -> Unit) {
    val label = tr(R.string.room_plan)
    // A plan is a drawing, not text: it never mirrors in right-to-left languages.
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(modifier.semantics { contentDescription = label }) {
            val layout = PlanLayout(draft, constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat(), with(LocalDensity.current) { 26.dp.toPx() })
            FloorAndWalls(draft, layout) { onSelect(null) }
            draft.items.sortedBy {
                when {
                    it.id == selection -> 3
                    it.kind.placement == FurnitureKind.Placement.Ceiling -> 0
                    it.kind.placement == FurnitureKind.Placement.Wall -> 2
                    else -> 1
                }
            }.forEach { item -> key(item.id) { ItemView(draft, item, layout, item.id == selection, item.id == selection || item.id == highlighted, onSelect, onChange) } }
            draft.openings.forEach { opening -> key(opening.id) { OpeningView(draft, opening, layout, opening.id == selection, opening.id == selection || opening.id == highlighted, onSelect, onChange) } }
        }
    }
}

@Composable
private fun FloorAndWalls(draft: RoomDraft, layout: PlanLayout, onTap: () -> Unit) {
    val palette = colors
    val measurer = rememberTextMeasurer()
    val style = Type.caption2.semibold.copy(color = colors.secondary, fontFeatureSettings = "tnum")
    val width = Format.length(draft.width)
    val length = Format.length(draft.length)
    Canvas(Modifier.fillMaxSize().pointerInput(Unit) { detectTapGestures { onTap() } }.clearAndSetSemantics {}) {
        val origin = layout.point(-draft.width / 2, -draft.length / 2)
        val room = Rect(origin, Size(draft.width * layout.scale, draft.length * layout.scale))
        drawRect(palette.planFloor, room.topLeft, room.size)

        // A half-meter grid, to judge distances by.
        var x = 0.5f
        while (x < draft.width) {
            drawLine(palette.hairline, Offset(origin.x + x * layout.scale, room.top), Offset(origin.x + x * layout.scale, room.bottom), 1.dp.toPx())
            x += 0.5f
        }
        var z = 0.5f
        while (z < draft.length) {
            drawLine(palette.hairline, Offset(room.left, origin.y + z * layout.scale), Offset(room.right, origin.y + z * layout.scale), 1.dp.toPx())
            z += 0.5f
        }

        val wall = max(RoomDraft.WALL_THICKNESS * layout.scale, 4.dp.toPx())
        val outer = room.inflate(wall / 2)
        drawRect(palette.ink, outer.topLeft, outer.size, style = Stroke(wall))

        // Door swings, so nothing is put in a doorway by accident.
        for (door in draft.openings) {
            if (door.kind == OpeningKind.Window) continue
            val hinge = draft.point(door.wall, door.offset - door.width / 2)
            val pivot = layout.point(hinge.x, hinge.y)
            val radius = door.width * layout.scale
            val start = when (door.wall) {
                RoomDraft.WallSide.Top, RoomDraft.WallSide.Left -> 0f
                RoomDraft.WallSide.Bottom -> -90f
                RoomDraft.WallSide.Right -> 90f
            }
            val corner = pivot - Offset(radius, radius)
            val size = Size(radius * 2, radius * 2)
            drawArc(if (door.kind.isGlass) palette.blue.copy(alpha = 0.08f) else palette.ink.copy(alpha = 0.05f), start, 90f, true, corner, size)
            drawArc(palette.secondary.copy(alpha = 0.5f), start, 90f, true, corner, size, style = Stroke(1.dp.toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 3.dp.toPx()))))
        }

        val top = measurer.measure(width, style)
        drawText(top, topLeft = Offset(size.width / 2 - top.size.width / 2, room.top - wall - top.size.height - 2.dp.toPx()))
        val side = measurer.measure(length, style)
        val center = Offset(room.left - wall - side.size.height / 2 - 2.dp.toPx(), size.height / 2)
        rotate(-90f, center) { drawText(side, topLeft = center - Offset(side.size.width / 2f, side.size.height / 2f)) }
    }
}

/**
 * Follows a finger from where the piece was. [move] gets the position in meters; `isDropped` is true
 * once, at the end, when the piece may snap to a wall.
 */
@Composable
private fun Modifier.planDrag(start: Vec2, scale: Float, onStart: () -> Unit, move: (x: Float, z: Float, isDropped: Boolean) -> Unit): Modifier {
    val origin by rememberUpdatedState(start)
    val currentScale by rememberUpdatedState(scale)
    val begin by rememberUpdatedState(onStart)
    val report by rememberUpdatedState(move)
    return pointerInput(Unit) {
        var from = Vec2(0f, 0f)
        var moved = Offset.Zero
        detectDragGestures(
            onDragStart = { from = origin; moved = Offset.Zero; begin() },
            onDragEnd = { report(from.x + moved.x / currentScale, from.y + moved.y / currentScale, true) },
            onDragCancel = { report(from.x + moved.x / currentScale, from.y + moved.y / currentScale, true) },
        ) { change, amount ->
            change.consume()
            moved += amount
            report(from.x + moved.x / currentScale, from.y + moved.y / currentScale, false)
        }
    }
}

/**
 * A piece at a spot on the plan, with a touch area at least 40 dp across around it. It is placed in
 * the layout phase. Under a finger it follows exactly; when dropped it glides to where it snaps.
 */
@Composable
private fun Piece(center: Offset, isDragged: Boolean, width: Dp, height: Dp, modifier: Modifier, content: @Composable () -> Unit) {
    val touch = DpSize(max(width, 40.dp), max(height, 40.dp))
    val glide by animateOffsetAsState(center, if (isDragged || LocalReduceMotion.current) snap() else Motion.lively(), label = "piece")
    Box(
        Modifier.offset { IntOffset((glide.x - touch.width.toPx() / 2).roundToInt(), (glide.y - touch.height.toPx() / 2).roundToInt()) }.size(touch).then(modifier),
        Alignment.Center,
    ) { Box(Modifier.size(width, height), Alignment.Center) { content() } }
}

@Composable
private fun ItemView(draft: RoomDraft, item: RoomDraft.Item, layout: PlanLayout, isSelected: Boolean, isHighlighted: Boolean, onSelect: (String?) -> Unit, onChange: (RoomDraft) -> Unit) {
    val density = LocalDensity.current
    val width = with(density) { max((item.planWidth * layout.scale).toDp(), 6.dp) }
    val height = with(density) { max((item.planDepth * layout.scale).toDp(), 6.dp) }
    val short = min(width, height)
    val isCeiling = item.kind.placement == FurnitureKind.Placement.Ceiling
    val radius = if (isCeiling) short / 2 else 5.dp
    val tint = if (isHighlighted) colors.brand else if (item.kind.isTall) colors.brand.copy(alpha = 0.7f) else colors.ink.copy(alpha = 0.75f)
    val fill = if (isCeiling) Color.Transparent else if (item.kind.isTall) colors.planTall else colors.card
    val name = item.kind.displayName
    val size = tr(R.string.by, Format.length(item.width), Format.length(item.depth))
    var isDragged by remember { mutableStateOf(false) }
    val moves = listOf(tr(R.string.move_left) to Vec2(-0.25f, 0f), tr(R.string.move_right) to Vec2(0.25f, 0f), tr(R.string.move_up) to Vec2(0f, -0.25f), tr(R.string.move_down) to Vec2(0f, 0.25f))

    Piece(
        layout.point(item.centerX, item.centerZ), isDragged, width, height,
        Modifier
            .planDrag(Vec2(item.centerX, item.centerZ), layout.scale, { isDragged = true; onSelect(item.id) }) { x, z, isDropped ->
                if (isDropped) isDragged = false
                onChange(draft.movingItem(item.id, x, z, isDropped))
            }
            .clickable(null, null, role = Role.Button) { onSelect(if (isSelected) null else item.id) }
            .semantics {
                contentDescription = name
                stateDescription = size
                selected = isSelected
                customActions = moves.map { (title, by) -> CustomAccessibilityAction(title) { onChange(draft.movingItem(item.id, item.centerX + by.x, item.centerZ + by.y, true)); true } }
            },
    ) {
        Canvas(Modifier.fillMaxSize()) {
            val corner = CornerRadius(radius.toPx())
            val line = (if (isHighlighted) 2.5.dp else 1.5.dp).toPx()
            if (isHighlighted) drawRoundRect(tint.copy(alpha = 0.18f), Offset(-4.dp.toPx(), -4.dp.toPx()), Size(this.size.width + 8.dp.toPx(), this.size.height + 8.dp.toPx()), CornerRadius(radius.toPx() + 4.dp.toPx()))
            drawRoundRect(fill, cornerRadius = corner)
            drawRoundRect(tint, Offset(line / 2, line / 2), Size(this.size.width - line, this.size.height - line), corner, Stroke(line, pathEffect = if (isCeiling) PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx())) else null))
        }
        if (short >= 16.dp) Icon(item.kind.icon, null, Modifier.size(min(short * 0.62f, 24.dp)), if (isHighlighted) colors.brand else colors.secondary)
    }
}

@Composable
private fun OpeningView(draft: RoomDraft, opening: RoomDraft.Opening, layout: PlanLayout, isSelected: Boolean, isHighlighted: Boolean, onSelect: (String?) -> Unit, onChange: (RoomDraft) -> Unit) {
    val density = LocalDensity.current
    val isVertical = opening.wall.isVertical
    val along = with(density) { (opening.width * layout.scale).toDp() }
    val across = with(density) { max((RoomDraft.WALL_THICKNESS * layout.scale).toDp(), 4.dp) } + 4.dp
    val point = draft.point(opening.wall, opening.offset)
    val fill = if (opening.kind.isGlass) colors.blue else colors.planFloor
    val border = if (isHighlighted) colors.brand else if (opening.kind.isGlass) colors.blue else colors.ink
    val name = opening.kind.displayName
    val size = Format.length(opening.width)
    var isDragged by remember { mutableStateOf(false) }
    Piece(
        layout.point(point.x, point.y), isDragged, if (isVertical) across else along, if (isVertical) along else across,
        Modifier
            .planDrag(point, layout.scale, { isDragged = true; onSelect(opening.id) }) { x, z, isDropped ->
                if (isDropped) isDragged = false
                onChange(draft.movingOpening(opening.id, x, z))
            }
            .clickable(null, null, role = Role.Button) { onSelect(if (isSelected) null else opening.id) }
            .semantics { contentDescription = name; stateDescription = size; selected = isSelected },
    ) {
        Canvas(Modifier.fillMaxSize()) {
            val corner = CornerRadius(min(this.size.width, this.size.height) / 2)
            val line = (if (isHighlighted) 2.5.dp else 1.5.dp).toPx()
            drawRoundRect(fill, cornerRadius = corner)
            drawRoundRect(border, Offset(line / 2, line / 2), Size(this.size.width - line, this.size.height - line), corner, Stroke(line))
            val inset = 4.dp.toPx()
            if (opening.kind.isGlass) {
                if (isVertical) drawLine(Color.White.copy(alpha = 0.85f), Offset(this.size.width / 2, inset), Offset(this.size.width / 2, this.size.height - inset), 1.5.dp.toPx())
                else drawLine(Color.White.copy(alpha = 0.85f), Offset(inset, this.size.height / 2), Offset(this.size.width - inset, this.size.height / 2), 1.5.dp.toPx())
            }
        }
    }
}
