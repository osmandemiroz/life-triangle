package com.safezonear.features.onboarding

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.MutableFloatState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.lerp as lerpRect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp as lerpColor
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.features.quake.tint
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.Keyframes
import com.safezonear.ui.LocalAppColors
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.PlanArt
import com.safezonear.ui.ProtectiveAction
import com.safezonear.ui.ProtectiveActionPictogram
import com.safezonear.ui.Shapes
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.drawPlan
import com.safezonear.ui.eased
import com.safezonear.ui.rememberSeconds
import com.safezonear.ui.seismographTrace
import com.safezonear.ui.sprung
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** The room every page of the introduction draws, in design units. */
private object Plan {
    val size = Size(342f, 340f)
    /** The shorter stage of the last page. */
    const val COMPACT_HEIGHT = 250f

    val room = rect(36f, 36f, 270f, 232f)
    val window = rect(96f, 34f, 70f, 4f)
    val bed = rect(52f, 54f, 88f, 126f)
    val nightstand = rect(148f, 54f, 26f, 26f)
    val wardrobe = rect(266f, 60f, 36f, 108f)
    /** The wardrobe lying on the floor: its height now spans the room from the same wall. */
    val wardrobeFallen = rect(180f, 60f, 122f, 108f)
    val shelf = rect(40f, 196f, 20f, 66f)
    val desk = rect(196f, 206f, 106f, 58f)
    val chair = rect(237f, 178f, 24f, 24f)
    val safeZone = rect(192f, 200f, 112f, 66f)
}

private fun rect(x: Float, y: Float, width: Float, height: Float) = PlanArt.rect(x, y, width, height)

// A burst of ground motion that decays: strongest early, settling by about 1.7 s.
private val jitterX = Keyframes(0f to 0f, .10f to -4f, .21f to 5f, .32f to -6f, .43f to 6f, .55f to -5f, .67f to 5f, .81f to -4f, .96f to 3f, 1.14f to -2f, 1.36f to 1f, 1.66f to 0f)
private val jitterY = Keyframes(0f to 0f, .10f to 1f, .21f to -2f, .32f to 2f, .43f to -1f, .55f to 2f, .67f to -2f, .81f to 1f, .96f to -1f, 1.14f to 1f, 1.66f to 0f)
private val jitterTurn = Keyframes(0f to 0f, .10f to -.6f, .21f to .7f, .32f to -.8f, .43f to .6f, .55f to -.7f, .67f to .5f, .81f to -.4f, .96f to .3f, 1.14f to -.2f, 1.36f to .1f, 1.66f to 0f)
private const val SHAKE_START = 0.45f
/** Long enough for every animation on a page to have finished. */
private const val SETTLED = 30f

private class Detection(val rect: Rect, val radius: Float, val delay: Float, val label: String? = null, val labelAt: Offset = Offset.Zero, val labelDelay: Float = 0f)

/**
 * One room that carries the whole introduction: it trembles, is scanned, is shaken until its
 * wardrobe falls, and finally shrinks into the building around it.
 */
