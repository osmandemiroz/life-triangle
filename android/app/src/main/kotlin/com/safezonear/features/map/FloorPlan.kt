package com.safezonear.features.map

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.data.ScannedSpace
import com.safezonear.data.with
import com.safezonear.model.HazardKind
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.SafetyTier
import com.safezonear.model.Vec2
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.ZoneNumberBadge
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.round
import kotlin.math.roundToInt
import kotlin.math.sin

val windowBlue = Color(0xFF32ADE6)

/** What a floor plan shows. */
data class FloorPlanContent(
    val walls: List<Element> = emptyList(),
    val windows: List<Element> = emptyList(),
    val doors: List<Element> = emptyList(),
    val objects: List<Item> = emptyList(),
    val protectionZones: List<Zone> = emptyList(),
    val hazards: List<Hazard> = emptyList(),
) {
    data class Element(val id: String, val footprint: OrientedRect2D)
    data class Item(val id: String, val footprint: OrientedRect2D, val category: RoomObjectCategory)
    data class Zone(val id: String, val footprint: OrientedRect2D, val tier: SafetyTier, val number: Int)
    data class Hazard(val id: String, val footprint: OrientedRect2D, val kind: HazardKind)

    val isEmpty: Boolean get() = walls.isEmpty() && objects.isEmpty()

    /** The wall orientation the plan is turned to, so the room appears square to the screen. */
    val alignmentYaw: Float get() = walls.maxByOrNull { it.footprint.halfWidth }?.footprint?.yaw ?: 0f

    /** What defines the visible extent of the room. Hazard areas are left out: a window's reaches outside. */
    val boundingFootprints: List<OrientedRect2D>
        get() = (walls.map { it.footprint } + objects.map { it.footprint }).ifEmpty { protectionZones.map { it.footprint } + hazards.map { it.footprint } }

    companion object {
        fun of(space: ScannedSpace): FloorPlanContent {
            fun elements(matches: (RoomSurfaceKind) -> Boolean) = space.surfaces.filter { matches(it.kind) }.map { Element(it.id, it.footprint) }
            return FloorPlanContent(
                walls = elements { it == RoomSurfaceKind.Wall },
                windows = elements { it == RoomSurfaceKind.Window },
                doors = elements { it.isDoor || it == RoomSurfaceKind.Opening },
                objects = space.objects.map { Item(it.id, it.footprint, it.category) },
                protectionZones = space.protectionZones.mapIndexed { index, zone -> Zone(zone.id, zone.footprint, zone.type.tier, index + 1) },
                hazards = space.sortedHazardZones.map { Hazard(it.id, it.footprint, it.kind) },
            )
        }
    }
}

/** Fits a room, seen from above, into a rectangle on screen, and maps points both ways. */
class FloorPlanProjection(footprints: List<OrientedRect2D>, alignmentYaw: Float, size: Size, padding: Float) {
    /** The smallest turn that makes the reference wall horizontal or vertical. */
    val rotation: Float = (PI / 2).toFloat().let { quarter -> alignmentYaw - quarter * round(alignmentYaw / quarter) }

    /** Pixels per meter. */
    val scale: Float
    private val minPlan: Vec2
    private val offset: Offset

    init {
        val points = footprints.flatMap { it.corners }.map { rotate(it, rotation) }
        val minX = points.minOfOrNull { it.x } ?: -1f
        val maxX = points.maxOfOrNull { it.x } ?: 1f
        val minZ = points.minOfOrNull { it.y } ?: -1f
        val maxZ = points.maxOfOrNull { it.y } ?: 1f
        val width = max(maxX - minX, 0.5f)
        val depth = max(maxZ - minZ, 0.5f)
        scale = min(max(size.width - padding * 2, 1f) / width, max(size.height - padding * 2, 1f) / depth)
        minPlan = Vec2(minX, minZ)
        offset = Offset((size.width - width * scale) / 2, (size.height - depth * scale) / 2)
    }

    fun point(plan: Vec2): Offset {
        val p = rotate(plan, rotation)
        return Offset(offset.x + (p.x - minPlan.x) * scale, offset.y + (p.y - minPlan.y) * scale)
    }

    /** A place on screen back to room X/Z in meters. */
    fun planPoint(view: Offset): Vec2 = rotate(Vec2((view.x - offset.x) / scale + minPlan.x, (view.y - offset.y) / scale + minPlan.y), -rotation)

    fun path(rect: OrientedRect2D): Path = polygon(rect.corners.map(::point))

    /** The two ends of a thin panel's center line. */
    fun centerLine(rect: OrientedRect2D): Pair<Offset, Offset> {
        val axis = rect.axisX * rect.halfWidth
        return point(rect.center2 - axis) to point(rect.center2 + axis)
    }

    fun center(rect: OrientedRect2D): Offset = point(rect.center2)

