package com.safezonear.features.scan

import android.content.Context
import android.view.HapticFeedbackConstants
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.CenterFocusWeak
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.RemoveModerator
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material.icons.rounded.ViewInAr
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.features.map.ExplanationSheet
import com.safezonear.features.map.SafetyMapFilter
import com.safezonear.features.map.ZoneSelection
import com.safezonear.features.map.polygon
import com.safezonear.gl.ArBatch
import com.safezonear.gl.ArView
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.ProtectionZone
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.SafetyTier
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.CircleButton
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.TextAction
import com.safezonear.ui.Type
import com.safezonear.ui.ZoneBadge
import com.safezonear.ui.ZoneNumberBadge
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlinx.coroutines.flow.firstOrNull

/** Lines a saved room up with the real one, then draws its protection spots and hazards in it. */
private class ArSafetyModel(context: Context, private val space: ScannedSpace, private val density: Float, private val animates: Boolean) {
    val reference: RoomAlignment.Reference? = RoomAlignment.reference(space.surfaces)
    val zones: List<ProtectionZone> = space.protectionZones

    var firstMark: Vec2? by mutableStateOf(null)
        private set
    var alignment: RoomAlignment? by mutableStateOf(null)
        private set

    /** How far off the last pair of marks was, m. */
    var mismatch: Float? by mutableStateOf(null)
        private set
    var target: Vec2? by mutableStateOf(null)
        private set
    var filter: SafetyMapFilter by mutableStateOf(SafetyMapFilter.All)
    var selection: ZoneSelection? by mutableStateOf(null)

    val controller = ArController(context) { view -> draw(view) }

    fun mark(): Boolean {
        val at = target ?: return false
        val reference = reference ?: return false
        controller.isOriginLocked = true
        val first = firstMark
        if (first == null) {
            firstMark = at
            mismatch = null
            return true
        }
        when (val result = RoomAlignment.match(reference, first, at)) {
            is RoomAlignment.Result.Aligned -> alignment = result.alignment
            is RoomAlignment.Result.Mismatch -> {
                mismatch = result.difference
                firstMark = null
            }
        }
        return true
    }

    fun restart() {
        firstMark = null
        alignment = null
        mismatch = null
        selection = null
    }

    fun select(x: Float, y: Float) {
        val alignment = alignment ?: return
        val hit = controller.view?.ray(x, y)?.atHeight(0f) ?: return
        val point = alignment.reversed(hit.onFloor)
        fun nearest(areas: List<Pair<String, OrientedRect2D>>) = areas.filter { it.second.expanded(0.08f).containsPoint(point.x, point.y) }.minByOrNull { it.second.footprintAreaSquareMeters }?.first
        selection = nearest(if (filter.showsProtection) zones.map { it.id to it.footprint } else emptyList())?.let { ZoneSelection(it, isHazard = false) }
            ?: nearest(if (filter.showsHazards) space.hazardZones.map { it.id to it.footprint } else emptyList())?.let { ZoneSelection(it, isHazard = true) }
    }

    /** Where a label over an area floats. */
    fun labelPoint(area: OrientedRect2D, height: Float): Vec3 = alignment?.apply(area.center2).let { Vec3(it?.x ?: 0f, height, it?.y ?: 0f) }