@Composable
fun OnboardingStage(beat: OnboardingBeat, shakeRun: Int, modifier: Modifier = Modifier) {
    val reduceMotion = LocalReduceMotion.current
    val palette = colors
    val measurer = rememberTextMeasurer()
    val still = if (reduceMotion) SETTLED else 0f

    // Everything is drawn from clocks, so moving between pages never leaves a half-finished animation behind.
    val seconds = rememberSeconds()
    val scanClock = remember { mutableFloatStateOf(still) }
    val shakeClock = remember { mutableFloatStateOf(still) }
    val buildingClock = remember { mutableFloatStateOf(still) }
    suspend fun run(clock: MutableFloatState, until: Float) {
        clock.floatValue = still
        if (reduceMotion) return
        val start = withFrameNanos { it }
        while (clock.floatValue < until) withFrameNanos { clock.floatValue = (it - start) / 1e9f }
    }
    LaunchedEffect(beat, shakeRun) {
        when (beat) {
            OnboardingBeat.Scan -> run(scanClock, SETTLED * 20)
            OnboardingBeat.Limits -> run(buildingClock, 2f)
            OnboardingBeat.ShakeTest -> {
                launch {
                    if (reduceMotion) return@launch
                    delay((SHAKE_START * 1000).toLong())
                    Services.haptics.rumble(1.5, listOf(0.85)) { 0.45f * (1 - it.toFloat() / 1.6f) }
                }
                try {
                    run(shakeClock, SETTLED * 20)
                } finally {
                    Services.haptics.stop()
                }
            }
            else -> Unit
        }
    }

    @Composable
    fun presence(vararg beats: OnboardingBeat, duration: Int = 450) = animateFloatAsState(if (beat in beats) 1f else 0f, tween(duration), label = "presence")
    val hook = presence(OnboardingBeat.Hook)
    val scan = presence(OnboardingBeat.Scan)
    val shake = presence(OnboardingBeat.ShakeTest)
    val limits = presence(OnboardingBeat.Limits, duration = 750)
    val emergency = presence(OnboardingBeat.WhenItShakes)

    val detections = listOf(
        Detection(rect(96f, 33f, 70f, 6f), 2f, .25f, tr(R.string.window), Offset(104f, 46f), .65f),
        Detection(Plan.bed, 8f, .45f, tr(R.string.bed), Offset(70f, 134f), .85f),
        Detection(Plan.nightstand, 4f, .45f),
        Detection(Plan.wardrobe, 3f, .5f, tr(R.string.wardrobe), Offset(182f, 102f), .95f),
        Detection(Plan.chair, 12f, 1.65f),
        Detection(Plan.shelf, 2f, 1.8f, tr(R.string.shelf), Offset(66f, 222f), 2.1f),
        Detection(Plan.desk, 4f, 1.9f, tr(R.string.desk), Offset(222f, 244f), 2.25f),
    )
    val words = StageWords(
        tr(R.string.stays_on_this_phone), tr(R.string.objects_found, detections.size), tr(R.string.avoid), tr(R.string.anchored), tr(R.string.take_cover),
        listOf(tr(R.string.recommended), tr(R.string.needs_review), tr(R.string.avoid)), tr(R.string.this_room), tr(R.string.mapped_by_you), tr(R.string.the_building), tr(R.string.not_assessed),
    )

    Box(modifier.clip(Shapes.card).drawBehind { drawRect(lerpColor(palette.card, Color(0xFF161618), emergency.value)) }.border(0.5.dp, colors.hairline, Shapes.card)) {
        Canvas(Modifier.fillMaxSize()) {
            if (emergency.value >= 1f) return@Canvas
            val height = Plan.size.height + (Plan.COMPACT_HEIGHT - Plan.size.height) * limits.value
            drawPlan(palette, measurer, Size(Plan.size.width, height)) {
                val visible = 1 - emergency.value
                if (hook.value > 0f) seismograph(seconds.value, hook.value * visible)
                if (limits.value > 0f) building(buildingClock.floatValue, limits.value, words)

                val time = shakeClock.floatValue
                val since = time - SHAKE_START
                // The trace phase under the pen, so the room trembles with the line being drawn.
                val signal = if (reduceMotion) 0f else seismographTrace(0.368 - seconds.value * 0.9) * hook.value
                val zoom = 1 + (0.19f - 1) * limits.value
                scope.withTransform({
                    translate(111.5f * limits.value, 104f * limits.value)
                    scale(zoom, zoom, Offset.Zero)
                    translate(signal * 5 + jitterX.at(since) * shake.value, signal * -1.5f + jitterY.at(since) * shake.value)
                    rotate(signal * 0.7f + jitterTurn.at(since) * shake.value, Offset(171f, 153f))
                }) {
                    room(
                        visible, 1 - 0.85f * scan.value,
                        sprung(time, 1f, 0.5f) * shake.value, eased(time, 1f, 0.9f) * shake.value,
                    )
                }
                if (scan.value > 0f) scanning(scanClock.floatValue, scan.value, detections, words, !reduceMotion)
                if (shake.value > 0f) safetyMap(time, shake.value, words, !reduceMotion)
            }
        }
        if (emergency.value > 0f) ProtectiveSteps(Modifier.fillMaxSize().graphicsLayer { alpha = emergency.value })
    }
}

private class StageWords(
    val stays: String, val found: String, val avoid: String, val anchored: String, val cover: String, val legend: List<String>,
    val thisRoom: String, val mapped: String, val theBuilding: String, val notAssessed: String,
)

