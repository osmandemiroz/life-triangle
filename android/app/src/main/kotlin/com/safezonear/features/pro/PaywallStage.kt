package com.safezonear.features.pro

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.features.learn.icon
import com.safezonear.tr
import com.safezonear.ui.Keyframes
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.PlanArt
import com.safezonear.ui.SeismographLine
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.drawPlan
import com.safezonear.ui.eased
import com.safezonear.ui.rememberSeconds
import com.safezonear.ui.semibold

// Six seconds: calm, a burst of shaking, the bookshelf tips and is stood back up.
private val shakeX = Keyframes.swings(2.2f, 0.12f, -2f, 2f, -3f, 3f, -3f, 2f, -2f, 1f, -1f, 0f)
private val shakeY = Keyframes.swings(2.2f, 0.12f, 1f, -1f, 1f, -1f, 0.5f, -0.5f, 0.5f, 0f)
private val tilt = Keyframes.swings(2.2f, 0.12f, -0.5f, 0.5f, -0.6f, 0.6f, -0.4f, 0.4f, -0.3f, 0.2f, 0f)
private val danger = Keyframes(0f to 0.45f, 2.5f to 0.45f, 3.2f to 1f, 4.8f to 1f, 6f to 0.45f)
private val tip = Keyframes(0f to 0f, 2.8f to 0f, 3.3f to 1f, 4.8f to 1f, 5.5f to 0f)

private fun rect(x: Float, y: Float, width: Float, height: Float) = PlanArt.rect(x, y, width, height)

/** A home of four rooms going through an earthquake, over and over. */
@Composable
internal fun PaywallHomeStage() {
    // Without animations it stands still, with the fall zones fully marked.
    val seconds = rememberSeconds(still = 4.8f)
    val reduceMotion = LocalReduceMotion.current
    val palette = colors
    val measurer = rememberTextMeasurer()
    val names = listOf(tr(R.string.bedroom), tr(R.string.kids_room), tr(R.string.living_room), tr(R.string.kitchen))
    val label = tr(R.string.a_home_of_four_rooms_in_the_earthquake_simulator)
    Column(Modifier.clearAndSetSemantics { contentDescription = label; role = Role.Image }, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Canvas(Modifier.fillMaxWidth().widthIn(max = 420.dp).aspectRatio(316f / 166f)) {
            drawPlan(palette, measurer, Size(316f, 166f)) {
                val t = if (reduceMotion) 4.8f else (seconds.value - 4.8f) % 6f
                scope.withTransform({
                    translate(8f + shakeX.at(t), 5f + shakeY.at(t))
                    rotate(tilt.at(t), Offset(150f, 76f))
                }) { home(names, if (reduceMotion) 1f else danger.at(t), if (reduceMotion) 0f else tip.at(t)) }
            }
        }
        StageCaption(tr(R.string.earthquake_test_4_rooms), null) { SeismographLine(Modifier.weight(1f).height(26.dp), colors.brand, 1.6.dp, 0.9f) }
    }
}

private fun PlanArt.home(names: List<String>, danger: Float, tip: Float) {
    val outer = rect(-1.5f, -1.5f, 303f, 155f)
    fill(outer, colors.planFloor, 7f)
    // Inner walls, with gaps for the doors.
    listOf(rect(159f, 0f, 2f, 56f), rect(159f, 80f, 2f, 72f), rect(0f, 87f, 100f, 2f), rect(124f, 87f, 36f, 2f), rect(160f, 95f, 16f, 2f), rect(200f, 95f, 100f, 2f)).forEach { fill(it, colors.ink) }

    // Bedroom: the wardrobe would fall forward; the inside corner is the place to take cover.
    fallZone(rect(96f, 21f, 62f, 26f), danger)
    block(rect(100f, 4f, 54f, 14f), colors.planTall, 3f)
    bed(rect(12f, 30f, 50f, 50f), true)
    block(rect(66f, 32f, 12f, 12f), colors.muted, 2f, 1.2f)
    coverSpot(rect(106f, 54f, 44f, 26f), true)
    tag(names[0], Offset(8f, 8f))

    // Kids' room: a low shelf along the wall.
    fallZone(rect(92f, 113f, 64f, 23f), danger)
    block(rect(96f, 138f, 56f, 11f), colors.planTall, 2f)
    bed(rect(10f, 117f, 46f, 28f), false)
    tag(names[1], Offset(8f, 95f))

    // Living room: the bookshelf on the right wall tips into the room.
    fallZone(rect(256f, 8f, 25f, 64f), danger)
    val width = 13 + 23 * tip
    block(rect(296 - width, 12f, width, 56f), colors.planTall, 2f)
    block(rect(188f, 38f, 36f, 18f), colors.muted, 9f, 1.2f)
    block(rect(172f, 64f, 66f, 22f), colors.card, 6f)
    fill(rect(173.5f, 65.5f, 63f, 6f), colors.muted, 4f)
    tag(names[2], Offset(168f, 8f))

    // Kitchen: under the sturdy table is the place to take cover.
    coverSpot(rect(230f, 102f, 54f, 32f), false)
    block(rect(237f, 106f, 40f, 24f), colors.card, 3f)
    scope.drawCircle(colors.actionGreen, 7f, Offset(283f, 103f))
    check(Offset(283f, 102.6f), 3.4f, Color.White, 1.6f)
    block(rect(166f, 138f, 128f, 10f), colors.muted, 2f, 1.2f)
    tag(names[3], Offset(168f, 103f))

    outline(outer, colors.ink, 7f, 3f)
    // A window on the living room's outside wall.
    fill(rect(199f, -3f, 56f, 3f), colors.blue)
}

