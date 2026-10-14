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
import OSLog
import RoomPlan
import simd
import SwiftData

@MainActor
enum RoomPersistenceService {

    static func createScannedSpace(from room: CapturedRoom, name: String, isLidarScan: Bool, worldMapData: Data?, appearance: RoomAppearanceAnalyzer.Result?, context: ModelContext) -> ScannedSpace {
        var surfaces = RoomPlanMapper.mapSurfaces(room)
        var objects = RoomPlanMapper.mapObjects(room)
        if let appearance {
            for index in objects.indices { objects[index].appearance = appearance.objects[objects[index].id] }
            for index in surfaces.indices { surfaces[index].color = appearance.surfaces[surfaces[index].id] }
        }
        let space = insertScannedSpace(name: name, surfaces: surfaces, objects: objects, isLidarScan: isLidarScan, worldMapData: worldMapData, context: context)
        if let appearance {
            space.floorTextureData = appearance.floorTexture
            space.floorTextureTileSize = appearance.floorTexture == nil ? nil : Double(appearance.floorTextureTileSize)
            space.coverPhotoData = appearance.coverPhoto
            space.coverPhotoPose = appearance.coverPose
            space.thumbnailData = appearance.coverPhoto.flatMap { RoomPhoto.thumbnail(from: $0, maxPixelSize: 480) }
            save(context)
        }
        return space
    }

    /// Persists already-mapped geometry. Separated from `createScannedSpace(from:)` so rooms can be
    /// created without RoomPlan (sample data in debug builds, and tests).
    @discardableResult
    static func insertScannedSpace(name: String, surfaces: [DetectedSurface], objects: [DetectedRoomObject], isLidarScan: Bool, worldMapData: Data?, context: ModelContext) -> ScannedSpace {
        let wallCount = surfaces.filter { if case .wall = $0.kind { return true } else { return false } }.count
        let quality = scanQuality(wallCount: wallCount, surfaceCount: surfaces.count, objectCount: objects.count)

        let space = ScannedSpace(name: name, isLidarScan: isLidarScan, scanQuality: quality)
        space.worldMapData = worldMapData
        context.insert(space)

        for surface in surfaces {
            let stored = StoredSurface(kind: surface.kind, confidence: surface.confidence, footprint: surface.footprint, interiorState: surface.interiorState)
            stored.color = surface.color
            context.insert(stored)
            space.surfaces.append(stored)
        }
        for object in objects {
            let stored = StoredObject(id: object.id, category: object.category, confidence: object.confidence, footprint: object.footprint, note: object.note)
            stored.shapeHints = object.shapeHints
            stored.appearance = object.appearance
            context.insert(stored)
            space.objects.append(stored)
        }

        recomputeSafety(for: space, context: context)
        return space
    }

    /// Re-runs the safety engine and replaces this space's persisted zones. Call after any
    /// change that could affect the result: verification answers, manual hazards/points, or
    /// interior-wall confirmations. Pass `touchesUpdatedAt: false` for a plain refresh that
    /// shouldn't move the room to the top of the recent list.
    static func recomputeSafety(for space: ScannedSpace, context: ModelContext, touchesUpdatedAt: Bool = true) {
        // Detach before deleting: SwiftData doesn't update a to-many array until the next save, so
        // deleting alone would leave stale zones visible alongside the new ones.
        let staleProtection = space.protectionZones
        let staleHazards = space.hazardZones
        space.protectionZones.removeAll()
        space.hazardZones.removeAll()
        staleProtection.forEach(context.delete)
        staleHazards.forEach(context.delete)

        let result = SafetyAssessmentEngine.assess(space.assessmentInput())

        for zone in result.protectionZones {
            let persisted = ProtectionZone(type: zone.type, footprint: zone.footprint, relatedObjectID: zone.relatedObjectID, reasons: zone.reasons, warnings: zone.warnings)
            context.insert(persisted)
            space.protectionZones.append(persisted)
        }
        for hazard in result.hazardZones {
            let persisted = HazardZone(kind: hazard.kind, footprint: hazard.footprint, relatedObjectID: hazard.relatedObjectID)
            context.insert(persisted)
            space.hazardZones.append(persisted)
        }
        if touchesUpdatedAt {
            space.updatedAt = .now
        }
        save(context)
    }

