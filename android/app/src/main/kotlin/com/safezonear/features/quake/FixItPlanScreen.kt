package com.safezonear.features.quake

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.Celebration
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.ShoppingCart
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Services
import com.safezonear.data.FixItTask
import com.safezonear.data.ScannedSpace
import com.safezonear.data.removingFix
import com.safezonear.data.settingFix
import com.safezonear.features.learn.icon
import com.safezonear.features.pro.rememberQuakeLabGate
import com.safezonear.services.AppLinks
import com.safezonear.services.Format
import com.safezonear.services.ReviewMoment
import com.safezonear.services.ReviewPrompt
import com.safezonear.services.findActivity
import com.safezonear.services.shareText
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.QuakeEngine
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.HazardBadge
import com.safezonear.ui.IconWell
import com.safezonear.ui.MenuAction
import com.safezonear.ui.MoreMenu
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.ProgressRing
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Symbols
import com.safezonear.ui.TagChip
import com.safezonear.ui.TipCallout
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.launch

/** Everything there is to secure, room by room, with what it changes and what to buy. */
@Composable
fun FixItPlanScreen() {
    val router = LocalRouter.current
    val store = Services.rooms
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val openLab = rememberQuakeLabGate { router.present(Cover.QuakeLab(it)) }
    val rooms = store.spaces.filter { it.fixItTasks.isNotEmpty() }.sortedByDescending { it.updatedAt }

    val withPlanDone = remember { mutableStateMapOf<String, HazardBand>() }
    val rescoring = remember { mutableStateListOf<String>() }
    var completedRoomName by rememberSaveable { mutableStateOf<String?>(null) }

    /** Works out where a room lands with its whole plan done, and re-runs it with the finished fixes if asked. */
    suspend fun score(roomId: String, saves: Boolean) {
        val room = store.space(roomId) ?: return
        val scenario = room.quakeSummary?.scenario ?: return
        rescoring += roomId
        try {
            if (saves) {
                val summary = QuakeEngine.run(room.quakeInput(), scenario).summary()
                store.update(roomId) { it.copy(quakeSummary = summary) }
            }
            withPlanDone[roomId] = QuakeEngine.worstBand(room.quakeInput(), scenario, room.fixes(done = false)) ?: HazardBand.Low
        } finally {
            rescoring -= roomId
        }
    }
    LaunchedEffect(Unit) { rooms.forEach { if (it.id !in withPlanDone) score(it.id, saves = false) } }

    fun toggle(room: ScannedSpace, task: FixItTask) {
        val isDone = !task.isDone
        store.update(room.id) { it.settingFix(task.id, isDone) }
        if (isDone) {
            ReviewPrompt.record(ReviewMoment.FixCompleted, context.findActivity(), scope)
            if (store.space(room.id)?.fixItTasks?.all { it.isDone } == true) completedRoomName = room.name
        } else completedRoomName = null
        scope.launch { score(room.id, saves = true) }
    }

    Screen(tr(R.string.fix_it_plan), subtitle = tr(R.string.secure_what_would_fall_first)) {
        if (rooms.isEmpty()) {
            EmptyPlan(store.spaces.maxByOrNull { it.updatedAt }, openLab)
            return@Screen
        }
        val tasks = rooms.flatMap { it.fixItTasks }
        PlanSummary(tasks)
        completedRoomName?.let { TipCallout(tr(R.string.every_fix_in_is_done_its_earthquake_test_has_bee, it), Icons.Rounded.Celebration, colors.emerald) }
        rooms.forEach { room ->
            key(room.id) {
                SectionTitle(room.name)
                Card(spacing = 6.dp) {
                    RoomStatus(room, withPlanDone[room.id], room.id in rescoring) { openLab(room.id) }
                    room.sortedFixItTasks.forEach { task ->
                        key(task.id) {
                            HorizontalDivider(color = colors.hairline)
                            FixTaskRow(room, task, { toggle(room, task) }) {
                                store.update(room.id) { it.removingFix(task.id) }
                                scope.launch { score(room.id, saves = true) }
                            }
                        }
                    }
                }
            }
        }
        ShoppingList(tasks.filterNot { it.isDone })
    }
}

@Composable
private fun EmptyPlan(room: ScannedSpace?, onTest: (String) -> Unit) = Column(Modifier.fillMaxWidth().padding(top = 70.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
    IconWell(Icons.Rounded.Handyman, colors.orange, 72.dp)
    Text(tr(R.string.nothing_in_your_plan_yet), Modifier.semantics { heading() }, style = Type.title2, textAlign = TextAlign.Center)
    Text(tr(R.string.run_an_earthquake_test_on_one_of_your_rooms_then), style = Type.subheadline, color = colors.secondary, textAlign = TextAlign.Center)
    if (room != null) PillButton(tr(R.string.test, room.name), { onTest(room.id) }, kind = PillKind.Danger, icon = Symbols.earthquake)
}

@Composable
private fun PlanSummary(tasks: List<FixItTask>) {
    val done = tasks.count { it.isDone }
    val minutes = tasks.filterNot { it.isDone }.sumOf { it.fix.minutes }
    val progress = if (tasks.isEmpty()) 0f else done.toFloat() / tasks.size
    val shown by animateFloatAsState(progress, Motion.lively())
    Card(Modifier.semantics(mergeDescendants = true) {}, padding = 16.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp), verticalAlignment = Alignment.CenterVertically) {
            ProgressRing(shown, Modifier.size(72.dp), 8.dp, colors.emerald) { Text(Format.percent(progress.toDouble()), style = Type.subheadline.bold) }
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(tr(R.string.of_fixes_done, done, tasks.size), style = Type.headline)
                Text(if (minutes > 0) tr(R.string.about_left, Format.minutes(minutes)) else tr(R.string.all_done_re_test_a_room_after_you_move_furniture), style = Type.subheadline, color = colors.secondary)
            }
        }
    }
}

