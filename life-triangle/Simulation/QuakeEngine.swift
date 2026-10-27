//
//  QuakeEngine.swift
//  life-triangle
//
//  Runs the earthquake simulator for a room. One deterministic run is not a
//  meaningful answer — whether a block overturns is famously sensitive to the
//  exact motion, and a bigger pulse can leave standing what a smaller one
//  topples — so every run is an ensemble: 20 earthquakes at the same strength,
//  each with its own random phases, and each object's friction, weight, and
//  balance perturbed within their uncertainty. The report states how many of
//  the 20 made each object fail.
//
//  The 3D view then plays back one of those 20 earthquakes — the one whose
//  outcome best matches the overall verdict — so what people watch is the
//  physics they're being told about, not a separate animation.
//

import Foundation

nonisolated struct QuakeScenario: Codable, Hashable, Sendable {
    enum Source: Codable, Hashable, Sendable {
        case intensity(ShakingIntensity)
        case magnitude(Double, distanceKm: Double)
    }

    var source: Source
    var seed: UInt64 = 0x5AFE_5EED_0000_0001

    static let `default` = QuakeScenario(source: .intensity(.default))

    /// Intensity presets don't name an earthquake; they borrow the length of a typical damaging one.
    static let presetMagnitude = 6.8
    static let presetDistanceKm = 10.0

    var magnitude: Double {
        if case .magnitude(let magnitude, _) = source { return magnitude }
        return Self.presetMagnitude
    }

    var distanceKm: Double {
        if case .magnitude(_, let distance) = source { return distance }
        return Self.presetDistanceKm
    }

    var groundPGAInG: Double {
        switch source {
        case .intensity(let intensity): return intensity.groundPGAInG
        case .magnitude(let magnitude, let distance): return IntensityScale.pgaInG(magnitude: magnitude, distanceKm: distance)
        }
    }

    /// Peak ground velocity the synthetic motion is tuned to, cm/s: Worden et al. (2012) for an
    /// intensity, Joyner & Boore (1981) for a magnitude and distance.
    func groundPGVInCmPerS(soil: SoilClass) -> Double {
        switch source {
        case .intensity(let intensity): return intensity.groundPGVInCmPerS
        case .magnitude(let magnitude, let distance): return IntensityScale.pgvInCmPerS(magnitude: magnitude, distanceKm: distance, soil: soil)
        }
    }

    /// Ground-level intensity, as a continuous MMI value.
    var groundMMI: Double {
        switch source {
        case .intensity(let intensity): return intensity.mmi
        case .magnitude: return IntensityScale.mmi(fromPGAInG: groundPGAInG)
        }
    }

    var nearestIntensity: ShakingIntensity { ShakingIntensity.nearest(toMMI: groundMMI) }

    var title: String {
        switch source {
        case .intensity(let intensity):
            return String(localized: "Intensity \(intensity.romanNumeral) · \(intensity.title)")
        case .magnitude(let magnitude, let distance):
            let magnitudeText = magnitude.formatted(.number.precision(.fractionLength(1)))
            let distanceText = distance.formatted(.number.precision(.fractionLength(0)))
            return String(localized: "Magnitude \(magnitudeText), \(distanceText) km away")
        }
    }
}

/// How one object fared across the ensemble.
nonisolated struct EnsembleOutcome: Sendable {
    let realisations: Int
    var toppled = 0
    var fellOff = 0
    var mountFailed = 0
    var spilled = 0
    var walked = 0
    var rocked = 0
    var slid = 0
    var medianSlide = 0.0
    var medianTipRatio = 0.0
    var medianFailureTime: Double?
    /// Median of the object's own peak horizontal acceleration, g (floor motion × support amplification).
    var peakAccelerationG = 0.0
    /// Median peak horizontal velocity, m/s.
    var peakVelocity = 0.0

    func fraction(_ count: Int) -> Double { realisations > 0 ? Double(count) / Double(realisations) : 0 }

    var probabilityTopple: Double { fraction(toppled) }
    var probabilityFallOff: Double { fraction(fellOff) }
    var probabilityMountFailure: Double { fraction(mountFailed) }
    var probabilitySpill: Double { fraction(spilled) }
    var probabilityWalk: Double { fraction(walked) }
    var failures: Int { toppled + fellOff + mountFailed }

    static func none(realisations: Int) -> EnsembleOutcome { EnsembleOutcome(realisations: realisations) }
}

