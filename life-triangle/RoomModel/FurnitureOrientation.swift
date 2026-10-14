//
//  FurnitureOrientation.swift
//  life-triangle
//
//  RoomPlan measures each object's box but not which way it faces. These
//  heuristics pick the front the way a person would: a wardrobe's back is
//  against the wall, a bed's headboard is at the wall end, a chair faces its
//  table, a sofa faces the TV. They only affect how the 3D model is drawn.
//

import Foundation
import simd

nonisolated enum FurnitureOrientation {

    /// Furthest a face can be from a wall and still count as standing against it, m.
    static let wallContact: Float = 0.6

    struct Arrangement: Hashable, Sendable {
        var facing: ObjectFacing
        /// Which end of the model an L-shaped sofa's corner is at: −1 at its −X end, +1 at its +X end
        /// (in the model's own frame, front toward +Z).
        var cornerSide: Float
    }

    /// How every object in a room should be drawn.
    static func arrangements(objects: [DetectedRoomObject], surfaces: [DetectedSurface], archetypes: [UUID: ObjectArchetype]) -> [UUID: Arrangement] {
        let walls = surfaces.filter { if case .wall = $0.kind { return true } else { return false } }.map(\.footprint)
        let center = roomCenter(objects: objects, walls: walls)
        var result: [UUID: Arrangement] = [:]
        for object in objects {
            let archetype = archetypes[object.id] ?? .unknownObject
            let facing = facing(for: object, archetype: archetype, walls: walls, objects: objects, roomCenter: center)
            result[object.id] = Arrangement(facing: facing, cornerSide: cornerSide(for: object, facing: facing, walls: walls))
        }
        return result
    }

    static func roomCenter(objects: [DetectedRoomObject], walls: [OrientedRect2D]) -> SIMD2<Float> {
        let corners = (walls.isEmpty ? objects.map(\.footprint) : walls).flatMap(\.corners)
        guard let minX = corners.map(\.x).min(), let maxX = corners.map(\.x).max(),
              let minZ = corners.map(\.y).min(), let maxZ = corners.map(\.y).max() else { return .zero }
        return SIMD2((minX + maxX) / 2, (minZ + maxZ) / 2)
    }

    static func facing(for object: DetectedRoomObject, archetype: ObjectArchetype, walls: [OrientedRect2D], objects: [DetectedRoomObject], roomCenter: SIMD2<Float>) -> ObjectFacing {
        let footprint = object.footprint
        let center = SIMD2(footprint.centerX, footprint.centerZ)
        let longAlongX = footprint.halfWidth >= footprint.halfDepth
        let nearlySquare = min(footprint.halfWidth, footprint.halfDepth) / max(max(footprint.halfWidth, footprint.halfDepth), 0.01) > 0.85
        let shortSides: [ObjectFacing] = longAlongX ? [.positiveZ, .negativeZ] : [.positiveX, .negativeX]
        let longEnds: [ObjectFacing] = longAlongX ? [.positiveX, .negativeX] : [.positiveZ, .negativeZ]
        let all = ObjectFacing.allCases

        func toward(_ target: SIMD2<Float>, among candidates: [ObjectFacing]) -> ObjectFacing {
            let direction = target - center
            guard simd_length(direction) > 0.01 else { return candidates[0] }
            return candidates.max { simd_dot($0.direction(in: footprint), direction) < simd_dot($1.direction(in: footprint), direction) } ?? candidates[0]
        }

        /// Faces away from the nearest wall behind it, if one is close enough.
        func awayFromWall(among candidates: [ObjectFacing]) -> ObjectFacing? {
            let distances = candidates.map { ($0, wallDistance(behind: $0, of: footprint, walls: walls)) }
            guard let best = distances.min(by: { $0.1 < $1.1 }), best.1 < wallContact else { return nil }
            return best.0
        }

        switch archetype {
        case .diningTable, .coffeeTable:
            return .positiveZ
        case .bed, .crib:
            return awayFromWall(among: longEnds) ?? toward(roomCenter, among: longEnds)
        case .sofa:
            let candidates = nearlySquare ? all : shortSides
            if let facing = awayFromWall(among: candidates) { return facing }
            if let tv = objects.filter({ $0.category == .television }).min(by: { distance($0, center) < distance($1, center) }), distance(tv, center) < 7 {
                return toward(SIMD2(tv.footprint.centerX, tv.footprint.centerZ), among: candidates)
            }
            return toward(roomCenter, among: candidates)
        case .chair, .officeChair:
            let tables = objects.filter { $0.category == .table && $0.id != object.id }
            if let table = tables.min(by: { gap($0.footprint, footprint) < gap($1.footprint, footprint) }), gap(table.footprint, footprint) < 0.9 {
                return toward(SIMD2(table.footprint.centerX, table.footprint.centerZ), among: all)
            }
            return awayFromWall(among: all) ?? toward(roomCenter, among: all)
        case .builtIn where object.category == .bathtub:
            return .positiveZ
        case .builtIn where object.category == .stairs:
            return awayFromWall(among: longEnds) ?? toward(roomCenter, among: longEnds)
        default:
            let candidates = nearlySquare ? all : shortSides
            return awayFromWall(among: candidates) ?? toward(roomCenter, among: candidates)
        }
    }

    /// For an L-shaped sofa, the side whose end is closer to a wall holds the corner.
    static func cornerSide(for object: DetectedRoomObject, facing: ObjectFacing, walls: [OrientedRect2D]) -> Float {
        // The object's local direction that the model's +X end points along.
        let right: ObjectFacing
        switch facing {
        case .positiveZ: right = .positiveX
        case .negativeZ: right = .negativeX
        case .positiveX: right = .negativeZ
        case .negativeX: right = .positiveZ
        }
        let rightDistance = wallDistance(behind: right.opposite, of: object.footprint, walls: walls)
        let leftDistance = wallDistance(behind: right, of: object.footprint, walls: walls)
        return rightDistance < leftDistance ? 1 : -1
    }

    /// How far the object's face opposite `front` is from the nearest wall parallel to it, m.
    static func wallDistance(behind front: ObjectFacing, of footprint: OrientedRect2D, walls: [OrientedRect2D]) -> Float {
        let back = front.opposite
        let direction = back.direction(in: footprint)
        let faceOffset = back.halfExtent(in: footprint)
        let faceCenter = SIMD2(footprint.centerX, footprint.centerZ) + direction * faceOffset
        let alongX = back.swapsAxes
        let probe = OrientedRect2D(
            centerX: faceCenter.x, centerZ: faceCenter.y,
            halfWidth: alongX ? 0.01 : footprint.halfWidth * 0.8,
            halfDepth: alongX ? footprint.halfDepth * 0.8 : 0.01,
            yaw: footprint.yaw, minY: footprint.minY, maxY: footprint.maxY
        )
        // Only a wall running along the face counts; a side wall in a corner is not behind it.
        let parallel = walls.filter { abs(simd_dot($0.axes.x, direction)) < 0.5 }
        // And it must actually be behind the face, not in front of it.
        let behind = parallel.filter { simd_dot(SIMD2($0.centerX, $0.centerZ) - faceCenter, direction) > -0.15 }
        return behind.map { SpatialIntersectionEngine.horizontalDistance(probe, $0) }.min() ?? .infinity
    }

    private static func distance(_ object: DetectedRoomObject, _ point: SIMD2<Float>) -> Float {
        simd_distance(SIMD2(object.footprint.centerX, object.footprint.centerZ), point)
    }

    private static func gap(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Float {
        SpatialIntersectionEngine.horizontalDistance(a, b)
    }
}
