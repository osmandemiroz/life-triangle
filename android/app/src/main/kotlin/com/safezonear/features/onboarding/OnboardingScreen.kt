package com.safezonear.features.onboarding

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.NoAccounts
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.safezonear.L10n
import com.safezonear.R
import com.safezonear.features.learn.icon
import com.safezonear.services.ArSupport
import com.safezonear.services.findActivity
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.CircleButton
import com.safezonear.ui.IconWell
import com.safezonear.ui.LocalAppColors
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.sign
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

enum class OnboardingBeat { Hook, Scan, ShakeTest, WhenItShakes, Limits }

/** One room, five pages: what the app does, what to do in an earthquake, and what it can't know. */
@Composable
fun OnboardingScreen(onFinish: () -> Unit) {
    var beat by rememberSaveable { mutableStateOf(OnboardingBeat.Hook) }
    var direction by remember { mutableIntStateOf(1) }
    var shakeRun by remember { mutableIntStateOf(0) }
    val reduceMotion = LocalReduceMotion.current
    val view = LocalView.current
    val isRtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val drag = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()

    fun go(by: Int) {
        val target = OnboardingBeat.entries.getOrNull(beat.ordinal + by) ?: return
        direction = by.sign
        beat = target
        view.performHapticFeedback(android.view.HapticFeedbackConstants.CLOCK_TICK)
    }
    BackHandler(beat != OnboardingBeat.Hook) { go(-1) }

    // The emergency page is dark in every theme, like Earthquake Mode itself.
    val isEmergency = beat == OnboardingBeat.WhenItShakes
    val palette = if (isEmergency) AppColors.Dark else colors
    val background by animateColorAsState(palette.canvas, tween(500))
    val isLight = !palette.isDark
    SideEffect {
        view.context.findActivity()?.window?.let { window ->
            WindowCompat.getInsetsController(window, view).run {
                isAppearanceLightStatusBars = isLight
                isAppearanceLightNavigationBars = isLight
            }
        }
    }

    CompositionLocalProvider(LocalAppColors provides palette, LocalContentColor provides palette.text) {
        BoxWithConstraints(
            Modifier.fillMaxSize().drawBehind { drawRect(background) }.safeDrawingPadding().pointerInput(isRtl) {
                // Horizontal swipes move between pages; the text and picture follow the finger a little.
                val forward = if (isRtl) 1 else -1
                val velocity = VelocityTracker()
                detectHorizontalDragGestures(
                    onDragStart = { velocity.resetTracking() },
                    onDragEnd = {
                        val end = drag.value + velocity.calculateVelocity().x * 0.15f
                        if (abs(end) > 90.dp.toPx()) go(if (end.sign.toInt() == forward) 1 else -1)
                        scope.launch { drag.animateTo(0f, Motion.lively()) }
                    },
                    onDragCancel = { scope.launch { drag.animateTo(0f, Motion.lively()) } },
                ) { change, amount ->
                    velocity.addPosition(change.uptimeMillis, change.position)
                    scope.launch { drag.snapTo(drag.value + amount) }
                }
            },
            Alignment.TopCenter,
        ) {
            val isCompact = beat == OnboardingBeat.Limits
            val stageWidth = minOf(maxWidth - 48.dp, 520.dp)
            // Never more than a share of the screen, so the text keeps room on small phones and at large sizes.
            val share = if (isCompact || LocalDensity.current.fontScale > 1.4f) 0.3f else 0.42f
            val stageHeight by animateDpAsState(minOf(stageWidth * (if (isCompact) 250f / 342 else 340f / 342), maxHeight * share), Motion.lively())

            Column(Modifier.widthIn(max = 568.dp).fillMaxHeight().padding(horizontal = 24.dp)) {
                TopRow(beat != OnboardingBeat.Limits) { direction = 1; beat = OnboardingBeat.Limits }
                Progress(beat)
                OnboardingStage(beat, shakeRun, Modifier.padding(top = 16.dp).fillMaxWidth().height(stageHeight).graphicsLayer { translationX = drag.value * 0.08f }.clearAndSetSemantics {})
                AnimatedContent(
                    beat, Modifier.weight(1f).graphicsLayer { translationX = drag.value * 0.25f },
                    transitionSpec = {
                        val sign = direction * (if (reduceMotion) 0 else 1)
                        fadeIn(tween(60)) togetherWith fadeOut(tween(200)) + slideOutHorizontally(tween(260)) { -sign * it / 12 } using null
                    },
                    label = "copy",
                ) { shown ->
                    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(top = 22.dp, bottom = 12.dp)) { Copy(shown) { shakeRun++ } }
                }
                Row(Modifier.padding(top = 8.dp, bottom = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                    AnimatedVisibility(beat != OnboardingBeat.Hook, enter = expandHorizontally() + fadeIn(), exit = shrinkHorizontally() + fadeOut()) {
                        CircleButton(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, tr(R.string.back), { go(-1) }, Modifier.padding(end = 12.dp).border(1.dp, colors.hairline, CircleShape), 54.dp)
                    }
                    PillButton(
                        when (beat) {
                            OnboardingBeat.Hook -> tr(R.string.show_me_how)
                            OnboardingBeat.Limits -> tr(R.string.i_understand_get_started)
                            else -> tr(R.string.t_continue)
                        },
                        { if (beat == OnboardingBeat.Limits) onFinish() else go(1) }, Modifier.weight(1f), if (beat == OnboardingBeat.Limits) PillKind.Brand else PillKind.Primary,
                    )
                }
            }
        }
    }
}

