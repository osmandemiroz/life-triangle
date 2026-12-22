package com.safezonear.features.review

import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.adding
import com.safezonear.data.showsProtectionPoint
import com.safezonear.data.with
import com.safezonear.features.learn.icon
import com.safezonear.features.map.FloorPlan
import com.safezonear.features.map.FloorPlanContent
import com.safezonear.features.map.FloorPlanProjection
import com.safezonear.features.map.Marker
import com.safezonear.features.rooms.FormField
import com.safezonear.model.ManualHazard
import com.safezonear.model.ManualHazardKind
import com.safezonear.model.ManualProtectionPoint
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.simulation.QuakeBodyBuilder
import com.safezonear.tr
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.ConfirmDialog
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.Shapes
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold

/** What the user is marking on the plan. */
enum class MarkerKind { Hazard, SafeSpot }

/** How high a hazard marked on the plan sits above the floor: a hanging lamp is overhead, glass furniture is low. */
private val ManualHazardKind.heightAboveFloor: Float
    get() = when (this) {
        ManualHazardKind.Mirror -> 1.3f
        ManualHazardKind.TallShelf -> 1f
        ManualHazardKind.HangingObject -> 2f
        ManualHazardKind.GlassFurniture -> 0.4f
        ManualHazardKind.HeavyWallDecoration -> 1.5f
        ManualHazardKind.Other -> 1f
    }

/** Marks a hazard the app couldn't see, or a spot the user knows is clear, by tapping the floor plan. */
@Composable
fun MarkerSheet(space: ScannedSpace, kind: MarkerKind, onDismiss: () -> Unit) {
    val content = remember(space.surfaces, space.objects) { FloorPlanContent.of(space) }
    var hazardKind by rememberSaveable { mutableStateOf(ManualHazardKind.Mirror) }
    var x by rememberSaveable { mutableStateOf<Float?>(null) }
    var z by rememberSaveable { mutableStateOf<Float?>(null) }
    var note by rememberSaveable(stateSaver = TextFieldValue.Saver) { mutableStateOf(TextFieldValue()) }
    var showsRejected by rememberSaveable { mutableStateOf(false) }
    val isHazard = kind == MarkerKind.Hazard
    val point = x?.let { px -> z?.let { pz -> Vec2(px, pz) } }

    fun save() {
        val spot = point ?: return
        // Only the spot on the floor is known: raise a hazard to where that kind usually is.
        val floor = QuakeBodyBuilder.floorHeight(space.objects, space.surfaces)
        if (isHazard) {
            val hazard = ManualHazard(kind = hazardKind, position = Vec3(spot.x, floor + hazardKind.heightAboveFloor, spot.y), note = note.text.trim())
            Services.rooms.update(space.id) { it.adding(hazard) }
            onDismiss()
        } else {
            val marked = ManualProtectionPoint(position = Vec3(spot.x, floor, spot.y), note = note.text.trim())
            Services.rooms.update(space.id) { it.adding(marked) }
            if (Services.rooms.space(space.id)?.showsProtectionPoint(marked.id) == true) onDismiss() else showsRejected = true
        }
    }

    BottomSheet(onDismiss, if (isHazard) tr(R.string.add_missing_hazard) else tr(R.string.mark_a_safe_spot)) {
        Row(Modifier.semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Icon(if (point == null) Icons.Rounded.TouchApp else Icons.Rounded.CheckCircle, null, Modifier.size(20.dp), if (point == null) colors.text else colors.emerald)
            Text(
                when {
                    point != null -> tr(R.string.marked_tap_save_or_tap_again_to_move_it)
                    isHazard -> tr(R.string.tap_the_plan_where_the_hazard_is)
                    else -> tr(R.string.tap_the_plan_where_youd_take_cover)
                },
                style = Type.subheadline.semibold,
            )
        }
        PlanPointPicker(content, if (isHazard) colors.orange else colors.emerald, point, Modifier.fillMaxWidth().height(260.dp).background(colors.muted, Shapes.inner)) { x = it.x; z = it.y }
        if (isHazard) {
            Text(tr(R.string.hazard_type), style = Type.subheadline.semibold)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                ManualHazardKind.entries.forEach { ChoiceChip(it.displayName, Symbols.of(it), it == hazardKind) { hazardKind = it } }
            }
        }
        Text(tr(R.string.note_optional), style = Type.subheadline.semibold)
        FormField(note, { note = it }, if (isHazard) tr(R.string.e_g_large_mirror_above_dresser) else tr(R.string.e_g_corner_by_the_bookshelf))
        PillButton(tr(R.string.save_2), ::save, enabled = point != null)
    }
    if (showsRejected) ConfirmDialog(
        tr(R.string.this_spot_is_inside_a_hazard_area),
        tr(R.string.your_marker_was_saved_but_its_too_close_to_a_win),
        tr(R.string.ok), onDismiss, onDismiss,
    )
}

/** One option among several, with a picture of it. */
@Composable
fun ChoiceChip(title: String, icon: ImageVector?, isSelected: Boolean, modifier: Modifier = Modifier, onClick: () -> Unit) = Row(
    modifier.clip(CircleShape).background(if (isSelected) colors.ink else colors.card).border(0.5.dp, if (isSelected) colors.ink else colors.hairline, CircleShape)
        .selectable(isSelected, role = Role.RadioButton, onClick = onClick).padding(horizontal = 14.dp, vertical = 10.dp),
    horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically,
) {
    val tint = if (isSelected) colors.onInk else colors.text
    if (icon != null) Icon(icon, null, Modifier.size(18.dp), tint)
    Text(title, style = Type.subheadline.semibold, color = tint)
}

@Composable
private fun PlanPointPicker(content: FloorPlanContent, tint: Color, point: Vec2?, modifier: Modifier, onPick: (Vec2) -> Unit) {
    val label = tr(R.string.room_plan)
    val state = if (point == null) tr(R.string.nothing_marked) else tr(R.string.marked)
    val hint = tr(R.string.tap_a_spot_on_the_plan_to_mark_it)
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(modifier.semantics { contentDescription = "$label. $hint"; stateDescription = state }) {
            val density = LocalDensity.current
            val projection = remember(content, constraints) {
                FloorPlanProjection(content.boundingFootprints, content.alignmentYaw, Size(constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat()), with(density) { 14.dp.toPx() })
            }
            FloorPlan(content, Modifier.fillMaxSize().pointerInput(projection) { detectTapGestures { onPick(projection.planPoint(it)) } }, showsZones = false, showsLabels = false)
            if (point != null) {
                val center = projection.point(point)
                val pop = remember { Animatable(0.4f) }
                LaunchedEffect(point) { pop.snapTo(0.4f); pop.animateTo(1f, Motion.lively()) }
                Marker(center, 34.dp) {
                    Box(Modifier.size(34.dp).scale(pop.value).shadow(4.dp, CircleShape).background(tint, CircleShape), Alignment.Center) { Icon(Icons.Rounded.Place, null, Modifier.size(20.dp), Color.White) }
                }
            }
        }
    }
}
