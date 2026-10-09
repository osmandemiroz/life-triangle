//
//  GroundMotion.swift
//  life-triangle
//
//  A three-component acceleration history (two horizontal, one vertical),
//  plus the synthesizer that generates one for a chosen shaking level.
//
//  Synthetic accelerograms are Clough–Penzien filtered white noise (a
//  Kanai–Tajimi ground filter followed by a high-pass filter, so velocity and
//  displacement don't drift), shaped by a rise–plateau–decay envelope whose
//  length grows with magnitude and distance, baseline-corrected, and scaled
//  to the target peak acceleration. Upper floors see the ground motion
//  filtered through the building's own first mode and scaled to the ASCE 7-22
//  floor amplification.
//

import Foundation

nonisolated struct GroundMotion: Sendable {
    /// Sample interval, s.
    let dt: Double
    /// World X acceleration, m/s².
    let east: [Double]
    /// World Z acceleration, m/s².
    let north: [Double]
    /// Vertical acceleration, m/s².
    let up: [Double]
    /// Largest horizontal resultant, m/s².
    let peakHorizontal: Double

    init(dt: Double, east: [Double], north: [Double], up: [Double]) {
        self.dt = dt
        self.east = east
        self.north = north
        self.up = up
        var peak = 0.0
        for i in east.indices {
            peak = max(peak, (east[i] * east[i] + north[i] * north[i]).squareRoot())
        }
        peakHorizontal = peak
    }

    var sampleCount: Int { east.count }
    var duration: Double { Double(max(sampleCount - 1, 0)) * dt }
    var peakHorizontalInG: Double { peakHorizontal / Seismic.g }

    /// The horizontal acceleration projected onto a unit direction in the ground plane (x, z).
    func component(along direction: SIMD2<Double>) -> [Double] {
        var result = [Double](repeating: 0, count: sampleCount)
        for i in 0..<sampleCount {
            result[i] = east[i] * direction.x + north[i] * direction.y
        }
        return result
    }

    /// The same motion with every component multiplied by `factor`.
    func scaled(by factor: Double) -> GroundMotion {
        GroundMotion(dt: dt, east: east.map { $0 * factor }, north: north.map { $0 * factor }, up: up.map { $0 * factor })
    }

    /// Largest horizontal resultant velocity, m/s.
    var peakHorizontalVelocity: Double {
        var vx = 0.0, vz = 0.0, peak = 0.0
        for i in 1..<max(sampleCount, 1) {
            vx += 0.5 * (east[i] + east[i - 1]) * dt
            vz += 0.5 * (north[i] + north[i - 1]) * dt
            peak = max(peak, (vx * vx + vz * vz).squareRoot())
        }
        return peak
    }

    /// Ground displacement sampled every `interval` seconds, for drawing the room shake. Integrated
    /// with a gentle high-pass so the room always returns to where it started.
    func displacementTrack(interval: Double) -> [SIMD2<Float>] {
        let leak = 2 * Double.pi * 0.12 * dt
        var vx = 0.0, vz = 0.0, dx = 0.0, dz = 0.0
        var track: [SIMD2<Float>] = []
        let stride = max(Int((interval / dt).rounded()), 1)
        for i in 0..<sampleCount {
            vx = vx * (1 - leak) + east[i] * dt
            vz = vz * (1 - leak) + north[i] * dt
            dx = dx * (1 - leak) + vx * dt
            dz = dz * (1 - leak) + vz * dt
            if i % stride == 0 { track.append(SIMD2(Float(dx), Float(dz))) }
        }
        return track
    }

    /// Horizontal resultant acceleration in g, sampled every `interval` seconds (the peak within
    /// each interval, so short spikes aren't hidden).
    func accelerationTrackInG(interval: Double) -> [Float] {
        let stride = max(Int((interval / dt).rounded()), 1)
        var track: [Float] = []
        var windowPeak = 0.0
        for i in 0..<sampleCount {
            windowPeak = max(windowPeak, (east[i] * east[i] + north[i] * north[i]).squareRoot())
            if i % stride == 0 {
                track.append(Float(windowPeak / Seismic.g))
                windowPeak = 0
            }
        }
        return track
    }
}