nonisolated struct ObjectHazard: Identifiable, Sendable {
    let body: QuakeBody
    let outcome: EnsembleOutcome
    let assessment: HazardAssessment
    let fixes: [FixKind]
    /// The run the 3D view plays back.
    let shown: BlockResponse?

    var id: UUID { body.id }
    var name: String { body.archetype.displayName }
}

nonisolated struct PlaybackEvent: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case toppled
        case fellOff
        case cameOffWall
    }

    let objectID: UUID
    let time: Double
    let kind: Kind
    let objectName: String

    var id: String { "\(objectID.uuidString)-\(time)" }

    var message: String {
        let time = time.formatted(.number.precision(.fractionLength(1)))
        switch kind {
        case .toppled: return String(localized: "\(objectName) toppled — \(time) s")
        case .fellOff: return String(localized: "\(objectName) fell — \(time) s")
        case .cameOffWall: return String(localized: "\(objectName) came off the wall — \(time) s")
        }
    }
}

/// What the 3D view plays back: one of the ensemble's earthquakes, sampled for rendering.
nonisolated struct QuakePlayback: Sendable {
    let interval: Double
    let duration: Double
    /// Floor displacement, for shaking the whole room, m (world X/Z).
    let roomOffset: [SIMD2<Float>]
    /// Floor acceleration, g.
    let floorAccelerationG: [Float]
    let tracks: [UUID: MotionTrack]
    let events: [PlaybackEvent]

    var sampleCount: Int { floorAccelerationG.count }

    /// Index and blend fraction for a playback time.
    func position(at time: Double) -> (index: Int, fraction: Float) {
        let raw = max(time, 0) / interval
        let index = min(Int(raw), max(sampleCount - 2, 0))
        return (index, Float(min(max(raw - Double(index), 0), 1)))
    }
}

/// The ensemble's floor motions, kept so the room can be re-run with a fix applied.
nonisolated struct QuakeEnsemble: Sendable {
    let groundMotions: [GroundMotion]
    let floorMotions: [GroundMotion]
    /// Per object, per realisation: did it fail? Objects standing on it fall with it.
    let failures: [UUID: [Bool]]
}

nonisolated struct QuakeReport: Sendable {
    let roomName: String
    let scenario: QuakeScenario
    let building: BuildingProfile
    let realisations: Int
    let groundPGAInG: Double
    let floorPGAInG: Double
    let floorPGV: Double
    let floorAmplification: Double
    /// Every object, worst first.
    let hazards: [ObjectHazard]
    let playback: QuakePlayback
    let ensemble: QuakeEnsemble
    let input: QuakeRoomInput

    var simulated: [ObjectHazard] { hazards.filter(\.body.isSimulated) }
    var listedHazards: [ObjectHazard] { simulated.filter(\.assessment.band.isHazard) }
    var safeObjects: [ObjectHazard] { hazards.filter { !$0.assessment.band.isHazard } }
    var worstBand: HazardBand? { simulated.map(\.assessment.band).max() }
    var hazardCount: Int { listedHazards.count }

    func count(in band: HazardBand) -> Int { simulated.filter { $0.assessment.band == band }.count }
    func hazard(id: UUID) -> ObjectHazard? { hazards.first { $0.id == id } }

    func summary(runAt date: Date = .now) -> QuakeSummary {
        QuakeSummary(
            scenario: scenario,
            runAt: date,
            worstBand: worstBand,
            hazardCount: hazardCount,
            entries: listedHazards.map { QuakeSummary.Entry(objectID: $0.id, archetype: $0.body.archetype, band: $0.assessment.band, score: $0.assessment.score, verdict: $0.assessment.verdict) }
        )
    }
}

