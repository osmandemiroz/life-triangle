package com.safezonear.features.prepare

import android.os.Build
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Checklist
import androidx.compose.material.icons.rounded.Dashboard
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material.icons.rounded.WifiOff
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Services
import com.safezonear.data.ChecklistRow
import com.safezonear.data.PreparednessTask
import com.safezonear.data.Settings
import com.safezonear.features.learn.icon
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.DashboardCard
import com.safezonear.ui.IconBulletRow
import com.safezonear.ui.Motion
import com.safezonear.ui.OpenArrow
import com.safezonear.ui.ProgressRing
import com.safezonear.ui.ProtectiveAction
import com.safezonear.ui.ProtectiveActionPictogram
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Symbols
import com.safezonear.ui.TagChip
import com.safezonear.ui.TileRow
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.reveal
import com.safezonear.ui.semibold

/** The Prepare tab: practice, secure the home, and agree on a plan. */
@Composable
fun PrepareScreen() {
    val router = LocalRouter.current
    val checklist = Services.checklist
    val fixes = Services.rooms.spaces.flatMap { it.fixItTasks }
    val doneFixes = fixes.count { it.isDone }

    Screen(tr(R.string.prepare), subtitle = tr(R.string.practice_and_secure_your_home), hasDock = true) {
        DrillHeroCard(Modifier.reveal(0)) { router.push(Route.Practice) }
        TileRow(Modifier.reveal(1)) { tile ->
            ProgressTile(
                tr(R.string.prepare_home), if (checklist.total == 0) 0f else checklist.doneCount.toFloat() / checklist.total, tr(R.string.of_steps, checklist.doneCount, checklist.total),
                Icons.Rounded.Checklist, colors.indigo, tile,
            ) { router.push(Route.Checklist) }
            ProgressTile(
                tr(R.string.fix_it_plan), if (fixes.isEmpty()) 0f else doneFixes.toFloat() / fixes.size, if (fixes.isEmpty()) tr(R.string.run_an_earthquake_test_first) else tr(R.string.of_fixes, doneFixes, fixes.size),
                Icons.Rounded.Handyman, colors.orange, tile,
            ) { router.push(Route.FixItPlan) }
        }
        DashboardCard(tr(R.string.emergency_plan), Services.plan.summary, Icons.Rounded.Groups, colors.emerald, Modifier.reveal(2)) { router.push(Route.EmergencyPlan) }
        SectionTitle(tr(R.string.when_the_ground_shakes), Modifier.reveal(2))
        Card(Modifier.reveal(3), spacing = 14.dp) {
            IconBulletRow(Icons.Rounded.TouchApp, tr(R.string.the_red_earthquake_button_is_always_on_the_home), tr(R.string.you_can_also_press_and_hold_the_app_icon_and_cho), colors.red)
            IconBulletRow(Icons.Rounded.Dashboard, tr(R.string.quick_settings_tile), tr(R.string.swipe_down_edit_your_tiles_and_add_earthquake_mo), colors.brand)
            IconBulletRow(Icons.Rounded.WifiOff, tr(R.string.works_offline), tr(R.string.earthquake_guidance_never_needs_an_internet_conn), colors.blue)
        }
    }
}

@Composable
private fun DrillHeroCard(modifier: Modifier, onClick: () -> Unit) {
    val last = Settings.lastDrillDate
    Card(modifier.pressable(label = tr(R.string.starts_a_timed_drill), onClick = onClick), padding = 20.dp, spacing = 14.dp) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            TagChip(tr(R.string.practice), colors.brand)
            Spacer(Modifier.weight(1f))
            OpenArrow()
        }
        Text(tr(R.string.drop_cover_hold_on_2), style = Type.title2)
        Row(Modifier.clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(ProtectiveAction.Drop, ProtectiveAction.Cover, ProtectiveAction.HoldOn).forEach { action ->
                Box(Modifier.weight(1f).background(colors.muted, RoundedCornerShape(16.dp)).padding(8.dp), Alignment.Center) { ProtectiveActionPictogram(action, Modifier.size(68.dp)) }
            }
        }
        Text(if (last != null) tr(R.string.last_practiced, Format.relativeDay(last)) else tr(R.string.a_60_second_run_through_builds_the_reflex_you_ha), style = Type.subheadline, color = colors.secondary)
    }
}

@Composable
private fun ProgressTile(title: String, value: Float, detail: String, icon: ImageVector, tint: Color, modifier: Modifier, onClick: () -> Unit) {
    val shown by animateFloatAsState(value, Motion.lively())
    Card(modifier.fillMaxHeight().heightIn(min = 168.dp).pressable(onClick = onClick), padding = 16.dp, spacing = 6.dp) {
        ProgressRing(shown, Modifier.size(58.dp), 6.dp, tint) { Icon(icon, null, Modifier.size(24.dp), tint) }
        Spacer(Modifier.weight(1f))
        Text(title, style = Type.headline)
        Text(detail, style = Type.footnote, color = colors.secondary)
    }
}

/** The twelve steps that make a home safer. */
@Composable
fun ChecklistScreen() {
    val checklist = Services.checklist
    val view = LocalView.current
    Screen(tr(R.string.prepare_home), subtitle = tr(R.string.reduce_hazards_before_an_earthquake)) {
        val isComplete = checklist.doneCount == checklist.total && checklist.total > 0
        LaunchedEffect(isComplete) { if (isComplete && Build.VERSION.SDK_INT >= 30) view.performHapticFeedback(android.view.HapticFeedbackConstants.CONFIRM) }
        val shown by animateFloatAsState(if (checklist.total == 0) 0f else checklist.doneCount.toFloat() / checklist.total, Motion.lively())
        Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
            ProgressRing(shown, Modifier.size(58.dp), 6.dp) { Text(Format.integer(checklist.doneCount), style = Type.headline) }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(tr(R.string.of_steps_done, checklist.doneCount, checklist.total), style = Type.headline)
                Text(if (isComplete) tr(R.string.great_work_review_this_list_once_a_year) else tr(R.string.each_step_removes_a_hazard_or_gets_you_ready_tap), style = Type.subheadline, color = colors.secondary)
            }
        }
        PreparednessTask.catalog.groupBy { it.group }.forEach { (group, tasks) ->
            SectionTitle(group.title)
            Card(padding = 6.dp, spacing = 0.dp) {
                tasks.forEachIndexed { index, task ->
                    if (index > 0) HorizontalDivider(Modifier.padding(start = 52.dp), color = colors.hairline)
                    ChecklistRow(task, task.id in checklist.done) { checklist.toggle(task.id) }
                }
            }
        }
    }
}

@Composable
private fun ChecklistRow(task: PreparednessTask, isDone: Boolean, onToggle: () -> Unit) {
    val mark by animateFloatAsState(if (isDone) 1f else 0f, Motion.lively())
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).toggleable(isDone, role = Role.Checkbox) { onToggle() }.padding(12.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(Modifier.size(26.dp), Alignment.Center) {
            Icon(Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(26.dp).alpha(1 - mark), colors.tertiary)
            Icon(Icons.Rounded.CheckCircle, null, Modifier.size(26.dp).scale(0.5f + mark * 0.5f).alpha(mark), colors.emerald)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                val tint = if (isDone) colors.secondary else colors.text
                Icon(Symbols.of(task.icon), null, Modifier.size(20.dp), tint)
                Text(task.title, style = Type.subheadline.semibold.copy(textDecoration = if (isDone) TextDecoration.LineThrough else null), color = tint)
            }
            Text(task.detail, style = Type.footnote, color = colors.secondary)
        }
    }
}
