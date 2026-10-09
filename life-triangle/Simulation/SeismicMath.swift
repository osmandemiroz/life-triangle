//
//  SeismicMath.swift
//  life-triangle
//
//  Shared constants and deterministic randomness for the earthquake simulator.
//  Every simulated earthquake is generated from a seed, so the same room and
//  the same settings always produce the same verdict — on every launch and
//  every OS release.
//

import Foundation

nonisolated enum Seismic {
    /// Standard gravity, m/s².
    static let g = 9.80665
}

/// SplitMix64. Tiny, fast, and identical across OS releases — unlike `SystemRandomNumberGenerator`
/// (not seedable) and `Hasher` (reseeded on every launch, which would change a safety verdict
/// between launches).
nonisolated struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64
    private var spareGaussian: Double?

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in [0, 1).
    mutating func unit() -> Double {
        Double(next() >> 11) * 0x1p-53
    }

    /// Standard normal, by the Box–Muller transform.
    mutating func gaussian() -> Double {
        if let spare = spareGaussian {
            spareGaussian = nil
            return spare
        }
        let u1 = max(unit(), 1e-12)
        let u2 = unit()
        let radius = (-2 * log(u1)).squareRoot()
        spareGaussian = radius * sin(2 * .pi * u2)
        return radius * cos(2 * .pi * u2)
    }

    /// A lognormal sample with the given median and log-standard-deviation.
    mutating func lognormal(median: Double, sigma: Double) -> Double {
        median * exp(sigma * gaussian())
    }
}

nonisolated enum SeedMixer {
    /// A stable 64-bit fingerprint of a UUID (FNV-1a over its bytes). `UUID.hashValue` must never be
    /// used for this: Swift reseeds its hasher per process.
    static func fingerprint(_ id: UUID) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        withUnsafeBytes(of: id.uuid) { bytes in
            for byte in bytes {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01B3
            }
        }
        return hash
    }

    /// The seed of one realisation in an ensemble.
    static func realisationSeed(base: UInt64, index: Int) -> UInt64 {
        base &+ UInt64(index) &* 0x9E37_79B9_7F4A_7C15
    }
}

nonisolated extension Array where Element == Double {
    /// The median, or 0 for an empty array.
    var median: Double {
        guard !isEmpty else { return 0 }
        let sorted = self.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
}

nonisolated extension Double {
    func clamped(_ lower: Double, _ upper: Double) -> Double {
        Swift.min(Swift.max(self, lower), upper)
    }
}
