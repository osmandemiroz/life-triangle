package com.safezonear.features.emergency

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Accessible
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.Bed
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DirectionsCar
import androidx.compose.material.icons.rounded.FlashlightOff
import androidx.compose.material.icons.rounded.FlashlightOn
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Park
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material.icons.rounded.Waves
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.safezonear.R
import com.safezonear.app.AppState
import com.safezonear.app.EarthquakeModePhase
import com.safezonear.app.Services
import com.safezonear.services.EmergencySignals
import com.safezonear.services.findActivity
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.CircleButton
import com.safezonear.ui.LocalAppColors
import com.safezonear.ui.ProtectiveAction
import com.safezonear.ui.ProtectiveActionTile
import com.safezonear.ui.Shapes
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold

private enum class Situation {
    Indoors, HighRise, Bed, Wheelchair, Outdoors, Coast, Driving;

    val title: String
        get() = when (this) {
            Indoors -> tr(R.string.indoors)
            HighRise -> tr(R.string.high_rise)
            Bed -> tr(R.string.in_bed)
            Wheelchair -> tr(R.string.wheelchair)
            Outdoors -> tr(R.string.outdoors)
            Coast -> tr(R.string.near_the_coast)
            Driving -> tr(R.string.driving)
        }
    val icon: ImageVector
        get() = when (this) {
            Indoors -> Icons.Rounded.Home
            HighRise -> Icons.Rounded.Apartment
            Bed -> Icons.Rounded.Bed
            Wheelchair -> Icons.AutoMirrored.Rounded.Accessible
            Outdoors -> Icons.Rounded.Park
            Coast -> Icons.Rounded.Waves
            Driving -> Icons.Rounded.DirectionsCar
        }

    /** Saved protection spots are rooms in a building, so they're shown where the user is inside one. */
    val showsSavedSpots: Boolean get() = this == Indoors || this == HighRise

    /** Picture panels in order: Drop, Cover, Hold On indoors, and Lock, Cover, Hold On in a wheelchair. */
    val steps: List<Pair<ProtectiveAction, String>>
        get() = when (this) {
            Indoors, HighRise -> listOf(ProtectiveAction.Drop to tr(R.string.drop), ProtectiveAction.Cover to tr(R.string.cover), ProtectiveAction.HoldOn to tr(R.string.hold_on))
            Bed -> listOf(ProtectiveAction.StayInBed to tr(R.string.stay_in_bed))
            Wheelchair -> listOf(ProtectiveAction.LockWheels to tr(R.string.lock), ProtectiveAction.CoverInWheelchair to tr(R.string.cover), ProtectiveAction.HoldOnInWheelchair to tr(R.string.hold_on))
            Outdoors -> listOf(ProtectiveAction.MoveToOpenArea to tr(R.string.move_away_then_drop))
            Coast -> listOf(ProtectiveAction.HoldOn to tr(R.string.hold_on), ProtectiveAction.MoveToHigherGround to tr(R.string.then_high_ground))
            Driving -> listOf(ProtectiveAction.PullOverAndStop to tr(R.string.pull_over_stop))
        }
    val instruction: String
        get() = when (this) {
            Indoors -> tr(R.string.protect_your_head_and_neck_where_you_are_stay_aw)
            HighRise -> tr(R.string.drop_cover_and_hold_on_where_you_are_stay_away_f)
            Bed -> tr(R.string.stay_in_bed_turn_face_down_and_cover_your_head_a)
            Wheelchair -> tr(R.string.lock_your_wheels_bend_forward_and_cover_your_hea)
            Outdoors -> tr(R.string.move_away_from_buildings_trees_and_power_lines_i)
            Coast -> tr(R.string.drop_cover_and_hold_on_as_soon_as_you_can_stand)
            Driving -> tr(R.string.pull_over_away_from_bridges_and_power_lines_set)
        }
}

private val EarthquakeModePhase.title: String get() = if (this == EarthquakeModePhase.During) tr(R.string.during_shaking) else tr(R.string.after_shaking)

internal val faintWhite = Color.White.copy(alpha = 0.6f)

/**
 * What to do right now, readable at a glance and in the dark. Always dark with high contrast, works
 * offline, and never waits for anything.
 */
