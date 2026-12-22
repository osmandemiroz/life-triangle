package com.safezonear.features.quake

import android.content.Context
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.MyLocation
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.safezonear.L10n
import com.safezonear.R
import com.safezonear.features.review.Disclosure
import com.safezonear.services.Format
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.IntensityScale
import com.safezonear.simulation.ObjectHazard
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakeReport
import com.safezonear.simulation.ShakingIntensity
import com.safezonear.tr
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.CircleButton
import com.safezonear.ui.HazardBadge
import com.safezonear.ui.HazardBandBar
import com.safezonear.ui.IconWell
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.SeismographLine
import com.safezonear.ui.Symbols
import com.safezonear.ui.TextAction
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.isTextLarge
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold
import kotlin.math.log10
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

@Composable
internal fun ColumnScope.ConfigurePanel(model: QuakeLabModel, maxHeight: Dp, onEditBuilding: () -> Unit, onShake: () -> Unit) {
    Column(Modifier.heightIn(max = maxHeight).weight(1f, fill = false).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Text(tr(R.string.how_strong), Modifier.semantics { heading() }, style = Type.title2)
        ChipPicker(QuakeLabModel.ScenarioMode.entries, model.mode, { model.mode = it }, segmented = true) { it.title }
        if (model.mode == QuakeLabModel.ScenarioMode.Intensity) IntensityPicker(model) else MagnitudeControls(model)
        Readout(model)
        BuildingRow(model, onEditBuilding)
    }
    Spacer(Modifier.height(14.dp))
    PillButton(tr(R.string.shake_it), onShake, kind = PillKind.Danger, icon = Symbols.earthquake)
}

@Composable
private fun IntensityPicker(model: QuakeLabModel) = Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
    ShakingIntensity.entries.chunked(3).forEach { row ->
        Row(Modifier.selectableGroup(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            row.forEach { intensity ->
                val isSelected = model.intensity == intensity
                val tint = intensity.tint
                val text = intensity.textTint
                val fill by animateColorAsState(if (isSelected) tint else colors.card)
                val label = tr(R.string.intensity_3, intensity.romanNumeral, intensity.title)
                Column(
                    Modifier.weight(1f).clip(RoundedCornerShape(16.dp)).background(fill).border(1.dp, if (isSelected) Color.Transparent else text.copy(alpha = 0.25f), RoundedCornerShape(16.dp))
                        .selectable(isSelected, role = Role.RadioButton) { model.intensity = intensity }.semantics { contentDescription = label }.padding(horizontal = 4.dp, vertical = 10.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp),
                ) {
                    val ink = if (isSelected) Color.White else text
                    Text(intensity.romanNumeral, style = Type.title3.copy(fontWeight = FontWeight.Black), color = ink)
                    AutoSizeText(intensity.title, Type.caption2.semibold.copy(color = ink, textAlign = TextAlign.Center))
                }
            }
        }
    }
    Text(model.intensity.effectDescription, style = Type.footnote, color = colors.secondary)
}

@Composable
private fun LabSlider(title: String, value: String, position: Float, range: ClosedFloatingPointRange<Float>, onChange: (Float) -> Unit) = Column {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), style = Type.subheadline, color = colors.secondary)
        Text(value, style = Type.title3.bold.copy(fontFeatureSettings = "tnum"))
    }
    Slider(
        position, onChange, Modifier.semantics { contentDescription = title; stateDescription = value }, valueRange = range,
        colors = SliderDefaults.colors(thumbColor = colors.ink, activeTrackColor = colors.ink, inactiveTrackColor = colors.muted),
    )
}