nonisolated enum AccelerogramSynthesizer {
    /// Sample interval of every generated record (200 Hz).
    static let dt = 0.005
    /// Peak vertical acceleration as a fraction of the horizontal peak (the classic 2/3 rule).
    static let verticalRatio = 2.0 / 3.0

    /// Rise, strong-shaking plateau, and decaying tail of the shaking, in seconds.
    struct Envelope: Equatable, Sendable {
        let lead: Double
        let rise: Double
        let strong: Double
        let tail: Double

        var total: Double { min(lead + rise + strong + tail, 40) }

        func value(at t: Double) -> Double {
            if t < lead { return 0 }
            let sinceStart = t - lead
            if sinceStart < rise { return pow(sinceStart / rise, 2) }
            if sinceStart < rise + strong { return 1 }
            return exp(-3 * (sinceStart - rise - strong) / tail)
        }
    }

    /// Strong shaking lasts longer for bigger earthquakes, farther away, and on soft ground.
    static func envelope(magnitude: Double, distanceKm: Double, soil: SoilClass) -> Envelope {
        let strong = 2.5 * pow(10, 0.25 * (magnitude - 5)) * soil.durationFactor + 0.04 * distanceKm
        return Envelope(lead: 0.3, rise: (0.3 * strong).clamped(0.8, 4), strong: strong, tail: 1.2 * strong)
    }

    /// A reproducible synthetic ground motion whose horizontal peak is `pgaInG`. When a target peak
    /// velocity is given, the ground filter's frequency is tuned (same random phases) until the
    /// record's peak velocity is within about 20 % of it, so the motion matches both the
    /// acceleration and the velocity a real earthquake of that strength has. Velocity matters as
    /// much as acceleration for whether tall things overturn.
    static func synthesize(pgaInG: Double, pgvInCmPerS: Double? = nil, magnitude: Double, distanceKm: Double, soil: SoilClass, seed: UInt64) -> GroundMotion {
        var omega = soil.groundFilter.omega
        var motion = synthesize(pgaInG: pgaInG, omega: omega, damping: soil.groundFilter.damping, magnitude: magnitude, distanceKm: distanceKm, soil: soil, seed: seed)
        guard let target = pgvInCmPerS, target > 0 else { return motion }
        for _ in 0..<5 {
            let ratio = motion.peakHorizontalVelocity * 100 / target
            if (0.83...1.2).contains(ratio) { break }
            // Peak velocity falls roughly in proportion to the filter's frequency.
            omega = (omega * ratio).clamped(3, 45)
            motion = synthesize(pgaInG: pgaInG, omega: omega, damping: soil.groundFilter.damping, magnitude: magnitude, distanceKm: distanceKm, soil: soil, seed: seed)
        }
        return motion
    }

    private static func synthesize(pgaInG: Double, omega: Double, damping: Double, magnitude: Double, distanceKm: Double, soil: SoilClass, seed: UInt64) -> GroundMotion {
        let shape = envelope(magnitude: magnitude, distanceKm: distanceKm, soil: soil)
        let count = Int(shape.total / dt) + 1
        var rng = SeededGenerator(seed: seed)

        let modulation = (0..<count).map { shape.value(at: Double($0) * dt) }
        var east = baselineCorrected(zip(filteredNoise(count: count, omega: omega, damping: damping, rng: &rng), modulation).map(*), envelope: modulation)
        var north = baselineCorrected(zip(filteredNoise(count: count, omega: omega, damping: damping, rng: &rng), modulation).map(*), envelope: modulation)
        var up = baselineCorrected(zip(filteredNoise(count: count, omega: omega * 1.5, damping: damping, rng: &rng), modulation).map(*), envelope: modulation)

        let target = max(pgaInG, 0) * Seismic.g
        let horizontalPeak = GroundMotion(dt: dt, east: east, north: north, up: up).peakHorizontal
        let horizontalScale = horizontalPeak > 0 ? target / horizontalPeak : 0
        let verticalPeak = up.map(abs).max() ?? 0
        let verticalScale = verticalPeak > 0 ? target * verticalRatio / verticalPeak : 0
        east = east.map { $0 * horizontalScale }
        north = north.map { $0 * horizontalScale }
        up = up.map { $0 * verticalScale }
        return GroundMotion(dt: dt, east: east, north: north, up: up)
    }

    /// The motion of a building's floor: the ground motion plus the building's own first-mode
    /// response, weighted so the horizontal peak equals `H_f × PGA` (ASCE 7-22 §13.3.1).
    static func floorMotion(ground: GroundMotion, building: BuildingProfile) -> GroundMotion {
        let amplification = FloorAmplification.factor(for: building)
        guard amplification > 1.001, ground.peakHorizontal > 0 else { return ground }

        let omega = 2 * Double.pi / max(FloorAmplification.approximatePeriod(building), 0.05)
        let relativeEast = relativeAcceleration(of: ground.east, omega: omega, damping: 0.05, dt: ground.dt)
        let relativeNorth = relativeAcceleration(of: ground.north, omega: omega, damping: 0.05, dt: ground.dt)

        func combined(_ weight: Double) -> (east: [Double], north: [Double]) {
            (zip(ground.east, relativeEast).map { $0 + weight * $1 }, zip(ground.north, relativeNorth).map { $0 + weight * $1 })
        }
        func peak(_ weight: Double) -> Double {
            let (east, north) = combined(weight)
            var result = 0.0
            for i in east.indices { result = max(result, (east[i] * east[i] + north[i] * north[i]).squareRoot()) }
            return result
        }

        let target = amplification * ground.peakHorizontal
        var low = 0.0
        var high = 1.0
        while peak(high) < target && high < 64 { high *= 2 }
        for _ in 0..<24 {
            let middle = (low + high) / 2
            if peak(middle) < target { low = middle } else { high = middle }
        }
        let (east, north) = combined(high)
        let actual = GroundMotion(dt: ground.dt, east: east, north: north, up: ground.up).peakHorizontal
        let correction = actual > 0 ? target / actual : 1
        return GroundMotion(dt: ground.dt, east: east.map { $0 * correction }, north: north.map { $0 * correction }, up: ground.up)
    }

    // MARK: - Filters

    /// Clough–Penzien filtered white noise: a Kanai–Tajimi ground filter (ω_g, ζ_g) followed by a
    /// high-pass filter at ω_f = 0.1·ω_g, ζ_f = 0.6. The high-pass is what keeps velocity and
    /// displacement from drifting, which would otherwise make furniture "slide" on a numerical
    /// artefact.
    private static func filteredNoise(count: Int, omega: Double, damping: Double, rng: inout SeededGenerator) -> [Double] {
        let highPassOmega = 0.1 * omega
        let highPassDamping = 0.6
        let warmUp = Int(3.0 / dt)
        let substeps = 4
        let h = dt / Double(substeps)

        var x1 = 0.0, v1 = 0.0, x2 = 0.0, v2 = 0.0
        var output: [Double] = []
        output.reserveCapacity(count)
        for i in 0..<(count + warmUp) {
            let noise = rng.gaussian()
            var sample = 0.0
            for _ in 0..<substeps {
                let groundAcceleration = -noise - 2 * damping * omega * v1 - omega * omega * x1
                v1 += groundAcceleration * h
                x1 += v1 * h
                let kanaiTajimi = -(2 * damping * omega * v1 + omega * omega * x1)
                let highPassed = kanaiTajimi - 2 * highPassDamping * highPassOmega * v2 - highPassOmega * highPassOmega * x2
                v2 += highPassed * h
                x2 += v2 * h
                sample = highPassed
            }
            if i >= warmUp { output.append(sample) }
        }
        return output
    }

    /// Removes the net velocity the record would otherwise leave behind, without adding motion at
    /// the quiet start and end: subtracts `k·e(t)`, with `k` chosen so the final velocity is zero.
    private static func baselineCorrected(_ samples: [Double], envelope: [Double]) -> [Double] {
        let envelopeSum = envelope.reduce(0, +)
        guard envelopeSum > 0 else { return samples }
        let k = samples.reduce(0, +) / envelopeSum
        return zip(samples, envelope).map { $0 - k * $1 }
    }

    /// Relative acceleration `ẍ` of a damped oscillator under base acceleration `a_g`:
    /// `ẍ + 2ζωẋ + ω²x = −a_g`.
    private static func relativeAcceleration(of input: [Double], omega: Double, damping: Double, dt: Double) -> [Double] {
        let substeps = 4
        let h = dt / Double(substeps)
        var x = 0.0, v = 0.0
        var output = [Double](repeating: 0, count: input.count)
        for i in input.indices {
            let next = i + 1 < input.count ? input[i + 1] : input[i]
            var acceleration = 0.0
            for step in 0..<substeps {
                let fraction = Double(step) / Double(substeps)
                let base = input[i] + (next - input[i]) * fraction
                acceleration = -base - 2 * damping * omega * v - omega * omega * x
                v += acceleration * h
                x += v * h
            }
            output[i] = acceleration
        }
        return output
    }
}
