//
//  RoomLayoutEstimator.swift
//  life-triangle
//
//  Builds the room's shell — floor, walls, doors, windows — from the planes
//  ARKit finds with the LiDAR scanner (each classified as wall, floor,
//  ceiling, door, or window). Patches of the same wall are merged, walls are
//  squared to the room's dominant direction (most rooms are rectangular, and
//  ARKit's plane normals wobble by a few degrees), wall ends are extended or
//  trimmed to meet at corners, and doors and windows are snapped into the
//  wall they sit in. Flights of stairs are found from their treads
//  (`StairEstimator`), and those treads are kept out of the floor estimate.
//  Pure geometry: no ARKit types, so it is unit-tested.
//

import Foundation
import simd

/// A plane ARKit has found, copied out of an `ARPlaneAnchor`.
nonisolated struct PlaneSnapshot: Codable, Sendable {
    enum Kind: String, Codable, Sendable { case wall, floor, ceiling, door, window, table, seat, other }

    var kind: Kind
    var isVertical: Bool
    /// The plane's normal in world space (an `ARPlaneAnchor`'s local +Y).
    var normal: SIMD3<Float>
    /// The plane's outline, in world space.
    var boundary: [SIMD3<Float>]

    var centroid: SIMD3<Float> { boundary.isEmpty ? .zero : boundary.reduce(.zero, +) / Float(boundary.count) }
}

/// A straight wall, as a segment on the ground plane plus its height.
nonisolated struct WallSegment: Sendable, Hashable {
    var start: SIMD2<Float>
    var end: SIMD2<Float>
    /// Horizontal unit normal (x, z), pointing into the room.
    var normal: SIMD2<Float>
    var minY: Float
    var maxY: Float
    /// Share of the wall's final area the scan actually saw.
    var coverage: Float

    var length: Float { simd_distance(start, end) }
    var direction: SIMD2<Float> { SIMD2(-normal.y, normal.x) }
    var offset: Float { simd_dot(start, normal) }
    var yaw: Float { atan2(normal.x, normal.y) }
    var center: SIMD2<Float> { (start + end) / 2 }

    var plane: WallPlane {
        WallPlane(
            point: SIMD3(center.x, (minY + maxY) / 2, center.y), normal: SIMD3(normal.x, 0, normal.y),
            halfLength: length / 2, minY: minY, maxY: maxY
        )
    }
}

/// A door or window in a wall.
nonisolated struct WallOpening: Sendable, Hashable {
    var isDoor: Bool
    var center: SIMD2<Float>
    var normal: SIMD2<Float>
    var width: Float
    var minY: Float
    var maxY: Float
}

nonisolated struct RoomLayout: Sendable {
    var floorY: Float
    var ceilingY: Float?
    var dominantYaw: Float?
    var walls: [WallSegment]
    var openings: [WallOpening]
    var floor: OrientedRect2D?
    var stairs: [StairRun] = []

    static let empty = RoomLayout(floorY: 0, ceilingY: nil, dominantYaw: nil, walls: [], openings: [], floor: nil)

    var roomFrame: RoomFrame {
        RoomFrame(floorY: floorY, ceilingY: ceilingY, dominantYaw: dominantYaw, walls: walls.map(\.plane))
    }

    var windowCount: Int { openings.filter { !$0.isDoor }.count }

    /// The layout as the app's surfaces.
    func surfaces() -> [DetectedSurface] {
        let thickness: Float = 0.12
        var result: [DetectedSurface] = walls.map { wall in
            DetectedSurface(
                kind: .wall,
                confidence: wall.coverage >= 0.6 ? .high : (wall.coverage >= 0.3 ? .medium : .low),
                footprint: OrientedRect2D(
                    centerX: wall.center.x, centerZ: wall.center.y,
                    halfWidth: wall.length / 2, halfDepth: thickness / 2,
                    yaw: wall.yaw, minY: wall.minY, maxY: wall.maxY
                )
            )
        }
        result += openings.map { opening in
            DetectedSurface(
                kind: opening.isDoor ? .door(isOpen: false) : .window,
                confidence: .medium,
                footprint: OrientedRect2D(
                    centerX: opening.center.x, centerZ: opening.center.y,
                    halfWidth: opening.width / 2, halfDepth: thickness / 2,
                    yaw: atan2(opening.normal.x, opening.normal.y), minY: opening.minY, maxY: opening.maxY
                )
            )
        }
        if let floor {
            result.append(DetectedSurface(kind: .floor, confidence: walls.count >= 3 ? .high : .medium, footprint: floor))
        }
        return result
    }
}