    static func setVerification(objectID: UUID, question: VerificationQuestionKind, state: VerificationState, in space: ScannedSpace, context: ModelContext) {
        if let existing = space.verifications.first(where: { $0.subjectID == objectID && $0.questionKind == question }) {
            existing.state = state
            existing.updatedAt = .now
        } else {
            let verification = UserVerification(subjectID: objectID, questionKind: question, state: state)
            context.insert(verification)
            space.verifications.append(verification)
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
        context.insert(hazard)
        space.manualHazards.append(hazard)
        recomputeSafety(for: space, context: context)
    }

    /// Adds a user-marked protection point. Returns false when the engine rejected it because it
    /// sits inside a hazard area — the marker is kept, but no protection zone is shown for it.
    @discardableResult
    static func addManualProtectionPoint(position: Vector3D, note: String, to space: ScannedSpace, context: ModelContext) -> Bool {
        let point = ManualProtectionPoint(position: position, note: note)
        context.insert(point)
        space.manualProtectionPoints.append(point)
        recomputeSafety(for: space, context: context)
        return space.protectionZones.contains { $0.relatedObjectID == point.id }
    }

    static func removeManualHazard(_ hazard: ManualHazard, from space: ScannedSpace, context: ModelContext) {
        space.manualHazards.removeAll { $0.id == hazard.id }
        context.delete(hazard)
        recomputeSafety(for: space, context: context)
    }

    static func removeManualProtectionPoint(_ point: ManualProtectionPoint, from space: ScannedSpace, context: ModelContext) {
        space.manualProtectionPoints.removeAll { $0.id == point.id }
        context.delete(point)
        recomputeSafety(for: space, context: context)
    }

    static func setObjectCategory(_ category: RoomObjectCategory, for objectID: UUID, in space: ScannedSpace, context: ModelContext) {
        guard let object = space.objects.first(where: { $0.id == objectID }), object.category != category else { return }
        object.category = category
        object.userCorrectedCategory = true
        // Answers given for the old category no longer apply (e.g. "is this table sturdy?" for what
        // turned out to be a cabinet), so they are cleared rather than silently reused.
        let stale = space.verifications.filter { $0.subjectID == objectID }
        space.verifications.removeAll { $0.subjectID == objectID }
        stale.forEach(context.delete)
        recomputeSafety(for: space, context: context)
    }

    static func rename(_ space: ScannedSpace, to name: String, context: ModelContext) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        space.name = trimmed
        space.updatedAt = .now
        save(context)
    }

    static func deleteScannedSpace(_ space: ScannedSpace, context: ModelContext) {
        context.delete(space)
        save(context)
    }

    static func deleteAllScannedSpaces(context: ModelContext) {
        let spaces = (try? context.fetch(FetchDescriptor<ScannedSpace>())) ?? []
        spaces.forEach(context.delete)
        save(context)
    }

    /// Stores a refreshed world map. Only call this after the AR session has successfully
    /// relocalized against the room's existing map — a map from an unaligned session would put every
    /// overlay in the wrong place on the next visit (spec §28).
    static func saveWorldMap(_ data: Data, for space: ScannedSpace, context: ModelContext) {
        space.worldMapData = data
        save(context)
    }

    static func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            AppLog.persistence.error("Failed to save model context: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func scanQuality(wallCount: Int, surfaceCount: Int, objectCount: Int) -> ScanQuality {
        // Fewer than three walls means the room outline itself is incomplete, whatever else was found.
        guard wallCount >= 3 else { return .limited }
        switch surfaceCount + objectCount {
        case 0...5: return .limited
        case 6...9: return .fair
        case 10...16: return .good
        default: return .thorough
        }
    }
}

