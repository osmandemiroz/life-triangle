package com.safezonear.simulation

import androidx.compose.runtime.getValue
import com.safezonear.model.Vec2
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sqrt

/** A three-component acceleration history, m/s², sampled every [dt] seconds. */
class GroundMotion(val dt: Double, val east: DoubleArray, val north: DoubleArray, val up: DoubleArray) {
    /** Largest horizontal resultant, m/s². */
    val peakHorizontal: Double = peakResultant(east, north)

    val sampleCount: Int get() = east.size
    val duration: Double get() = max(sampleCount - 1, 0) * dt
    val peakHorizontalInG: Double get() = peakHorizontal / Seismic.G

    /** The horizontal acceleration along a unit direction on the ground plane, times [factor]. */
    fun component(direction: Vec2, factor: Double): DoubleArray {
        val x = direction.x.toDouble()
        val z = direction.y.toDouble()
        return DoubleArray(sampleCount) { (east[it] * x + north[it] * z) * factor }
    }

    /** Largest horizontal resultant velocity, m/s. */
    val peakHorizontalVelocity: Double by lazy {
        var vx = 0.0
        var vz = 0.0
        var peak = 0.0
        for (i in 1 until sampleCount) {
            vx += 0.5 * (east[i] + east[i - 1]) * dt
            vz += 0.5 * (north[i] + north[i - 1]) * dt
            peak = max(peak, vx * vx + vz * vz)
        }
        sqrt(peak)
    }

    /**
     * Ground displacement sampled every [interval] seconds, for drawing the room shake: x, z pairs.
     * Integrated with a gentle high-pass so the room always returns to where it started.
     */
    fun displacementTrack(interval: Double): FloatArray {
        val leak = 2 * PI * 0.12 * dt
        val stride = strideFor(interval)
        val track = FloatArray(((sampleCount - 1) / stride + 1) * 2)
        var vx = 0.0
        var vz = 0.0
        var dx = 0.0
        var dz = 0.0
        for (i in 0 until sampleCount) {
            vx = vx * (1 - leak) + east[i] * dt
            vz = vz * (1 - leak) + north[i] * dt
            dx = dx * (1 - leak) + vx * dt
            dz = dz * (1 - leak) + vz * dt
            if (i % stride == 0) {
                track[i / stride * 2] = dx.toFloat()
                track[i / stride * 2 + 1] = dz.toFloat()
            }
        }
        return track
    }

    /** Horizontal acceleration in g every [interval] seconds: the peak within each interval. */
    fun accelerationTrackInG(interval: Double): FloatArray {
        val stride = strideFor(interval)
        val track = FloatArray((sampleCount - 1) / stride + 1)
        var windowPeak = 0.0
        for (i in 0 until sampleCount) {
            windowPeak = max(windowPeak, sqrt(east[i] * east[i] + north[i] * north[i]))
            if (i % stride == 0) {
                track[i / stride] = (windowPeak / Seismic.G).toFloat()
                windowPeak = 0.0
            }
        }
        return track
    }

    private fun strideFor(interval: Double) = max((interval / dt).roundToInt(), 1)

    companion object {
        internal fun peakResultant(east: DoubleArray, north: DoubleArray): Double {
            var peak = 0.0
            for (i in east.indices) peak = max(peak, east[i] * east[i] + north[i] * north[i])
            return sqrt(peak)
        }
    }
}

/**
 * Generates a ground motion for a chosen shaking level: Clough–Penzien filtered white noise shaped
 * by a rise–plateau–decay envelope, baseline-corrected, and scaled to the target peak acceleration.
 */
object AccelerogramSynthesizer {
    /** Sample interval of every generated record (200 Hz). */
    const val DT = 0.005

    /** Peak vertical acceleration as a fraction of the horizontal peak (the classic 2/3 rule). */
    private const val VERTICAL_RATIO = 2.0 / 3.0

    /** Rise, strong-shaking plateau, and decaying tail, in seconds. */
    data class Envelope(val lead: Double, val rise: Double, val strong: Double, val tail: Double) {
        val total: Double get() = min(lead + rise + strong + tail, 40.0)

        fun value(t: Double): Double {
            if (t < lead) return 0.0
            val since = t - lead
            if (since < rise) return (since / rise).pow(2)
            if (since < rise + strong) return 1.0
            return exp(-3 * (since - rise - strong) / tail)
        }
    }

    /** Strong shaking lasts longer for bigger earthquakes, farther away, and on soft ground. */
    fun envelope(magnitude: Double, distanceKm: Double, soil: SoilClass): Envelope {
        val strong = 2.5 * 10.0.pow(0.25 * (magnitude - 5)) * soil.durationFactor + 0.04 * distanceKm
        return Envelope(0.3, (0.3 * strong).coerceIn(0.8, 4.0), strong, 1.2 * strong)
    }

    /**
     * A reproducible motion whose horizontal peak is [pgaInG]. With a target peak velocity, the
     * ground filter's frequency is tuned (same random phases) until the record's peak velocity is
     * within about 20 % of it. Velocity matters as much as acceleration for whether tall things
     * overturn.
     */
    fun synthesize(pgaInG: Double, pgvInCmPerS: Double?, magnitude: Double, distanceKm: Double, soil: SoilClass, seed: ULong): GroundMotion {
        val modulation = envelope(magnitude, distanceKm, soil).let { shape ->
            DoubleArray((shape.total / DT).toInt() + 1) { shape.value(it * DT) }
        }
        var omega = soil.filterOmega
        var motion = synthesize(pgaInG, omega, soil.filterDamping, modulation, seed)
        if (pgvInCmPerS == null || pgvInCmPerS <= 0) return motion
        repeat(5) {
            val ratio = motion.peakHorizontalVelocity * 100 / pgvInCmPerS
            if (ratio in 0.83..1.2) return motion
            // Peak velocity falls roughly in proportion to the filter's frequency.
            omega = (omega * ratio).coerceIn(3.0, 45.0)
            motion = synthesize(pgaInG, omega, soil.filterDamping, modulation, seed)
        }
        return motion
    }

