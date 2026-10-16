//
//  ManualHazard.swift
//  life-triangle
//
//  Hazards RoomPlan cannot reliably classify on its own — mirrors, glass
//  furniture, and hanging/heavy objects — are placed manually by the user in
//  AR (spec §8, §14). Never inferred automatically. (The experimental scanner,
//  Debug builds only, detects mirrors, wall items, and ceiling fixtures as
//  room objects instead.)
//

import Foundation
import SwiftData

nonisolated enum ManualHazardKind: String, Codable, CaseIterable, Hashable, Sendable {
    case mirror
    case tallShelf
    case hangingObject
    case glassFurniture
    case heavyWallDecoration
    case other

    var displayName: String {
        switch self {
        case .mirror: return String(localized: "Mirror")
        case .tallShelf: return String(localized: "Tall Shelf")
        case .hangingObject: return String(localized: "Hanging Object")
        case .glassFurniture: return String(localized: "Glass Furniture")
        case .heavyWallDecoration: return String(localized: "Heavy Wall Decoration")
        case .other: return String(localized: "Other Hazard")
        }
    }

    var hazardKind: HazardKind {
        switch self {
        case .mirror: return .manualMirror
        case .tallShelf: return .storageShelving
        case .hangingObject: return .manualHangingObject
        case .glassFurniture: return .manualGlass
        case .heavyWallDecoration: return .manualHeavyDecor
        case .other: return .manualOther
        }
    }

    var symbolName: String {
        switch self {
        case .mirror: return "mirror.side.left"
        case .tallShelf: return "books.vertical"
        case .hangingObject: return "lamp.ceiling"
        case .glassFurniture: return "cube.transparent"
        case .heavyWallDecoration: return "photo.artframe"
        case .other: return "exclamationmark.triangle"
        }
    }
}

@Model
final class ManualHazard {
    var id: UUID
    var kind: ManualHazardKind
    var position: Vector3D
    var note: String
    var createdAt: Date

    var scannedSpace: ScannedSpace?

    init(kind: ManualHazardKind, position: Vector3D, note: String = "") {
        self.id = UUID()
        self.kind = kind
        self.position = position
        self.note = note
        self.createdAt = .now
    }

    /// A small default footprint centered on the marked point, used for hazard-zone geometry.
    var footprint: OrientedRect2D {
        OrientedRect2D(
            centerX: position.x, centerZ: position.z,
            halfWidth: 0.3, halfDepth: 0.3,
            yaw: 0,
            minY: position.y - 0.3, maxY: position.y + 0.3
        )
    }
}

/// A user-marked "this spot is a reasonable protection point" location — for cases where the
/// app's own table/interior-wall reasoning misses something the user has judged for themselves
/// (spec §12, `ProtectionZoneType.manualProtectionPoint`). Placed the same way as manual hazards.
@Model
final class ManualProtectionPoint {
    var id: UUID
    var position: Vector3D
    var note: String
    var createdAt: Date

    var scannedSpace: ScannedSpace?

    init(position: Vector3D, note: String = "") {
        self.id = UUID()
        self.position = position
        self.note = note
        self.createdAt = .now
    }

    var footprint: OrientedRect2D {
        OrientedRect2D(
            centerX: position.x, centerZ: position.z,
            halfWidth: 0.35, halfDepth: 0.35,
            yaw: 0,
            minY: position.y, maxY: position.y + 1.0
        )
    }
}
