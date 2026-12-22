package com.safezonear.features.quake

import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Checklist
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.GppMaybe
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.ShoppingCart
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.safezonear.L10n
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.addingFix
import com.safezonear.data.settingFix
import com.safezonear.features.learn.icon
import com.safezonear.services.Format
import com.safezonear.services.ReviewMoment
import com.safezonear.services.ReviewPrompt
import com.safezonear.simulation.BlockOutcome
import com.safezonear.simulation.FixKind
import com.safezonear.simulation.HazardAssessment
import com.safezonear.simulation.ObjectArchetype
import com.safezonear.simulation.ObjectHazard
import com.safezonear.simulation.Placement
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakeReport
import com.safezonear.simulation.Seismic
import com.safezonear.tr
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.Card
import com.safezonear.ui.HazardBadge
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Shapes
import com.safezonear.ui.Symbols
import com.safezonear.ui.TagChip
import com.safezonear.ui.ThinProgressBar
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlin.math.max
import kotlin.math.roundToInt
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope

/** Why one object is a hazard, in numbers anyone can follow, and what to do about it. */
@Composable
fun HazardDetailSheet(hazard: ObjectHazard, report: QuakeReport, space: ScannedSpace?, onDismiss: () -> Unit, onArchetypeChange: (ObjectArchetype?) -> Unit) = BottomSheet(onDismiss) {
    val body = hazard.body
    var isChoosingType by remember { mutableStateOf(false) }
    // How each fix would change the score. They don't depend on each other, so they run side by side.
    val afterFix by produceState(emptyMap<FixKind, HazardAssessment>(), hazard.assessment) {
        value = coroutineScope {
            hazard.fixes.filter { it !in body.appliedFixes }.map { fix -> async { QuakeEngine.assessment(hazard.id, report, setOf(fix))?.let { fix to it } } }.awaitAll().filterNotNull().toMap()
        }
    }

    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
        AutoSizeText(hazard.name, Type.title2.copy(color = colors.text), Modifier.weight(1f).semantics { heading() })
        if (body.isSimulated) Box {
            PillButton(tr(R.string.what_is_this), { isChoosingType = true }, Modifier.width(IntrinsicSize.Max), PillKind.Secondary, compact = true, icon = Icons.Rounded.Edit)
            DropdownMenu(isChoosingType, { isChoosingType = false }, containerColor = colors.card, shape = Shapes.inner) {
                ObjectArchetype.choices(body.category).forEach { archetype ->
                    DropdownMenuItem(
                        { Text(archetype.displayName, style = Type.subheadline.semibold) }, { isChoosingType = false; onArchetypeChange(archetype); onDismiss() },
                        leadingIcon = { Icon(Symbols.of(archetype), null, Modifier.size(20.dp)) },
                        trailingIcon = { if (archetype == body.archetype) Icon(Icons.Rounded.Check, null, Modifier.size(18.dp)) },
                    )
                }
                HorizontalDivider(color = colors.hairline)
                DropdownMenuItem({ Text(tr(R.string.use_the_apps_guess), style = Type.subheadline.semibold) }, { isChoosingType = false; onArchetypeChange(null); onDismiss() }, leadingIcon = { Icon(Icons.AutoMirrored.Rounded.Undo, null, Modifier.size(20.dp)) })
            }
        }
    }
    Verdict(hazard, report)
    if (body.isSimulated) {
        Why(hazard, report)
        Timeline(hazard, report)
        Scoring(hazard.assessment)
    }
    Fixes(hazard, space, afterFix)
    Text(tr(R.string.weights_are_estimated_within_about_30_and_fricti, report.realisations), style = Type.caption, color = colors.secondary)
}

