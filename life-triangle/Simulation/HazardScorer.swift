//
//  HazardScorer.swift
//  life-triangle
//
//  Turns what the simulator saw into a ranked, explained hazard. The rubric
//  follows FEMA E-74's approach — how likely something is to fail, crossed
//  with how bad it would be — but grounds the likelihood in the physics
//  (what fraction of the simulated earthquakes made it fail) and publishes
//  every factor, weight, and rule in the app, so nothing is a black box.
//
//    score = 100 × √likelihood × consequence      (0–100, then bands)
//
//  The square root keeps rare-but-dangerous objects from vanishing from the
//  list. The band is the headline; the number is secondary, because its
//  precision is not real.
//

import Foundation

nonisolated enum HazardBand: String, Codable, CaseIterable, Comparable, Hashable, Sendable {
    case low
    case moderate
    case high
    case severe

    init(score: Int) {
        switch score {
        case ..<20: self = .low
        case 20..<45: self = .moderate
        case 45..<70: self = .high
        default: self = .severe
        }
    }

    private var rank: Int {
        switch self {
        case .low: return 0
        case .moderate: return 1
        case .high: return 2
        case .severe: return 3
        }
    }

    static func < (lhs: HazardBand, rhs: HazardBand) -> Bool { lhs.rank < rhs.rank }

    var displayName: String {
        switch self {
        case .low: return String(localized: "Low")
        case .moderate: return String(localized: "Moderate")
        case .high: return String(localized: "High")
        case .severe: return String(localized: "Severe")
        }
    }

    /// Distinct shapes, so the band never depends on color alone.
    var symbolName: String {
        switch self {
        case .low: return "checkmark.circle.fill"
        case .moderate: return "exclamationmark.circle.fill"
        case .high: return "exclamationmark.triangle.fill"
        case .severe: return "exclamationmark.octagon.fill"
        }
    }

    var actionText: String {
        switch self {
        case .low: return String(localized: "No action needed.")
        case .moderate: return String(localized: "Worth a quick, cheap fix.")
        case .high: return String(localized: "Secure it. It's likely to fall and could hurt someone or block your way out.")
        case .severe: return String(localized: "Secure it before you sleep in this room again.")
        }
    }

    /// Counts as a hazard worth listing.
    var isHazard: Bool { self != .low }
}

/// What an object would land on.
nonisolated enum StrikeTarget: String, Codable, Hashable, Sendable {
    case crib
    case bed
    case doorway
    case seat
}

/// The plain-language result for one object, from the simulator's verdict — never from thresholds
/// alone (a "stable, never failed" object must never be described by the energy it would release).
nonisolated enum HazardVerdict: Codable, Hashable, Sendable {
    case topples(StrikeTarget?)
    case mayTopple(StrikeTarget?)
    case fallsOff
    case mayFallOff
    case comesOffWall
    case mayComeOffWall
    case spillsContents
    case walks
    case rocks
    case slides
    case staysPut
    case heldByAnchors
    case builtIn

    var headline: String {
        switch self {
        case .topples(let target):
            switch target {
            case .crib: return String(localized: "Topples onto the crib")
            case .bed: return String(localized: "Topples onto the bed")
            case .doorway: return String(localized: "Topples across the doorway")
            case .seat: return String(localized: "Topples onto a seat")
            case nil: return String(localized: "Topples over")
            }
        case .mayTopple(let target):
            switch target {
            case .crib: return String(localized: "Could topple onto the crib")
            case .bed: return String(localized: "Could topple onto the bed")
            case .doorway: return String(localized: "Could topple across the doorway")
            case .seat: return String(localized: "Could topple onto a seat")
            case nil: return String(localized: "Could topple over")
            }
        case .fallsOff: return String(localized: "Slides off and falls")
        case .mayFallOff: return String(localized: "Could slide off and fall")
        case .comesOffWall: return String(localized: "Pulls off the wall")
        case .mayComeOffWall: return String(localized: "Could pull off the wall")
        case .spillsContents: return String(localized: "Doors fly open and contents spill")
        case .walks: return String(localized: "Walks across the floor")
        case .rocks: return String(localized: "Rocks but stays standing")
        case .slides: return String(localized: "Shifts a little")
        case .staysPut: return String(localized: "Stays put")
        case .heldByAnchors: return String(localized: "Anchored — held in place")
        case .builtIn: return String(localized: "Built in — nothing to do")
        }
    }

    var isFailure: Bool {
        switch self {
        case .topples, .fallsOff, .comesOffWall: return true
        default: return false
        }
    }
}

