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

    /// Whether the scan captured so little that the user should be nudged to scan again.
    var suggestsRescan: Bool { self == .limited }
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

    /// JSON-encoded `BuildingProfile`: the user's answers about the building, for the earthquake
    /// simulator. Nil until they've answered.
    var buildingProfileData: Data?

    /// JSON-encoded `QuakeSummary` of the last earthquake simulation, so lists can show it.
    var quakeSummaryData: Data?

    /// A photo of the room taken from the scan's camera (JPEG, portrait), shown on room cards and
    /// beside the 3D model. Nil for rooms scanned before photos were kept, and for sample rooms.
    @Attribute(.externalStorage) var coverPhotoData: Data?
    /// JSON-encoded `CameraPose` the cover photo was taken from, so the model can be drawn from
    /// the same viewpoint.
    var coverPhotoPoseData: Data?
    /// A small, seamless floor texture (PNG) cut from the scan's camera images, for the 3D model.
    @Attribute(.externalStorage) var floorTextureData: Data?
    /// The real-world size of one tile of `floorTextureData`, m.
    var floorTextureTileSize: Double?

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

    @Relationship(deleteRule: .cascade, inverse: \FixItTask.scannedSpace)
    var fixItTasks: [FixItTask] = []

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

    /// Per-object verification answers, in the shape the Safety engine consumes.
    func verificationMap() -> VerificationMap {
        var map: VerificationMap = [:]
        for verification in verifications {
            map[verification.subjectID, default: [:]][verification.questionKind] = verification.state
        }
        return map
    }

    /// Everything the Safety engine needs about this room, as plain value types.
    func assessmentInput() -> SafetyAssessmentInput {
        SafetyAssessmentInput(
            objects: runtimeObjects(),
            surfaces: runtimeSurfaces(),
            manualHazards: manualHazards.map { ManualHazardInput(id: $0.id, kind: $0.kind, footprint: $0.footprint) },
            manualProtectionPoints: manualProtectionPoints.map { ManualProtectionPointInput(id: $0.id, footprint: $0.footprint) },
            verifications: verificationMap()
        )
    }

    /// SwiftData does not preserve to-many ordering, so zones are sorted for stable numbering on the
    /// floor plan, in lists, and in AR.
    var sortedProtectionZones: [ProtectionZone] {
        protectionZones.sorted {
            if $0.type.sortRank != $1.type.sortRank { return $0.type.sortRank < $1.type.sortRank }
            if $0.footprint.centerX != $1.footprint.centerX { return $0.footprint.centerX < $1.footprint.centerX }
            return $0.footprint.centerZ < $1.footprint.centerZ
        }
    }

    var sortedHazardZones: [HazardZone] {
        hazardZones.sorted {
            if $0.kind.displayName != $1.kind.displayName { return $0.kind.displayName < $1.kind.displayName }
            if $0.footprint.centerX != $1.footprint.centerX { return $0.footprint.centerX < $1.footprint.centerX }
            return $0.footprint.centerZ < $1.footprint.centerZ
        }
    }

    /// The most confident protection zone in this room, if any.
    var bestProtectionZone: ProtectionZone? { sortedProtectionZones.first }

    /// True when a world map was captured with the scan, so AR overlays can be aligned to the room.
    var hasARAlignment: Bool { worldMapData != nil }

    /// True for a room drawn by hand on the plan rather than scanned. Release builds create rooms
    /// only by a LiDAR scan or by drawing, so a room that isn't a LiDAR scan was drawn.
    var isDrawnByHand: Bool { !isLidarScan }

    /// The tag shown on room cards: how thorough the scan was, or that it was drawn.
    var sourceLabel: String {
        isDrawnByHand ? String(localized: "Drawn by Hand") : scanQuality.displayName
    }

    /// Verification questions the Verify screen asks about this room, per object.
    func verificationQuestions(for object: StoredObject) -> [VerificationQuestionKind] {
        switch object.category {
        case .table: return [.sturdyTable, .notGlassOrFolding]
        case .television: return [.televisionMounted]
        case let category where category.isPotentialTippingHazard: return [.furnitureAnchored]
        default: return []
        }
    }

    /// Objects the Verify screen asks about, in a stable order.
    var objectsNeedingVerification: [StoredObject] {
        objects
            .filter { !verificationQuestions(for: $0).isEmpty }
            .sorted {
                if $0.category.displayName != $1.category.displayName { return $0.category.displayName < $1.category.displayName }
                return $0.footprint.centerX < $1.footprint.centerX
            }
    }

    /// The answer recorded for one question, or nil if the user hasn't answered it yet.
    func answer(for objectID: UUID, question: VerificationQuestionKind) -> VerificationState? {
        verifications.first { $0.subjectID == objectID && $0.questionKind == question }?.state
    }

    /// How many object questions are still unanswered. Walls are optional and not counted.
    var unansweredQuestionCount: Int {
        objectsNeedingVerification.reduce(0) { total, object in
            total + verificationQuestions(for: object).filter { answer(for: object.id, question: $0) == nil }.count
        }
    }

    var totalQuestionCount: Int {
        objectsNeedingVerification.reduce(0) { $0 + verificationQuestions(for: $1).count }
    }

    /// Walls, sorted for stable numbering on the Verify screen.
    var sortedWalls: [StoredSurface] {
        surfaces
            .filter { if case .wall = $0.kind { return true } else { return false } }
            .sorted {
                if $0.footprint.centerX != $1.footprint.centerX { return $0.footprint.centerX < $1.footprint.centerX }
                return $0.footprint.centerZ < $1.footprint.centerZ
            }
    }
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

    /// JSON-encoded `RGBColor` measured from the camera; nil when it wasn't seen well enough.
    var colorData: Data?

    var color: RGBColor? {
        get { colorData.flatMap { try? JSONDecoder().decode(RGBColor.self, from: $0) } }
        set { colorData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var runtime: DetectedSurface {
        DetectedSurface(id: id, kind: kind, confidence: confidence, footprint: footprint, interiorState: interiorState, color: color)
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
    /// What the user said the object really is (e.g. a glass-door cabinet rather than a bookcase),
    /// for the earthquake simulator. Raw `ObjectArchetype`; nil to use the app's own guess.
    var archetypeOverrideRaw: String?

    var scannedSpace: ScannedSpace?

    init(id: UUID = UUID(), category: RoomObjectCategory, confidence: ScanConfidence, footprint: OrientedRect2D, note: String = "") {
        self.id = id
        self.category = category
        self.confidence = confidence
        self.footprint = footprint
        self.note = note
        self.userCorrectedCategory = false
    }

    /// JSON-encoded `ObjectShapeHints` from RoomPlan.
    var shapeHintsData: Data?
    /// JSON-encoded `ObjectAppearance` measured from the camera.
    var appearanceData: Data?

    var shapeHints: ObjectShapeHints? {
        get { shapeHintsData.flatMap { try? JSONDecoder().decode(ObjectShapeHints.self, from: $0) } }
        set { shapeHintsData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var appearance: ObjectAppearance? {
        get { appearanceData.flatMap { try? JSONDecoder().decode(ObjectAppearance.self, from: $0) } }
        set { appearanceData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var runtime: DetectedRoomObject {
        DetectedRoomObject(id: id, category: category, confidence: confidence, footprint: footprint, note: note, shapeHints: shapeHints, appearance: appearance)
    }
}
