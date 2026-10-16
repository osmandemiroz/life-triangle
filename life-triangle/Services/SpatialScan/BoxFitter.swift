//
//  BoxFitter.swift
//  life-triangle
//
//  Fits each tracked object's point cloud with the app's oriented box. Boxes
//  are turned to match the walls (rooms are furnished square to their walls),
//  extents use robust percentiles so a few stray points don't inflate them,
//  floor-standing furniture reaches down to the floor, and a piece only seen
//  from the front is given its typical depth, extending away from the camera
//  but never through a wall.
//

import Foundation
import simd

nonisolated enum BoxFitter {

    static func fit(_ object: TrackedObject, room: RoomFrame) -> OrientedRect2D? {
        let points = object.points
        guard points.count >= 8, let detectionClass = object.leadingClass else { return nil }
        if object.category.isWallOrCeilingMounted, object.category != .ceilingFixture, let normal = object.wallNormal {
            return wallBox(points: points, normal: normal, detectionClass: detectionClass)
        }
        if object.category == .ceilingFixture {
            return hangingBox(points: points, room: room)
        }
        return standingBox(points: points, object: object, detectionClass: detectionClass, room: room)
    }

    /// Furniture and appliances: aligned to the walls, down to the floor, depth completed.
    static func standingBox(points: [SIMD3<Float>], object: TrackedObject, detectionClass: DetectionClass, room: RoomFrame) -> OrientedRect2D {
        let yaw = room.dominantYaw ?? principalYaw(points)
        let (axisX, axisZ) = axes(yaw: yaw)
        var a = percentileRange(points.map { simd_dot($0.xz, axisX) }, low: 0.03, high: 0.97)
        var b = percentileRange(points.map { simd_dot($0.xz, axisZ) }, low: 0.03, high: 0.97)
        let heights = percentileRange(points.map(\.y), low: 0.02, high: 0.98)

        // Seen only from the front, a piece looks as thin as its front face. Give it its typical
        // depth, extending away from where it was seen from.
        let wallMounted = object.category.isWallOrCeilingMounted
        if !wallMounted, detectionClass.typicalDepth >= 0.15, !object.cameraPositions.isEmpty {
            let camera = object.cameraPositions.reduce(.zero, +) / Float(object.cameraPositions.count)
            let center = axisX * ((a.lowerBound + a.upperBound) / 2) + axisZ * ((b.lowerBound + b.upperBound) / 2)
            let view = center - camera.xz
            let alongX = abs(simd_dot(view, axisX)) > abs(simd_dot(view, axisZ))
            let axis = alongX ? axisX : axisZ
            let direction: Float = simd_dot(view, axis) >= 0 ? 1 : -1
            var range = alongX ? a : b
            let target = detectionClass.typicalDepth * 0.75
            if range.upperBound - range.lowerBound < target {
                let needed = target - (range.upperBound - range.lowerBound)
                let farFace = direction > 0 ? range.upperBound : range.lowerBound
                let allowed = room.walls.compactMap { wall -> Float? in
                    distanceToWall(fromFace: farFace, axis: axis, sign: direction, fixedCoordinate: alongX ? b : a, fixedAxis: alongX ? axisZ : axisX, wall: wall)
                }.min().map { max(0, $0 - 0.02) } ?? needed
                let extension_ = min(needed, allowed)
                range = direction > 0 ? range.lowerBound...(range.upperBound + extension_) : (range.lowerBound - extension_)...range.upperBound
                if alongX { a = range } else { b = range }
            }
        }

        let minimumSize: Float = 0.08
        if a.upperBound - a.lowerBound < minimumSize { a = (a.lowerBound - minimumSize / 2)...(a.upperBound + minimumSize / 2) }
        if b.upperBound - b.lowerBound < minimumSize { b = (b.lowerBound - minimumSize / 2)...(b.upperBound + minimumSize / 2) }

        var minY = heights.lowerBound
        switch detectionClass.mounting {
        case .floor:
            minY = room.floorY
        case .floorOrFurniture, .ceilingOrFloor, .wall:
            if minY < room.floorY + 0.15 { minY = room.floorY }
        }
        let maxY = max(heights.upperBound, minY + 0.05)
        let center = axisX * ((a.lowerBound + a.upperBound) / 2) + axisZ * ((b.lowerBound + b.upperBound) / 2)
        return OrientedRect2D(
            centerX: center.x, centerZ: center.y,
            halfWidth: (a.upperBound - a.lowerBound) / 2, halfDepth: (b.upperBound - b.lowerBound) / 2,
            yaw: yaw, minY: minY, maxY: maxY
        )
    }

    /// Mirrors, pictures, and other flat wall items: a thin panel on the wall, facing the room.
    static func wallBox(points: [SIMD3<Float>], normal: SIMD3<Float>, detectionClass: DetectionClass) -> OrientedRect2D {
        // Local Z is the wall normal, so the panel's width runs along local X.
        let yaw = atan2(normal.x, normal.z)
        let (axisX, axisZ) = axes(yaw: yaw)
        let a = percentileRange(points.map { simd_dot($0.xz, axisX) }, low: 0.05, high: 0.95)
        let b = percentileRange(points.map { simd_dot($0.xz, axisZ) }, low: 0, high: 1)
        let heights = percentileRange(points.map(\.y), low: 0.05, high: 0.95)
        let depth = max(b.upperBound - b.lowerBound, 0.02)
        let center = axisX * ((a.lowerBound + a.upperBound) / 2) + axisZ * ((b.lowerBound + b.upperBound) / 2)
        return OrientedRect2D(
            centerX: center.x, centerZ: center.y,
            halfWidth: max(a.upperBound - a.lowerBound, 0.1) / 2, halfDepth: depth / 2,
            yaw: yaw, minY: heights.lowerBound, maxY: max(heights.upperBound, heights.lowerBound + 0.1)
        )
    }

    /// Pendant lights, chandeliers, and ceiling fans: from the fixture up to the ceiling.
    static func hangingBox(points: [SIMD3<Float>], room: RoomFrame) -> OrientedRect2D {
        let yaw = room.dominantYaw ?? 0
        let (axisX, axisZ) = axes(yaw: yaw)
        let a = percentileRange(points.map { simd_dot($0.xz, axisX) }, low: 0.03, high: 0.97)
        let b = percentileRange(points.map { simd_dot($0.xz, axisZ) }, low: 0.03, high: 0.97)
        let heights = percentileRange(points.map(\.y), low: 0.02, high: 0.98)
        let top = max(room.ceilingY ?? (heights.upperBound + 0.05), heights.lowerBound + 0.1)
        let center = axisX * ((a.lowerBound + a.upperBound) / 2) + axisZ * ((b.lowerBound + b.upperBound) / 2)
        return OrientedRect2D(
            centerX: center.x, centerZ: center.y,
            halfWidth: max(a.upperBound - a.lowerBound, 0.15) / 2, halfDepth: max(b.upperBound - b.lowerBound, 0.15) / 2,
            yaw: yaw, minY: heights.lowerBound, maxY: top
        )
    }

    // MARK: Objects found in the mesh

    /// Walls within this angle of a box face are aligned with it.
    static let wallAlignmentTolerance: Float = 10 * .pi / 180
    /// A box face this close to a wall is pressed against it (furniture stands against walls).
    static let wallSnapDistance: Float = 0.12
    /// A face this far from a wall may still reach it, if the piece looks too shallow (its back wasn't seen).
    static let wallReachDistance: Float = 0.4

    /// Fits an object found in the mesh: the tightest box around its surface, turned square to the
    /// room when it nearly is, then aligned to and clipped by the walls. `inside` is a point inside
    /// the room (where the scan was made from), so an unseen back is completed away from it.
    static func meshBox(_ object: SegmentedObject, room: RoomFrame, inside: SIMD3<Float>?) -> OrientedRect2D? {
        guard object.points.count >= 8, let detectionClass = object.detectionClass else { return nil }
        let points = object.points
        let yaw = squaredYaw(minimumAreaYaw(points.map(\.xz)), to: room.dominantYaw)
        let (axisX, axisZ) = axes(yaw: yaw)
        var a = percentileRange(points.map { simd_dot($0.xz, axisX) }, low: 0.01, high: 0.99)
        var b = percentileRange(points.map { simd_dot($0.xz, axisZ) }, low: 0.01, high: 0.99)
        let heights = percentileRange(points.map(\.y), low: 0.01, high: 0.99)

        // Each of the four faces against the walls: pressed flat, never through.
        let typical = detectionClass.typicalDepth
        for (axis, isX) in [(axisX, true), (axisZ, false)] {
            for sign: Float in [-1, 1] {
                var range = isX ? a : b
                let other = isX ? b : a
                let otherAxis = isX ? axisZ : axisX
                let face = sign > 0 ? range.upperBound : range.lowerBound
                guard let gap = wallGap(fromFace: face, axis: axis, sign: sign, across: other, acrossAxis: otherAxis, walls: room.walls) else { continue }
                let extent = range.upperBound - range.lowerBound
                var move: Float = 0
                if gap < 0 {
                    move = gap - 0.01
                } else if !detectionClass.standsAgainstWall {
                    continue
                } else if gap <= wallSnapDistance {
                    move = max(0, gap - 0.01)
                } else if extent < typical * 0.8, gap <= max(wallReachDistance, typical * 1.6) {
                    // Too shallow to be whole, and the wall is about where its back would be.
                    move = gap - 0.01
                }
                guard move != 0 else { continue }
                range = sign > 0 ? range.lowerBound...max(range.lowerBound + 0.05, range.upperBound + move)
                                 : min(range.upperBound - 0.05, range.lowerBound - move)...range.upperBound
                if isX { a = range } else { b = range }
            }
        }

        // A piece still shallower than such things ever are had its back hidden: give it a typical
        // depth, away from where it was scanned from (walls still win).
        if typical >= 0.15, let inside, detectionClass.standsAgainstWall {
            let center = axisX * ((a.lowerBound + a.upperBound) / 2) + axisZ * ((b.lowerBound + b.upperBound) / 2)
            let away = center - inside.xz
            let alongX = abs(simd_dot(away, axisX)) >= abs(simd_dot(away, axisZ))
            var range = alongX ? a : b
            if range.upperBound - range.lowerBound < typical * 0.6 {
                let axis = alongX ? axisX : axisZ
                let sign: Float = simd_dot(away, axis) >= 0 ? 1 : -1
                let needed = typical * 0.75 - (range.upperBound - range.lowerBound)
                let face = sign > 0 ? range.upperBound : range.lowerBound
                let limit = wallGap(fromFace: face, axis: axis, sign: sign, across: alongX ? b : a, acrossAxis: alongX ? axisZ : axisX, walls: room.walls).map { max(0, $0 - 0.01) } ?? needed
                let grow = min(needed, limit)
                range = sign > 0 ? range.lowerBound...(range.upperBound + grow) : (range.lowerBound - grow)...range.upperBound
                if alongX { a = range } else { b = range }
            }
        }

        var minY = heights.lowerBound
        if detectionClass.mounting == .floor || minY < room.floorY + 0.15 { minY = room.floorY }
        var maxY = heights.upperBound
        // A table's height is its top, not the books and lamps standing on it.
        if object.category == .table, object.surfaceHeights.count >= 6 {
            let surface = percentileRange(object.surfaceHeights, low: 0.5, high: 0.5).lowerBound
            maxY = min(maxY, surface + 0.02)
        }
        maxY = max(maxY, minY + 0.05)
        let center = axisX * ((a.lowerBound + a.upperBound) / 2) + axisZ * ((b.lowerBound + b.upperBound) / 2)
        return OrientedRect2D(
            centerX: center.x, centerZ: center.y,
            halfWidth: max(a.upperBound - a.lowerBound, 0.05) / 2, halfDepth: max(b.upperBound - b.lowerBound, 0.05) / 2,
            yaw: yaw, minY: minY, maxY: maxY
        )
    }

    /// How far a box face can move outward (`sign` along `axis`) before meeting a wall facing it,
    /// negative if the face is already through the wall. Nil when no wall lines up with the face.
    static func wallGap(fromFace face: Float, axis: SIMD2<Float>, sign: Float, across: ClosedRange<Float>, acrossAxis: SIMD2<Float>, walls: [WallPlane]) -> Float? {
        let outward = axis * sign
        let mid = (across.lowerBound + across.upperBound) / 2
        let facePoint = axis * face + acrossAxis * mid
        var nearest: Float?
        for wall in walls {
            let normal = wall.normal.xz
            // The wall must face back toward the box (its normal points into the room).
            guard simd_dot(outward, -normal) > cos(wallAlignmentTolerance) else { continue }
            let gap = simd_dot(wall.point.xz - facePoint, -normal)
            guard gap > -0.3, gap < 1.0 else { continue }
            let along = SIMD2<Float>(-normal.y, normal.x)
            guard abs(simd_dot(facePoint - wall.point.xz, along)) <= wall.halfLength + 0.2 else { continue }
            if nearest.map({ abs(gap) < abs($0) }) ?? true { nearest = gap }
        }
        return nearest
    }

    /// The yaw of the smallest-area rectangle around points (rotating calipers on their convex hull).
    static func minimumAreaYaw(_ points: [SIMD2<Float>]) -> Float {
        let hull = convexHull(points)
        guard hull.count >= 3 else { return 0 }
        var best: (area: Float, yaw: Float) = (.greatestFiniteMagnitude, 0)
        for index in hull.indices {
            let edge = hull[(index + 1) % hull.count] - hull[index]
            guard simd_length(edge) > 1e-4 else { continue }
            let direction = simd_normalize(edge)
            let normal = SIMD2(-direction.y, direction.x)
            var low = SIMD2<Float>(repeating: .greatestFiniteMagnitude), high = SIMD2<Float>(repeating: -.greatestFiniteMagnitude)
            for point in hull {
                let projected = SIMD2(simd_dot(point, direction), simd_dot(point, normal))
                low = simd_min(low, projected)
                high = simd_max(high, projected)
            }
            let area = (high.x - low.x) * (high.y - low.y)
            // Local X = (cos yaw, −sin yaw) runs along the edge.
            if area < best.area { best = (area, atan2(-direction.y, direction.x)) }
        }
        return best.yaw
    }

    /// The nearest of the room's axes (every quarter turn from its walls' yaw) when within the
    /// alignment tolerance; otherwise the yaw as measured.
    static func squaredYaw(_ yaw: Float, to dominantYaw: Float?) -> Float {
        guard let dominantYaw else { return yaw }
        let quarter = Float.pi / 2
        let steps = ((yaw - dominantYaw) / quarter).rounded()
        let target = dominantYaw + steps * quarter
        return abs(atan2(sin(yaw - target), cos(yaw - target))) <= 12 * .pi / 180 ? target : yaw
    }

    /// Andrew's monotone chain.
    static func convexHull(_ points: [SIMD2<Float>]) -> [SIMD2<Float>] {
        let sorted = points.sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
        guard sorted.count >= 3 else { return sorted }
        func cross(_ o: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        var lower: [SIMD2<Float>] = []
        for point in sorted {
            while lower.count >= 2, cross(lower[lower.count - 2], lower[lower.count - 1], point) <= 0 { lower.removeLast() }
            lower.append(point)
        }
        var upper: [SIMD2<Float>] = []
        for point in sorted.reversed() {
            while upper.count >= 2, cross(upper[upper.count - 2], upper[upper.count - 1], point) <= 0 { upper.removeLast() }
            upper.append(point)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }

    // MARK: Helpers

    /// `OrientedRect2D`'s local X and Z axes on the ground plane for a yaw.
    static func axes(yaw: Float) -> (x: SIMD2<Float>, z: SIMD2<Float>) {
        (SIMD2(cos(yaw), -sin(yaw)), SIMD2(sin(yaw), cos(yaw)))
    }

    /// The yaw whose local X axis follows the points' longest horizontal spread.
    static func principalYaw(_ points: [SIMD3<Float>]) -> Float {
        guard points.count > 2 else { return 0 }
        let mean = points.reduce(SIMD2<Float>.zero) { $0 + $1.xz } / Float(points.count)
        var xx: Float = 0, zz: Float = 0, xz: Float = 0
        for point in points {
            let d = point.xz - mean
            xx += d.x * d.x
            zz += d.y * d.y
            xz += d.x * d.y
        }
        let angle = 0.5 * atan2(2 * xz, xx - zz)
        // Local X = (cos yaw, −sin yaw) should equal (cos angle, sin angle).
        return -angle
    }

    static func percentileRange(_ values: [Float], low: Float, high: Float) -> ClosedRange<Float> {
        guard !values.isEmpty else { return 0...0 }
        let sorted = values.sorted()
        let last = Float(sorted.count - 1)
        let lower = sorted[Int((last * low).rounded())]
        let upper = sorted[Int((last * high).rounded())]
        return min(lower, upper)...max(lower, upper)
    }

    /// How far a box face at coordinate `face` on `axis` can move in the `sign` direction before
    /// meeting a wall that actually spans the box's position on the other axis. Nil if it never
    /// meets this wall.
    static func distanceToWall(fromFace face: Float, axis: SIMD2<Float>, sign: Float, fixedCoordinate: ClosedRange<Float>, fixedAxis: SIMD2<Float>, wall: WallPlane) -> Float? {
        let normal = wall.normal.xz
        let direction = axis * sign
        let denominator = simd_dot(direction, normal)
        guard abs(denominator) > 0.5 else { return nil }
        // The face's center point on the ground plane.
        let mid = (fixedCoordinate.lowerBound + fixedCoordinate.upperBound) / 2
        let origin = axis * face + fixedAxis * mid
        let distance = simd_dot(wall.point.xz - origin, normal) / denominator
        guard distance >= -0.05 else { return nil }
        let hit = origin + direction * distance
        let along = SIMD2<Float>(-normal.y, normal.x)
        guard abs(simd_dot(hit - wall.point.xz, along)) <= wall.halfLength + 0.3 else { return nil }
        return max(0, distance)
    }

    /// Share of the smaller box that the two boxes have in common, in 3D (sampled).
    static func overlapRatio(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Float {
        let (small, large) = a.footprintAreaSquareMeters * a.verticalExtent <= b.footprintAreaSquareMeters * b.verticalExtent ? (a, b) : (b, a)
        let vertical = max(0, min(small.maxY, large.maxY) - max(small.minY, large.minY))
        guard vertical > 0, small.verticalExtent > 0 else { return 0 }
        let (axisX, axisZ) = small.axes
        let samples = 8
        var inside = 0
        for i in 0..<samples {
            for j in 0..<samples {
                let u = (Float(i) + 0.5) / Float(samples) * 2 - 1
                let v = (Float(j) + 0.5) / Float(samples) * 2 - 1
                let point = SIMD2(small.centerX, small.centerZ) + axisX * (u * small.halfWidth) + axisZ * (v * small.halfDepth)
                if large.containsPoint(x: point.x, z: point.y) { inside += 1 }
            }
        }
        return Float(inside) / Float(samples * samples) * (vertical / small.verticalExtent)
    }
}
