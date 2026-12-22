package com.safezonear.simulation

import java.util.UUID
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt

// Shared constants and deterministic randomness for the earthquake simulator. Every simulated
// earthquake comes from a seed, so the same room and settings always give the same verdict, on
// every launch and on both platforms.

object Seismic {
    /** Standard gravity, m/s². */
    const val G = 9.80665
}

/** SplitMix64: tiny, fast, and identical to the iOS app's generator bit for bit. */
class SeededGenerator(seed: ULong) {
    private var state = seed.toLong()
    private var spareGaussian = Double.NaN

    private fun next(): Long {
        state += -0x61C8864680B583EBL // 0x9E3779B97F4A7C15
        var z = state
        z = (z xor (z ushr 30)) * -0x40A7B892E31B1A47L // 0xBF58476D1CE4E5B9
        z = (z xor (z ushr 27)) * -0x6B2FB644ECCEEE15L // 0x94D049BB133111EB
        return z xor (z ushr 31)
    }

    /** Uniform in [0, 1). */
    fun unit(): Double = (next() ushr 11).toDouble() * 1.1102230246251565E-16

    /** Standard normal, by the Box–Muller transform. */
    fun gaussian(): Double {
        val spare = spareGaussian
        if (!spare.isNaN()) {
            spareGaussian = Double.NaN
            return spare
        }
        val u1 = max(unit(), 1e-12)
        val u2 = unit()
        val radius = sqrt(-2 * ln(u1))
        spareGaussian = radius * sin(2 * PI * u2)
        return radius * cos(2 * PI * u2)
    }

    /** A lognormal sample with the given median and log-standard-deviation. */
    fun lognormal(median: Double, sigma: Double): Double = median * exp(sigma * gaussian())
}

object SeedMixer {
    /** A stable 64-bit fingerprint of an id (FNV-1a over its bytes). */
    fun fingerprint(id: String): ULong {
        val uuid = runCatching { UUID.fromString(id) }.getOrElse { UUID.nameUUIDFromBytes(id.toByteArray()) }
        var hash = 0xCBF29CE484222325uL
        for (part in longArrayOf(uuid.mostSignificantBits, uuid.leastSignificantBits)) {
            for (shift in 56 downTo 0 step 8) {
                hash = hash xor ((part ushr shift) and 0xFF).toULong()
                hash *= 0x00000100000001B3uL
            }
        }
        return hash
    }

    /** The seed of one realisation in an ensemble. */
    fun realisationSeed(base: ULong, index: Int): ULong = base + index.toULong() * 0x9E3779B97F4A7C15uL
}

/** The median, or 0 for an empty list. */
fun List<Double>.median(): Double {
    if (isEmpty()) return 0.0
    val sorted = sorted()
    val middle = sorted.size / 2
    return if (sorted.size % 2 == 0) (sorted[middle - 1] + sorted[middle]) / 2 else sorted[middle]
}