    companion object {
        fun rotate(p: Vec2, angle: Float): Vec2 {
            val c = cos(angle)
            val s = sin(angle)
            return Vec2(p.x * c - p.y * s, p.x * s + p.y * c)
        }
    }
}

fun polygon(points: List<Offset>) = Path().apply {
    points.forEachIndexed { index, p -> if (index == 0) moveTo(p.x, p.y) else lineTo(p.x, p.y) }
    close()
}

enum class SafetyMapFilter {
    Protection, Hazards, All;

    val title: String
        get() = when (this) {
            Protection -> tr(R.string.protection)
            Hazards -> tr(R.string.hazards)
            All -> tr(R.string.all)
        }
    val showsProtection get() = this != Hazards
    val showsHazards get() = this != Protection
}

/** The area the user tapped, on the floor plan or in AR. */
data class ZoneSelection(val id: String, val isHazard: Boolean)

/**
 * The room from above. Pass [onSelect] to make the areas tappable, or [highlightedId] to point out one
 * object or wall.
 */
@Composable
fun FloorPlan(
    content: FloorPlanContent,
    modifier: Modifier = Modifier,
    filter: SafetyMapFilter = SafetyMapFilter.All,
    highlightedId: String? = null,
    showsZones: Boolean = true,
    showsLabels: Boolean = true,
    selection: ZoneSelection? = null,
    onSelect: ((ZoneSelection?) -> Unit)? = null,
) {
    val summary = tr(R.string.floor_plan_with_protection_spots_and_hazard_area, content.protectionZones.size, content.hazards.size)
    // A plan is a drawing of a real place: it never mirrors in right-to-left languages.
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(modifier.clearAndSetSemantics { contentDescription = summary; role = Role.Image }) {
            val density = LocalDensity.current
            val size = Size(constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat())
            val projection = remember(content, size, showsLabels) {
                FloorPlanProjection(content.boundingFootprints, content.alignmentYaw, size, with(density) { (if (showsLabels) 28.dp else 14.dp).toPx() })
            }
            val outline = remember(projection) { ConvexHull.of(content.walls.flatMap { it.footprint.corners }.map(projection::point)).takeIf { it.size >= 3 }?.let(::polygon) }
            val palette = colors
            val select by rememberUpdatedState(onSelect)
            Canvas(
                Modifier.fillMaxSize().then(
                    if (onSelect == null) Modifier else Modifier.pointerInput(projection, filter) {
                        detectTapGestures { select?.invoke(content.hit(projection.planPoint(it), filter)) }
                    },
                ),
            ) { drawPlan(content, projection, outline, palette, filter, highlightedId, showsZones, selection) }
            if (showsLabels) {
                if (showsZones && filter.showsHazards) content.hazards.forEach { hazard ->
                    // A hazard area can extend past the walls; its icon stays inside them.
                    val inset = with(density) { 12.dp.toPx() }
                    val bounds = outline?.getBounds()
                    val center = projection.center(hazard.footprint).let { c ->
                        if (bounds == null || bounds.width < inset * 2 || bounds.height < inset * 2) c
                        else Offset(c.x.coerceIn(bounds.left + inset, bounds.right - inset), c.y.coerceIn(bounds.top + inset, bounds.bottom - inset))
                    }
                    Marker(center, 20.dp) {
                        Box(Modifier.size(20.dp).background(palette.red, CircleShape), Alignment.Center) { Icon(Symbols.of(hazard.kind), null, Modifier.size(12.dp), Color.White) }
                    }
                }
                if (showsZones && filter.showsProtection) content.protectionZones.forEach { zone -> Marker(projection.center(zone.footprint), 26.dp) { ZoneNumberBadge(zone.number, palette.tint(zone.tier)) } }
                ScaleBar(projection.scale, Modifier.align(Alignment.BottomStart))
            }
        }
    }
}

/** Centers a small label on a point of the plan. */
@Composable
fun Marker(center: Offset, size: Dp, content: @Composable () -> Unit) {
    val half = with(LocalDensity.current) { size.toPx() / 2 }
    Box(Modifier.offset { IntOffset((center.x - half).roundToInt(), (center.y - half).roundToInt()) }) { content() }
}

/** The smallest area under a tap, protection spots first. */
internal fun FloorPlanContent.hit(point: Vec2, filter: SafetyMapFilter): ZoneSelection? {
    if (filter.showsProtection) {
        protectionZones.filter { it.footprint.containsPoint(point.x, point.y) }.minByOrNull { it.footprint.footprintAreaSquareMeters }?.let { return ZoneSelection(it.id, isHazard = false) }
    }
    if (filter.showsHazards) {
        hazards.filter { it.footprint.containsPoint(point.x, point.y) }.minByOrNull { it.footprint.footprintAreaSquareMeters }?.let { return ZoneSelection(it.id, isHazard = true) }
    }
    return null
}

