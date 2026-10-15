//
//  RoomTypes.swift
//  life-triangle
//
//  The app's own object/surface/confidence types, plus the plain value structs
//  the Safety engine consumes. Both scanners (the bundled detector and Apple's
//  RoomPlan) map into these, which insulates the rest of the app (and the
//  unit tests) from either one and keeps the engine testable without ARKit.
//

import Foundation

/// What a scanned object is. The first group mirrors `CapturedRoom.Object.Category`; the rest are
/// hazards only the bundled detector finds (RoomPlan has no category for them). Unknown/future
/// categories map to `.other`.
nonisolated enum RoomObjectCategory: String, Codable, CaseIterable, Hashable, Sendable {
    case storage
    case refrigerator
    case stove
    case bed
    case sink
    case washerDryer
    case toilet
    case bathtub
    case oven
    case dishwasher
    case table
    case sofa
    case chair
    case fireplace
    case television
    case stairs
    /// A floor or table lamp.
    case lamp
    /// A pendant light, chandelier, or ceiling fan.
    case ceilingFixture
    case mirror
    /// A framed picture, wall clock, board, or wall-mounted air conditioner.
    case wallMounted
    case piano
    case other

    var displayName: String {
        switch self {
        case .storage: return String(localized: "Storage Furniture")
        case .refrigerator: return String(localized: "Refrigerator")
        case .stove: return String(localized: "Stove")
        case .bed: return String(localized: "Bed")
        case .sink: return String(localized: "Sink")
        case .washerDryer: return String(localized: "Washer / Dryer")
        case .toilet: return String(localized: "Toilet")
        case .bathtub: return String(localized: "Bathtub")
        case .oven: return String(localized: "Oven")
        case .dishwasher: return String(localized: "Dishwasher")
        case .table: return String(localized: "Table")
        case .sofa: return String(localized: "Sofa")
        case .chair: return String(localized: "Chair")
        case .fireplace: return String(localized: "Fireplace")
        case .television: return String(localized: "Television")
        case .stairs: return String(localized: "Stairs")
        case .lamp: return String(localized: "Lamp")
        case .ceilingFixture: return String(localized: "Ceiling Light or Fan")
        case .mirror: return String(localized: "Mirror")
        case .wallMounted: return String(localized: "Wall-Mounted Item")
        case .piano: return String(localized: "Piano")
        case .other: return String(localized: "Object")
        }
    }

    var symbolName: String {
        switch self {
        case .storage: return "archivebox"
        case .refrigerator: return "refrigerator"
        case .stove, .oven: return "flame"
        case .bed: return "bed.double"
        case .sink: return "sink"
        case .washerDryer: return "washer"
        case .toilet, .bathtub: return "shower"
        case .dishwasher: return "dishwasher"
        case .table: return "table.furniture"
        case .sofa: return "sofa"
        case .chair: return "chair"
        case .fireplace: return "fireplace"
        case .television: return "tv"
        case .stairs: return "figure.stairs"
        case .lamp: return "lamp.floor"
        case .ceilingFixture: return "lamp.ceiling"
        case .mirror: return "mirror.side.left"
        case .wallMounted: return "photo.artframe"
        case .piano: return "pianokeys"
        case .other: return "cube"
        }
    }

    /// Fixed to a wall or ceiling rather than standing on the floor or furniture.
    var isWallOrCeilingMounted: Bool {
        switch self {
        case .ceilingFixture, .mirror, .wallMounted: return true
        default: return false
        }
    }

    /// Objects the Safety engine will ever consider as a cover candidate.
    var isPotentialCoverSurface: Bool {
        switch self {
        case .table: return true
        default: return false
        }
    }

    /// Objects whose own footprint must never be recommended as a protection area (spec §14, §35).
    var isNeverProtectionArea: Bool {
        switch self {
        case .stairs: return true
        default: return false
        }
    }

    /// Objects treated as tall/tip-prone by default, pending anchoring confirmation.
    var isPotentialTippingHazard: Bool {
        switch self {
        case .storage, .refrigerator, .washerDryer, .piano: return true
        default: return false
        }
    }
}

/// Mirrors `CapturedRoom.Surface.Category`. RoomPlan's `door` case carries an `isOpen` flag.
nonisolated enum RoomSurfaceKind: Codable, Hashable, Sendable {
    case wall
    case floor
    case window
    case door(isOpen: Bool)
    case opening
    case other

    var displayName: String {
        switch self {
        case .wall: return String(localized: "Wall")
        case .floor: return String(localized: "Floor")
        case .window: return String(localized: "Window")
        case .door: return String(localized: "Door")
        case .opening: return String(localized: "Opening")
        case .other: return String(localized: "Surface")
        }
    }
}

/// Mirrors `CapturedRoom.Confidence`.
nonisolated enum ScanConfidence: String, Codable, CaseIterable, Hashable, Sendable, Comparable {
    case low
    case medium
    case high

    private var rank: Int {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        }
    }

    static func < (lhs: ScanConfidence, rhs: ScanConfidence) -> Bool { lhs.rank < rhs.rank }

    var displayName: String {
        switch self {
        case .low: return String(localized: "Low")
        case .medium: return String(localized: "Medium")
        case .high: return String(localized: "High")
        }
    }
}

/// A plain, Codable, engine-facing representation of a RoomPlan (or manually corrected) object.
/// This is what `SafetyAssessmentEngine` actually consumes — never SwiftData models directly.
nonisolated struct DetectedRoomObject: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var category: RoomObjectCategory
    var confidence: ScanConfidence
    var footprint: OrientedRect2D
    var note: String
    /// RoomPlan's shape details (round table, swivel chair…), for the 3D model and the simulator's
    /// guess of what the object is. Never used by the safety engine.
    var shapeHints: ObjectShapeHints?
    /// Colors measured from the camera, for the 3D model only.
    var appearance: ObjectAppearance?

    init(id: UUID = UUID(), category: RoomObjectCategory, confidence: ScanConfidence, footprint: OrientedRect2D, note: String = "", shapeHints: ObjectShapeHints? = nil, appearance: ObjectAppearance? = nil) {
        self.id = id
        self.category = category
        self.confidence = confidence
        self.footprint = footprint
        self.note = note
        self.shapeHints = shapeHints
        self.appearance = appearance
    }
}

/// A plain, Codable, engine-facing representation of a RoomPlan wall/window/door/opening/floor.
nonisolated struct DetectedSurface: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var kind: RoomSurfaceKind
    var confidence: ScanConfidence
    var footprint: OrientedRect2D
    var interiorState: InteriorWallState
    /// The paint, door, or floor color measured from the camera, for the 3D model only.
    var color: RGBColor?

    init(id: UUID = UUID(), kind: RoomSurfaceKind, confidence: ScanConfidence, footprint: OrientedRect2D, interiorState: InteriorWallState = .unknown, color: RGBColor? = nil) {
        self.id = id
        self.kind = kind
        self.confidence = confidence
        self.footprint = footprint
        self.interiorState = interiorState
        self.color = color
    }
}
