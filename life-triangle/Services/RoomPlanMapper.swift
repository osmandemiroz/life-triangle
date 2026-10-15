//
//  RoomPlanMapper.swift
//  life-triangle
//
//  Converts RoomPlan's `CapturedRoom` into the app's own plain, engine-facing
//  value types. Only used when Apple RoomPlan is the selected scanner.
//

import Foundation
import RoomPlan
import simd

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