@Composable
private fun TopRow(canSkip: Boolean, onSkip: () -> Unit) = Row(Modifier.height(56.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
    Box(Modifier.size(28.dp).background(colors.actionOrange, CircleShape), Alignment.Center) { Icon(Symbols.earthquake, null, Modifier.size(17.dp), Color.White) }
    AutoSizeText("SafeZone AR", Type.subheadline.semibold.copy(color = colors.text), Modifier.weight(1f))
    if (canSkip) Box(Modifier.heightIn(min = 48.dp).pressable(onClick = onSkip), Alignment.Center) {
        Text(tr(R.string.skip), Modifier.background(colors.card, CircleShape).border(1.dp, colors.hairline, CircleShape).padding(horizontal = 16.dp, vertical = 9.dp), style = Type.subheadline.semibold)
    }
}

@Composable
private fun Progress(beat: OnboardingBeat) {
    val label = tr(R.string.page_of, beat.ordinal + 1, OnboardingBeat.entries.size)
    Row(Modifier.fillMaxWidth().padding(top = 6.dp).clearAndSetSemantics { contentDescription = label }, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        OnboardingBeat.entries.forEach { item ->
            val tint by animateColorAsState(if (item == beat) colors.brand else if (item < beat) colors.ink else colors.ink.copy(alpha = 0.14f))
            Box(Modifier.weight(1f).height(3.dp).background(tint, CircleShape))
        }
    }
}

/** Each line rises into place a moment after the one above it. */
@Composable
private fun Modifier.riseIn(order: Int): Modifier {
    val reduceMotion = LocalReduceMotion.current
    val shown = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        delay(60L + order * 60)
        shown.animateTo(1f, spring(0.85f, 130f))
    }
    return graphicsLayer {
        alpha = shown.value.coerceIn(0f, 1f)
        translationY = if (reduceMotion) 0f else (1 - shown.value) * 16.dp.toPx()
    }
}

