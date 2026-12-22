package com.safezonear.ui

import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.sp
import kotlin.math.min

/**
 * Draws the little floor plans in the introduction and on the Pro screen. Everything is placed in a
 * picture's own design units, which [draw] scales to whatever size the picture is shown at.
 */
class PlanArt(val scope: DrawScope, val colors: AppColors, private val measurer: TextMeasurer) {
    private val hatch = Path()

    fun line(from: Offset, to: Offset, color: Color = colors.ink, width: Float = 1.5f, dash: FloatArray? = null) =
        scope.drawLine(color, from, to, width, StrokeCap.Round, dash?.let { PathEffect.dashPathEffect(it) })

    fun fill(rect: Rect, color: Color, radius: Float = 0f) = scope.drawRoundRect(color, rect.topLeft, rect.size, CornerRadius(radius))

    fun outline(rect: Rect, color: Color, radius: Float = 0f, width: Float = 1.5f, dash: FloatArray? = null) =
        scope.drawRoundRect(color, rect.topLeft, rect.size, CornerRadius(radius), Stroke(width, pathEffect = dash?.let { PathEffect.dashPathEffect(it) }))

    /** A piece of furniture seen from above. */
    fun block(rect: Rect, fill: Color, radius: Float = 4f, width: Float = 1.5f) {
        fill(rect, fill, radius)
        outline(rect, colors.ink, radius, width)
    }

    /** Diagonal lines filling [rect]. */
    fun hatching(rect: Rect, color: Color, radius: Float, spacing: Float = 6f) {
        hatch.rewind()
        hatch.addRoundRect(RoundRect(rect, CornerRadius(radius)))
        scope.clipPath(hatch) {
            var x = rect.left - rect.height
            while (x < rect.right) {
                drawLine(color, Offset(x, rect.bottom), Offset(x + rect.height, rect.top), 2f)
                x += spacing
            }
        }
    }

    /** Where furniture would land: red, hatched. */
    fun fallZone(rect: Rect, alpha: Float = 1f) {
        fill(rect, colors.red.copy(alpha = 0.07f * alpha), 6f)
        hatching(rect, colors.red.copy(alpha = 0.32f * alpha), 6f)
        outline(rect, colors.red.copy(alpha = 0.75f * alpha), 6f)
    }

    /** A place to take cover: green, with an optional check in the middle. */
    fun coverSpot(rect: Rect, showsCheck: Boolean) {
        fill(rect, colors.emerald.copy(alpha = 0.12f), 8f)
        outline(rect, colors.emerald, 8f)
        if (showsCheck) check(rect.center, 5f, colors.emerald, 2f)
    }

    fun check(center: Offset, reach: Float, color: Color, width: Float) {
        val corner = center + Offset(-reach * 0.2f, reach * 0.62f)
        scope.drawLine(color, center + Offset(-reach * 0.8f, 0f), corner, width, StrokeCap.Round)
        scope.drawLine(color, corner, center + Offset(reach * 0.85f, -reach * 0.62f), width, StrokeCap.Round)
    }

    fun measure(text: String, size: Float, weight: FontWeight = FontWeight.SemiBold): TextLayoutResult =
        measurer.measure(text, TextStyle(fontSize = size.sp, fontWeight = weight), softWrap = false, maxLines = 1, density = Density(1f))

    fun text(text: String, at: Offset, size: Float, color: Color, weight: FontWeight = FontWeight.SemiBold, alignment: Float = 0f) {
        val layout = measure(text, size, weight)
        scope.drawText(layout, color, Offset(at.x - layout.size.width * alignment, at.y))
    }

    /** A name in a white capsule with an orange dot. */
    fun tag(name: String, at: Offset, alpha: Float = 1f, size: Float = 9.5f, height: Float = 16f, zoom: Float = 1f) {
        if (alpha <= 0.01f) return
        val layout = measure(name, size)
        val rect = Rect(at, Size(layout.size.width + 21f, height))
        scope.scale(zoom, rect.center) {
            fill(rect.translate(0f, 1f), Color.Black.copy(alpha = 0.06f * alpha), height / 2)
            fill(rect, colors.card.copy(alpha = alpha), height / 2)
            outline(rect, colors.ink.copy(alpha = 0.12f * alpha), height / 2, 1f)
            drawCircle(colors.brand.copy(alpha = alpha), 2.6f, Offset(rect.left + 8.5f, rect.center.y))
            drawText(layout, colors.ink.copy(alpha = alpha), Offset(rect.left + 15f, rect.center.y - layout.size.height / 2f))
        }
    }

