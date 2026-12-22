package com.safezonear.features.quake

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import com.safezonear.R
import com.safezonear.services.Format
import com.safezonear.simulation.ShakingIntensity
import com.safezonear.tr
import com.safezonear.ui.colors

/** Physical quantities, worded for the simulator's screens. */
object QuakeFormat {
    fun acceleration(g: Double): String = tr(R.string.g, Format.number(g, 2))
    fun velocity(metersPerSecond: Double): String = Format.metersPerSecond(metersPerSecond)
    fun mass(kg: Double): String = Format.kilograms(kg)
    fun seconds(value: Double): String = tr(R.string.s, Format.number(value, 1))
    fun factor(value: Double): String = Format.number(value, 1) + "×"
    fun runs(count: Int, total: Int): String = tr(R.string.in_of_simulated_earthquakes, count, total)
}

/** How alarming an intensity is, from emerald to deep purple. */
val ShakingIntensity.tint: Color
    @Composable get() = when (this) {
        ShakingIntensity.V -> colors.emerald
        ShakingIntensity.VI -> colors.amber
        ShakingIntensity.VII -> colors.orange
        ShakingIntensity.VIII -> colors.red
        ShakingIntensity.IX -> Color(0xFF9E144D)
        ShakingIntensity.X -> Color(0xFF6B0D5C)
    }

/** The same color, light enough to read as text on a dark card. */
val ShakingIntensity.textTint: Color
    @Composable get() = if (colors.isDark && this >= ShakingIntensity.IX) lerp(tint, Color.White, 0.5f) else tint