/** The locked room, waiting for its earthquake test. */
@Composable
internal fun PaywallRoomStage(roomName: String) {
    val palette = colors
    val measurer = rememberTextMeasurer()
    val label = tr(R.string.floor_plan_of_its_earthquake_test_needs_safezone, roomName)
    Column(Modifier.clearAndSetSemantics { contentDescription = label; role = Role.Image }, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Canvas(Modifier.fillMaxWidth().widthIn(max = 420.dp).aspectRatio(290f / 146f)) {
            drawPlan(palette, measurer, Size(290f, 146f)) {
                scope.translate(8f, 5f) {
                    val outer = rect(-1.5f, -1.5f, 277f, 137f)
                    fill(outer, colors.planFloor, 7f)
                    bed(rect(12f, 14f, 54f, 80f), true)
                    fallZone(rect(224f, 18f, 32f, 78f))
                    block(rect(258f, 22f, 12f, 70f), colors.planTall, 2f)
                    coverSpot(rect(120f, 44f, 60f, 34f), true)
                    block(rect(122f, 90f, 16f, 16f), colors.card, 8f, 1.2f)
                    block(rect(92f, 110f, 78f, 18f), colors.muted, 2f, 1.2f)
                    block(rect(186f, 110f, 30f, 18f), colors.muted, 3f, 1.2f)
                    outline(outer, colors.ink, 7f, 3f)
                    // A window on the top wall, and the doorway on the left.
                    fill(rect(103f, -3f, 70f, 3f), colors.blue)
                    fill(rect(-3f, 101f, 3f, 26f), colors.planFloor)
                }
            }
        }
        StageCaption(tr(R.string.earthquake_test_needs_pro), Icons.Rounded.Lock) {
            Canvas(Modifier.weight(1f).height(26.dp)) {
                drawLine(palette.ink.copy(alpha = 0.22f), Offset(0f, size.height / 2), Offset(size.width, size.height / 2), 1.6.dp.toPx(), StrokeCap.Round, PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 5.dp.toPx())))
            }
        }
    }
}

@Composable
private fun StageCaption(text: String, icon: ImageVector?, trace: @Composable RowScope.() -> Unit) = Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
    Row(Modifier.heightIn(min = 26.dp).background(colors.muted, CircleShape).padding(horizontal = 10.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        if (icon != null) Icon(icon, null, Modifier.size(12.dp)) else Box(Modifier.size(6.dp).background(colors.brand, CircleShape))
        Text(text, style = Type.caption.semibold, maxLines = 1)
    }
    trace()
}

@Composable
internal fun PaywallUnlockedSeal() {
    val seconds = rememberSeconds()
    val pop = remember { Animatable(0.6f) }
    LaunchedEffect(Unit) { pop.animateTo(1f, spring(0.6f, 160f)) }
    val palette = colors
    val label = tr(R.string.safezone_pro_is_unlocked)
    Box(Modifier.fillMaxWidth().padding(vertical = 8.dp).clearAndSetSemantics { contentDescription = label; role = Role.Image }, Alignment.Center) {
        Canvas(Modifier.size(120.dp)) {
            val wave = eased(seconds.value % 2.4f, 0f, 2.2f)
            drawCircle(palette.emerald.copy(alpha = 0.3f * (1 - wave)), size.width / 2 * (0.8f + 0.45f * wave), style = Stroke(2.dp.toPx()))
            drawCircle(palette.emerald.copy(alpha = 0.12f), size.width / 2 - 12.dp.toPx())
        }
        Box(Modifier.size(76.dp).scale(pop.value).background(colors.actionGreen, CircleShape), Alignment.Center) { Icon(Icons.Rounded.Check, null, Modifier.size(42.dp), Color.White) }
    }
}