@Composable
private fun MagnitudeControls(model: QuakeLabModel) = Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
    LabSlider(tr(R.string.magnitude), Format.number(model.magnitude, 1), model.magnitude.toFloat(), IntensityScale.magnitudeRange.start.toFloat()..IntensityScale.magnitudeRange.endInclusive.toFloat()) {
        model.magnitude = (it * 10).roundToInt() / 10.0
    }
    // A log scale, so nearby distances, where most of the change happens, get room.
    LabSlider(
        tr(R.string.distance_from_the_fault), tr(R.string.km, Format.number(model.distanceKm, 0)), log10(model.distanceKm).toFloat(),
        log10(IntensityScale.distanceRange.start).toFloat()..log10(IntensityScale.distanceRange.endInclusive).toFloat(),
    ) { model.distanceKm = 10.0.pow(it.toDouble()).roundToInt().toDouble().coerceIn(IntensityScale.distanceRange) }
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Icons.Rounded.MyLocation, null, Modifier.size(16.dp), colors.secondary)
        Text(tr(R.string.about_intensity_at_your_building, ShakingIntensity.romanNumeral(model.scenario.groundMMI)), style = Type.footnote.semibold, color = colors.secondary)
    }
}

@Composable
private fun Readout(model: QuakeLabModel) = Column(Modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(4.dp)) {
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        val shown by animateFloatAsState(model.previewFloorPGA.toFloat(), tween(260))
        Text(QuakeFormat.acceleration(shown.toDouble()), Modifier.alignByBaseline(), style = Type.title.copy(fontFeatureSettings = "tnum"))
        Text(tr(R.string.at_your_floor), Modifier.alignByBaseline(), style = Type.subheadline, color = colors.secondary)
    }
    Text(tr(R.string.at_the_ground, QuakeFormat.acceleration(model.previewGroundPGA)), style = Type.footnote, color = colors.secondary)
    if (model.floorAmplification > 1.05) Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Icon(Icons.Rounded.Apartment, null, Modifier.size(17.dp), colors.orange)
        Text(tr(R.string.your_floor_shakes_about_harder_than_the_ground, QuakeFormat.factor(model.floorAmplification)), style = Type.footnote.semibold, color = colors.orange)
    }
}

@Composable
private fun BuildingRow(model: QuakeLabModel, onEdit: () -> Unit) {
    val building = model.building
    Card(Modifier.pressable(label = tr(R.string.which_floor_what_the_building_is_made_of_and_the), onClick = onEdit), RoundedCornerShape(20.dp), 12.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            IconWell(Symbols.of(building.structure), colors.blue, 42.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(building.floorDescription, style = Type.subheadline.semibold)
                Text("${building.roomUse.displayName} · ${building.floorFinish.displayName}", style = Type.caption, color = colors.secondary)
                if (!model.isBuildingConfirmed) Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Error, null, Modifier.size(14.dp), colors.amber)
                    Text(tr(R.string.check_these_first), style = Type.caption.semibold, color = colors.amber)
                }
            }
            Text(tr(R.string.change), Modifier.background(colors.muted, CircleShape).padding(horizontal = 12.dp, vertical = 6.dp), style = Type.subheadline.semibold)
        }
    }
}

@Composable
internal fun SimulatingPanel() = Row(Modifier.semantics(mergeDescendants = true) { liveRegion = LiveRegionMode.Polite }, horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
    SeismographLine(Modifier.size(64.dp, 40.dp), colors.red, 2.dp)
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(tr(R.string.simulating_earthquakes, QuakeEngine.REALISATIONS), style = Type.headline)
        Text(tr(R.string.each_one_shakes_every_object_with_slightly_diffe), style = Type.footnote, color = colors.secondary)
    }
}

@Composable
internal fun PlaybackPanel(model: QuakeLabModel) = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    Text(model.report?.scenario?.title.orEmpty(), style = Type.headline)
    PlaybackProgress(model)
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        CircleButton(if (model.isPaused) Icons.Rounded.PlayArrow else Icons.Rounded.Pause, if (model.isPaused) tr(R.string.play) else tr(R.string.pause), model::togglePause, size = 48.dp, background = colors.ink, tint = colors.onInk)
        val speed = tr(R.string.speed)
        ChipPicker(listOf(0.5f, 1f), model.rate, model::play, Modifier.width(150.dp).semantics { contentDescription = speed }, segmented = true) { if (it == 1f) "1×" else "0.5×" }
        Spacer(Modifier.weight(1f))
        PillButton(tr(R.string.skip), model::skipToEnd, Modifier.width(IntrinsicSize.Max), PillKind.Secondary, compact = true, icon = Icons.Rounded.SkipNext)
    }
    Text(tr(R.string.showing_1_of_the_simulated_earthquakes_the_one_m, QuakeEngine.REALISATIONS), style = Type.caption, color = colors.secondary)
}

