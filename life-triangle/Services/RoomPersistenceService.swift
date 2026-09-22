//
//  RoomPersistenceService.swift
//  life-triangle
//
//  The boundary between RoomPlan's `CapturedRoom` and the app's own SwiftData
//  models, and the single place that re-runs `SafetyAssessmentEngine`. Safety
//  is recomputed only on scan completion, verification changes, manual hazard
//  changes, or geometry changes — never every AR frame (spec §37).
//

import Foundation
import RoomPlan
import SwiftData

@MainActor
enum RoomPersistenceService {

    static func createScannedSpace(from room: CapturedRoom, name: String, isLidarScan: Bool, thumbnail: Data?, context: ModelContext) -> ScannedSpace {
        let surfaces = RoomPlanMapper.mapSurfaces(room)
        let objects = RoomPlanMapper.mapObjects(room)
        let quality = scanQuality(surfaceCount: surfaces.count, objectCount: objects.count)

        let space = ScannedSpace(name: name, isLidarScan: isLidarScan, scanQuality: quality)
        space.thumbnailData = thumbnail
        context.insert(space)

        for surface in surfaces {
            let stored = StoredSurface(kind: surface.kind, confidence: surface.confidence, footprint: surface.footprint, interiorState: surface.interiorState)
            stored.scannedSpace = space
            context.insert(stored)
        }
        for object in objects {
            let stored = StoredObject(id: object.id, category: object.category, confidence: object.confidence, footprint: object.footprint, note: object.note)
            stored.scannedSpace = space
            context.insert(stored)
        }

        recomputeSafety(for: space, context: context)
        return space
    }

    /// Re-runs the safety engine and replaces this space's persisted zones. Call after any
    /// change that could affect the result: verification answers, manual hazards/points, or
    /// interior-wall confirmations.
    static func recomputeSafety(for space: ScannedSpace, context: ModelContext) {
        for zone in space.protectionZones { context.delete(zone) }
        for zone in space.hazardZones { context.delete(zone) }

        var verificationMap: VerificationMap = [:]
        for verification in space.verifications {
            verificationMap[verification.objectID, default: [:]][verification.questionKind] = verification.state
        }

        let manualHazards = space.manualHazards.map { ManualHazardInput(id: $0.id, kind: $0.kind, footprint: $0.footprint) }
        let manualPoints = space.manualProtectionPoints.map { ManualProtectionPointInput(id: $0.id, footprint: $0.footprint) }

        let input = SafetyAssessmentInput(
            objects: space.runtimeObjects(),
            surfaces: space.runtimeSurfaces(),
            manualHazards: manualHazards,
            manualProtectionPoints: manualPoints,
            verifications: verificationMap
        )
        let result = SafetyAssessmentEngine.assess(input)

        for zone in result.protectionZones {
            let persisted = ProtectionZone(type: zone.type, footprint: zone.footprint, relatedObjectID: zone.relatedObjectID, reasons: zone.reasons, warnings: zone.warnings)
            persisted.scannedSpace = space
            context.insert(persisted)
        }
        for hazard in result.hazardZones {
            let persisted = HazardZone(kind: hazard.kind, footprint: hazard.footprint, relatedObjectID: hazard.relatedObjectID)
            persisted.scannedSpace = space
            context.insert(persisted)
        }
        space.updatedAt = .now
    }

    static func setVerification(objectID: UUID, question: VerificationQuestionKind, state: VerificationState, in space: ScannedSpace, context: ModelContext) {
        if let existing = space.verifications.first(where: { $0.objectID == objectID && $0.questionKind == question }) {
            existing.state = state
            existing.updatedAt = .now
        } else {
            let verification = UserVerification(objectID: objectID, questionKind: question, state: state)
            verification.scannedSpace = space
            context.insert(verification)
        }
        recomputeSafety(for: space, context: context)
    }

    static func setInteriorWallState(surfaceID: UUID, state: InteriorWallState, in space: ScannedSpace, context: ModelContext) {
        guard let surface = space.surfaces.first(where: { $0.id == surfaceID }) else { return }
        surface.interiorState = state
        recomputeSafety(for: space, context: context)
    }

    static func addManualHazard(kind: ManualHazardKind, position: Vector3D, note: String, to space: ScannedSpace, context: ModelContext) {
        let hazard = ManualHazard(kind: kind, position: position, note: note)
        hazard.scannedSpace = space
        context.insert(hazard)
        recomputeSafety(for: space, context: context)
    }