@Composable
private fun Verdict(hazard: ObjectHazard, report: QuakeReport) {
    val assessment = hazard.assessment
    val band = assessment.band
    val tint = if (band.isHazard) colors.tint(band) else colors.secondary
    Column(Modifier.fillMaxWidth().background(tint.copy(alpha = 0.1f), RoundedCornerShape(20.dp)).padding(16.dp).semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(52.dp).background(tint.copy(alpha = 0.14f), RoundedCornerShape(14.dp)), Alignment.Center) { Icon(Symbols.of(hazard.body.archetype), null, Modifier.size(28.dp), tint) }
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                if (hazard.body.isSimulated) HazardBadge(band, prominent = true)
                Text(assessment.verdict.headline, style = Type.title3)
            }
        }
        if (!hazard.body.isSimulated) {
            Text(tr(R.string.built_in_fixtures_are_fixed_to_the_building_so_t), style = Type.subheadline, color = colors.secondary)
            return@Column
        }
        Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
            Text(Format.integer(assessment.score), Modifier.alignByBaseline(), style = Type.largeTitle, color = colors.tint(band))
            Text(tr(R.string.out_of_100), Modifier.alignByBaseline(), style = Type.subheadline, color = colors.secondary)
        }
        Text(band.actionText, style = Type.subheadline)
        if (hazard.outcome.failures > 0) {
            val runs = QuakeFormat.runs(hazard.outcome.failures, report.realisations)
            Text(if (hazard.body.isAnchored) tr(R.string.without_its_anchors_it_would_fail, runs) else tr(R.string.failed, runs), style = Type.footnote, color = colors.secondary)
        }
    }
}

@Composable
private fun Why(hazard: ObjectHazard, report: QuakeReport) {
    val body = hazard.body
    val block = body.rigidBlock
    val peak = hazard.outcome.peakAccelerationG
    SectionTitle(tr(R.string.why))
    Card(spacing = 2.dp) {
        WhyRow(
            tr(R.string.weight), tr(R.string.about, QuakeFormat.mass(body.mass.kg)), tr(R.string.could_be, QuakeFormat.mass(body.mass.low), QuakeFormat.mass(body.mass.high)),
            tr(R.string.estimated_from_its_measured_size_and_what_it_is),
        )
        if (body.placement == Placement.WallMounted) {
            WhyRow(
                tr(R.string.fixings_hold), tr(R.string.about_n, (body.mountCapacity ?: 0.0).toInt()), tr(R.string.the_shaking_pulls_with_about_n, (body.mass.kg * peak * Seismic.G).toInt()),
                tr(R.string.wall_hung_things_fall_when_the_force_of_the_shak),
            )
        } else {
            WhyRow(
                tr(R.string.shape), tr(R.string.taller_than_deep, Format.number(body.slenderness, 1)),
                when {
                    body.slenderness >= 4 -> tr(R.string.tall_and_narrow)
                    body.slenderness >= 2.5 -> tr(R.string.fairly_tall)
                    else -> tr(R.string.low_and_wide)
                },
                tr(R.string.tall_narrow_objects_tip_low_wide_ones_slide_its, (body.comHeightFraction * 100).roundToInt()),
            )
            WhyRow(
                tr(R.string.starts_to_rock_at), QuakeFormat.acceleration(block.rockingThresholdInG), tr(R.string.this_earthquake_reaches, QuakeFormat.acceleration(peak)),
                tr(R.string.a_block_starts_rocking_when_the_floor_accelerate),
            )
            WhyRow(
                tr(R.string.needs_a_push_of), QuakeFormat.velocity(block.minimumOverturningVelocity), tr(R.string.this_earthquake_delivers, QuakeFormat.velocity(hazard.outcome.peakVelocity)),
                tr(R.string.to_go_all_the_way_over_the_shaking_also_has_to_m),
            )
            WhyRow(
                tr(R.string.slides_at), QuakeFormat.acceleration(body.staticFriction),
                if (body.placement is Placement.OnFurniture || body.placement == Placement.Raised) tr(R.string.on_the_surface_it_stands_on) else tr(R.string.on_2, report.building.floorFinish.displayName.lowercase(L10n.locale)),
                tr(R.string.friction_from_engineering_tables_for_its_base_on),
            )
        }
        if (body.supportAmplification > 1.01) WhyRow(
            tr(R.string.standing_on_furniture), QuakeFormat.factor(body.supportAmplification), tr(R.string.the_shaking_on_top_of_furniture_is_stronger),
            tr(R.string.furniture_that_isnt_anchored_sways_under_whateve),
        )
    }
}