@Composable
private fun PlaybackProgress(model: QuakeLabModel) = Column(Modifier.clearAndSetSemantics {}, verticalArrangement = Arrangement.spacedBy(4.dp)) {
    val track = colors.muted
    val fill = colors.red
    Canvas(Modifier.fillMaxWidth().height(6.dp)) {
        val radius = CornerRadius(size.height / 2)
        drawRoundRect(track, cornerRadius = radius)
        val width = size.width * model.progress
        drawRoundRect(fill, Offset(if (layoutDirection == LayoutDirection.Rtl) size.width - width else 0f, 0f), Size(width, size.height), radius)
    }
    Row {
        Text(QuakeFormat.seconds(model.time), Modifier.weight(1f), style = Type.caption.copy(fontFeatureSettings = "tnum"), color = colors.secondary)
        Text(QuakeFormat.seconds(model.report?.playback?.duration ?: 0.0), style = Type.caption.copy(fontFeatureSettings = "tnum"), color = colors.secondary)
    }
}

@Composable
internal fun ResultsPanel(
    report: QuakeReport, isDemo: Boolean, isCollapsed: Boolean, maxHeight: Dp, onToggleCollapsed: () -> Unit, onSelect: (String) -> Unit, onReplay: () -> Unit, onConfigure: () -> Unit,
    onMakePlan: (() -> Unit)?, onEditBuilding: () -> Unit, onShowMethod: () -> Unit, onShare: (Context) -> Unit,
) = Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
    val context = LocalContext.current
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(tr(R.string.results), Modifier.semantics { heading() }, style = Type.title2)
            Text(report.scenario.title, style = Type.subheadline, color = colors.secondary)
        }
        CircleButton(Icons.Rounded.Share, tr(R.string.share), { onShare(context) }, size = 44.dp)
        CircleButton(if (isCollapsed) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown, if (isCollapsed) tr(R.string.show_results) else tr(R.string.hide_results), onToggleCollapsed, size = 44.dp)
    }
    if (isCollapsed) SummaryLine(report)
    else LazyColumn(Modifier.heightIn(max = maxHeight), verticalArrangement = Arrangement.spacedBy(12.dp), contentPadding = PaddingValues(bottom = 8.dp)) {
        item { VerdictCard(report) }
        if (report.listedHazards.isNotEmpty()) {
            item { Text(L10n.uppercase(tr(R.string.worst_first)), Modifier.padding(top = 4.dp).semantics { heading() }, style = Type.caption.semibold, color = colors.secondary) }
            items(report.listedHazards, key = { it.id }) { HazardRow(it, report.realisations) { onSelect(it.id) } }
        }
        if (report.safeObjects.isNotEmpty()) item { SafeObjects(report, onSelect) }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(tr(R.string.these_are_estimates_from_your_scan_weights_withi), style = Type.caption, color = colors.secondary)
                TextAction(tr(R.string.how_the_simulation_works), onShowMethod, style = Type.caption.semibold)
                TextAction(tr(R.string.building, report.building.floorDescription), onEditBuilding, style = Type.caption.semibold)
            }
        }
        item {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                if (onMakePlan != null && report.hazardCount > 0) PillButton(tr(R.string.make_a_fix_it_plan), onMakePlan, icon = Icons.Rounded.Handyman)
                else if (isDemo) Text(tr(R.string.this_is_a_demo_room_add_one_of_your_own_rooms_to), style = Type.footnote, color = colors.secondary)
                PillButton(tr(R.string.watch_again), onReplay, kind = PillKind.Secondary, icon = Icons.Rounded.Replay)
                PillButton(if (report.hazardCount == 0) tr(R.string.try_stronger) else tr(R.string.change_strength), onConfigure, kind = PillKind.Secondary, icon = Icons.Rounded.Tune)
            }
        }
    }
}

