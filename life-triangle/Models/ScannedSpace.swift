//
//  ScannedSpace.swift
//  life-triangle
//
//  SwiftData persistence for a scanned room: its surfaces, objects, and the
//  most recently computed safety model. Everything lives on-device only.
//

import Foundation
import SwiftData

/// A qualitative, non-precise indicator of scan thoroughness (spec §17: never show a fake percentage).
nonisolated enum ScanQuality: String, Codable, CaseIterable, Hashable, Sendable {
    case limited
    case fair
    case good
    case thorough

    var displayName: String {
        switch self {
        case .limited: return String(localized: "Limited Coverage")
        case .fair: return String(localized: "Fair Coverage")
        case .good: return String(localized: "Good Coverage")
        case .thorough: return String(localized: "Thorough Coverage")
        }
    }
}

/// A scanned room and everything derived from it.
@Model
final class ScannedSpace {
    var id: UUID
    var name: String
    var createdAt: Date
    var updatedAt: Date
    var thumbnailData: Data?
    var scanQuality: ScanQuality
    var isLidarScan: Bool

    /// Archived `ARWorldMap` data (`NSKeyedArchiver`), used to relocalize this room's AR safety map later.
    /// Nil until a successful AR safety-map session has captured and saved one.
    var worldMapData: Data?

    @Relationship(deleteRule: .cascade, inverse: \StoredSurface.scannedSpace)
    var surfaces: [StoredSurface] = []

    @Relationship(deleteRule: .cascade, inverse: \StoredObject.scannedSpace)
    var objects: [StoredObject] = []

    @Relationship(deleteRule: .cascade, inverse: \ManualHazard.scannedSpace)
    var manualHazards: [ManualHazard] = []

    @Relationship(deleteRule: .cascade, inverse: \ManualProtectionPoint.scannedSpace)
    var manualProtectionPoints: [ManualProtectionPoint] = []

    @Relationship(deleteRule: .cascade, inverse: \UserVerification.scannedSpace)
    var verifications: [UserVerification] = []

    @Relationship(deleteRule: .cascade, inverse: \ProtectionZone.scannedSpace)
    var protectionZones: [ProtectionZone] = []

    @Relationship(deleteRule: .cascade, inverse: \HazardZone.scannedSpace)
    var hazardZones: [HazardZone] = []

    init(name: String, isLidarScan: Bool, scanQuality: ScanQuality) {
        self.id = UUID()
        self.name = name
        self.createdAt = .now
        self.updatedAt = .now
        self.isLidarScan = isLidarScan
        self.scanQuality = scanQuality
    }

    /// Converts persisted objects/surfaces back into the plain value types the Safety engine consumes.
    func runtimeObjects() -> [DetectedRoomObject] { objects.map { $0.runtime } }
    func runtimeSurfaces() -> [DetectedSurface] { surfaces.map { $0.runtime } }
}

/// A persisted wall, window, door, opening, or floor.
@Model
final class StoredSurface {
    var id: UUID
    var kindRaw: Data // Codable-encoded RoomSurfaceKind (has an associated value, so it isn't a raw enum)
    var confidence: ScanConfidence
    var footprint: OrientedRect2D
    var interiorState: InteriorWallState

    var scannedSpace: ScannedSpace?

    init(kind: RoomSurfaceKind, confidence: ScanConfidence, footprint: OrientedRect2D, interiorState: InteriorWallState = .unknown) {
        self.id = UUID()
        self.kindRaw = (try? JSONEncoder().encode(kind)) ?? Data()
        self.confidence = confidence
        self.footprint = footprint
        self.interiorState = interiorState
    }

    var kind: RoomSurfaceKind {
        (try? JSONDecoder().decode(RoomSurfaceKind.self, from: kindRaw)) ?? .other
    }

    var runtime: DetectedSurface {
        DetectedSurface(id: id, kind: kind, confidence: confidence, footprint: footprint, interiorState: interiorState)
    }
}

/// A persisted RoomPlan (or manually corrected) object.
@Model
final class StoredObject {
    var id: UUID
    var category: RoomObjectCategory
    var confidence: ScanConfidence
    var footprint: OrientedRect2D
    var note: String
    var userCorrectedCategory: Bool

    var scannedSpace: ScannedSpace?

    init(id: UUID = UUID(), category: RoomObjectCategory, confidence: ScanConfidence, footprint: OrientedRect2D, note: String = "") {
        self.id = id
        self.category = category
        self.confidence = confidence
        self.footprint = footprint
        self.note = note
        self.userCorrectedCategory = false
    }

    var runtime: DetectedRoomObject {
        DetectedRoomObject(id: id, category: category, confidence: confidence, footprint: footprint, note: note)
    }
}