@Composable
private fun WhyRow(label: String, value: String, detail: String, explanation: String) {
    var isOpen by rememberSaveable { mutableStateOf(false) }
    val turn by animateFloatAsState(if (isOpen) 180f else 0f)
    val state = if (isOpen) tr(R.string.expanded) else tr(R.string.collapsed)
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).clickable { isOpen = !isOpen }.semantics { stateDescription = state }.animateContentSize().padding(vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(label, Modifier.weight(1f), style = Type.subheadline, color = colors.secondary)
            Column(Modifier.weight(1.3f), horizontalAlignment = Alignment.End) {
                Text(value, style = Type.subheadline.semibold, textAlign = TextAlign.End)
                Text(detail, style = Type.caption, color = colors.secondary, textAlign = TextAlign.End)
            }
            Icon(Icons.Rounded.KeyboardArrowDown, null, Modifier.size(18.dp).rotate(turn), colors.tertiary)
        }
        if (isOpen) Text(explanation, style = Type.caption, color = colors.secondary)
    }
}

@Composable
private fun Timeline(hazard: ObjectHazard, report: QuakeReport) {
    val shown = hazard.shown ?: return
    if (shown.firstMotionTime == null && shown.failureTime == null) return
    val isMounted = hazard.body.placement == Placement.WallMounted
    SectionTitle(tr(R.string.what_happens))
    Card {
        TimelineRow(0.0, tr(R.string.shaking_starts), colors.secondary)
        shown.firstMotionTime?.takeIf { !isMounted }?.let { TimelineRow(it, if (shown.firstRockTime == it) tr(R.string.starts_rocking) else tr(R.string.starts_sliding), colors.amber) }
        shown.firstRockTime?.takeIf { it != shown.firstMotionTime }?.let { TimelineRow(it, tr(R.string.starts_rocking), colors.amber) }
        val failure = shown.failureTime
        if (failure != null && shown.failed) {
            val what = when {
                isMounted -> tr(R.string.comes_off_the_wall)
                shown.outcome == BlockOutcome.Toppled -> tr(R.string.topples)
                else -> tr(R.string.falls)
            }
            TimelineRow(failure, tr(R.string.about_j_of_impact, what, Format.number(hazard.body.failureEnergy, 0)), colors.red)
        } else TimelineRow(report.playback.duration, tr(R.string.shaking_stops_still_standing), colors.emerald)
        Text(tr(R.string.from_the_earthquake_shown_in_3d_one_of_the_simul, report.realisations), style = Type.caption, color = colors.secondary)
    }
}

@Composable
private fun TimelineRow(time: Double, text: String, tint: Color) = Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
    Text(QuakeFormat.seconds(time), Modifier.width(52.dp).alignByBaseline(), style = Type.caption.semibold.copy(fontFeatureSettings = "tnum"), color = colors.secondary)
    Box(Modifier.padding(top = 6.dp).size(8.dp).background(tint, CircleShape))
    Text(text, Modifier.weight(1f).alignByBaseline(), style = Type.subheadline)
}

@Composable
private fun Scoring(assessment: HazardAssessment) {
    SectionTitle(tr(R.string.how_its_scored))
    Card {
        Text(tr(R.string.score_100_likelihood_consequence_100, Format.number(assessment.likelihood, 2), Format.number(assessment.consequence, 2)), style = Type.footnote.semibold)
        Text(tr(R.string.likelihood_is_how_often_it_failed_across_the_sim), style = Type.caption, color = colors.secondary)
        assessment.factors.forEach { factor ->
            Column(Modifier.semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(factor.kind.title, Modifier.weight(1f), style = Type.subheadline.semibold)
                    Text(tr(R.string.of_pts, factor.points.roundToInt(), (factor.kind.weight * 100).roundToInt()), style = Type.caption, color = colors.secondary)
                }
                ThinProgressBar(factor.value.toFloat(), tint = colors.orange)
                Text(factor.detail, style = Type.caption, color = colors.secondary)
            }
        }
        assessment.adjustments.forEach { NoteRow(it.explanation, Icons.Rounded.Tune, colors.secondary) }
        assessment.floorRule?.let { NoteRow(tr(R.string.minimum_score, it.minimumScore, it.explanation), Icons.Rounded.GppMaybe, colors.orange) }
    }
}