@Composable
private fun Copy(beat: OnboardingBeat, onShakeAgain: () -> Unit) {
    val canScan = ArSupport.canScanRooms
    val kicker = when (beat) {
        OnboardingBeat.Hook -> tr(R.string.before_it_shakes)
        OnboardingBeat.Scan -> tr(R.string.scan)
        OnboardingBeat.ShakeTest -> tr(R.string.shake_test_2)
        OnboardingBeat.WhenItShakes -> tr(R.string.when_it_shakes)
        OnboardingBeat.Limits -> tr(R.string.before_you_begin)
    }
    val title = when (beat) {
        OnboardingBeat.Hook -> tr(R.string.know_where_to_take_cover_before_the_ground_shake)
        OnboardingBeat.Scan -> if (canScan) tr(R.string.mark_the_corners_once_your_phone_maps_the_room) else tr(R.string.draw_the_room_once_your_phone_maps_it)
        OnboardingBeat.ShakeTest -> tr(R.string.then_we_shake_it_virtually)
        OnboardingBeat.WhenItShakes -> tr(R.string.drop_cover_hold_on)
        OnboardingBeat.Limits -> tr(R.string.a_preparedness_aid_not_a_guarantee)
    }
    val message = when (beat) {
        OnboardingBeat.Hook -> tr(R.string.safezone_ar_maps_your_room_shakes_it_in_a_simula)
        OnboardingBeat.Scan -> if (canScan) tr(R.string.point_the_camera_at_each_corner_and_tap_then_add)
        else tr(R.string.this_phone_doesnt_support_ar_scanning_so_youll_d)
        OnboardingBeat.ShakeTest -> tr(R.string.a_physics_simulation_shows_what_could_tip_slide)
        OnboardingBeat.WhenItShakes -> tr(R.string.dont_run_and_dont_scan_get_down_where_you_are_pr)
        OnboardingBeat.Limits -> null
    }

    Text("${"%02d".format(beat.ordinal + 1)} · ${L10n.uppercase(kicker)}", Modifier.riseIn(0).clearAndSetSemantics { contentDescription = kicker }, style = Type.caption.bold.copy(letterSpacing = 1.sp), color = colors.brandText)
    Text(title, Modifier.padding(top = 10.dp).riseIn(1).semantics { heading() }, style = Type.title)
    if (message != null) Text(message, Modifier.padding(top = 12.dp).riseIn(2), style = Type.body, color = colors.secondary)

    when (beat) {
        OnboardingBeat.Hook -> Unit
        OnboardingBeat.Scan -> FlowRow(Modifier.padding(top = 18.dp).riseIn(3), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            PromiseChip(Icons.Rounded.NoAccounts, tr(R.string.no_account))
            PromiseChip(Icons.Rounded.Lock, tr(R.string.scans_stay_on_device))
            PromiseChip(Icons.Rounded.WifiOff, tr(R.string.works_offline))
        }
        OnboardingBeat.ShakeTest -> PillButton(tr(R.string.shake_again), onShakeAgain, Modifier.padding(top = 18.dp).width(IntrinsicSize.Max).riseIn(3), PillKind.Secondary, compact = true, icon = Icons.Rounded.Replay)
        OnboardingBeat.WhenItShakes -> Row(Modifier.padding(top = 18.dp).riseIn(3), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(34.dp).background(colors.actionRed, CircleShape), Alignment.Center) { Icon(Symbols.earthquake, null, Modifier.size(19.dp), Color.White) }
            Text(tr(R.string.the_red_earthquake_button_is_always_on_the_home), style = Type.subheadline.semibold)
        }
        OnboardingBeat.Limits -> Column(Modifier.padding(top = 20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            LimitRow(Icons.Rounded.Apartment, tr(R.string.not_a_structural_assessment), tr(R.string.it_cant_tell_whether_your_building_is_safe), Modifier.riseIn(2))
            LimitRow(Icons.Rounded.Visibility, tr(R.string.only_what_you_mark), tr(R.string.it_checks_the_windows_doors_and_furniture_you_ad), Modifier.riseIn(3))
            LimitRow(Icons.Rounded.Campaign, tr(R.string.follow_official_instructions), tr(R.string.always_follow_instructions_from_local_emergency), Modifier.riseIn(4))
        }
    }
}

@Composable
private fun PromiseChip(icon: ImageVector, text: String) = Row(
    Modifier.background(colors.card, CircleShape).border(1.dp, colors.hairline, CircleShape).padding(horizontal = 11.dp, vertical = 7.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(16.dp))
    Text(text, style = Type.footnote.semibold)
}

@Composable
private fun LimitRow(icon: ImageVector, title: String, detail: String, modifier: Modifier) = Row(modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
    IconWell(icon, colors.amber, 38.dp)
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(title, style = Type.subheadline.semibold)
        Text(detail, style = Type.subheadline, color = colors.secondary)
    }
}