    private fun ArBatch.draw(view: ArView) {
        val alignment = alignment
        val line = 2.2f * density
        if (alignment == null) {
            val hit = view.ray().atHeight(0f)?.takeIf { it.distanceTo(view.position) < 8f }
            target = hit?.onFloor
            firstMark?.let { first ->
                val from = Vec3(first.x, 0f, first.y)
                if (hit != null) line(from, hit, BRAND, line * 1.3f)
                dot(from, 7 * density, Color.White)
                dot(from, 4.5f * density, BRAND)
            }
            if (hit != null) {
                ring(hit, 0.09f, BRAND, line)
                dot(hit, 7 * density, Color.White)
                dot(hit, 4.5f * density, BRAND)
            }
            return
        }
        val transform = alignment.transform
        fun corners(area: OrientedRect2D, y: Float, grow: Float = 1f) = area.copy(halfWidth = area.halfWidth * grow, halfDepth = area.halfDepth * grow).corners.map { transform.transformPoint(Vec3(it.x, y, it.y)) }

        if (filter.showsHazards) for (hazard in space.hazardZones) {
            val area = hazard.footprint
            val isSelected = selection?.id == hazard.id
            fill(corners(area, 0.008f), RED.copy(alpha = if (isSelected) 0.38f else 0.22f))
            val stripes = max(3, (area.halfWidth * 2 / 0.3f).toInt())
            for (index in 0 until stripes) {
                val along = area.axisX * (area.halfWidth * (2f * index / (stripes - 1) - 1))
                val from = area.center2 + along - area.axisZ * area.halfDepth
                val to = area.center2 + along + area.axisZ * area.halfDepth
                line(transform.transformPoint(Vec3(from.x, 0.01f, from.y)), transform.transformPoint(Vec3(to.x, 0.01f, to.y)), RED.copy(alpha = 0.6f), line * 0.8f)
            }
            loop(corners(area, 0.01f), RED, if (isSelected) line * 1.5f else line)
        }
        if (filter.showsProtection) for (zone in zones) {
            val area = zone.footprint
            val tint = AppColors.Dark.tint(zone.type.tier)
            val isSelected = selection?.id == zone.id
            val pulse = if (animates) 1.0175f + 0.0175f * sin(System.nanoTime() / 1e9 * PI / 1.8).toFloat() else 1f
            fill(corners(area, 0.012f, pulse), tint.copy(alpha = if (isSelected) 0.45f else 0.3f))
            loop(corners(area, 0.014f, pulse), tint, if (isSelected) line * 1.6f else line)
            val height = beamHeight(area)
            corners(area, 0f).forEach { line(it, it + Vec3(0f, height, 0f), tint.copy(alpha = 0.6f), line) }
        }
    }

    companion object {
        private val BRAND = Color(0xFFFF8F4D)
        private val RED = Color(0xFFF55C4F)
        fun beamHeight(area: OrientedRect2D) = area.verticalExtent.coerceIn(0.4f, 1.4f)
    }
}