private fun PlanArt.room(alpha: Float, furnitureAlpha: Float, tipped: Float, shifted: Float) {
    if (alpha <= 0f) return
    val bounds = rect(-20f, -20f, 382f, 380f)
    val layer = Paint().apply { this.alpha = alpha }
    val canvas = scope.drawContext.canvas
    canvas.saveLayer(bounds, layer)
    fill(Plan.room, colors.planFloor, 6f)
    outline(Plan.room, colors.ink, 6f, 3f)

    // A window pane set into the top wall.
    fill(Plan.window, colors.planFloor)
    fill(Plan.window, colors.blue.copy(alpha = 0.14f))
    outline(Plan.window, colors.blue, width = 1f)

    // The door: a gap in the bottom wall, its leaf, and its swing.
    fill(rect(104f, 266f, 40f, 4f), colors.planFloor)
    line(Offset(104f, 268f), Offset(104f, 230f))
    scope.drawArc(colors.ink.copy(alpha = 0.35f), -90f, 90f, false, Offset(66f, 230f), Size(76f, 76f), style = Stroke(1f, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3f, 3f))))

    canvas.saveLayer(bounds, Paint().apply { this.alpha = furnitureAlpha })
    block(Plan.bed, colors.muted, 8f)
    block(rect(59f, 61f, 34f, 20f), colors.card, 6f, 1.2f)
    block(rect(99f, 61f, 34f, 20f), colors.card, 6f, 1.2f)
    line(Offset(52f, 104f), Offset(140f, 104f), colors.ink.copy(alpha = 0.35f), 1f)
    block(Plan.nightstand, colors.muted)
    block(rect(155f, 61f, 12f, 12f), colors.card, 6f, 1f)

    // Width and position change together, so the wardrobe falls away from its wall.
    val wardrobe = lerpRect(Plan.wardrobe, Plan.wardrobeFallen, tipped)
    block(wardrobe, colors.planTall, 3f)
    line(Offset(wardrobe.left, wardrobe.center.y), Offset(wardrobe.right, wardrobe.center.y), width = 1f)

    block(Plan.shelf, colors.planTall, 2f)
    listOf(212f, 229f, 246f).forEach { line(Offset(40f, it), Offset(60f, it), width = 0.8f) }
    block(Plan.desk, colors.card)
    outline(rect(232f, 222f, 36f, 24f), colors.ink, 3f, 1f)
    block(Plan.chair.translate(-8f * shifted, -6f * shifted), colors.muted, 12f)
    canvas.restore()
    canvas.restore()
}

/** The trace under the room, drawn by a pen at its right end. */
private fun PlanArt.seismograph(time: Float, alpha: Float) {
    val path = Path()
    val pen = 300f
    for (index in 0..100) {
        val x = pen * index / 100
        val y = 306f - seismographTrace(0.368 + (pen - x) / 342.0 * 3 - time * 0.9) * 44 * 0.45f * 0.9f
        if (index == 0) path.moveTo(x, y) else path.lineTo(x, y)
    }
    scope.drawPath(path, Brush.horizontalGradient(0f to colors.ink.copy(alpha = 0f), 0.18f to colors.ink.copy(alpha = alpha), 1f to colors.ink.copy(alpha = alpha), endX = pen), style = Stroke(1.6f, cap = StrokeCap.Round, join = StrokeJoin.Round))
    val tip = Offset(pen, 306f - seismographTrace(0.368 - time * 0.9) * 44 * 0.45f * 0.9f)
    scope.drawCircle(colors.brand.copy(alpha = 0.18f * alpha), 8f, tip)
    scope.drawCircle(colors.brand.copy(alpha = alpha), 4f, tip)
}

private fun PlanArt.scanning(time: Float, alpha: Float, detections: List<Detection>, words: StageWords, isMoving: Boolean) {
    for (item in detections) {
        val shown = eased(time, item.delay, 0.45f) * alpha
        if (shown <= 0f) continue
        scope.scale(0.94f + 0.06f * shown, item.rect.center) {
            fill(item.rect, colors.brand.copy(alpha = 0.08f * shown), item.radius)
            outline(item.rect, colors.brand.copy(alpha = shown), item.radius, 2f)
        }
    }
    if (isMoving) {
        // The scanner's light, trailing just behind the line.
        val phase = time % 3.2f
        val y = 36 + 232 * (phase / 2.8f).coerceAtMost(1f)
        val light = min(phase / 0.17f, ((2.8f - phase) / 0.23f)).coerceIn(0f, 1f) * alpha
        if (light > 0f) {
            val top = max(y - 24, 36f)
            scope.drawRect(Brush.verticalGradient(listOf(colors.brand.copy(alpha = 0f), colors.brand.copy(alpha = 0.16f * light)), top, y), Offset(36f, top), Size(270f, y - top))
            fill(rect(30f, y - 1, 282f, 2f), colors.brand.copy(alpha = light), 1f)
        }
    }
    for (item in detections) if (item.label != null) tag(item.label, item.labelAt, eased(time, item.labelDelay, 0.25f) * alpha, 11f, 20f, 0.85f + 0.15f * sprung(time, item.labelDelay, 0.4f))
    lock(Offset(24f, 303f), colors.secondary.copy(alpha = alpha))
    text(words.stays, Offset(34f, 296f), 12f, colors.secondary.copy(alpha = alpha), FontWeight.Normal)
    text(words.found, Offset(324f, 296f), 12f, colors.text.copy(alpha = alpha * eased(time, 2.4f, 0.4f)), alignment = 1f)
}