@Composable
private fun SafeObjects(report: QuakeReport, onSelect: (String) -> Unit) {
    var isOpen by rememberSaveable { mutableStateOf(false) }
    Column(Modifier.animateContentSize(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Card(shape = RoundedCornerShape(20.dp), padding = 6.dp) { Disclosure(tr(R.string.everything_else, report.safeObjects.size), isOpen, { isOpen = !isOpen }, Modifier.padding(horizontal = 8.dp)) }
        if (isOpen) report.safeObjects.forEach { HazardRow(it, report.realisations) { onSelect(it.id) } }
    }
}

@Composable
internal fun VerdictCard(report: QuakeReport) {
    val band = report.worstBand ?: HazardBand.Low
    val hasHazards = report.hazardCount > 0
    val tint = if (hasHazards) colors.tint(band) else colors.emerald
    Column(Modifier.fillMaxWidth().background(tint.copy(alpha = 0.12f), RoundedCornerShape(24.dp)).padding(16.dp).semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(if (hasHazards) tr(R.string.hazards_2, report.hazardCount) else tr(R.string.nothing_falls), Modifier.weight(1f), style = Type.largeTitle, color = tint)
            if (hasHazards) HazardBadge(band, prominent = true)
        }
        Text(
            if (hasHazards) tr(R.string.worst_hazard_in_this_room, band.displayName, band.actionText) else tr(R.string.at_this_strength_everything_in_this_room_stays_s),
            style = Type.subheadline,
        )
        HazardBandBar(HazardBand.entries.associateWith { report.count(it) })
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            HazardBand.entries.forEach { entry ->
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Symbols.of(entry), entry.displayName, Modifier.size(15.dp), colors.tint(entry))
                    Text(Format.integer(report.count(entry)), style = Type.caption.semibold, color = colors.tint(entry))
                }
            }
        }
        Text(tr(R.string.based_on_simulated_earthquakes_reaching_on_your, report.realisations, QuakeFormat.acceleration(report.floorPGAInG)), style = Type.caption, color = colors.secondary)
    }
}

@Composable
private fun SummaryLine(report: QuakeReport) = Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
    val band = report.worstBand
    if (band != null && report.hazardCount > 0) {
        HazardBadge(band, prominent = true)
        Text(tr(R.string.hazards_2, report.hazardCount), style = Type.headline)
    } else {
        Icon(Icons.Rounded.CheckCircle, null, Modifier.size(20.dp), colors.emerald)
        Text(tr(R.string.nothing_falls), style = Type.headline, color = colors.emerald)
    }
    Text(tr(R.string.tap_an_object_for_details), Modifier.weight(1f), style = Type.caption, color = colors.secondary, textAlign = TextAlign.End)
}

@Composable
internal fun HazardRow(hazard: ObjectHazard, realisations: Int, onClick: () -> Unit) {
    val band = hazard.assessment.band
    val tint = if (band.isHazard) colors.tint(band) else colors.secondary
    Card(Modifier.pressable(label = tr(R.string.shows_why_and_how_to_fix_it), onClick = onClick), RoundedCornerShape(20.dp), 12.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(44.dp).background(tint.copy(alpha = 0.14f), RoundedCornerShape(12.dp)), Alignment.Center) { Icon(Symbols.of(hazard.body.archetype), null, Modifier.size(24.dp), tint) }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(hazard.name, style = Type.subheadline.semibold)
                Text(hazard.assessment.verdict.headline, style = Type.caption, color = colors.secondary)
                if (hazard.outcome.failures > 0 && !hazard.body.isAnchored) Text(QuakeFormat.runs(min(hazard.outcome.failures, realisations), realisations), style = Type.caption2, color = colors.secondary)
                if (isTextLarge && hazard.body.isSimulated) HazardBadge(band, hazard.assessment.score)
            }
            if (!isTextLarge && hazard.body.isSimulated) HazardBadge(band, hazard.assessment.score)
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(18.dp), colors.tertiary)
        }
    }
}