@Composable
private fun NoteRow(text: String, icon: ImageVector, tint: Color) = Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
    Icon(icon, null, Modifier.size(16.dp), tint)
    Text(text, style = Type.caption, color = tint)
}

@Composable
private fun Fixes(hazard: ObjectHazard, space: ScannedSpace?, afterFix: Map<FixKind, HazardAssessment>) {
    val body = hazard.body
    if (hazard.fixes.isEmpty()) {
        if (body.isSimulated && !hazard.assessment.band.isHazard) Card { NoteRow(tr(R.string.nothing_to_fix_at_this_strength), Icons.Rounded.CheckCircle, colors.emerald) }
        return
    }
    // How much each of two brackets must hold in this earthquake: demand, not a design value.
    val newtons = body.mass.kg * max(hazard.outcome.peakAccelerationG, 0.1) * Seismic.G / 2
    val note = tr(R.string.in_this_earthquake_each_of_two_brackets_must_hol, newtons.roundToInt(), (newtons / Seismic.G).roundToInt())
    SectionTitle(tr(R.string.how_to_fix_it))
    hazard.fixes.forEach { fix -> FixCard(fix, hazard.id, space, afterFix[fix], if (fix in FixKind.anchoringFixes) note else null, fix in body.appliedFixes) }
}

@Composable
private fun FixCard(fix: FixKind, objectId: String, space: ScannedSpace?, after: HazardAssessment?, note: String?, isApplied: Boolean) = Card(spacing = 10.dp) {
    val store = Services.rooms
    val task = space?.fixItTask(objectId, fix)
    Row(Modifier.semantics(mergeDescendants = true) { heading() }, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Symbols.of(fix), null, Modifier.size(22.dp))
        Text(fix.title, style = Type.headline)
    }
    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        TagChip(tr(R.string.min, fix.minutes), colors.blue)
        TagChip(fix.cost.displayName, colors.blue)
        TagChip(fix.difficulty.displayName, colors.blue)
    }
    Text(fix.instructions, style = Type.subheadline)
    if (note != null) Text(note, style = Type.caption, color = colors.secondary)
    if (fix.hardware.isNotEmpty()) Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Text(tr(R.string.youll_need), style = Type.caption.semibold, color = colors.secondary)
        fix.hardware.forEach { NoteRow(it, Icons.Rounded.ShoppingCart, colors.text) }
    }
    Text(fix.source, style = Type.caption2, color = colors.secondary)
    when {
        isApplied -> Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.Verified, null, Modifier.size(20.dp), colors.emerald)
            Text(tr(R.string.done_already_counted_in_this_result), style = Type.subheadline.semibold, color = colors.emerald)
        }
        after != null -> Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(tr(R.string.after_this_fix), style = Type.subheadline)
            HazardBadge(after.band, after.score)
        }
        else -> Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            CircularProgressIndicator(Modifier.size(15.dp), colors.secondary, 2.dp)
            Text(tr(R.string.re_running_the_simulation_with_this_fix), style = Type.caption, color = colors.secondary)
        }
    }
    if (space != null && !isApplied) {
        val isDone = task?.isDone == true
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            if (task == null) PillButton(tr(R.string.add_to_plan), { store.update(space.id) { it.addingFix(objectId, fix) } }, Modifier.weight(1f), PillKind.Tonal, compact = true, icon = Icons.Rounded.Add)
            else Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.Checklist, null, Modifier.size(18.dp), colors.secondary)
                Text(tr(R.string.in_your_plan), style = Type.subheadline, color = colors.secondary)
            }
            PillButton(
                if (isDone) tr(R.string.done) else tr(R.string.mark_done),
                {
                    store.update(space.id) { room -> room.addingFix(objectId, fix).let { planned -> planned.settingFix(planned.fixItTask(objectId, fix)!!.id, !isDone) } }
                    if (!isDone) ReviewPrompt.count(ReviewMoment.FixCompleted)
                },
                Modifier.weight(1f), if (isDone) PillKind.Safe else PillKind.Secondary, compact = true, icon = if (isDone) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
            )
        }
    }
}