private fun PlanArt.lock(center: Offset, color: Color) {
    fill(Rect(center + Offset(-4f, -1.5f), Size(8f, 6.5f)), color, 1.5f)
    scope.drawArc(color, 180f, 180f, false, center + Offset(-2.6f, -5f), Size(5.2f, 7f), style = Stroke(1.4f))
}

private fun PlanArt.safetyMap(time: Float, alpha: Float, words: StageWords, isMoving: Boolean) {
    val hazards = eased(time, 2.2f, 0.4f) * alpha
    val shelf = eased(time, 2.35f, 0.4f) * alpha
    fun zone(rect: Rect, tint: Color, radius: Float, strength: Float) {
        if (strength <= 0f) return
        hatching(rect, tint.copy(alpha = 0.3f * strength), radius, 7f)
        outline(rect, tint.copy(alpha = strength), radius, dash = floatArrayOf(5f, 4f))
    }
    zone(rect(178f, 56f, 126f, 116f), colors.red, 10f, hazards)
    zone(rect(92f, 40f, 78f, 30f), colors.red, 8f, hazards)
    zone(rect(40f, 190f, 70f, 74f), colors.amber, 10f, shelf)

    val safe = eased(time, 2.65f, 0.3f) * alpha
    if (safe > 0f) scope.scale(0.6f + 0.4f * sprung(time, 2.65f, 0.55f), Plan.safeZone.center) {
        fill(Plan.safeZone, colors.emerald.copy(alpha = 0.14f * safe), 12f)
        outline(Plan.safeZone, colors.emerald.copy(alpha = safe), 12f, 2f)
    }
    if (isMoving && time > 3.2f) {
        val ping = eased((time - 3.2f) % 1.6f, 0f, 1.1f)
        scope.drawCircle(colors.emerald.copy(alpha = 0.7f * (1 - ping) * alpha), 30 * (1 + ping), Offset(249f, 233f), style = Stroke(2f))
    }
    chip(words.avoid, Offset(190f, 144f), colors.actionRed, hazards, 0.85f + 0.15f * sprung(time, 2.2f, 0.4f))
    chip(words.anchored, Offset(44f, 164f), colors.actionAmber, shelf, 0.85f + 0.15f * sprung(time, 2.4f, 0.4f))
    chip(words.cover, Offset(212f, 272f), colors.actionGreen, eased(time, 2.8f, 0.3f) * alpha, 0.85f + 0.15f * sprung(time, 2.8f, 0.4f), showsCheck = true)

    // The same words the results screen uses, so the map reads the same later.
    val layouts = words.legend.map { measure(it, 12f, FontWeight.Normal) }
    val width = layouts.sumOf { it.size.width } + 14 * 3 + 14 * 2
    var x = (Plan.size.width - width) / 2f
    layouts.zip(listOf(colors.emerald, colors.amber, colors.red)).forEach { (layout, tint) ->
        scope.drawCircle(tint.copy(alpha = alpha), 4f, Offset(x + 4, 314f))
        scope.drawText(layout, colors.secondary.copy(alpha = alpha), Offset(x + 14, 314f - layout.size.height / 2f))
        x += 28 + layout.size.width
    }
}

private val panes = listOf(124f to 58f, 146f to 58f, 186f to 58f, 208f to 58f, 186f to 120f, 208f to 120f, 124f to 182f, 146f to 182f, 186f to 182f, 208f to 182f)