/// The last run's headline, saved with the room so lists can show it without re-simulating.
nonisolated struct QuakeSummary: Codable, Hashable, Sendable {
    struct Entry: Codable, Hashable, Sendable {
        var objectID: UUID
        var archetype: ObjectArchetype
        var band: HazardBand
        var score: Int
        var verdict: HazardVerdict
    }

    var scenario: QuakeScenario
    var runAt: Date
    var worstBand: HazardBand?
    var hazardCount: Int
    var entries: [Entry]
}

nonisolated enum QuakeEngine {
    static let realisations = 20
    static let playbackInterval = 1.0 / 60.0

    /// Runs the whole room off the main thread.
    @concurrent
    static func run(_ input: QuakeRoomInput, scenario: QuakeScenario) async -> QuakeReport {
        simulate(input, scenario: scenario)
    }

    static func simulate(_ input: QuakeRoomInput, scenario: QuakeScenario) -> QuakeReport {
        let building = input.building.normalized()
        let ensemble = motions(for: scenario, building: building)
        let bodies = QuakeBodyBuilder.bodies(for: input)
        let context = HazardContext(bodies: bodies, surfaces: input.surfaces, building: building)

        let run = runEnsemble(bodies, floorMotions: ensemble.floorMotions, seed: scenario.seed)

        var assessments: [UUID: HazardAssessment] = [:]
        for body in bodies {
            assessments[body.id] = HazardScorer.assess(body, outcome: run.outcomes[body.id] ?? .none(realisations: realisations), context: context)
        }

        let shownIndex = representativeRealisation(bodies: bodies, failures: run.failures, assessments: assessments)
        let playback = makePlayback(bodies: bodies, run: run, index: shownIndex, floor: ensemble.floorMotions[shownIndex])

        let hazards = bodies.map { body -> ObjectHazard in
            let assessment = assessments[body.id] ?? .notSimulated
            return ObjectHazard(
                body: body,
                outcome: run.outcomes[body.id] ?? .none(realisations: realisations),
                assessment: assessment,
                fixes: FixCatalog.fixes(for: body, assessment: assessment),
                shown: run.responses[body.id]?[safe: shownIndex]
            )
        }
        .sorted {
            if $0.assessment.score != $1.assessment.score { return $0.assessment.score > $1.assessment.score }
            if $0.body.isSimulated != $1.body.isSimulated { return $0.body.isSimulated }
            return $0.body.mass.kg > $1.body.mass.kg
        }

        let floor = ensemble.floorMotions[0]
        return QuakeReport(
            roomName: input.name,
            scenario: scenario,
            building: building,
            realisations: realisations,
            groundPGAInG: scenario.groundPGAInG,
            floorPGAInG: floor.peakHorizontalInG,
            floorPGV: floor.peakHorizontalVelocity,
            floorAmplification: FloorAmplification.factor(for: building),
            hazards: hazards,
            playback: playback,
            ensemble: QuakeEnsemble(groundMotions: ensemble.groundMotions, floorMotions: ensemble.floorMotions, failures: run.failures),
            input: input
        )
    }

    /// The same room at the same shaking, with extra fixes applied — the honest "after this fix".
    /// The whole room is shaken again, since a fixed object can change what it bumps into.
    static func assessment(of objectID: UUID, in report: QuakeReport, applying fixes: Set<FixKind>) -> HazardAssessment? {
        var input = report.input
        input.completedFixes[objectID, default: []].formUnion(fixes)
        let bodies = QuakeBodyBuilder.bodies(for: input)
        guard let body = bodies.first(where: { $0.id == objectID }) else { return nil }
        let run = runEnsemble(bodies, floorMotions: report.ensemble.floorMotions, seed: report.scenario.seed)
        let context = HazardContext(bodies: bodies, surfaces: input.surfaces, building: report.building)
        return HazardScorer.assess(body, outcome: run.outcomes[objectID] ?? .none(realisations: realisations), context: context)
    }

    /// The worst band in the room once every listed fix is done.
    @concurrent
    static func worstBand(of input: QuakeRoomInput, scenario: QuakeScenario, adding plannedFixes: [UUID: Set<FixKind>]) async -> HazardBand? {
        var planned = input
        for (objectID, fixes) in plannedFixes { planned.completedFixes[objectID, default: []].formUnion(fixes) }
        return simulate(planned, scenario: scenario).worstBand
    }

    // MARK: - Motions

    private struct Motions {
        let groundMotions: [GroundMotion]
        let floorMotions: [GroundMotion]
    }

    private static func motions(for scenario: QuakeScenario, building: BuildingProfile) -> Motions {
        var ground: [GroundMotion] = []
        var floor: [GroundMotion] = []
        for index in 0..<realisations {
            let motion = AccelerogramSynthesizer.synthesize(
                pgaInG: scenario.groundPGAInG,
                pgvInCmPerS: scenario.groundPGVInCmPerS(soil: building.soil),
                magnitude: scenario.magnitude,
                distanceKm: scenario.distanceKm,
                soil: building.soil,
                seed: SeedMixer.realisationSeed(base: scenario.seed, index: index)
            )
            ground.append(motion)
            floor.append(AccelerogramSynthesizer.floorMotion(ground: motion, building: building))
        }
        return Motions(groundMotions: ground, floorMotions: floor)
    }

    // MARK: - The ensemble

    private struct EnsembleRun {
        var outcomes: [UUID: EnsembleOutcome] = [:]
        /// Per object, per realisation.
        var responses: [UUID: [BlockResponse]] = [:]
        var failures: [UUID: [Bool]] = [:]
        /// Per realisation, the exact (perturbed) blocks it shook, so playback can replay one.
        var blocks: [[UUID: RigidBlock]] = []
        /// Per realisation, when each wall-hung object came off the wall.
        var releases: [[UUID: Double]] = []
    }

    /// Every earthquake shakes the whole room at once, so the furniture runs into the walls and
    /// into itself instead of passing through.
    private static func runEnsemble(_ bodies: [QuakeBody], floorMotions: [GroundMotion], seed: UInt64) -> EnsembleRun {
        var run = EnsembleRun()
        let order = hostFirstOrder(bodies)
        for (index, motion) in floorMotions.enumerated() {
            var blocks: [UUID: RigidBlock] = [:]
            var excitations: [UUID: BlockExcitation] = [:]
            var mounts: [UUID: BlockResponse] = [:]
            var releases: [UUID: Double] = [:]
            for body in order where body.isSimulated {
                var rng = SeededGenerator(seed: SeedMixer.realisationSeed(base: seed ^ SeedMixer.fingerprint(body.id), index: index))
                // Realisation 0 is unperturbed; the rest sample the uncertainty in friction, mass, and balance.
                if body.placement == .wallMounted {
                    let mount = mountResponse(body, motion: motion, rng: &rng, perturb: index > 0)
                    mounts[body.id] = mount
                    // It hangs in the room with everything else, so where it falls it meets what's there.
                    blocks[body.id] = body.rigidBlock
                    if mount.failed, let time = mount.failureTime { releases[body.id] = time }
                } else {
                    blocks[body.id] = perturbedBlock(body, rng: &rng, perturb: index > 0)
                }
                excitations[body.id] = excitation(for: body, motion: motion)
            }
            let room = RoomSimulation.run(bodies, blocks: blocks, excitations: excitations, releases: releases, count: motion.sampleCount, dt: motion.dt)
            for body in order where body.isSimulated {
                guard var response = mounts[body.id] ?? room.responses[body.id] else { continue }
                // Whatever stands on a falling host falls with it.
                if let hostID = body.hostID, let host = run.responses[hostID]?[safe: index], host.failed, !response.failed {
                    response.outcome = .fellOff
                    response.failureTime = response.failureTime ?? host.failureTime ?? 0
                }
                run.responses[body.id, default: []].append(response)
            }
            run.blocks.append(blocks)
            run.releases.append(releases)
        }
        for body in bodies {
            let responses = run.responses[body.id] ?? []
            run.outcomes[body.id] = aggregate(body, responses: responses, floorMotions: floorMotions)
            run.failures[body.id] = body.isSimulated ? responses.map(\.failed) : Array(repeating: false, count: floorMotions.count)
        }
        return run
    }

    /// The object's block, with its friction, mass, and balance drawn from their uncertainty.
    private static func perturbedBlock(_ body: QuakeBody, rng: inout SeededGenerator, perturb: Bool) -> RigidBlock {
        var block = body.rigidBlock
        guard perturb else { return block }
        block.staticFriction = rng.lognormal(median: block.staticFriction, sigma: 0.22)
        block.kineticFriction = block.staticFriction * 0.8
        block.mass = rng.lognormal(median: block.mass, sigma: body.mass.logSigma)
        block.comHeight = max(block.comHeight * (1 + 0.05 * rng.gaussian()), 0.02)
        block.halfWidth = max(block.halfWidth * (1 + 0.03 * rng.gaussian()), 0.01)
        block.restitutionFactor = (block.restitutionFactor + (rng.unit() - 0.5) * 0.1).clamped(0.3, 1)
        return block
    }

    /// How one object fared across the ensemble.
    private static func aggregate(_ body: QuakeBody, responses: [BlockResponse], floorMotions: [GroundMotion]) -> EnsembleOutcome {
        var outcome = EnsembleOutcome(realisations: floorMotions.count)
        guard body.isSimulated else { return outcome }
        var slides: [Double] = []
        var tipRatios: [Double] = []
        var failureTimes: [Double] = []
        var peaks: [Double] = []
        var velocities: [Double] = []
        for (response, motion) in zip(responses, floorMotions) {
            if body.placement == .wallMounted {
                if response.failed { outcome.mountFailed += 1 }
                if response.slidePath > 0 { outcome.spilled += 1 }
            } else {
                switch response.outcome {
                case .toppled: outcome.toppled += 1
                case .fellOff: outcome.fellOff += 1
                case .rocked: outcome.rocked += 1
                case .slid: outcome.slid += 1
                case .stayed: break
                }
                if response.slideDistance >= RigidBlockSolver.walkingDistance { outcome.walked += 1 }
                slides.append(response.slideDistance)
                tipRatios.append(response.peakTipRatio)
            }
            if let time = response.failureTime { failureTimes.append(time) }
            peaks.append(motion.peakHorizontalInG * body.supportAmplification)
            velocities.append(motion.peakHorizontalVelocity * body.supportAmplification)
        }
        outcome.medianSlide = slides.median
        outcome.medianTipRatio = tipRatios.median
        outcome.medianFailureTime = failureTimes.isEmpty ? nil : failureTimes.median
        outcome.peakAccelerationG = peaks.median
        outcome.peakVelocity = velocities.median
        return outcome
    }

    /// The floor motion resolved onto an object's own axes, amplified by what it stands on.
    private static func excitation(for body: QuakeBody, motion: GroundMotion) -> BlockExcitation {
        let tipping = SIMD2(Double(body.tippingAxis.x), Double(body.tippingAxis.y))
        let cross = SIMD2(Double(body.crossAxis.x), Double(body.crossAxis.y))
        let amplification = body.supportAmplification
        return BlockExcitation(
            dt: motion.dt,
            along: motion.component(along: tipping).map { $0 * amplification },
            across: motion.component(along: cross).map { $0 * amplification },
            vertical: motion.up
        )
    }

    /// Wall-hung objects don't rock; they fail when the inertial force exceeds what the fixings hold.
    /// Cabinet doors with ordinary catches fly open at roughly 0.25–0.4 g.
    private static func mountResponse(_ body: QuakeBody, motion: GroundMotion, rng: inout SeededGenerator, perturb: Bool) -> BlockResponse {
        let capacity = perturb ? rng.lognormal(median: body.mountCapacity ?? 1500, sigma: 0.3) : (body.mountCapacity ?? 1500)
        let mass = perturb ? rng.lognormal(median: body.mass.kg, sigma: body.mass.logSigma) : body.mass.kg
        let spillThreshold = (perturb ? 0.25 + 0.15 * rng.unit() : 0.32) * Seismic.g
        var failureTime: Double?
        var spillTime: Double?
        for i in 0..<motion.sampleCount {
            let acceleration = (motion.east[i] * motion.east[i] + motion.north[i] * motion.north[i]).squareRoot()
            if spillTime == nil, acceleration > spillThreshold { spillTime = Double(i) * motion.dt }
            if mass * acceleration > capacity {
                failureTime = Double(i) * motion.dt
                break
            }
        }
        return BlockResponse(
            outcome: failureTime == nil ? .stayed : .fellOff,
            slideDistance: 0,
            // Reused as a flag: a positive path means the doors opened.
            slidePath: spillTime == nil ? 0 : 1,
            peakTipRatio: 0,
            failureTime: failureTime,
            firstMotionTime: spillTime,
            firstRockTime: nil,
            tipSide: 0,
            impacts: 0,
            track: nil
        )
    }

    // MARK: - Playback

    /// Supports first, then whatever stands on them, then whatever stands on those.
    static func hostFirstOrder(_ bodies: [QuakeBody]) -> [QuakeBody] {
        let byID = Dictionary(uniqueKeysWithValues: bodies.map { ($0.id, $0) })
        func depth(_ body: QuakeBody) -> Int {
            var depth = 0
            var current = body
            while let hostID = current.hostID, let host = byID[hostID], depth < bodies.count {
                depth += 1
                current = host
            }
            return depth
        }
        return bodies.enumerated()
            .sorted { (depth($0.element), $0.offset) < (depth($1.element), $1.offset) }
            .map(\.element)
    }

    /// The realisation whose outcomes best match the ensemble's majority, weighted toward the
    /// objects that matter most, so the 3D playback tells the same story as the report.
    private static func representativeRealisation(bodies: [QuakeBody], failures: [UUID: [Bool]], assessments: [UUID: HazardAssessment]) -> Int {
        var bestIndex = 0
        var bestScore = -Double.infinity
        for index in 0..<realisations {
            var agreement = 0.0
            for body in bodies where body.isSimulated {
                guard let flags = failures[body.id], flags.count == realisations else { continue }
                let majority = flags.filter { $0 }.count * 2 >= realisations
                let weight = Double(assessments[body.id]?.score ?? 0) + 1
                if flags[index] == majority { agreement += weight }
            }
            if agreement > bestScore {
                bestScore = agreement
                bestIndex = index
            }
        }
        return bestIndex
    }

    private static func makePlayback(bodies: [QuakeBody], run: EnsembleRun, index: Int, floor: GroundMotion) -> QuakePlayback {
        // A whole number of record samples per playback sample, so the 3D view runs in real time
        // and its events line up with what it shows.
        let interval = Double(max(Int((playbackInterval / floor.dt).rounded()), 1)) * floor.dt
        let acceleration = floor.accelerationTrackInG(interval: interval)
        let count = acceleration.count
        var tracks: [UUID: MotionTrack] = [:]
        var events: [PlaybackEvent] = []

        // Replays exactly the run the report counted, recording it this time. Objects that went
        // down with their host are carried by the host's own motion in the 3D view.
        let blocks = run.blocks[safe: index] ?? [:]
        var excitations: [UUID: BlockExcitation] = [:]
        for body in bodies where blocks[body.id] != nil { excitations[body.id] = excitation(for: body, motion: floor) }
        let recorded = RoomSimulation.run(bodies, blocks: blocks, excitations: excitations, releases: run.releases[safe: index] ?? [:], count: floor.sampleCount, dt: floor.dt, trackInterval: interval)

        for body in bodies {
            guard body.isSimulated, let shown = run.responses[body.id]?[safe: index], !(body.isAnchored && body.placement != .wallMounted) else {
                tracks[body.id] = .still(interval: interval, count: count)
                continue
            }

            if let track = recorded.tracks[body.id] {
                tracks[body.id] = track
            } else {
                tracks[body.id] = .still(interval: interval, count: count)
            }

            if let time = shown.failureTime, shown.failed {
                let kind: PlaybackEvent.Kind
                switch (body.placement, shown.outcome) {
                case (.wallMounted, _): kind = .cameOffWall
                case (_, .toppled): kind = .toppled
                default: kind = .fellOff
                }
                events.append(PlaybackEvent(objectID: body.id, time: time, kind: kind, objectName: body.archetype.displayName))
            }
        }

        return QuakePlayback(
            interval: interval,
            duration: floor.duration,
            roomOffset: floor.displacementTrack(interval: interval),
            floorAccelerationG: acceleration,
            tracks: tracks,
            events: events.sorted { $0.time < $1.time }
        )
    }
}

nonisolated extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