nonisolated enum RoomLayoutEstimator {
    /// Walls within this angle of the room's main axes are squared to them.
    static let squaringTolerance: Float = 12 * .pi / 180
    /// Wall patches closer than this to the same line are one wall.
    static let mergeOffset: Float = 0.18
    /// Wall patches with a gap smaller than this along the line are one wall.
    static let mergeGap: Float = 0.6
    /// Wall ends within this distance of a corner are extended or trimmed to meet it.
    static let cornerReach: Float = 0.8
    static let minimumWallLength: Float = 0.5
    /// Assumed room height when the ceiling wasn't seen and the walls were only seen low down.
    static let defaultRoomHeight: Float = 2.4

    /// Estimates the room shell. `viewpoints` are camera positions during the scan; they tell which
    /// side of each wall is inside the room, and where the floor is if ARKit didn't find one.
    static func estimate(planes: [PlaneSnapshot], viewpoints: [SIMD3<Float>]) -> RoomLayout {
        let inside = viewpoints.isEmpty ? nil : viewpoints.reduce(.zero, +) / Float(viewpoints.count)

        var walls = planes.filter(isWallCandidate).compactMap { wallPatch(from: $0, inside: inside) }
        let dominantYaw = dominantYaw(of: walls)
        if let dominantYaw {
            walls = walls.map { square($0, to: dominantYaw) }
        }
        walls = merge(walls)
        walls = walls.filter { $0.length >= minimumWallLength }
        walls = joinCorners(walls)

        // ARKit can classify a stair tread as floor; one below this floor mustn't become the floor.
        let flights = StairEstimator.flights(in: planes, dominantYaw: dominantYaw)
        let treads = Set(flights.flatMap(\.treadIndices))
        let floorY = floorLevel(planes: planes.indices.filter { !treads.contains($0) }.map { planes[$0] }, viewpoints: viewpoints)
        let ceilingY = ceilingLevel(planes: planes, floorY: floorY)

        let top = ceilingY ?? max(walls.map(\.maxY).max() ?? 0, floorY + defaultRoomHeight)
        walls = walls.map { wall in
            var wall = wall
            let seenArea = wall.length * max(wall.maxY - wall.minY, 0)
            wall.minY = floorY
            wall.maxY = top
            let fullArea = wall.length * (top - floorY)
            wall.coverage = fullArea > 0 ? min(1, seenArea / fullArea) : 0
            return wall
        }

        let openings = planes.compactMap { opening(from: $0, walls: walls, floorY: floorY) }
        return RoomLayout(
            floorY: floorY, ceilingY: ceilingY, dominantYaw: dominantYaw,
            walls: walls, openings: deduplicated(openings),
            floor: floorRect(walls: walls, planes: planes, floorY: floorY, yaw: dominantYaw),
            stairs: flights.map { StairEstimator.run(from: $0, floorY: floorY) }
        )
    }

    // MARK: Floor and ceiling

    static func floorLevel(planes: [PlaneSnapshot], viewpoints: [SIMD3<Float>]) -> Float {
        let floors = planes.filter { $0.kind == .floor && !$0.isVertical && area(of: $0) >= 0.3 }
        if let lowest = floors.map(\.centroid.y).min() { return lowest }
        // Without a floor plane, assume the phone was held about chest height.
        if let lowestCamera = viewpoints.map(\.y).min() { return lowestCamera - 1.35 }
        return 0
    }

    static func ceilingLevel(planes: [PlaneSnapshot], floorY: Float) -> Float? {
        let heights = planes
            .filter { $0.kind == .ceiling && !$0.isVertical && area(of: $0) >= 0.3 }
            .map(\.centroid.y)
            .filter { $0 > floorY + 1.9 }
            .sorted()
        return heights.isEmpty ? nil : heights[heights.count / 2]
    }

    // MARK: Walls

    static func isWallCandidate(_ plane: PlaneSnapshot) -> Bool {
        guard plane.isVertical, plane.boundary.count >= 3 else { return false }
        switch plane.kind {
        case .wall: return true
        // Unclassified vertical planes that are big enough are usually wall too.
        case .other: return area(of: plane) >= 0.6 && verticalSpan(of: plane) >= 1.0
        default: return false
        }
    }

    static func wallPatch(from plane: PlaneSnapshot, inside: SIMD3<Float>?) -> WallSegment? {
        var normal = SIMD2(plane.normal.x, plane.normal.z)
        guard simd_length(normal) > 0.5 else { return nil }
        normal = simd_normalize(normal)
        let centroid = plane.centroid
        if let inside, simd_dot(inside.xz - centroid.xz, normal) < 0 { normal = -normal }
        return segment(points: plane.boundary, normal: normal)
    }

    /// The segment spanned by points, on the line through their centroid with this normal.
    static func segment(points: [SIMD3<Float>], normal: SIMD2<Float>, coverage: Float = 1) -> WallSegment? {
        guard !points.isEmpty else { return nil }
        let direction = SIMD2(-normal.y, normal.x)
        let centroid = points.reduce(SIMD2<Float>.zero) { $0 + $1.xz } / Float(points.count)
        let offset = simd_dot(centroid, normal)
        let along = points.map { simd_dot($0.xz, direction) }
        guard let low = along.min(), let high = along.max(), high - low > 0.05 else { return nil }
        let heights = points.map(\.y)
        return WallSegment(
            start: direction * low + normal * offset, end: direction * high + normal * offset,
            normal: normal, minY: heights.min() ?? 0, maxY: heights.max() ?? 0, coverage: coverage
        )
    }

    /// The yaw the walls mostly follow (mod 90°), weighted by length; nil without walls.
    static func dominantYaw(of walls: [WallSegment]) -> Float? {
        guard !walls.isEmpty else { return nil }
        var sinSum: Float = 0, cosSum: Float = 0
        for wall in walls {
            let weight = wall.length * max(wall.maxY - wall.minY, 0.2)
            sinSum += weight * sin(4 * wall.yaw)
            cosSum += weight * cos(4 * wall.yaw)
        }
        guard sinSum != 0 || cosSum != 0 else { return nil }
        return atan2(sinSum, cosSum) / 4
    }

    /// Turns a wall to the nearest of the room's main axes, if it's close to one.
    static func square(_ wall: WallSegment, to dominantYaw: Float) -> WallSegment {
        let quarter = Float.pi / 2
        let steps = ((wall.yaw - dominantYaw) / quarter).rounded()
        let target = dominantYaw + steps * quarter
        let difference = atan2(sin(wall.yaw - target), cos(wall.yaw - target))
        guard abs(difference) <= squaringTolerance else { return wall }
        let normal = SIMD2(sin(target), cos(target))
        let points = [wall.start, wall.end].flatMap { [SIMD3($0.x, wall.minY, $0.y), SIMD3($0.x, wall.maxY, $0.y)] }
        return segment(points: points, normal: normal, coverage: wall.coverage) ?? wall
    }

    /// Joins patches of the same wall: facing the same way, on the same line, touching or close.
    static func merge(_ walls: [WallSegment]) -> [WallSegment] {
        var merged: [WallSegment] = []
        for wall in walls.sorted(by: { $0.length > $1.length }) {
            if let index = merged.firstIndex(where: { canMerge($0, wall) }) {
                merged[index] = combine(merged[index], wall)
            } else {
                merged.append(wall)
            }
        }
        // A merge can bring two kept walls together; repeat until nothing changes.
        return merged.count < walls.count ? merge(merged) : merged
    }

    static func canMerge(_ a: WallSegment, _ b: WallSegment) -> Bool {
        guard simd_dot(a.normal, b.normal) > cos(10 * Float.pi / 180) else { return false }
        guard abs(a.offset - simd_dot(b.center, a.normal)) < mergeOffset else { return false }
        let direction = a.direction
        let aRange = sorted(simd_dot(a.start, direction), simd_dot(a.end, direction))
        let bRange = sorted(simd_dot(b.start, direction), simd_dot(b.end, direction))
        let gap = max(aRange.lowerBound, bRange.lowerBound) - min(aRange.upperBound, bRange.upperBound)
        return gap < mergeGap
    }

    static func combine(_ a: WallSegment, _ b: WallSegment) -> WallSegment {
        let normal = simd_normalize(a.normal * a.length + b.normal * b.length)
        let points = [a.start, a.end, b.start, b.end].flatMap { [SIMD3($0.x, min(a.minY, b.minY), $0.y), SIMD3($0.x, max(a.maxY, b.maxY), $0.y)] }
        // Keep the longer patch's line: it's the better-measured one.
        let offset = (a.offset * a.length + simd_dot(b.center, normal) * b.length) / (a.length + b.length)
        guard var result = segment(points: points, normal: normal) else { return a }
        let shift = normal * (offset - result.offset)
        result.start += shift
        result.end += shift
        return result
    }

    /// Extends or trims wall ends that nearly meet so the outline closes at its corners.
    static func joinCorners(_ walls: [WallSegment]) -> [WallSegment] {
        var walls = walls
        for i in walls.indices {
            for j in walls.indices where j > i {
                guard abs(simd_dot(walls[i].normal, walls[j].normal)) < 0.5,
                      let corner = intersection(walls[i], walls[j]) else { continue }
                let endI = nearerEnd(of: walls[i], to: corner)
                let endJ = nearerEnd(of: walls[j], to: corner)
                guard endI.distance < cornerReach, endJ.distance < cornerReach else { continue }
                if endI.isStart { walls[i].start = corner } else { walls[i].end = corner }
                if endJ.isStart { walls[j].start = corner } else { walls[j].end = corner }
            }
        }
        return walls
    }

    static func intersection(_ a: WallSegment, _ b: WallSegment) -> SIMD2<Float>? {
        // Solve a.start + s·a.direction on b's line: dot(p, b.normal) = b.offset.
        let denominator = simd_dot(a.direction, b.normal)
        guard abs(denominator) > 0.1 else { return nil }
        let s = (b.offset - simd_dot(a.start, b.normal)) / denominator
        return a.start + a.direction * s
    }

    static func nearerEnd(of wall: WallSegment, to point: SIMD2<Float>) -> (isStart: Bool, distance: Float) {
        let toStart = simd_distance(wall.start, point)
        let toEnd = simd_distance(wall.end, point)
        return toStart <= toEnd ? (true, toStart) : (false, toEnd)
    }

    // MARK: Doors and windows

    static func opening(from plane: PlaneSnapshot, walls: [WallSegment], floorY: Float) -> WallOpening? {
        guard plane.isVertical, plane.kind == .door || plane.kind == .window, plane.boundary.count >= 3 else { return nil }
        let isDoor = plane.kind == .door
        let raw = SIMD2(plane.normal.x, plane.normal.z)
        guard simd_length(raw) > 0.5 else { return nil }
        let centroid = plane.centroid
        // Snap to the wall it sits in, so the 3D model can cut it out of that wall.
        let host = walls
            .filter { abs(simd_dot($0.normal, simd_normalize(raw))) > cos(25 * Float.pi / 180) }
            .filter { abs(simd_dot(centroid.xz, $0.normal) - $0.offset) < 0.35 }
            .filter { wall in
                let t = simd_dot(centroid.xz - wall.start, wall.direction)
                return t > -0.3 && t < wall.length + 0.3
            }
            .min { abs(simd_dot(centroid.xz, $0.normal) - $0.offset) < abs(simd_dot(centroid.xz, $1.normal) - $1.offset) }
        let normal = host?.normal ?? simd_normalize(raw)
        let direction = SIMD2(-normal.y, normal.x)
        let along = plane.boundary.map { simd_dot($0.xz, direction) }
        let heights = plane.boundary.map(\.y)
        guard let low = along.min(), let high = along.max(), let bottom = heights.min(), let top = heights.max() else { return nil }
        let width = high - low
        let offset = host?.offset ?? simd_dot(centroid.xz, normal)
        var minY = bottom
        if isDoor {
            guard width >= 0.5, width <= 2.4, top - floorY >= 1.5 else { return nil }
            minY = floorY
        } else {
            guard width >= 0.3, top - bottom >= 0.3 else { return nil }
        }
        let center = direction * ((low + high) / 2) + normal * offset
        return WallOpening(isDoor: isDoor, center: center, normal: normal, width: width, minY: minY, maxY: top)
    }

    /// Drops repeats of the same door or window (ARKit can report one twice).
    static func deduplicated(_ openings: [WallOpening]) -> [WallOpening] {
        var kept: [WallOpening] = []
        for opening in openings.sorted(by: { $0.width > $1.width }) {
            let repeated = kept.contains { other in
                other.isDoor == opening.isDoor && simd_distance(other.center, opening.center) < max(other.width, opening.width) / 2
            }
            if !repeated { kept.append(opening) }
        }
        return kept
    }

    // MARK: Floor outline

    static func floorRect(walls: [WallSegment], planes: [PlaneSnapshot], floorY: Float, yaw: Float?) -> OrientedRect2D? {
        var points = walls.flatMap { [$0.start, $0.end] }
        if walls.count < 3 {
            points += planes.filter { $0.kind == .floor && !$0.isVertical }.flatMap { $0.boundary.map(\.xz) }
        }
        guard points.count >= 3 else { return nil }
        let yaw = yaw ?? 0
        let (axisX, axisZ) = BoxFitter.axes(yaw: yaw)
        let a = points.map { simd_dot($0, axisX) }
        let b = points.map { simd_dot($0, axisZ) }
        guard let aMin = a.min(), let aMax = a.max(), let bMin = b.min(), let bMax = b.max(), aMax - aMin > 0.3, bMax - bMin > 0.3 else { return nil }
        let center = axisX * ((aMin + aMax) / 2) + axisZ * ((bMin + bMax) / 2)
        return OrientedRect2D(
            centerX: center.x, centerZ: center.y, halfWidth: (aMax - aMin) / 2, halfDepth: (bMax - bMin) / 2,
            yaw: yaw, minY: floorY - 0.01, maxY: floorY
        )
    }

    // MARK: Helpers

    static func area(of plane: PlaneSnapshot) -> Float {
        let points = plane.boundary
        guard points.count >= 3 else { return 0 }
        // Shoelace formula in the plane, using the plane normal.
        var cross = SIMD3<Float>.zero
        for index in points.indices {
            cross += simd_cross(points[index], points[(index + 1) % points.count])
        }
        return abs(simd_dot(cross, simd_normalize(plane.normal))) / 2
    }

    static func verticalSpan(of plane: PlaneSnapshot) -> Float {
        let heights = plane.boundary.map(\.y)
        return (heights.max() ?? 0) - (heights.min() ?? 0)
    }

    private static func sorted(_ a: Float, _ b: Float) -> ClosedRange<Float> { min(a, b)...max(a, b) }
}