/// Converts RoomPlan's `CapturedRoom` into the app's own plain, engine-facing value types.
/// This is the only place in the app that reads RoomPlan's category/confidence/attribute enums directly.
enum RoomPlanMapper {

    static func mapObjects(_ room: CapturedRoom) -> [DetectedRoomObject] {
        room.objects.map { object in
            let transform = Transform3D(object.transform)
            let hints = mapShapeHints(object)
            return DetectedRoomObject(
                id: object.identifier,
                category: mapObjectCategory(object.category),
                confidence: mapConfidence(object.confidence),
                footprint: OrientedRect2D(center: transform.translation, dimensions: Dimensions3D(object.dimensions), yaw: transform.yaw),
                shapeHints: hints.isEmpty ? nil : hints
            )
        }
    }

    /// RoomPlan's attributes for an object (iOS 17+): table shape, chair type, sofa layout, storage type.
    private static func mapShapeHints(_ object: CapturedRoom.Object) -> ObjectShapeHints {
        var hints = ObjectShapeHints()
        switch object.attribute(of: TableShapeType.self) {
        case .rectangular: hints.tableShape = .rectangular
        case .circularElliptic: hints.tableShape = .round
        case .lShaped: hints.tableShape = .lShaped
        default: break
        }
        switch object.attribute(of: TableType.self) {
        case .coffee: hints.tableKind = .coffee
        case .dining: hints.tableKind = .dining
        default: break
        }
        switch object.attribute(of: ChairType.self) {
        case .dining: hints.chairKind = .dining
        case .stool: hints.chairKind = .stool
        case .swivel: hints.chairKind = .swivel
        default: break
        }
        switch object.attribute(of: ChairArmType.self) {
        case .existing: hints.chairHasArms = true
        case .missing: hints.chairHasArms = false
        default: break
        }
        switch object.attribute(of: ChairBackType.self) {
        case .existing: hints.chairHasBack = true
        case .missing: hints.chairHasBack = false
        default: break
        }
        switch object.attribute(of: ChairLegType.self) {
        case .star: hints.chairHasStarBase = true
        case .four: hints.chairHasStarBase = false
        default: break
        }
        switch object.attribute(of: SofaType.self) {
        case .rectangular: hints.sofaKind = .rectangular
        case .lShaped: hints.sofaKind = .lShaped
        case .lShapedExtension: hints.sofaKind = .lShapedExtension
        case .singleSeat: hints.sofaKind = .singleSeat
        default: break
        }
        switch object.attribute(of: StorageType.self) {
        case .cabinet: hints.storageKind = .cabinet
        case .shelf: hints.storageKind = .shelf
        default: break
        }
        return hints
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
        let floors = room.floors.map { mapFloor($0) }
        return walls + windows + doors + openings + floors
    }

    /// Floors are horizontal: their plane is the surface's local X/Y, with local Z as the normal,
    /// so they can't go through the vertical-panel mapping used for walls, windows, and doors.
    private static func mapFloor(_ surface: CapturedRoom.Surface) -> DetectedSurface {
        let transform = Transform3D(surface.transform)
        let center = transform.translation
        let localX = surface.transform.columns.0
        // Matches OrientedRect2D's convention, where the rect's local X axis is (cos yaw, -sin yaw).
        let yaw = atan2(-localX.z, localX.x)
        let footprint = OrientedRect2D(
            centerX: center.x, centerZ: center.z,
            halfWidth: surface.dimensions.x / 2, halfDepth: surface.dimensions.y / 2,
            yaw: yaw,
            minY: center.y - 0.01, maxY: center.y
        )
        return DetectedSurface(id: surface.identifier, kind: .floor, confidence: mapConfidence(surface.confidence), footprint: footprint)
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
