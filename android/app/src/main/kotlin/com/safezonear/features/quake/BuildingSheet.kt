package com.safezonear.features.quake

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.RadioButtonChecked
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.features.learn.icon
import com.safezonear.features.review.Disclosure
import com.safezonear.services.Format
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.FloorFinish
import com.safezonear.simulation.RoomUse
import com.safezonear.simulation.SoilClass
import com.safezonear.simulation.StructureType
import com.safezonear.tr
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.Card
import com.safezonear.ui.CircleButton
import com.safezonear.ui.PillButton
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold

/** Which floor the room is on and what it stands on: they decide how hard it shakes. */
@Composable
fun BuildingSheet(profile: BuildingProfile, confirmTitle: String, onDismiss: () -> Unit, onSave: (BuildingProfile) -> Unit) = BottomSheet(onDismiss, tr(R.string.about_this_room)) {
    var draft by remember { mutableStateOf(profile.normalized()) }
    var showsGround by rememberSaveable { mutableStateOf(false) }

    Question(tr(R.string.what_is_this_room), tr(R.string.hazards_near_beds_count_more_because_someone_asl)) {
        ChipFlow(RoomUse.entries, draft.roomUse, { it.displayName }, { Symbols.of(it) }) { draft = draft.copy(roomUse = it) }
    }
    Question(tr(R.string.the_building), tr(R.string.upper_floors_shake_harder_than_the_ground_on_the)) {
        StepperRow(tr(R.string.storeys_above_ground), Format.integer(draft.storeys), draft.storeys > 1, draft.storeys < BuildingProfile.MAXIMUM_STOREYS) { draft = draft.copy(storeys = draft.storeys + it).normalized() }
        StepperRow(tr(R.string.this_room_is_on), if (draft.floorLevel == 0) tr(R.string.ground_floor) else tr(R.string.floor_2, draft.floorLevel), draft.floorLevel > 0, draft.floorLevel < draft.storeys - 1) { draft = draft.copy(floorLevel = draft.floorLevel + it).normalized() }
        Text(tr(R.string.built_from), style = Type.subheadline.semibold)
        ChipFlow(StructureType.entries, draft.structure, { it.displayName }, { Symbols.of(it) }) { draft = draft.copy(structure = it) }
    }
    Question(tr(R.string.floor_surface), tr(R.string.smooth_floors_let_furniture_slide_carpet_holds_i)) {
        ChipFlow(FloorFinish.entries, draft.floorFinish, { it.displayName }) { draft = draft.copy(floorFinish = it) }
    }
    Card(Modifier.animateContentSize(), padding = 14.dp, spacing = 6.dp) {
        Disclosure(tr(R.string.ground_conditions), showsGround, { showsGround = !showsGround })
        if (showsGround) Column(Modifier.selectableGroup()) {
            SoilClass.entries.forEach { soil ->
                Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).selectable(draft.soil == soil, role = Role.RadioButton) { draft = draft.copy(soil = soil) }.padding(vertical = 10.dp, horizontal = 4.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Icon(if (draft.soil == soil) Icons.Rounded.RadioButtonChecked else Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(22.dp), if (draft.soil == soil) colors.ink else colors.tertiary)
                    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(soil.displayName, style = Type.subheadline.semibold)
                        Text(soil.detail, style = Type.caption, color = colors.secondary)
                    }
                }
            }
        }
    }
    PillButton(confirmTitle, { onSave(draft.normalized()) })
}

@Composable
private fun Question(title: String, footer: String, content: @Composable ColumnScope.() -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    SectionTitle(title)
    Card(content = content)
    Text(footer, Modifier.padding(horizontal = 6.dp), style = Type.footnote, color = colors.secondary)
}

/** Choices as chips that wrap onto as many lines as they need. */
@Composable
fun <T> ChipFlow(options: List<T>, selection: T?, title: (T) -> String, icon: ((T) -> ImageVector)? = null, onSelect: (T) -> Unit) =
    FlowRow(Modifier.selectableGroup(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        options.forEach { option ->
            val isSelected = option == selection
            val fill by animateColorAsState(if (isSelected) colors.ink else colors.muted)
            val ink = if (isSelected) colors.onInk else colors.text
            Row(
                Modifier.heightIn(min = 44.dp).clip(CircleShape).background(fill).selectable(isSelected, role = Role.RadioButton) { onSelect(option) }.padding(horizontal = 14.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
            ) {
                if (icon != null) Icon(icon(option), null, Modifier.size(18.dp), ink)
                Text(title(option), style = Type.subheadline.semibold, color = ink)
            }
        }
    }

/** A value with − and + buttons. */
@Composable
fun StepperRow(title: String, value: String, canDecrease: Boolean, canIncrease: Boolean, onStep: (Int) -> Unit) = Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
    Column(Modifier.weight(1f).semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }) {
        Text(title, style = Type.caption, color = colors.secondary)
        Text(value, style = Type.headline)
    }
    CircleButton(Icons.Rounded.Remove, tr(R.string.decrease), { onStep(-1) }, size = 44.dp, background = colors.muted, enabled = canDecrease)
    CircleButton(Icons.Rounded.Add, tr(R.string.increase), { onStep(1) }, size = 44.dp, background = colors.muted, enabled = canIncrease)
}