    static func addManualProtectionPoint(position: Vector3D, note: String, to space: ScannedSpace, context: ModelContext) {
        let point = ManualProtectionPoint(position: position, note: note)
        point.scannedSpace = space
        context.insert(point)
        recomputeSafety(for: space, context: context)
    }

    static func setObjectCategory(_ category: RoomObjectCategory, for objectID: UUID, in space: ScannedSpace, context: ModelContext) {
        guard let object = space.objects.first(where: { $0.id == objectID }) else { return }
        object.category = category
        object.userCorrectedCategory = true
        recomputeSafety(for: space, context: context)
    }

    static func deleteScannedSpace(_ space: ScannedSpace, context: ModelContext) {
        context.delete(space)
    }

    static func saveWorldMap(_ data: Data, for space: ScannedSpace) {
        space.worldMapData = data
        space.updatedAt = .now
    }

    private static func scanQuality(surfaceCount: Int, objectCount: Int) -> ScanQuality {
        switch surfaceCount + objectCount {
        case 0...3: return .limited
        case 4...8: return .fair
        case 9...16: return .good
        default: return .thorough
        }
    }
}

/// Converts RoomPlan's `CapturedRoom` into the app's own plain, engine-facing value types.
/// This is the only place in the app that reads RoomPlan's category/confidence enums directly.
private enum RoomPlanMapper {

    static func mapObjects(_ room: CapturedRoom) -> [DetectedRoomObject] {
        room.objects.map { object in
            let transform = Transform3D(object.transform)
            return DetectedRoomObject(
                id: object.identifier,
                category: mapObjectCategory(object.category),
                confidence: mapConfidence(object.confidence),
                footprint: OrientedRect2D(center: transform.translation, dimensions: Dimensions3D(object.dimensions), yaw: transform.yaw)
            )
        }
    }

    static func mapSurfaces(_ room: CapturedRoom) -> [DetectedSurface] {
        let walls = room.walls.map { mapSurface($0, kind: .wall) }
        let windows = room.windows.map { mapSurface($0, kind: .window) }
        let doors = room.doors.map { surface -> DetectedSurface in
            var isOpen = false
            if case .door(let open) = surface.category { isOpen = open }
            return mapSurface(surface, kind: .door(isOpen: isOpen))
        }
        let openings = room.openings.map { mapSurface($0, kind: .opening) }
        let floors = room.floors.map { mapSurface($0, kind: .floor) }
        return walls + windows + doors + openings + floors
    }

    private static func mapSurface(_ surface: CapturedRoom.Surface, kind: RoomSurfaceKind) -> DetectedSurface {
        // A wall/window/door panel is thin along its own normal; give it a small nominal
        // thickness so it participates in footprint intersection like any other volume.
        let thickness: Float = 0.12
        let transform = Transform3D(surface.transform)
        let center = transform.translation
        let footprint = OrientedRect2D(
            centerX: center.x, centerZ: center.z,
            halfWidth: surface.dimensions.x / 2, halfDepth: thickness / 2,
            yaw: transform.yaw,
            minY: center.y - surface.dimensions.y / 2, maxY: center.y + surface.dimensions.y / 2
        )
        return DetectedSurface(id: surface.identifier, kind: kind, confidence: mapConfidence(surface.confidence), footprint: footprint)
    }

    private static func mapObjectCategory(_ category: CapturedRoom.Object.Category) -> RoomObjectCategory {
        switch category {
        case .storage: return .storage
        case .refrigerator: return .refrigerator
        case .stove: return .stove
        case .bed: return .bed
        case .sink: return .sink
        case .washerDryer: return .washerDryer
        case .toilet: return .toilet
        case .bathtub: return .bathtub
        case .oven: return .oven
        case .dishwasher: return .dishwasher
        case .table: return .table
        case .sofa: return .sofa
        case .chair: return .chair
        case .fireplace: return .fireplace
        case .television: return .television
        case .stairs: return .stairs
        @unknown default: return .other
        }
    }

    private static func mapConfidence(_ confidence: CapturedRoom.Confidence) -> ScanConfidence {
        switch confidence {
        case .high: return .high
        case .medium: return .medium
        case .low: return .low
        @unknown default: return .low
        }
    }
}