    /** White words on a solid capsule. */
    fun chip(text: String, at: Offset, fill: Color, alpha: Float, zoom: Float, showsCheck: Boolean = false) {
        if (alpha <= 0.01f) return
        val layout = measure(text, 11f, FontWeight.Bold)
        val inset = if (showsCheck) 13f else 0f
        val rect = Rect(at, Size(layout.size.width + 18f + inset, 20f))
        scope.scale(zoom, rect.center) {
            fill(rect, fill.copy(alpha = alpha), 10f)
            if (showsCheck) check(Offset(rect.left + 14f, rect.center.y - 0.5f), 4f, Color.White.copy(alpha = alpha), 1.8f)
            drawText(layout, Color.White.copy(alpha = alpha), Offset(rect.left + 9f + inset, rect.center.y - layout.size.height / 2f))
        }
    }

    /** Pillow across the top (a full bed against the wall) or down the left side (a small bed). */
    fun bed(rect: Rect, isPillowAlongTop: Boolean) {
        block(rect, colors.card)
        if (isPillowAlongTop) {
            block(rect(rect.left + 5, rect.top + 4, rect.width - 10, min(12f, rect.height * 0.18f)), colors.muted, 3f, 1f)
            val y = rect.top + rect.height * 0.34f
            line(Offset(rect.left, y), Offset(rect.right, y), colors.ink.copy(alpha = 0.35f), 1f)
        } else block(rect(rect.left + 3, rect.top + 3, 9f, rect.height - 6), colors.muted, 2f, 1f)
    }

    companion object {
        fun rect(x: Float, y: Float, width: Float, height: Float) = Rect(Offset(x, y), Size(width, height))
    }
}

/** Scales a picture of [design] units to fit, centered across and against the top. */
fun DrawScope.drawPlan(colors: AppColors, measurer: TextMeasurer, design: Size, content: PlanArt.() -> Unit) {
    val zoom = min(size.width / design.width, size.height / design.height)
    withTransform({
        translate((size.width - design.width * zoom) / 2, 0f)
        scale(zoom, zoom, Offset.Zero)
    }) { PlanArt(this, colors, measurer).content() }
}

/** A value that changes over time through fixed points, eased between them. */
class Keyframes(vararg points: Pair<Float, Float>) {
    private val times = FloatArray(points.size) { points[it].first }
    private val values = FloatArray(points.size) { points[it].second }
    val end: Float get() = times.last()

    fun at(time: Float): Float {
        if (time <= times[0]) return values[0]
        for (i in 1 until times.size) if (time < times[i]) {
            val t = (time - times[i - 1]) / (times[i] - times[i - 1])
            return values[i - 1] + (values[i] - values[i - 1]) * (t * t * (3 - 2 * t))
        }
        return values.last()
    }

    companion object {
        /** A burst of evenly spaced swings starting at [start], still before and after. */
        fun swings(start: Float, step: Float, vararg values: Float) = Keyframes(start to 0f, *Array(values.size) { start + step * (it + 1) to values[it] })
    }
}

/** How far along something is that starts at [start] and takes [duration] seconds, easing out. */
fun eased(time: Float, start: Float, duration: Float): Float {
    val t = ((time - start) / duration).coerceIn(0f, 1f)
    return 1 - (1 - t) * (1 - t) * (1 - t)
}

/** Like [eased], but overshooting a little before it settles, as a spring does. */
fun sprung(time: Float, start: Float, duration: Float, bounce: Float = 1.4f): Float {
    val t = ((time - start) / duration).coerceIn(0f, 1f) - 1
    return if (time <= start) 0f else t * t * ((bounce + 1) * t + bounce) + 1
}
