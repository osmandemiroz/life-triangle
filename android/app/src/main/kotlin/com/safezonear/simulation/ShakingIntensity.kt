package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.tr
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sqrt
import kotlinx.serialization.Serializable

/**
 * Modified Mercalli Intensity, the scale people experience shaking on. Only the levels where
 * furniture starts to move are offered.
 */
@Serializable
enum class ShakingIntensity(val level: Int, val romanNumeral: String) {
    V(5, "V"), VI(6, "VI"), VII(7, "VII"), VIII(8, "VIII"), IX(9, "IX"), X(10, "X");

    /** The USGS "perceived shaking" label. */
    val title: String
        get() = when (this) {
            V -> tr(R.string.moderate)
            VI -> tr(R.string.strong)
            VII -> tr(R.string.very_strong)
            VIII -> tr(R.string.shaking_severe)
            IX -> tr(R.string.violent)
            X -> tr(R.string.extreme)
        }

    /** What this level of shaking does to the contents of a home. */
    val effectDescription: String
        get() = when (this) {
            V -> tr(R.string.felt_by_nearly_everyone_dishes_rattle_and_unstab)
            VI -> tr(R.string.hard_to_walk_books_fall_off_shelves_and_heavy_fu)
            VII -> tr(R.string.hard_to_stand_unsecured_shelves_and_tall_furnitu)
            VIII -> tr(R.string.heavy_furniture_overturns_ordinary_buildings_can)
            IX -> tr(R.string.violent_shaking_almost_anything_unsecured_falls)
            X -> tr(R.string.extreme_shaking_most_buildings_are_heavily_damag)
        }

    val mmi: Double get() = level.toDouble()
    val groundPGAInG: Double get() = IntensityScale.pgaInG(mmi)
    val groundPGVInCmPerS: Double get() = IntensityScale.pgvInCmPerS(mmi)

    companion object {
        val Default = VIII

        /** The offered intensity closest to a continuous MMI value. */
        fun nearest(mmi: Double): ShakingIntensity = entries[mmi.roundToInt().coerceIn(5, 10) - 5]

        private val numerals = listOf("I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII")

        /** Roman numeral for any MMI value, including ones below V. */
        fun romanNumeral(mmi: Double): String = numerals[mmi.roundToInt().coerceIn(1, 12) - 1]
    }
}

/**
 * Ground-motion relations. Intensity ↔ peak ground acceleration and velocity uses Worden et al.
 * (2012), the relation USGS ShakeMap uses. Magnitude and distance use Joyner & Boore (1981).
 */
object IntensityScale {
    /** `MMI = c1 + c2·log10(Y)` below the break point `t1`, `c3 + c4·log10(Y)` above it. */
    private class Relation(val c1: Double, val c2: Double, val c3: Double, val c4: Double, val t1: Double) {
        fun mmi(log: Double) = if (log <= t1) c1 + c2 * log else c3 + c4 * log
        fun log(mmi: Double) = if (mmi <= c1 + c2 * t1) (mmi - c1) / c2 else (mmi - c3) / c4
    }

    /** Worden et al. (2012), BSSA 102(1), Table 1. PGA in cm/s². */
    private val pga = Relation(1.78, 1.55, -1.60, 3.70, 1.57)

    /** Worden et al. (2012), BSSA 102(1), Table 1. PGV in cm/s. */
    private val pgv = Relation(3.78, 1.47, 2.89, 3.16, 0.53)

    fun mmiFromPGAInG(value: Double): Double = pga.mmi(log10(max(value, 1e-6) * Seismic.G * 100))
    fun mmiFromPGVInCmPerS(value: Double): Double = pgv.mmi(log10(max(value, 1e-6)))
    fun pgaInG(mmi: Double): Double = 10.0.pow(pga.log(mmi)) / 100 / Seismic.G
    fun pgvInCmPerS(mmi: Double): Double = 10.0.pow(pgv.log(mmi))

    /** Valid range of the Joyner & Boore (1981) data set, which the sliders are limited to. */
    val magnitudeRange = 5.0..8.0
    val distanceRange = 1.0..200.0

    /** Joyner & Boore (1981) peak acceleration. */
    fun pgaInG(magnitude: Double, distanceKm: Double): Double {
        val r = sqrt(distanceKm * distanceKm + 7.3 * 7.3)
        return 10.0.pow(-1.02 + 0.249 * magnitude - log10(r) - 0.00255 * r)
    }

    /** Joyner & Boore (1981) peak velocity, with their site term on soil. */
    fun pgvInCmPerS(magnitude: Double, distanceKm: Double, soil: SoilClass): Double {
        val r = sqrt(distanceKm * distanceKm + 16)
        val site = if (soil == SoilClass.Rock) 0.0 else 0.17
        return 10.0.pow(-0.67 + 0.489 * magnitude - log10(r) - 0.00256 * r + site)
    }
}