private fun DrawScope.drawPlan(
    content: FloorPlanContent, projection: FloorPlanProjection, outline: Path?, palette: AppColors, filter: SafetyMapFilter,
    highlightedId: String?, showsZones: Boolean, selection: ZoneSelection?,
) {
    val isSpotlighting = highlightedId != null
    val gray = Color(0xFF8E8E93)
    if (outline != null) drawPath(outline, palette.secondary.copy(alpha = if (palette.isDark) 0.16f else 0.09f))

    if (showsZones && filter.showsHazards) {
        val drawHazards: DrawScope.() -> Unit = {
            content.hazards.forEach { hazard ->
                val path = projection.path(hazard.footprint)
                val isSelected = selection == ZoneSelection(hazard.id, isHazard = true)
                drawPath(path, palette.red.copy(alpha = if (isSelected) 0.34f else 0.16f))
                drawPath(path, palette.red.copy(alpha = 0.7f), style = Stroke((if (isSelected) 2.5.dp else 1.dp).toPx(), pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx()))))
            }
        }
        if (outline != null) clipPath(outline) { drawHazards() } else drawHazards()
    }

    content.objects.forEach { item ->
        val path = projection.path(item.footprint)
        val isHighlighted = item.id == highlightedId
        drawPath(path, if (isHighlighted) palette.blue.copy(alpha = 0.45f) else gray.copy(alpha = if (isSpotlighting) 0.12f else 0.28f))
        drawPath(path, if (isHighlighted) palette.blue else gray.copy(alpha = if (isSpotlighting) 0.35f else 0.7f), style = Stroke((if (isHighlighted) 2.5.dp else 1.dp).toPx()))
    }

    if (showsZones && filter.showsProtection) content.protectionZones.forEach { zone ->
        val path = projection.path(zone.footprint)
        val isSelected = selection == ZoneSelection(zone.id, isHazard = false)
        val tint = palette.tint(zone.tier)
        drawPath(path, tint.copy(alpha = if (isSelected) 0.55f else 0.35f))
        drawPath(path, tint, style = Stroke((if (isSelected) 3.dp else 1.5.dp).toPx()))
    }

    val wallWidth = max(3.dp.toPx(), 0.12f * projection.scale)
    val extra = 1.dp.toPx()
    fun line(rect: OrientedRect2D, color: Color, width: Float, cap: StrokeCap = StrokeCap.Butt, effect: PathEffect? = null) {
        val (a, b) = projection.centerLine(rect)
        drawLine(color, a, b, width, cap, effect)
    }
    content.walls.forEach { wall ->
        val isHighlighted = wall.id == highlightedId
        line(wall.footprint, if (isHighlighted) palette.blue else palette.text.copy(alpha = if (isSpotlighting) 0.35f else 0.85f), if (isHighlighted) wallWidth + 3 * extra else wallWidth, StrokeCap.Round)
    }
    content.windows.forEach { line(it.footprint, windowBlue, wallWidth + extra) }
    content.doors.forEach {
        line(it.footprint, palette.card, wallWidth + extra)
        line(it.footprint, Color(0xCCA2845E), 2.dp.toPx(), effect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx())))
    }
}

@Composable
private fun ScaleBar(scale: Float, modifier: Modifier) = with(LocalDensity.current) {
    val meters = if (scale.toDp() > 60.dp) 1 else 2
    Column(modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(Format.meters(meters.toDouble(), 0), style = Type.caption2.semibold, color = colors.secondary)
        Box(Modifier.width((meters * scale).toDp()).height(2.dp).background(colors.secondary))
    }
}

@Composable
fun FloorPlanLegend(modifier: Modifier = Modifier) = FlowRow(modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
    listOf(colors.emerald to tr(R.string.protection), colors.amber to tr(R.string.verify_first), colors.red to tr(R.string.avoid), windowBlue to tr(R.string.window)).forEach { (color, title) ->
        Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(12.dp).background(color, RoundedCornerShape(3.dp)))
            Text(title, style = Type.caption, color = colors.secondary)
        }
    }
}

object ConvexHull {
    /** Andrew's monotone chain. Returns the hull in counter-clockwise order. */
    fun of(points: List<Offset>): List<Offset> {
        val sorted = points.sortedWith(compareBy({ it.x }, { it.y }))
        if (sorted.size < 3) return sorted
        fun cross(o: Offset, a: Offset, b: Offset) = (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        fun chain(points: List<Offset>): List<Offset> {
            val hull = mutableListOf<Offset>()
            for (p in points) {
                while (hull.size >= 2 && cross(hull[hull.size - 2], hull.last(), p) <= 0) hull.removeAt(hull.lastIndex)
                hull += p
            }
            return hull.dropLast(1)
        }
        return chain(sorted) + chain(sorted.reversed())
    }
}