@Composable
fun EarthquakeModeScreen() {
    val view = LocalView.current
    var phase by rememberSaveable { mutableStateOf(AppState.takeRequestedPhase() ?: EarthquakeModePhase.During) }
    var situation by rememberSaveable { mutableStateOf(Situation.Indoors) }
    val signals = remember { EmergencySignals(Services.torch) }

    DisposableEffect(Unit) {
        view.keepScreenOn = true
        val bars = view.context.findActivity()?.window?.let { WindowCompat.getInsetsController(it, view) }
        val wasLight = bars?.isAppearanceLightStatusBars ?: false
        val wasLightNavigation = bars?.isAppearanceLightNavigationBars ?: false
        bars?.isAppearanceLightStatusBars = false
        bars?.isAppearanceLightNavigationBars = false
        onDispose {
            view.keepScreenOn = false
            bars?.isAppearanceLightStatusBars = wasLight
            bars?.isAppearanceLightNavigationBars = wasLightNavigation
            signals.stopAll()
        }
    }
    // The alarm as each phase comes on screen. Screen readers hear the guidance through the live regions.
    LaunchedEffect(phase) { if (phase == EarthquakeModePhase.During) Services.haptics.criticalPulse() }
    // Asked for again while already open: from the widget, the tile, or a shortcut.
    LaunchedEffect(AppState.requestedPhase) { AppState.takeRequestedPhase()?.let { phase = it } }

    CompositionLocalProvider(LocalAppColors provides AppColors.Dark, LocalContentColor provides Color.White) {
        Column(
            Modifier.fillMaxSize().background(Color.Black)
                // A faint red glow from the top: urgent, without reducing contrast where the text is.
                .drawBehind { drawRect(Brush.radialGradient(listOf(Color(0x8C8C0F0F), Color.Transparent), Offset(size.width / 2, 0f), 520.dp.toPx())) }
                .safeDrawingPadding(),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            TopRow(signals)
            AnimatedContent(phase, Modifier.weight(1f), transitionSpec = { fadeIn(tween(220)) togetherWith fadeOut(tween(120)) }, label = "phase") { shown ->
                // A fresh scroll position for each phase, so the new one starts at its top.
                Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 14.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    Column(Modifier.widthIn(max = 640.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(20.dp)) {
                        PhasePicker(shown) { phase = it }
                        if (shown == EarthquakeModePhase.During) DuringShaking(situation) { situation = it } else AfterShakingPanel(signals)
                    }
                }
            }
            PhaseButton(phase) { phase = it }
        }
    }
}

@Composable
private fun TopRow(signals: EmergencySignals) = Row(Modifier.widthIn(max = 640.dp).fillMaxWidth().padding(horizontal = 20.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
    val quiet = Color.White.copy(alpha = 0.14f)
    CircleButton(Icons.Rounded.Close, tr(R.string.close), AppState::closeEarthquakeMode, size = 48.dp, background = quiet, tint = Color.White)
    Box(Modifier.weight(1f), Alignment.Center) {
        Row(
            Modifier.height(46.dp).background(quiet, CircleShape).padding(horizontal = 14.dp).semantics(mergeDescendants = true) { heading() },
            horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.Warning, null, Modifier.size(18.dp), colors.red)
            AutoSizeText(tr(R.string.earthquake_mode), Type.subheadline.semibold.copy(color = colors.red), Modifier.weight(1f, fill = false))
        }
    }
    if (signals.isTorchAvailable) {
        val isOn = signals.light != EmergencySignals.Light.Off
        val state = if (isOn) tr(R.string.on) else tr(R.string.off)
        CircleButton(
            if (isOn) Icons.Rounded.FlashlightOn else Icons.Rounded.FlashlightOff, tr(R.string.flashlight),
            { signals.toggleLight(if (isOn) signals.light else EmergencySignals.Light.Steady) },
            Modifier.semantics { stateDescription = state }, 48.dp, if (isOn) colors.amber else quiet, if (isOn) Color.Black else Color.White,
        )
    } else Spacer(Modifier.size(48.dp))
}

@Composable
private fun PhasePicker(phase: EarthquakeModePhase, onSelect: (EarthquakeModePhase) -> Unit) = Row(
    Modifier.fillMaxWidth().background(Color.White.copy(alpha = 0.1f), CircleShape).padding(4.dp).selectableGroup(), horizontalArrangement = Arrangement.spacedBy(6.dp),
) {
    EarthquakeModePhase.entries.forEach { option ->
        val isSelected = option == phase
        Box(
            Modifier.weight(1f).heightIn(min = 46.dp).clip(CircleShape).background(if (isSelected) Color.White else Color.Transparent)
                .selectable(isSelected, role = Role.Tab) { onSelect(option) }.padding(horizontal = 6.dp),
            Alignment.Center,
        ) { AutoSizeText(option.title, Type.subheadline.semibold.copy(color = if (isSelected) Color.Black else Color.White)) }
    }
}

/**
 * "Shaking Has Stopped" moves on to what to do next; afterwards, it brings Drop, Cover, and Hold On
 * back for an aftershock.
 */