/** The building drawn around the room, with the scanned flat marked: the app knows this room, not the structure. */
private fun PlanArt.building(time: Float, alpha: Float, words: StageWords) {
    val body = rect(110f, 40f, 124f, 186f)
    outline(rect(100f, 28f, 144f, 208f), colors.amber.copy(alpha = eased(time, 0.65f, 0.5f) * alpha), 12f, dash = floatArrayOf(4f, 4f))
    line(Offset(24f, 226f), Offset(318f, 226f), colors.ink.copy(alpha = alpha))

    // The outline draws itself, once around.
    val length = 2 * (body.width + body.height)
    val drawn = eased(time, 0.15f, 0.9f) * length
    if (drawn > 0f) scope.drawRect(colors.ink.copy(alpha = alpha), body.topLeft, body.size, style = Stroke(2f, pathEffect = PathEffect.dashPathEffect(floatArrayOf(drawn, length))))

    val detail = eased(time, 0.6f, 0.4f) * alpha
    val thin = colors.ink.copy(alpha = 0.45f * detail)
    line(Offset(110f, 102f), Offset(234f, 102f), thin, 1f)
    line(Offset(110f, 164f), Offset(234f, 164f), thin, 1f)
    line(Offset(173f, 40f), Offset(173f, 226f), thin, 1f)
    panes.forEach { (x, y) ->
        fill(rect(x, y, 14f, 22f), colors.muted.copy(alpha = detail), 2f)
        outline(rect(x, y, 14f, 22f), colors.ink.copy(alpha = 0.35f * detail), 2f, 1f)
    }
    fill(rect(116f, 108f, 56f, 50f), colors.brand.copy(alpha = 0.08f * detail), 4f)
    outline(rect(116f, 108f, 56f, 50f), colors.brand.copy(alpha = detail), 4f)
    line(Offset(96f, 133f), Offset(114f, 133f), colors.emerald.copy(alpha = detail))

    val left = eased(time, 0.9f, 0.4f) * alpha
    text(words.thisRoom, Offset(94f, 116f), 12f, colors.emerald.copy(alpha = left), FontWeight.Bold, 1f)
    text(words.mapped, Offset(94f, 132f), 11f, colors.secondary.copy(alpha = left), FontWeight.Normal, 1f)
    val right = eased(time, 1f, 0.4f) * alpha
    text(words.theBuilding, Offset(252f, 36f), 12f, colors.amber.copy(alpha = right), FontWeight.Bold)
    text(words.notAssessed, Offset(252f, 52f), 11f, colors.secondary.copy(alpha = right), FontWeight.Normal)
}

/** Drop, Cover, Hold On, taking turns to stand out. */
@Composable
private fun ProtectiveSteps(modifier: Modifier) = CompositionLocalProvider(LocalAppColors provides AppColors.Dark) {
    val seconds = rememberSeconds()
    val reduceMotion = LocalReduceMotion.current
    val current by remember { derivedStateOf { (seconds.value / 1.5f).toInt() % 3 } }
    Row(modifier.padding(12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        listOf(ProtectiveAction.Drop to tr(R.string.drop), ProtectiveAction.Cover to tr(R.string.cover), ProtectiveAction.HoldOn to tr(R.string.hold_on)).forEachIndexed { index, (action, caption) ->
            val strength by animateFloatAsState(if (reduceMotion || index == current) 1f else 0f, tween(300), label = "step")
            val isLit = !reduceMotion
            val brand = colors.brand
            Column(
                Modifier.weight(1f).fillMaxHeight().clip(RoundedCornerShape(18.dp))
                    .drawBehind {
                        val lit = if (isLit) strength else 0f
                        drawRect(lerpColor(Color.White.copy(alpha = 0.03f), brand.copy(alpha = 0.12f), lit))
                        drawRoundRect(lerpColor(Color.White.copy(alpha = 0.08f), brand, lit), cornerRadius = CornerRadius(18.dp.toPx()), style = Stroke(3.dp.toPx()))
                    }.padding(horizontal = 6.dp, vertical = 14.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(Format.integer(index + 1), style = Type.caption.bold, color = colors.secondary)
                Spacer(Modifier.weight(1f))
                ProtectiveActionPictogram(action, Modifier.fillMaxWidth().graphicsLayer { alpha = 0.4f + 0.6f * strength })
                Spacer(Modifier.height(10.dp))
                AutoSizeText(caption, Type.subheadline.copy(fontWeight = FontWeight.Black, color = colors.text, textAlign = TextAlign.Center))
                Spacer(Modifier.weight(1f))
            }
        }
    }
}
