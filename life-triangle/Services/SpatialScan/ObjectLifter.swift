//
//  ObjectLifter.swift
//  life-triangle
//
//  Turns a 2D detection into 3D: the LiDAR depth inside the box is split into
//  depth layers, the nearest substantial layer is taken as the object (what's
//  behind it is the wall or floor), and those pixels are back-projected into
//  world points. Mirrors and pictures are measured differently: a mirror's
//  depth shows the reflected room, so their corners are cast onto the wall
//  plane behind them instead.
//

import Foundation
import simd

/// One LiDAR depth map with the camera it was taken from, copied out of an `ARFrame`.
nonisolated struct DepthFrame: Sendable {
    let width: Int
    let height: Int
    /// Depth along the viewing axis, m; NaN where unknown or low confidence. Row-major, row 0 at the top.
    let depth: [Float]
    /// Camera-to-world transform (ARKit convention: looks down −Z, +Y up in the sensor image).
    let cameraTransform: simd_float4x4
    /// Intrinsics scaled to the depth map's resolution.
    let fx: Float
    let fy: Float
    let cx: Float
    let cy: Float

    init(width: Int, height: Int, depth: [Float], cameraTransform: simd_float4x4, fx: Float, fy: Float, cx: Float, cy: Float) {
        self.width = width
        self.height = height
        self.depth = depth
        self.cameraTransform = cameraTransform
        self.fx = fx
        self.fy = fy
        self.cx = cx
        self.cy = cy
    }

    /// Scales full-resolution camera intrinsics (for an image `imageWidth` wide) to the depth map.
    init(width: Int, height: Int, depth: [Float], cameraTransform: simd_float4x4, intrinsics: simd_float3x3, imageWidth: Float, imageHeight: Float) {
        let sx = Float(width) / imageWidth
        let sy = Float(height) / imageHeight
        self.init(
            width: width, height: height, depth: depth, cameraTransform: cameraTransform,
            fx: intrinsics.columns.0.x * sx, fy: intrinsics.columns.1.y * sy,
            cx: intrinsics.columns.2.x * sx, cy: intrinsics.columns.2.y * sy
        )
    }

    var cameraPosition: SIMD3<Float> { SIMD3(cameraTransform.columns.3.x, cameraTransform.columns.3.y, cameraTransform.columns.3.z) }

    /// The direction the camera looks, in world space.
    var cameraForward: SIMD3<Float> { -SIMD3(cameraTransform.columns.2.x, cameraTransform.columns.2.y, cameraTransform.columns.2.z) }

    func depth(atX x: Int, y: Int) -> Float { depth[y * width + x] }

    /// Back-projects a depth-map pixel center at a given depth into world space.
    func worldPoint(x: Float, y: Float, depth: Float) -> SIMD3<Float> {
        let local = SIMD4((x - cx) * depth / fx, -(y - cy) * depth / fy, -depth, 1)
        let world = cameraTransform * local
        return SIMD3(world.x, world.y, world.z)
    }

    /// The world-space ray through a normalized image point (0…1, origin top-left).
    func ray(throughNormalized point: SIMD2<Float>) -> (origin: SIMD3<Float>, direction: SIMD3<Float>) {
        let target = worldPoint(x: point.x * Float(width), y: point.y * Float(height), depth: 1)
        return (cameraPosition, simd_normalize(target - cameraPosition))
    }
}

/// A vertical plane the scan has found (a wall), for placing flat wall-mounted objects.
nonisolated struct WallPlane: Sendable, Hashable {
    /// A point on the plane.
    var point: SIMD3<Float>
    /// Horizontal unit normal.
    var normal: SIMD3<Float>
    /// Along-wall extent around `point`, m, and vertical extent.
    var halfLength: Float
    var minY: Float
    var maxY: Float

    /// Where a ray meets the plane, if in front of the ray and within the wall (plus a margin).
    func intersection(origin: SIMD3<Float>, direction: SIMD3<Float>, margin: Float = 0.4) -> (point: SIMD3<Float>, distance: Float)? {
        let denominator = simd_dot(direction, normal)
        guard abs(denominator) > 0.15 else { return nil }
        let distance = simd_dot(point - origin, normal) / denominator
        guard distance > 0.2 else { return nil }
        let hit = origin + direction * distance
        let along = SIMD3<Float>(-normal.z, 0, normal.x)
        guard abs(simd_dot(hit - point, along)) <= halfLength + margin,
              hit.y >= minY - margin, hit.y <= maxY + margin else { return nil }
        return (hit, distance)
    }

    /// The infinite plane's intersection, without the extent check.
    func unboundedIntersection(origin: SIMD3<Float>, direction: SIMD3<Float>) -> SIMD3<Float>? {
        let denominator = simd_dot(direction, normal)
        guard abs(denominator) > 0.05 else { return nil }
        let distance = simd_dot(point - origin, normal) / denominator
        return distance > 0 ? origin + direction * distance : nil
    }
}

