package com.safezonear.features.review

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.data.recategorizing
import com.safezonear.features.map.FloorPlan
import com.safezonear.features.map.FloorPlanContent
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.ScanConfidence
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Shapes
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import kotlinx.coroutines.flow.firstOrNull

/** One object: where it is, how big it is, and what it is, which the user can correct. */
@Composable
fun ObjectDetailScreen(spaceId: String, objectId: String) {
    val store = Services.rooms
    val space = store.space(spaceId) ?: return
    val item = space.objects.firstOrNull { it.id == objectId } ?: return
    val content = remember(space.surfaces, space.objects) { FloorPlanContent.of(space) }

    Screen(item.category.displayName, spacing = 18.dp) {
        Card(padding = 10.dp) {
            FloorPlan(content, Modifier.fillMaxWidth().height(180.dp).background(colors.muted, Shapes.inner), highlightedId = objectId, showsZones = false, showsLabels = false)
            Text(tr(R.string.highlighted_in_blue_on_the_floor_plan), Modifier.padding(horizontal = 6.dp), style = Type.footnote, color = colors.secondary)
        }

        SectionTitle(tr(R.string.what_is_this))
        Card {
            FlowRow(Modifier.selectableGroup(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                RoomObjectCategory.entries.forEach { category ->
                    ChoiceChip(category.displayName, Symbols.of(category), category == item.category) { store.update(spaceId) { it.recategorizing(objectId, category) } }
                }
            }
            if (item.userCorrectedCategory) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.Edit, null, Modifier.size(15.dp), colors.secondary)
                Text(tr(R.string.corrected_by_you), style = Type.caption, color = colors.secondary)
            }
        }
        Text(tr(R.string.if_the_scan_recognized_this_object_wrongly_choos), style = Type.footnote, color = colors.secondary)

        SectionTitle(tr(R.string.dimensions))
        Card {
            LabeledValue(tr(R.string.width), Format.meters(item.footprint.halfWidth * 2.0, 2))
            LabeledValue(tr(R.string.depth), Format.meters(item.footprint.halfDepth * 2.0, 2))
            LabeledValue(tr(R.string.height), Format.meters(item.footprint.verticalExtent.toDouble(), 2))
        }

        if (space.isDrawnByHand) {
            Card {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.DesignServices, null, Modifier.size(20.dp))
                    Text(tr(R.string.drawn_by_you), style = Type.body)
                }
            }
            Text(tr(R.string.sizes_and_positions_are_as_you_drew_them_so_the), style = Type.footnote, color = colors.secondary)
        } else {
            SectionTitle(tr(R.string.detection))
            Card {
                LabeledValue(tr(R.string.confidence), item.confidence.displayName)
                if (item.confidence == ScanConfidence.Low) Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(Icons.AutoMirrored.Rounded.Help, null, Modifier.size(20.dp), colors.amber)
                    Text(tr(R.string.the_scan_wasnt_sure_about_this_object_check_that), style = Type.subheadline, color = colors.amber)
                }
            }
            Text(tr(R.string.detection_confidence_describes_how_sure_the_scan), style = Type.footnote, color = colors.secondary)
        }
    }
}

/** A name on one side and its value on the other. */
@Composable
fun LabeledValue(name: String, value: String, modifier: Modifier = Modifier) = Row(modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
    Text(name, Modifier.weight(1f), style = Type.body)
    Text(value, style = Type.body, color = colors.secondary)
}