nonisolated struct ConsequenceFactor: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case impactEnergy
        case peopleNearby
        case exitBlocking
        case headHeight
        case glass
        case secondaryHazard

        var weight: Double {
            switch self {
            case .impactEnergy: return 0.35
            case .peopleNearby: return 0.25
            case .exitBlocking: return 0.10
            case .headHeight: return 0.10
            case .glass: return 0.10
            case .secondaryHazard: return 0.10
            }
        }

        var title: String {
            switch self {
            case .impactEnergy: return String(localized: "Impact energy")
            case .peopleNearby: return String(localized: "Who's in reach")
            case .exitBlocking: return String(localized: "Blocks the way out")
            case .headHeight: return String(localized: "Height")
            case .glass: return String(localized: "Glass")
            case .secondaryHazard: return String(localized: "Gas, water, or electricity")
            }
        }
    }

    let kind: Kind
    /// 0–1.
    let value: Double
    let detail: String

    var id: Kind { kind }
    var weight: Double { kind.weight }
    var points: Double { weight * value * 100 }
}

/// A rule that sets a minimum score regardless of the simulation, because the hazard is one FEMA,
/// AFAD, or building codes call out specifically.
nonisolated enum FloorRule: String, Codable, Hashable, Sendable {
    case aboveBed
    case waterHeater
    case childRoomFurniture

    var minimumScore: Int {
        switch self {
        case .aboveBed: return 75
        case .waterHeater: return 55
        case .childRoomFurniture: return 60
        }
    }

    var explanation: String {
        switch self {
        case .aboveBed:
            return String(localized: "It's above a bed. Nothing heavy should hang or stand over a bed — a sleeping person can't get out of the way. This is the single most common piece of advice in earthquake hazard hunts.")
        case .waterHeater:
            return String(localized: "Unstrapped water heaters are a leading cause of fires and flooding after earthquakes, and many building codes require them to be strapped.")
        case .childRoomFurniture:
            return String(localized: "Tall furniture that isn't anchored is a known tip-over danger for children, even without an earthquake.")
        }
    }
}

nonisolated enum ScoreAdjustment: String, Hashable, Sendable {
    case anchored
    case sleepingRoom
    case childRoom

    var explanation: String {
        switch self {
        case .anchored: return String(localized: "Anchored: the chance it falls is cut by 95 % (fixings can still pull out of weak walls).")
        case .sleepingRoom: return String(localized: "Bedroom: consequences count 10 % more, because people asleep can't react.")
        case .childRoom: return String(localized: "Child's room: consequences count 25 % more.")
        }
    }
}

nonisolated struct HazardAssessment: Hashable, Sendable {
    var likelihood: Double
    var consequence: Double
    var score: Int
    var band: HazardBand
    var verdict: HazardVerdict
    var factors: [ConsequenceFactor]
    var adjustments: [ScoreAdjustment]
    var floorRule: FloorRule?
    var strikeTarget: StrikeTarget?
    var blocksExit: Bool

    var strikesSleepingArea: Bool { strikeTarget == .bed || strikeTarget == .crib }

    static let notSimulated = HazardAssessment(likelihood: 0, consequence: 0, score: 0, band: .low, verdict: .builtIn, factors: [], adjustments: [], floorRule: nil, strikeTarget: nil, blocksExit: false)
}

/// The room around an object: who might be nearby and where the exits are.
nonisolated struct HazardContext: Sendable {
    let bodies: [QuakeBody]
    let exits: [OrientedRect2D]
    let building: BuildingProfile

    init(bodies: [QuakeBody], surfaces: [DetectedSurface], building: BuildingProfile) {
        self.bodies = bodies
        self.exits = surfaces.compactMap { surface in
            switch surface.kind {
            case .door, .opening: return surface.footprint.expanded(by: 0.4)
            default: return nil
            }
        }
        self.building = building
    }
}