@Composable
fun ArSafetyScreen(spaceId: String) {
    val router = LocalRouter.current
    val space = Services.rooms.space(spaceId) ?: return
    val context = LocalContext.current
    val view = LocalView.current
    val density = LocalDensity.current.density
    val reduceMotion = LocalReduceMotion.current
    val model = remember { ArSafetyModel(context.applicationContext, space, density, !reduceMotion) }
    val permission = rememberCameraPermission()
    var explanation by remember { mutableStateOf<ZoneSelection?>(null) }
    DisposableEffect(model) { onDispose { model.controller.close() } }

    CameraColors {
        Box(Modifier.fillMaxSize().background(Color.Black)) {
            if (permission.isGranted) {
                ArCameraView(model.controller, Modifier.fillMaxSize().pointerInput(model) { detectTapGestures { model.select(it.x, it.y) } })
                if (model.alignment != null && model.controller.status == ArStatus.Tracking) ZoneLabels(model, space)
            }
            Column(Modifier.fillMaxSize().safeDrawingPadding().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Row(Modifier.widthIn(max = 560.dp).fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    CircleButton(Icons.Rounded.Close, tr(R.string.close), router::dismissCover, size = 46.dp, background = Color(0xB8141416), tint = Color.White)
                    Column(Modifier.weight(1f).cameraGlass(RoundedCornerShape(16.dp)).padding(horizontal = 14.dp, vertical = 8.dp)) {
                        Text(space.name, Modifier.semantics { heading() }, style = Type.headline, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(tr(R.string.preparedness_view), style = Type.caption, color = colors.secondary)
                    }
                }
                if (permission.isGranted) Box(Modifier.widthIn(max = 560.dp)) { StatusBanner(model) }
                Spacer(Modifier.weight(1f))
                Column(Modifier.widthIn(max = 560.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    when {
                        !permission.isGranted -> if (permission.isBlocked) CameraBlockedCard() else Card(spacing = 12.dp) {
                            Text(tr(R.string.safezone_ar_needs_the_camera_to_see_your_room_vi), style = Type.subheadline)
                            PillButton(tr(R.string.t_continue), permission.request, kind = PillKind.Brand, icon = Icons.Rounded.CameraAlt)
                        }
                        model.controller.status is ArStatus.Failed || model.reference == null -> Unit
                        model.alignment == null -> AlignPanel(model, space) {
                            view.performHapticFeedback(if (model.mark()) HapticFeedbackConstants.VIRTUAL_KEY else HapticFeedbackConstants.CLOCK_TICK)
                        }
                        else -> {
                            model.selection?.let { ZoneCard(it, space, { explanation = it }) { model.selection = null } }
                            Row(Modifier.cameraGlass(RoundedCornerShape(26.dp)).padding(8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                ChipPicker(SafetyMapFilter.entries, model.filter, { model.filter = it; model.selection = null }, Modifier.weight(1f), segmented = true) { it.title }
                                CircleButton(Icons.Rounded.Refresh, tr(R.string.line_up_again), model::restart, background = colors.muted, tint = Color.White)
                            }
                        }
                    }
                }
            }
        }
    }
    explanation?.let { ExplanationSheet(space, it) { explanation = null } }
}

@Composable
private fun StatusBanner(model: ArSafetyModel) {
    val status = model.controller.status
    val hint = status.hint
    val difference = model.mismatch
    when {
        status is ArStatus.Failed -> InstructionBar(status.message, Icons.Rounded.WarningAmber, isWarning = true)
        model.reference == null -> InstructionBar(tr(R.string.this_room_cant_be_shown_in_ar_scan_it_again_to_e), Icons.Rounded.ViewInAr, isWarning = true)
        hint != null -> InstructionBar(hint, Icons.Rounded.CenterFocusWeak, isWarning = status is ArStatus.Searching)
        model.alignment == null -> InstructionBar(
            when {
                difference != null -> tr(R.string.those_corners_are_off_from_the_saved_wall_check, Format.length(abs(difference)))
                model.firstMark == null -> tr(R.string.stand_facing_the_orange_wall_point_at_its_left_c)
                else -> tr(R.string.now_point_at_its_right_corner_b_and_tap_mark)
            },
            Icons.Rounded.CenterFocusStrong, isWarning = difference != null,
        )
        model.zones.isEmpty() && model.filter != SafetyMapFilter.Hazards -> InstructionBar(tr(R.string.no_protection_spot_in_this_room_drop_cover_and_h), Icons.Rounded.RemoveModerator, isWarning = true)
        model.selection == null -> InstructionBar(tr(R.string.tap_a_highlighted_area_to_learn_more), Icons.Rounded.TouchApp)
    }
}

@Composable
private fun AlignPanel(model: ArSafetyModel, space: ScannedSpace, onMark: () -> Unit) = Row(
    Modifier.fillMaxWidth().cameraGlass(RoundedCornerShape(30.dp)).padding(16.dp), horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically,
) {
    ReferencePlan(space, model.reference ?: return@Row, Modifier.weight(1f).height(150.dp))
    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        val canMark by remember { derivedStateOf { model.target != null } }
        MarkButton(if (model.firstMark == null) tr(R.string.mark_a) else tr(R.string.mark_b), Icons.Rounded.Add, canMark, onMark)
        if (model.firstMark != null) TextAction(tr(R.string.undo), model::restart, color = colors.brand)
    }
}

/** The room from above, turned so the wall to find is at the top, as it is for someone facing it. */
@Composable
private fun ReferencePlan(space: ScannedSpace, reference: RoomAlignment.Reference, modifier: Modifier) {
    val palette = colors
    val measurer = rememberTextMeasurer()
    val style = Type.caption.bold
    val length = Format.length(reference.wall.footprint.halfWidth * 2)
    val label = tr(R.string.plan_of_the_room_the_wall_to_find_is_long, length)
    Canvas(modifier.semantics { contentDescription = label }) {
        val across = (reference.right - reference.left).let { it / max(it.length, 1e-4f) }
        val down = Vec2(-across.y, across.x)
        fun turned(point: Vec2) = Vec2(point dot across, point dot down)
        val walls = space.surfaces.filter { it.kind == RoomSurfaceKind.Wall }
        val corners = walls.flatMap { it.footprint.corners }.map(::turned)
        val low = Vec2(corners.minOf { it.x }, corners.minOf { it.y })
        val high = Vec2(corners.maxOf { it.x }, corners.maxOf { it.y })
        val pad = 14.dp.toPx()
        val scale = min((size.width - pad * 2) / (high.x - low.x), (size.height - pad * 2) / (high.y - low.y))
        val middle = (low + high) / 2f
        fun place(point: Vec2) = turned(point).let { Offset(center.x + (it.x - middle.x) * scale, center.y + (it.y - middle.y) * scale) }
        fun ends(area: OrientedRect2D) = (area.axisX * area.halfWidth).let { place(area.center2 - it) to place(area.center2 + it) }

        for (item in space.objects) drawPath(polygon(item.footprint.corners.map(::place)), Color(0x33FFFFFF))
        for (wall in walls) ends(wall.footprint).let { (a, b) -> drawLine(Color(0x99FFFFFF), a, b, 3.dp.toPx(), StrokeCap.Round) }
        for (surface in space.surfaces) {
            if (surface.kind != RoomSurfaceKind.Window && !surface.kind.isDoor) continue
            ends(surface.footprint).let { (a, b) -> drawLine(if (surface.kind == RoomSurfaceKind.Window) palette.blue else Color(0xFF55524E), a, b, 4.dp.toPx()) }
        }
        val a = place(reference.left)
        val b = place(reference.right)
        drawLine(palette.brand, a, b, 5.dp.toPx(), StrokeCap.Round)
        for ((name, at) in listOf("A" to a, "B" to b)) {
            drawCircle(palette.actionOrange, 11.dp.toPx(), at)
            val text = measurer.measure(name, style.copy(color = Color.White))
            drawText(text, topLeft = at - Offset(text.size.width / 2f, text.size.height / 2f))
        }
    }
}

@Composable
private fun ZoneLabels(model: ArSafetyModel, space: ScannedSpace) {
    val view = { model.controller.view }
    if (model.filter.showsHazards) for (hazard in space.sortedHazardZones) key(hazard.id) {
        ArLabel(model.labelPoint(hazard.footprint, hazard.footprint.verticalExtent.coerceIn(0.5f, 1.6f) + 0.12f), view) { ZoneLabel(hazard.kind.displayName, tr(R.string.avoid_during_shaking), colors.actionRed) }
    }
    if (model.filter.showsProtection) model.zones.forEachIndexed { index, zone ->
        key(zone.id) {
            ArLabel(model.labelPoint(zone.footprint, ArSafetyModel.beamHeight(zone.footprint) + 0.16f), view) {
                ZoneLabel("${Format.integer(index + 1)} · ${zone.type.displayName}", tr(R.string.drop_cover_hold_on_2), if (zone.type.tier == SafetyTier.Recommended) colors.actionGreen else colors.actionAmber)
            }
        }
    }
}

@Composable
private fun ZoneLabel(title: String, subtitle: String, tint: Color) = Column(
    Modifier.widthIn(max = 210.dp).background(tint.copy(alpha = 0.92f), RoundedCornerShape(12.dp)).padding(horizontal = 12.dp, vertical = 7.dp).semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally,
) {
    Text(title, style = Type.footnote.bold, color = Color.White, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis)
    Text(subtitle, style = Type.caption, color = Color.White, textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis)
}

@Composable
private fun ZoneCard(selection: ZoneSelection, space: ScannedSpace, onExplain: () -> Unit, onDismiss: () -> Unit) = Column(
    Modifier.fillMaxWidth().cameraGlass(RoundedCornerShape(24.dp)).padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp),
) {
    val index = space.protectionZones.indexOfFirst { it.id == selection.id }
    val zone = space.protectionZones.getOrNull(index)
    val hazard = space.hazardZones.firstOrNull { it.id == selection.id }
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        if (zone != null) ZoneNumberBadge(index + 1, colors.tint(zone.type.tier)) else Icon(Icons.Rounded.WarningAmber, null, Modifier.size(22.dp), colors.red)
        Text(zone?.type?.shortInstruction ?: hazard?.kind?.displayName.orEmpty(), Modifier.weight(1f), style = Type.headline)
        CircleButton(Icons.Rounded.Close, tr(R.string.dismiss), onDismiss, size = 34.dp, background = colors.muted, tint = Color.White)
    }
    if (zone != null) ZoneBadge(zone.type.tier) else if (hazard != null) {
        Text(tr(R.string.avoid_this_area), style = Type.subheadline.semibold, color = colors.red)
        Text(hazard.kind.explanation, style = Type.subheadline, color = colors.secondary)
    }
    PillButton(if (zone != null) tr(R.string.why_this_location_2) else tr(R.string.why_avoid_this_area_2), onExplain, kind = PillKind.Tonal)
}
