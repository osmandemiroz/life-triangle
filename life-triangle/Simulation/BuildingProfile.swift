//
//  BuildingProfile.swift
//  life-triangle
//
//  The few facts about a building that change how its floors shake and that
//  a scan cannot see: which floor the room is on, how tall the building is,
//  what it's made of, what's underfoot, and who uses the room. Everything
//  else the simulator needs is measured or estimated from the scan.
//

import Foundation

nonisolated enum StructureType: String, Codable, CaseIterable, Hashable, Sendable {
    case reinforcedConcrete
    case masonry
    case woodFrame
    case steelFrame
    case notSure

    var displayName: String {
        switch self {
        case .reinforcedConcrete: return String(localized: "Reinforced concrete")
        case .masonry: return String(localized: "Brick or stone")
        case .woodFrame: return String(localized: "Wood frame")
        case .steelFrame: return String(localized: "Steel frame")
        case .notSure: return String(localized: "Not sure")
        }
    }

    var symbolName: String {
        switch self {
        case .reinforcedConcrete: return "building.2"
        case .masonry: return "square.stack.3d.up"
        case .woodFrame: return "house"
        case .steelFrame: return "building.columns"
        case .notSure: return "questionmark.circle"
        }
    }

    /// ASCE 7-22 Eq. 12.8-7 in SI units: approximate fundamental period `T_a = C_t · h_n^x`, with
    /// `h_n` the building height in metres.
    var periodCoefficients: (ct: Double, x: Double) {
        switch self {
        case .reinforcedConcrete: return (0.0466, 0.9)
        case .steelFrame: return (0.0724, 0.8)
        case .masonry, .woodFrame, .notSure: return (0.0488, 0.75)
        }
    }
}

nonisolated enum FloorFinish: String, Codable, CaseIterable, Hashable, Sendable {
    case carpet
    case wood
    case laminate
    case tile
    case concrete

    var displayName: String {
        switch self {
        case .carpet: return String(localized: "Carpet or rug")
        case .wood: return String(localized: "Wood or parquet")
        case .laminate: return String(localized: "Laminate or vinyl")
        case .tile: return String(localized: "Tile or stone")
        case .concrete: return String(localized: "Concrete")
        }
    }
}

/// Ground conditions, which shape the frequency content and length of the shaking. Clough–Penzien
/// filter parameters follow Der Kiureghian & Neuenhofer (1992).
nonisolated enum SoilClass: String, Codable, CaseIterable, Hashable, Sendable {
    case rock
    case stiff
    case soft

    var displayName: String {
        switch self {
        case .rock: return String(localized: "Rock or very firm ground")
        case .stiff: return String(localized: "Firm soil (most homes)")
        case .soft: return String(localized: "Soft soil or fill")
        }
    }

    var detail: String {
        switch self {
        case .rock: return String(localized: "Short, sharp shaking.")
        case .stiff: return String(localized: "The typical case. Choose this if you're not sure.")
        case .soft: return String(localized: "Slower, longer, rolling shaking — common near rivers, coasts, and reclaimed land.")
        }
    }

    /// Ground filter frequency ω_g (rad/s) and damping ζ_g.
    var groundFilter: (omega: Double, damping: Double) {
        switch self {
        case .rock: return (15.0, 0.6)
        case .stiff: return (10.0, 0.4)
        case .soft: return (5.0, 0.2)
        }
    }

    /// Soft ground shakes for longer.
    var durationFactor: Double { self == .soft ? 1.3 : 1.0 }
}

nonisolated enum RoomUse: String, Codable, CaseIterable, Hashable, Sendable {
    case bedroom
    case childRoom
    case livingRoom
    case kitchen
    case office
    case other

    var displayName: String {
        switch self {
        case .bedroom: return String(localized: "Bedroom")
        case .childRoom: return String(localized: "Child's room")
        case .livingRoom: return String(localized: "Living room")
        case .kitchen: return String(localized: "Kitchen")
        case .office: return String(localized: "Office")
        case .other: return String(localized: "Other room")
        }
    }

    var symbolName: String {
        switch self {
        case .bedroom: return "bed.double"
        case .childRoom: return "figure.and.child.holdinghands"
        case .livingRoom: return "sofa"
        case .kitchen: return "refrigerator"
        case .office: return "desktopcomputer"
        case .other: return "square.dashed"
        }
    }

    /// People sleep here, so they can't get out of the way.
    var isSleepingRoom: Bool { self == .bedroom || self == .childRoom }
}

nonisolated struct BuildingProfile: Codable, Hashable, Sendable {
    /// The floor the room is on, counted from the ground floor (0).
    var floorLevel: Int
    /// Storeys above ground, at least 1.
    var storeys: Int
    var structure: StructureType
    var floorFinish: FloorFinish
    var soil: SoilClass
    var roomUse: RoomUse

    static let `default` = BuildingProfile(floorLevel: 0, storeys: 1, structure: .notSure, floorFinish: .laminate, soil: .stiff, roomUse: .other)

    static let maximumStoreys = 60

    /// Keeps the floor inside the building after either value changes.
    func normalized() -> BuildingProfile {
        var copy = self
        copy.storeys = min(max(storeys, 1), Self.maximumStoreys)
        copy.floorLevel = min(max(floorLevel, 0), copy.storeys - 1)
        return copy
    }

    /// Height of the room's floor as a fraction of the building's height, `z/h` in ASCE 7.
    var heightRatio: Double {
        let profile = normalized()
        return Double(profile.floorLevel) / Double(profile.storeys)
    }

    var floorDescription: String {
        let profile = normalized()
        if profile.floorLevel == 0 {
            return profile.storeys == 1
                ? String(localized: "Single-storey building")
                : String(localized: "Ground floor of \(profile.storeys) storeys")
        }
        return String(localized: "Floor \(profile.floorLevel) of \(profile.storeys) storeys")
    }

    /// A best guess at the room's use from what was scanned, for the user to confirm.
    static func suggestedRoomUse(for categories: [RoomObjectCategory]) -> RoomUse {
        if categories.contains(.bed) { return .bedroom }
        if categories.contains(where: { [.stove, .oven, .refrigerator, .dishwasher].contains($0) }) { return .kitchen }
        if categories.contains(.sofa) || categories.contains(.television) { return .livingRoom }
        return .other
    }
}

/// How much harder a building's upper floors shake than the ground. ASCE 7-22 §13.3.1.1:
/// `H_f = 1 + a1·(z/h) + a2·(z/h)^10`, `a1 = min(1/T_a, 2.5)`, `a2 = max(1 − (0.4/T_a)², 0)`.
/// The design reduction factor `R_p` is deliberately never applied: it is a ductility allowance
/// for sizing hardware, not physics, and dividing by it would understate real floor motion.
nonisolated enum FloorAmplification {
    /// Assumed residential storey height, metres.
    static let storeyHeight = 3.0

    static func approximatePeriod(_ building: BuildingProfile) -> Double {
        let profile = building.normalized()
        let height = Double(profile.storeys) * storeyHeight
        let (ct, x) = profile.structure.periodCoefficients
        return ct * pow(height, x)
    }

    static func factor(for building: BuildingProfile) -> Double {
        let ratio = building.heightRatio
        guard ratio > 0 else { return 1 }
        let period = max(approximatePeriod(building), 0.05)
        let a1 = min(1 / period, 2.5)
        let a2 = max(1 - pow(0.4 / period, 2), 0)
        return 1 + a1 * ratio + a2 * pow(ratio, 10)
    }
}
