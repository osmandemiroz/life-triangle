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