nonisolated enum HazardScorer {

    /// An object that "walks" across the floor counts for less than one that falls: it can crush
    /// feet and block a path, but rarely injures the way a falling object does.
    static let walkingWeight = 0.3
    /// Wall cabinets spilling their contents count for a little more than half.
    static let spillWeight = 0.6
    static let anchoredFactor = 0.05

    static func assess(_ body: QuakeBody, outcome: EnsembleOutcome, context: HazardContext) -> HazardAssessment {
        guard body.isSimulated else { return .notSimulated }

        let fixes = body.appliedFixes
        let others = context.bodies.filter { $0.id != body.id }
        let zones = body.strikeZones

        // Who and what is in reach.
        let ignoresBeds = fixes.contains(.moveAwayFromBed)
        func reaches(_ archetypes: Set<ObjectArchetype>) -> Bool {
            others.contains { other in
                archetypes.contains(other.archetype) && zones.contains { SpatialIntersectionEngine.footprintsOverlap($0, other.footprint) }
            }
        }
        // Only something big enough to obstruct a person counts as blocking the way out.
        let canObstruct = body.height >= 1.0 || body.mass.kg >= 30
        let blocksExit = canObstruct && !fixes.contains(.clearTheExit) && context.exits.contains { exit in zones.contains { SpatialIntersectionEngine.footprintsOverlap($0, exit) } }
        var target: StrikeTarget?
        if !ignoresBeds && reaches([.crib]) { target = .crib }
        else if !ignoresBeds && reaches([.bed]) { target = .bed }
        else if blocksExit { target = .doorway }
        else if reaches([.sofa, .chair, .officeChair, .desk, .diningTable]) { target = .seat }

        // Likelihood, from the ensemble.
        let latched = fixes.contains(.cabinetLatches)
        var likelihood: Double
        switch body.placement {
        case .wallMounted:
            let spill = body.archetype.traits.holdsContents && !latched ? spillWeight * outcome.probabilitySpill : 0
            likelihood = max(outcome.probabilityMountFailure, spill)
        default:
            likelihood = max(outcome.probabilityTopple, outcome.probabilityFallOff, walkingWeight * outcome.probabilityWalk)
        }
        var adjustments: [ScoreAdjustment] = []
        if body.isAnchored && body.placement != .wallMounted {
            likelihood *= anchoredFactor
            adjustments.append(.anchored)
        }

        // Consequence, if it does fail.
        let spillDominates = body.placement == .wallMounted && body.archetype.traits.holdsContents && !latched
        let energy = spillDominates ? min(body.mass.kg * 0.3, 10) * Seismic.g * (body.baseHeight + body.height / 2) : body.failureEnergy
        let energyValue = (log10(max(energy, 1) / 10) / 2).clamped(0, 1)

        let peopleValue: Double
        let peopleDetail: String
        switch target {
        case .crib:
            peopleValue = 1.0
            peopleDetail = String(localized: "It can reach the crib.")
        case .bed:
            peopleValue = 1.0
            peopleDetail = String(localized: "It can reach the bed, where someone asleep can't get out of the way.")
        case .seat:
            peopleValue = 0.7
            peopleDetail = String(localized: "It can reach a place where people sit.")
        case .doorway, nil:
            peopleValue = 0.25
            peopleDetail = String(localized: "No bed or seat in reach — but someone could be walking past.")
        }

        let headValue = ((body.topHeight - 0.5) / 1.5).clamped(0, 1)
        let glassValue = body.archetype.traits.glassSeverity * (fixes.contains(.glassFilm) ? 0.3 : 1)
        let secondary = body.archetype.traits.secondaryHazard
        let energyText = energy.formatted(.number.precision(.fractionLength(0)))

        let factors = [
            ConsequenceFactor(kind: .impactEnergy, value: energyValue, detail: String(localized: "About \(energyText) J if it falls. A bicycle helmet is tested to around 50 J.")),
            ConsequenceFactor(kind: .peopleNearby, value: peopleValue, detail: peopleDetail),
            ConsequenceFactor(kind: .exitBlocking, value: blocksExit ? 1 : 0, detail: blocksExit ? String(localized: "It can fall across a doorway.") : String(localized: "It can't reach a doorway.")),
            ConsequenceFactor(kind: .headHeight, value: headValue, detail: String(localized: "Its top is \(heightText(body.topHeight)) above the floor.")),
            ConsequenceFactor(kind: .glass, value: glassValue, detail: glassValue > 0 ? String(localized: "It has glass that can break.") : String(localized: "No glass.")),
            ConsequenceFactor(kind: .secondaryHazard, value: secondary.severity, detail: secondaryDetail(secondary)),
        ]
        var consequence = factors.reduce(0) { $0 + $1.weight * $1.value }
        if context.building.roomUse == .bedroom {
            consequence *= 1.10
            adjustments.append(.sleepingRoom)
        } else if context.building.roomUse == .childRoom {
            consequence *= 1.25
            adjustments.append(.childRoom)
        }
        consequence = consequence.clamped(0, 1)

        var score = Int((100 * likelihood.squareRoot() * consequence).rounded()).clampedScore

        // Rules that set a minimum.
        var floorRule: FloorRule?
        let sleepingSpots = others.filter { $0.archetype == .bed || $0.archetype == .crib }
        let isAboveBed = body.placement != .floor && !ignoresBeds && sleepingSpots.contains { bed in
            SpatialIntersectionEngine.footprintsOverlap(body.footprint, bed.footprint) && body.baseHeight >= bed.topHeight - 0.05
        }
        if isAboveBed {
            floorRule = .aboveBed
        } else if body.archetype == .waterHeater && !body.isAnchored {
            floorRule = .waterHeater
        } else if context.building.roomUse == .childRoom && !body.isAnchored && body.height >= 0.69
                    && [.dresser, .wardrobe, .bookcase, .lightShelf, .displayCabinet, .cabinet, .tvStand].contains(body.archetype) {
            floorRule = .childRoomFurniture
        }
        if let floorRule {
            let minimum = body.isAnchored && floorRule == .aboveBed ? 50 : floorRule.minimumScore
            score = max(score, minimum)
        }

        let verdict = verdict(for: body, outcome: outcome, target: target, latched: latched)
        return HazardAssessment(
            likelihood: likelihood,
            consequence: consequence,
            score: score,
            band: HazardBand(score: score),
            verdict: verdict,
            factors: factors,
            adjustments: adjustments,
            floorRule: floorRule,
            strikeTarget: target,
            blocksExit: blocksExit
        )
    }

    static func verdict(for body: QuakeBody, outcome: EnsembleOutcome, target: StrikeTarget?, latched: Bool) -> HazardVerdict {
        if !body.isSimulated { return .builtIn }
        if body.isAnchored && body.placement != .wallMounted { return .heldByAnchors }

        let modes: [(Double, HazardVerdict, HazardVerdict)] = [
            (outcome.probabilityTopple, .topples(target), .mayTopple(target)),
            (outcome.probabilityFallOff, .fallsOff, .mayFallOff),
            (outcome.probabilityMountFailure, .comesOffWall, .mayComeOffWall),
        ]
        if let worst = modes.max(by: { $0.0 < $1.0 }), worst.0 >= 0.15 {
            return worst.0 >= 0.5 ? worst.1 : worst.2
        }
        if body.archetype.traits.holdsContents && body.placement == .wallMounted && !latched && outcome.probabilitySpill >= 0.5 { return .spillsContents }
        if outcome.probabilityWalk >= 0.5 { return .walks }
        if outcome.fraction(outcome.rocked) >= 0.5 { return .rocks }
        if outcome.fraction(outcome.slid) >= 0.5 { return .slides }
        return .staysPut
    }

    private static func secondaryDetail(_ hazard: SecondaryHazard) -> String {
        switch hazard {
        case .none: return String(localized: "Nothing else to worry about.")
        case .gas: return String(localized: "It may be connected to gas. A broken gas line can start a fire.")
        case .water: return String(localized: "It's connected to water and can flood the room.")
        case .electrical: return String(localized: "It's plugged in and can damage wiring as it falls.")
        }
    }

    static func heightText(_ meters: Double) -> String {
        Measurement(value: meters, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1))))
    }
}

private nonisolated extension Int {
    var clampedScore: Int { Swift.min(Swift.max(self, 0), 100) }
}