@Composable
private fun PhaseButton(phase: EarthquakeModePhase, onChange: (EarthquakeModePhase) -> Unit) {
    val isDuring = phase == EarthquakeModePhase.During
    val tint = if (isDuring) Color.Black else Color.White
    Row(
        Modifier.widthIn(max = 640.dp).padding(horizontal = 20.dp, vertical = 10.dp).fillMaxWidth().heightIn(min = 62.dp)
            .pressable { onChange(if (isDuring) EarthquakeModePhase.After else EarthquakeModePhase.During) }
            .background(if (isDuring) Color(0xFFFAB838) else colors.actionRed, CircleShape).padding(horizontal = 18.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally), verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (isDuring) Icons.Rounded.CheckCircle else Icons.Rounded.Warning, null, Modifier.size(24.dp), tint)
        Text(if (isDuring) tr(R.string.shaking_has_stopped) else tr(R.string.shaking_again), style = Type.title3.bold, color = tint, textAlign = TextAlign.Center)
    }
}

@Composable
private fun DuringShaking(situation: Situation, onSelect: (Situation) -> Unit) {
    // The protective action as picture panels with big captions, like the official Drop, Cover, and
    // Hold On graphics: readable at a glance, and changing with the situation.
    Crossfade(situation, animationSpec = tween(180), label = "steps") { shown ->
        val isSingle = shown.steps.size == 1
        Row(Modifier.fillMaxWidth().height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            shown.steps.forEach { (action, caption) ->
                ProtectiveActionTile(
                    action, caption, Modifier.weight(1f).fillMaxHeight(), Color.White.copy(alpha = 0.09f),
                    Type.largeTitle.copy(fontSize = if (isSingle) 34.sp else 25.sp, lineHeight = if (isSingle) 40.sp else 30.sp, fontWeight = FontWeight.Black),
                    Color.White, if (isSingle) 190.dp else null,
                )
            }
        }
    }
    Text(situation.instruction, Modifier.padding(horizontal = 8.dp).semantics { liveRegion = LiveRegionMode.Assertive }, style = Type.title3, color = Color.White.copy(alpha = 0.92f), textAlign = TextAlign.Center)

    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(tr(R.string.where_are_you), Modifier.semantics { heading() }, style = Type.caption.semibold, color = faintWhite)
        Situation.entries.chunked(3).forEach { row ->
            Row(Modifier.height(IntrinsicSize.Max).selectableGroup(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { SituationTile(it, it == situation, Modifier.weight(1f).fillMaxHeight()) { onSelect(it) } }
                repeat(if (row.size == 1) 0 else 3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
    if (situation.showsSavedSpots) SavedSpots()
}

@Composable
private fun SituationTile(option: Situation, isSelected: Boolean, modifier: Modifier, onClick: () -> Unit) = Column(
    modifier.heightIn(min = 70.dp).clip(RoundedCornerShape(18.dp)).background(if (isSelected) Color.White else Color.White.copy(alpha = 0.12f))
        .selectable(isSelected, role = Role.RadioButton, onClick = onClick).padding(horizontal = 6.dp, vertical = 9.dp),
    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterVertically),
) {
    val tint = if (isSelected) Color.Black else Color.White
    Icon(option.icon, null, Modifier.size(22.dp), tint)
    // Two lines, so long names ("Tekerlekli sandalye") are never cut off.
    Text(option.title, style = Type.footnote.semibold, color = tint, textAlign = TextAlign.Center, maxLines = 2)
}

/** The best spot of the most recent rooms, labeled by room: the app doesn't know which one the user is in. */
@Composable
private fun SavedSpots() {
    val spots = Services.rooms.spaces.sortedByDescending { it.updatedAt }.take(3).mapNotNull { space -> space.bestProtectionZone?.let { space to it.type } }
    if (spots.isEmpty()) return
    EmergencyCard {
        Text(tr(R.string.your_saved_spots), Modifier.semantics { heading() }, style = Type.caption.semibold, color = faintWhite)
        spots.forEach { (space, type) ->
            Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Symbols.of(type.tier), null, Modifier.size(24.dp), colors.tint(type.tier))
                Column {
                    Text(space.name, style = Type.caption, color = Color.White.copy(alpha = 0.7f))
                    Text(type.shortInstruction, style = Type.headline, color = Color.White)
                }
            }
        }
        Text(tr(R.string.only_move_to_it_if_you_can_reach_it_immediately), style = Type.footnote.semibold, color = colors.amber)
    }
}

/** A card on Earthquake Mode's dark screen. */
@Composable
internal fun EmergencyCard(spacing: Dp = 12.dp, content: @Composable ColumnScope.() -> Unit) =
    Column(Modifier.fillMaxWidth().background(Color.White.copy(alpha = 0.08f), Shapes.card).padding(18.dp), verticalArrangement = Arrangement.spacedBy(spacing), content = content)
