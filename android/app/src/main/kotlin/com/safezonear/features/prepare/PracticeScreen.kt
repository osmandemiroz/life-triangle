package com.safezonear.features.prepare

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.SportsHandball
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material.icons.rounded.Vibration
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.Services
import com.safezonear.data.Settings
import com.safezonear.services.AppLinks
import com.safezonear.services.Format
import com.safezonear.services.ReviewMoment
import com.safezonear.services.ReviewPrompt
import com.safezonear.services.ShareMessage
import com.safezonear.services.findActivity
import com.safezonear.services.shareText
import com.safezonear.tr
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.FixedScreen
import com.safezonear.ui.IconBulletRow
import com.safezonear.ui.Metrics
import com.safezonear.ui.PageDots
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.ProgressRing
import com.safezonear.ui.ProtectiveAction
import com.safezonear.ui.ProtectiveActionPictogram
import com.safezonear.ui.ProtectiveActionTile
import com.safezonear.ui.SafetyCard
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.navigationBarHeight
import kotlinx.coroutines.delay

private enum class DrillStep {
    Drop, Cover, HoldOn;

    val title: String
        get() = when (this) {
            Drop -> tr(R.string.drop)
            Cover -> tr(R.string.cover)
            HoldOn -> tr(R.string.hold_on)
        }
    val detail: String
        get() = when (this) {
            Drop -> tr(R.string.drop_to_your_hands_and_knees_before_shaking_knoc)
            Cover -> tr(R.string.cover_your_head_and_neck_get_under_sturdy_cover)
            HoldOn -> tr(R.string.hold_on_to_your_shelter_or_your_head_and_neck_un)
        }
    val action: ProtectiveAction
        get() = when (this) {
            Drop -> ProtectiveAction.Drop
            Cover -> ProtectiveAction.Cover
            HoldOn -> ProtectiveAction.HoldOn
        }

    fun seconds(hold: Int): Int = when (this) {
        Drop -> 3
        Cover -> 4
        HoldOn -> hold
    }
}

private enum class DrillStage { Intro, Running, Finished }

/** A timed run through Drop, Cover, Hold On, with the phone vibrating at each step. */
@Composable
fun PracticeScreen() {
    var stage by rememberSaveable { mutableStateOf(DrillStage.Intro) }
    var holdSeconds by rememberSaveable { mutableIntStateOf(60) }
    var step by remember { mutableStateOf(DrillStep.Drop) }
    var remaining by remember { mutableIntStateOf(0) }
    val view = LocalView.current
    val scope = rememberCoroutineScope()

    if (stage == DrillStage.Running) {
        DisposableEffect(Unit) {
            view.keepScreenOn = true
            onDispose { view.keepScreenOn = false }
        }
        LaunchedEffect(Unit) {
            for (next in DrillStep.entries) {
                step = next
                Services.haptics.criticalPulse()
                for (left in next.seconds(holdSeconds) downTo 1) {
                    remaining = left
                    delay(1000)
                }
            }
            Services.haptics.criticalPulse()
            Settings.recordDrill()
            stage = DrillStage.Finished
            ReviewPrompt.record(ReviewMoment.DrillCompleted, view.context.findActivity(), scope)
        }
    }

    FixedScreen(tr(R.string.practice), subtitle = tr(R.string.drop_cover_hold_on_2)) {
        AnimatedContent(stage, Modifier.weight(1f).widthIn(max = Metrics.maxContentWidth).padding(horizontal = Metrics.screenPadding), transitionSpec = { (fadeIn(tween(260)) + scaleIn(tween(260), 0.97f)) togetherWith fadeOut(tween(160)) }, label = "stage") { shown ->
            when (shown) {
                DrillStage.Intro -> Intro(holdSeconds, { holdSeconds = it }) { stage = DrillStage.Running }
                DrillStage.Running -> Running(step, remaining, step.seconds(holdSeconds)) { stage = DrillStage.Intro }
                DrillStage.Finished -> Finished({ stage = DrillStage.Running }) { stage = DrillStage.Intro }
            }
        }
    }
}