@Composable
private fun RoomStatus(room: ScannedSpace, withPlanDone: HazardBand?, isRescoring: Boolean, onTest: () -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    room.quakeSummary?.let { summary ->
        Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(tr(R.string.now), style = Type.caption, color = colors.secondary)
                HazardBadge(summary.worstBand ?: HazardBand.Low)
            }
            Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(18.dp), colors.secondary)
            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(tr(R.string.with_the_plan_done), style = Type.caption, color = colors.secondary)
                if (withPlanDone != null) HazardBadge(withPlanDone) else CircularProgressIndicator(Modifier.size(18.dp), colors.secondary, 2.dp)
            }
            Spacer(Modifier.weight(1f))
            if (isRescoring) {
                val label = tr(R.string.re_scoring)
                CircularProgressIndicator(Modifier.size(18.dp).semantics { contentDescription = label }, colors.secondary, 2.dp)
            }
        }
        Text(tr(R.string.worst_hazard_at, summary.scenario.title), style = Type.caption, color = colors.secondary)
    }
    PillButton(tr(R.string.open_earthquake_test), onTest, kind = PillKind.Tonal, compact = true, icon = Symbols.earthquake)
}

/** What an object is called in lists: the type the simulator settled on, else its scan category. */
@Composable
private fun ScannedSpace.objectName(objectId: String): Pair<String, ImageVector> {
    val archetype = quakeSummary?.entries?.firstOrNull { it.objectId == objectId }?.archetype ?: archetypeOverrides[objectId]
    if (archetype != null) return archetype.displayName to Symbols.of(archetype)
    val category = objects.firstOrNull { it.id == objectId }?.category ?: return tr(R.string.t_object) to Symbols.box
    return category.displayName to Symbols.of(category)
}

@Composable
private fun FixTaskRow(room: ScannedSpace, task: FixItTask, onToggle: () -> Unit, onRemove: () -> Unit) = Row(verticalAlignment = Alignment.CenterVertically) {
    val (name, icon) = room.objectName(task.subjectId)
    val mark by animateFloatAsState(if (task.isDone) 1f else 0f, Motion.lively())
    Row(
        Modifier.weight(1f).clip(RoundedCornerShape(14.dp)).toggleable(task.isDone, role = Role.Checkbox) { onToggle() }.padding(vertical = 10.dp), horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(Modifier.size(26.dp)) {
            Icon(Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(26.dp).alpha(1 - mark), colors.tertiary)
            Icon(Icons.Rounded.CheckCircle, null, Modifier.size(26.dp).alpha(mark), colors.emerald)
        }
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(task.fix.title, style = Type.subheadline.semibold.copy(textDecoration = if (task.isDone) TextDecoration.LineThrough else null), color = if (task.isDone) colors.secondary else colors.text)
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(icon, null, Modifier.size(15.dp), colors.secondary)
                Text(name, style = Type.caption, color = colors.secondary)
            }
            if (!task.isDone) Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                TagChip(tr(R.string.min, task.fix.minutes), colors.blue)
                TagChip(task.fix.cost.displayName, colors.blue)
            }
        }
    }
    MoreMenu(listOf(MenuAction(tr(R.string.remove_2), Icons.Rounded.Delete, isDestructive = true, onClick = onRemove)), background = Color.Transparent)
}

@Composable
private fun ShoppingList(tasks: List<FixItTask>) {
    val items = tasks.flatMap { it.fix.hardware }.groupingBy { it }.eachCount().toList()
    if (items.isEmpty()) return
    val context = LocalContext.current
    SectionTitle(tr(R.string.shopping_list))
    Card {
        items.forEach { (name, count) ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.ShoppingCart, null, Modifier.size(18.dp), colors.secondary)
                Text(name, Modifier.weight(1f), style = Type.subheadline)
                if (count > 1) Text(tr(R.string.text, count), style = Type.subheadline, color = colors.secondary)
            }
        }
        PillButton(
            tr(R.string.share_shopping_list),
            { context.shareText(items.joinToString("\n") { (name, count) -> if (count > 1) "• $name ×$count" else "• $name" } + "\n\n" + tr(R.string.earthquake_fix_it_list_from_safezone_ar, AppLinks.PLAY_STORE)) },
            kind = PillKind.Tonal, compact = true, icon = Icons.Rounded.Share,
        )
    }
    Text(tr(R.string.choose_screws_and_wall_plugs_rated_for_your_wall), Modifier.padding(horizontal = 6.dp), style = Type.footnote, color = colors.secondary)
}