    private fun synthesize(pgaInG: Double, omega: Double, damping: Double, modulation: DoubleArray, seed: ULong): GroundMotion {
        val rng = SeededGenerator(seed)
        val east = shapedNoise(modulation, omega, damping, rng)
        val north = shapedNoise(modulation, omega, damping, rng)
        val up = shapedNoise(modulation, omega * 1.5, damping, rng)

        val target = max(pgaInG, 0.0) * Seismic.G
        val horizontalPeak = GroundMotion.peakResultant(east, north)
        val horizontalScale = if (horizontalPeak > 0) target / horizontalPeak else 0.0
        val verticalPeak = up.maxOfOrNull { abs(it) } ?: 0.0
        val verticalScale = if (verticalPeak > 0) target * VERTICAL_RATIO / verticalPeak else 0.0
        for (i in east.indices) {
            east[i] *= horizontalScale
            north[i] *= horizontalScale
            up[i] *= verticalScale
        }
        return GroundMotion(DT, east, north, up)
    }

    /**
     * The motion of a building's floor: the ground motion plus the building's own first-mode
     * response, weighted so the horizontal peak equals `H_f × PGA` (ASCE 7-22 §13.3.1).
     */
    fun floorMotion(ground: GroundMotion, building: BuildingProfile): GroundMotion {
        val amplification = FloorAmplification.factor(building)
        if (amplification <= 1.001 || ground.peakHorizontal <= 0) return ground

        val omega = 2 * PI / max(FloorAmplification.approximatePeriod(building), 0.05)
        val relativeEast = relativeAcceleration(ground.east, omega, 0.05, ground.dt)
        val relativeNorth = relativeAcceleration(ground.north, omega, 0.05, ground.dt)

        fun peak(weight: Double): Double {
            var result = 0.0
            for (i in relativeEast.indices) {
                val e = ground.east[i] + weight * relativeEast[i]
                val n = ground.north[i] + weight * relativeNorth[i]
                result = max(result, e * e + n * n)
            }
            return sqrt(result)
        }

        val target = amplification * ground.peakHorizontal
        var low = 0.0
        var high = 1.0
        while (peak(high) < target && high < 64) high *= 2
        repeat(24) {
            val middle = (low + high) / 2
            if (peak(middle) < target) low = middle else high = middle
        }
        val actual = peak(high)
        val correction = if (actual > 0) target / actual else 1.0
        return GroundMotion(
            ground.dt,
            DoubleArray(ground.sampleCount) { (ground.east[it] + high * relativeEast[it]) * correction },
            DoubleArray(ground.sampleCount) { (ground.north[it] + high * relativeNorth[it]) * correction },
            ground.up,
        )
    }

    /**
     * Clough–Penzien filtered white noise (a Kanai–Tajimi ground filter, then a high-pass that keeps
     * velocity and displacement from drifting), shaped by [modulation], with the net velocity it
     * would otherwise leave behind removed.
     */
    private fun shapedNoise(modulation: DoubleArray, omega: Double, damping: Double, rng: SeededGenerator): DoubleArray {
        val count = modulation.size
        val highPassOmega = 0.1 * omega
        val highPassDamping = 0.6
        val warmUp = (3.0 / DT).toInt()
        val substeps = 4
        val h = DT / substeps

        var x1 = 0.0
        var v1 = 0.0
        var x2 = 0.0
        var v2 = 0.0
        val output = DoubleArray(count)
        for (i in 0 until count + warmUp) {
            val noise = rng.gaussian()
            var sample = 0.0
            repeat(substeps) {
                val groundAcceleration = -noise - 2 * damping * omega * v1 - omega * omega * x1
                v1 += groundAcceleration * h
                x1 += v1 * h
                val kanaiTajimi = -(2 * damping * omega * v1 + omega * omega * x1)
                val highPassed = kanaiTajimi - 2 * highPassDamping * highPassOmega * v2 - highPassOmega * highPassOmega * x2
                v2 += highPassed * h
                x2 += v2 * h
                sample = highPassed
            }
            if (i >= warmUp) output[i - warmUp] = sample * modulation[i - warmUp]
        }

        val envelopeSum = modulation.sum()
        if (envelopeSum > 0) {
            val k = output.sum() / envelopeSum
            for (i in output.indices) output[i] -= k * modulation[i]
        }
        return output
    }

    /** Relative acceleration of a damped oscillator under base acceleration: `ẍ + 2ζωẋ + ω²x = −a_g`. */
    private fun relativeAcceleration(input: DoubleArray, omega: Double, damping: Double, dt: Double): DoubleArray {
        val substeps = 4
        val h = dt / substeps
        var x = 0.0
        var v = 0.0
        return DoubleArray(input.size) { i ->
            val next = if (i + 1 < input.size) input[i + 1] else input[i]
            var acceleration = 0.0
            for (step in 0 until substeps) {
                val base = input[i] + (next - input[i]) * (step.toDouble() / substeps)
                acceleration = -base - 2 * damping * omega * v - omega * omega * x
                v += acceleration * h
                x += v * h
            }
            acceleration
        }
    }
}