@Composable
private fun Intro(holdSeconds: Int, onLength: (Int) -> Unit, onStart: () -> Unit) = Column(
    Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(bottom = 24.dp + navigationBarHeight), verticalArrangement = Arrangement.spacedBy(20.dp),
) {
    Row(Modifier.height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        DrillStep.entries.forEach { ProtectiveActionTile(it.action, it.title, Modifier.weight(1f).fillMaxHeight(), background = colors.card) }
    }
    Text(tr(R.string.practice_drop_cover_hold_on), style = Type.title)
    Text(tr(R.string.practicing_makes_the_moves_automatic_so_you_reac), style = Type.body, color = colors.secondary)
    ChipPicker(listOf(20, 60), holdSeconds, onLength, segmented = true) { if (it == 20) tr(R.string.quick_20_s) else tr(R.string.full_60_s) }
    PillButton(tr(R.string.start_drill), onStart, kind = PillKind.Brand, icon = Icons.Rounded.PlayArrow)
    Settings.lastDrillDate?.let { last ->
        Text(tr(R.string.drills_completed_last_one, Settings.drillCount, Format.relativeDay(last)), Modifier.fillMaxWidth(), style = Type.footnote, color = colors.secondary, textAlign = TextAlign.Center)
    }
    SafetyCard(tr(R.string.how_it_works), Icons.Rounded.Info) {
        IconBulletRow(Icons.Rounded.Vibration, tr(R.string.follow_the_prompts_on_screen), tr(R.string.your_phone_vibrates_at_each_step))
        IconBulletRow(Icons.Rounded.SportsHandball, tr(R.string.really_do_it), tr(R.string.get_down_on_the_floor_and_under_a_table_if_one_i))
        IconBulletRow(Icons.Rounded.Groups, tr(R.string.practice_together), tr(R.string.include_everyone_at_home_in_different_rooms))
    }
}

@Composable
private fun Running(step: DrillStep, remaining: Int, total: Int, onStop: () -> Unit) {
    val left by animateFloatAsState(remaining.toFloat() / total.coerceAtLeast(1), tween(if (remaining == total) 250 else 1000, easing = LinearEasing), label = "left")
    Column(Modifier.fillMaxSize().padding(bottom = 16.dp + navigationBarHeight), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(24.dp, Alignment.CenterVertically)) {
        Spacer(Modifier.weight(1f))
        ProgressRing(left, Modifier.size(230.dp).background(colors.card, CircleShape).clearAndSetSemantics {}, 14.dp) {
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp)) {
                AnimatedContent(step, transitionSpec = { (fadeIn() + scaleIn(initialScale = 0.85f)) togetherWith (fadeOut() + scaleOut(targetScale = 0.85f)) }, label = "step") { ProtectiveActionPictogram(it.action, Modifier.size(130.dp)) }
                AnimatedContent(remaining, transitionSpec = { (slideInVertically { -it / 2 } + fadeIn()) togetherWith (slideOutVertically { it / 2 } + fadeOut()) }, label = "countdown") {
                    Text(Format.integer(it), style = Type.title2, color = colors.secondary)
                }
            }
        }
        Text(step.title, Modifier.semantics { heading(); liveRegion = LiveRegionMode.Assertive }, style = Type.largeTitle.copy(fontSize = 44.sp, lineHeight = 50.sp, fontWeight = FontWeight.Black), textAlign = TextAlign.Center)
        Text(step.detail, style = Type.title3.copy(fontWeight = FontWeight.Normal), color = colors.secondary, textAlign = TextAlign.Center)
        PageDots(DrillStep.entries.size, step.ordinal)
        Spacer(Modifier.weight(1f))
        PillButton(tr(R.string.stop_drill), onStop, kind = PillKind.Secondary)
    }
}

@Composable
private fun Finished(onAgain: () -> Unit, onDone: () -> Unit) {
    val context = LocalContext.current
    val pop = remember { Animatable(0.5f) }
    LaunchedEffect(Unit) { pop.animateTo(1f, spring(0.45f, 300f)) }
    Column(Modifier.fillMaxSize().padding(bottom = 16.dp + navigationBarHeight), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Spacer(Modifier.weight(1f))
        Icon(Icons.Rounded.Verified, null, Modifier.size(96.dp).scale(pop.value), colors.emerald)
        Text(tr(R.string.drill_complete), Modifier.semantics { heading() }, style = Type.largeTitle, textAlign = TextAlign.Center)
        Text(tr(R.string.well_done_next_time_try_it_in_a_different_room_o), style = Type.body, color = colors.secondary, textAlign = TextAlign.Center)
        Spacer(Modifier.weight(1f))
        // Earthquakes find whole households; the drill works best when everyone knows it.
        PillButton(tr(R.string.invite_your_family_to_practice), { context.shareText(ShareMessage.drill, AppLinks.PLAY_STORE) }, kind = PillKind.Tonal, icon = Icons.Rounded.Groups)
        PillButton(tr(R.string.practice_again), onAgain, kind = PillKind.Secondary, icon = Icons.Rounded.Refresh)
        PillButton(tr(R.string.done), onDone)
    }
}