/// A detection placed in the world: the points on the object seen in one frame.
nonisolated struct LiftedObservation: Sendable {
    let detectionClass: DetectionClass
    let score: Float
    var points: [SIMD3<Float>]
    let cameraPosition: SIMD3<Float>
    /// For wall-mounted objects: the wall's normal (pointing into the room).
    var wallNormal: SIMD3<Float>?

    var centroid: SIMD3<Float> {
        points.isEmpty ? .zero : points.reduce(.zero, +) / Float(points.count)
    }
}

nonisolated enum ObjectLifter {
    /// Samples taken per detection, so a big box doesn't cost more than a small one.
    static let targetSamples = 900
    /// Two depths farther apart than this (plus a share of the distance) are different layers.
    static let layerGap: Float = 0.12
    /// The nearest layer must hold at least this share of the box's depth samples to count as the
    /// object rather than something small in front of it.
    static let minimumLayerShare: Float = 0.08

    /// Places one detection in the world, or nil when the depth doesn't support it.
    static func lift(_ detection: ImageDetection, in frame: DepthFrame, walls: [WallPlane], floorY: Float?) -> LiftedObservation? {
        guard let detectionClass = detection.detectionClass else { return nil }
        let points: [SIMD3<Float>]
        var wallNormal: SIMD3<Float>?
        if detectionClass.mounting == .wall {
            if let placed = liftOntoWall(detection, detectionClass: detectionClass, frame: frame, walls: walls) {
                points = placed.points
                wallNormal = placed.normal
            } else if detectionClass.category != .mirror, let layered = liftFromDepth(detection, frame: frame, floorY: floorY) {
                points = layered
            } else {
                return nil
            }
        } else {
            guard let layered = liftFromDepth(detection, frame: frame, floorY: floorY) else { return nil }
            points = layered
        }
        guard points.count >= 6 else { return nil }
        return LiftedObservation(detectionClass: detectionClass, score: detection.score, points: points, cameraPosition: frame.cameraPosition, wallNormal: wallNormal)
    }

    /// The depth range of the object a box shows: the nearest substantial depth layer in the box's
    /// inner part (where background shows least), ignoring the floor when its height is known.
    static func depthLayer(_ detection: ImageDetection, frame: DepthFrame, floorY: Float?, minimumShare: Float = minimumLayerShare) -> ClosedRange<Float>? {
        let box = pixelBox(detection, frame: frame)
        guard box.maxX > box.minX, box.maxY > box.minY else { return nil }
        let insetX = Int(Float(box.maxX - box.minX) * 0.15)
        let insetY = Int(Float(box.maxY - box.minY) * 0.15)
        let inner = (minX: box.minX + insetX, minY: box.minY + insetY, maxX: box.maxX - insetX, maxY: box.maxY - insetY)
        var depths: [Float] = []
        forEachSample(in: inner, target: targetSamples) { x, y in
            let d = frame.depth(atX: x, y: y)
            guard d.isFinite, d > 0.15, d < 8 else { return }
            if let floorY, frame.worldPoint(x: Float(x) + 0.5, y: Float(y) + 0.5, depth: d).y < floorY + 0.03 { return }
            depths.append(d)
        }
        guard depths.count >= 12 else { return nil }
        return nearestLayer(depths, minimumShare: minimumShare)
    }

    /// The nearest substantial depth layer inside the box, as world points.
    static func liftFromDepth(_ detection: ImageDetection, frame: DepthFrame, floorY: Float?) -> [SIMD3<Float>]? {
        let box = pixelBox(detection, frame: frame)
        guard box.maxX > box.minX, box.maxY > box.minY else { return nil }

        // Pass 1: find the object's depth layer.
        guard let layer = depthLayer(detection, frame: frame, floorY: floorY) else { return nil }

        // Pass 2: everything in the whole box at that layer's depth.
        let low = layer.lowerBound - 0.04
        let high = layer.upperBound + 0.04
        var points: [SIMD3<Float>] = []
        forEachSample(in: box, target: targetSamples) { x, y in
            let d = frame.depth(atX: x, y: y)
            guard d.isFinite, d >= low, d <= high else { return }
            let point = frame.worldPoint(x: Float(x) + 0.5, y: Float(y) + 0.5, depth: d)
            // The floor seen under or around furniture isn't part of it.
            if let floorY, point.y < floorY + 0.03 { return }
            points.append(point)
        }
        return points
    }

    /// The depth range of the nearest layer holding a meaningful share of the samples.
    static func nearestLayer(_ depths: [Float], minimumShare: Float = minimumLayerShare) -> ClosedRange<Float>? {
        let sorted = depths.sorted()
        guard let first = sorted.first else { return nil }
        var layers: [ClosedRange<Float>] = []
        var counts: [Int] = []
        var start = first
        var previous = first
        var count = 0
        for d in sorted {
            if d - previous > layerGap + previous * 0.04 {
                layers.append(start...previous)
                counts.append(count)
                start = d
                count = 0
            }
            previous = d
            count += 1
        }
        layers.append(start...previous)
        counts.append(count)
        let minimum = max(4, Int(Float(sorted.count) * minimumShare))
        for (layer, count) in zip(layers, counts) where count >= minimum {
            return layer
        }
        return nil
    }

    /// Casts the box's corners onto the wall behind its center, for flat wall-mounted objects.
    static func liftOntoWall(_ detection: ImageDetection, detectionClass: DetectionClass, frame: DepthFrame, walls: [WallPlane]) -> (points: [SIMD3<Float>], normal: SIMD3<Float>)? {
        let center = frame.ray(throughNormalized: SIMD2(detection.centerX, detection.centerY))
        let hits = walls.compactMap { wall in wall.intersection(origin: center.origin, direction: center.direction).map { (wall, $0) } }
        guard let (wall, hit) = hits.min(by: { $0.1.distance < $1.1.distance }) else { return nil }
        // If the depth sensor sees something clearly in front of that wall at the center (and this
        // isn't a mirror, whose depth is a reflection), the wall is hidden: don't trust the hit.
        if detectionClass.category != .mirror {
            let px = min(max(Int(detection.centerX * Float(frame.width)), 0), frame.width - 1)
            let py = min(max(Int(detection.centerY * Float(frame.height)), 0), frame.height - 1)
            let measured = frame.depth(atX: px, y: py)
            let forward = simd_dot(hit.point - frame.cameraPosition, frame.cameraForward)
            if measured.isFinite, measured < forward - 0.5 { return nil }
        }
        let corners: [SIMD2<Float>] = [
            SIMD2(detection.minX, detection.minY), SIMD2(detection.maxX, detection.minY),
            SIMD2(detection.maxX, detection.maxY), SIMD2(detection.minX, detection.maxY),
        ]
        var points: [SIMD3<Float>] = [hit.point]
        for corner in corners {
            let ray = frame.ray(throughNormalized: corner)
            guard let point = wall.unboundedIntersection(origin: ray.origin, direction: ray.direction) else { return nil }
            points.append(point)
        }
        // Face the room: the normal points toward the camera.
        var normal = wall.normal
        if simd_dot(frame.cameraPosition - wall.point, normal) < 0 { normal = -normal }
        // The object's front sits off the wall by its thickness.
        let front = points.map { $0 + normal * detectionClass.typicalDepth }
        return (points + front, normal)
    }

    private static func pixelBox(_ detection: ImageDetection, frame: DepthFrame) -> (minX: Int, minY: Int, maxX: Int, maxY: Int) {
        (
            max(0, Int(detection.minX * Float(frame.width))),
            max(0, Int(detection.minY * Float(frame.height))),
            min(frame.width, Int((detection.maxX * Float(frame.width)).rounded(.up))),
            min(frame.height, Int((detection.maxY * Float(frame.height)).rounded(.up)))
        )
    }

    /// Visits a grid of about `target` pixels spread over the box.
    private static func forEachSample(in box: (minX: Int, minY: Int, maxX: Int, maxY: Int), target: Int, _ body: (Int, Int) -> Void) {
        let width = box.maxX - box.minX
        let height = box.maxY - box.minY
        guard width > 0, height > 0 else { return }
        let step = max(1, Int((Float(width * height) / Float(target)).squareRoot().rounded()))
        var y = box.minY
        while y < box.maxY {
            var x = box.minX
            while x < box.maxX {
                body(x, y)
                x += step
            }
            y += step
        }
    }
}
