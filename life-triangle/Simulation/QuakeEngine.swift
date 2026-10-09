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

/// The ensemble's floor motions, kept so single objects can be re-run with a fix applied.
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

        // Hosts are solved before what stands on them, so a TV falls with the dresser it's on.
        var failures: [UUID: [Bool]] = [:]
        var outcomes: [UUID: EnsembleOutcome] = [:]
        var responses: [UUID: [BlockResponse]] = [:]
        var blocks: [UUID: [RigidBlock?]] = [:]
        for body in hostFirstOrder(bodies) {
            let hostFailures = body.hostID.flatMap { failures[$0] }
            let result = simulate(body, floorMotions: ensemble.floorMotions, hostFailures: hostFailures, seed: scenario.seed)
            outcomes[body.id] = result.outcome
            responses[body.id] = result.responses
            failures[body.id] = result.failures
            blocks[body.id] = result.blocks
        }

        var assessments: [UUID: HazardAssessment] = [:]
        for body in bodies {
            assessments[body.id] = HazardScorer.assess(body, outcome: outcomes[body.id] ?? .none(realisations: realisations), context: context)
        }

        let shownIndex = representativeRealisation(bodies: bodies, failures: failures, assessments: assessments)
        let playback = makePlayback(bodies: bodies, responses: responses, blocks: blocks, index: shownIndex, floor: ensemble.floorMotions[shownIndex])

        let hazards = bodies.map { body -> ObjectHazard in
            let assessment = assessments[body.id] ?? .notSimulated
            return ObjectHazard(
                body: body,
                outcome: outcomes[body.id] ?? .none(realisations: realisations),
                assessment: assessment,
                fixes: FixCatalog.fixes(for: body, assessment: assessment),
                shown: responses[body.id]?[safe: shownIndex]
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
            ensemble: QuakeEnsemble(groundMotions: ensemble.groundMotions, floorMotions: ensemble.floorMotions, failures: failures),
            input: input
        )
    }

    /// The same room at the same shaking, with extra fixes applied — the honest "after this fix".
    static func assessment(of objectID: UUID, in report: QuakeReport, applying fixes: Set<FixKind>) -> HazardAssessment? {
        var input = report.input
        input.completedFixes[objectID, default: []].formUnion(fixes)
        let bodies = QuakeBodyBuilder.bodies(for: input)
        guard let body = bodies.first(where: { $0.id == objectID }) else { return nil }
        let hostFailures = body.hostID.flatMap { report.ensemble.failures[$0] }
        let result = simulate(body, floorMotions: report.ensemble.floorMotions, hostFailures: hostFailures, seed: report.scenario.seed)
        let context = HazardContext(bodies: bodies, surfaces: input.surfaces, building: report.building)
        return HazardScorer.assess(body, outcome: result.outcome, context: context)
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

    // MARK: - One object

    private struct BodyResult {
        let outcome: EnsembleOutcome
        let responses: [BlockResponse]
        let failures: [Bool]
        /// The exact (perturbed) block each realisation solved, so playback can replay one.
        let blocks: [RigidBlock?]
    }

    private static func simulate(_ body: QuakeBody, floorMotions: [GroundMotion], hostFailures: [Bool]?, seed: UInt64) -> BodyResult {
        var outcome = EnsembleOutcome(realisations: floorMotions.count)
        guard body.isSimulated else {
            return BodyResult(outcome: outcome, responses: [], failures: Array(repeating: false, count: floorMotions.count), blocks: [])
        }

        var responses: [BlockResponse] = []
        var failures: [Bool] = []
        var blocks: [RigidBlock?] = []
        var slides: [Double] = []
        var tipRatios: [Double] = []
        var failureTimes: [Double] = []
        var peaks: [Double] = []
        var velocities: [Double] = []
        let objectSeed = seed ^ SeedMixer.fingerprint(body.id)

        for (index, motion) in floorMotions.enumerated() {
            var rng = SeededGenerator(seed: SeedMixer.realisationSeed(base: objectSeed, index: index))
            // Realisation 0 is unperturbed; the rest sample the uncertainty in friction, mass, and balance.
            let perturb = index > 0
            var response: BlockResponse

            if body.placement == .wallMounted {
                response = mountResponse(body, motion: motion, rng: &rng, perturb: perturb)
                blocks.append(nil)
                if response.failed { outcome.mountFailed += 1 }
                if response.slidePath > 0 { outcome.spilled += 1 }
            } else {
                var block = body.rigidBlock
                if perturb {
                    block.staticFriction = rng.lognormal(median: block.staticFriction, sigma: 0.22)
                    block.kineticFriction = block.staticFriction * 0.8
                    block.mass = rng.lognormal(median: block.mass, sigma: body.mass.logSigma)
                    block.comHeight = max(block.comHeight * (1 + 0.05 * rng.gaussian()), 0.02)
                    block.halfWidth = max(block.halfWidth * (1 + 0.03 * rng.gaussian()), 0.01)
                    block.restitutionFactor = (block.restitutionFactor + (rng.unit() - 0.5) * 0.1).clamped(0.3, 1)
                }
                blocks.append(block)
                response = RigidBlockSolver.solve(block, excitation: excitation(for: body, motion: motion))
                // Whatever stands on a falling host falls with it.
                if let hostFailures, hostFailures[safe: index] == true, !response.failed {
                    response.outcome = .fellOff
                    response.failureTime = response.failureTime ?? 0
                }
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
            failures.append(response.failed)
            responses.append(response)
        }

        outcome.medianSlide = slides.median
        outcome.medianTipRatio = tipRatios.median
        outcome.medianFailureTime = failureTimes.isEmpty ? nil : failureTimes.median
        outcome.peakAccelerationG = peaks.median
        outcome.peakVelocity = velocities.median
        return BodyResult(outcome: outcome, responses: responses, failures: failures, blocks: blocks)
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

    /// Supports first, then whatever stands on them.
    private static func hostFirstOrder(_ bodies: [QuakeBody]) -> [QuakeBody] {
        let ids = Set(bodies.map(\.id))
        return bodies.filter { $0.hostID == nil || !ids.contains($0.hostID!) } + bodies.filter { $0.hostID != nil && ids.contains($0.hostID!) }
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

    private static func makePlayback(bodies: [QuakeBody], responses: [UUID: [BlockResponse]], blocks: [UUID: [RigidBlock?]], index: Int, floor: GroundMotion) -> QuakePlayback {
        let interval = playbackInterval
        let acceleration = floor.accelerationTrackInG(interval: interval)
        let count = acceleration.count
        var tracks: [UUID: MotionTrack] = [:]
        var events: [PlaybackEvent] = []

        for body in bodies {
            guard body.isSimulated, let shown = responses[body.id]?[safe: index], !(body.isAnchored && body.placement != .wallMounted) else {
                tracks[body.id] = .still(interval: interval, count: count)
                continue
            }

            if body.placement == .wallMounted {
                tracks[body.id] = fallingTrack(from: shown.failureTime, height: body.baseHeight, interval: interval, count: count)
            } else if let block = blocks[body.id]?[safe: index] ?? nil {
                // Replays exactly the run the report counted. Objects that went down with their host
                // are carried by the host's own motion in the 3D view.
                let recorded = RigidBlockSolver.solve(block, excitation: excitation(for: body, motion: floor), trackInterval: interval)
                tracks[body.id] = recorded.track ?? .still(interval: interval, count: count)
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

    /// A wall-hung object coming off at `time`: it drops to the floor and tips over as it lands.
    private static func fallingTrack(from time: Double?, height: Double, interval: Double, count: Int) -> MotionTrack {
        var track = MotionTrack.still(interval: interval, count: count)
        guard let time else { return track }
        let fallDuration = (2 * max(height, 0.1) / Seismic.g).squareRoot()
        for i in 0..<count {
            let t = Double(i) * interval - time
            guard t > 0 else { continue }
            let progress = min(t / fallDuration, 1)
            track.drop[i] = Float(min(0.5 * Seismic.g * t * t, height))
            track.tilt[i] = Float(progress * .pi / 2)
        }
        return track
    }
}

nonisolated extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
