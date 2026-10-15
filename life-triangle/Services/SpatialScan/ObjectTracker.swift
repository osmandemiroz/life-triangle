//
//  ObjectTracker.swift
//  life-triangle
//
//  Fuses per-frame detections into objects. Each observation is matched to the
//  object it overlaps in 3D (same category), and its points are added to that
//  object's voxel cloud, so walking around a sofa gradually reveals its full
//  depth. Only objects seen in several frames are reported, which filters out
//  one-off misdetections. At the end, each cloud is fitted with a box aligned
//  to the room's walls and turned into the app's `DetectedRoomObject`.
//

import Foundation
import simd

/// Room context the box fitting uses.
nonisolated struct RoomFrame: Sendable {
    var floorY: Float
    var ceilingY: Float?
    /// The walls' dominant direction (yaw of a wall normal), so furniture boxes line up with them.
    var dominantYaw: Float?
    var walls: [WallPlane]

    static let unknown = RoomFrame(floorY: 0, ceilingY: nil, dominantYaw: nil, walls: [])
}

nonisolated struct TrackedObject: Identifiable, Sendable {
    let id: UUID
    var category: RoomObjectCategory
    /// Summed scores per detector class, so the most-voted class supplies the shape hints.
    var classVotes: [Int: Float]
    var hits: Int
    var scoreSum: Float
    /// Voxel key → point (one per 4 cm cell).
    var voxels: [SIMD3<Int32>: SIMD3<Float>]
    var cameraPositions: [SIMD3<Float>]
    var wallNormal: SIMD3<Float>?
    var lastSeen: Int
    /// Bounds of every point added, kept up to date for cheap matching.
    var bounds: Bounds

    var meanScore: Float { hits > 0 ? scoreSum / Float(hits) : 0 }
    var points: [SIMD3<Float>] { Array(voxels.values) }

    var leadingClass: DetectionClass? {
        classVotes.max { $0.value < $1.value }.flatMap { DetectionTaxonomy.classes[$0.key] }
    }

    /// Seen often and confidently enough to report.
    var isConfirmed: Bool { hits >= ObjectTracker.minimumHits && meanScore >= 0.5 }
}

nonisolated struct ObjectTracker: Sendable {
    static let voxelSize: Float = 0.04
    static let maximumVoxels = 4000
    static let minimumHits = 2

    private(set) var objects: [TrackedObject] = []
    private var frameIndex = 0

    var confirmedCount: Int { objects.filter(\.isConfirmed).count }

    /// Adds one frame's observations.
    mutating func integrate(_ observations: [LiftedObservation], room: RoomFrame) {
        frameIndex += 1
        for observation in observations {
            guard let category = Self.category(of: observation, room: room) else { continue }
            let bounds = Bounds(observation.points)
            if let index = bestMatch(for: observation, category: category, bounds: bounds) {
                merge(observation, into: index)
            } else {
                var object = TrackedObject(
                    id: UUID(), category: category, classVotes: [:], hits: 0, scoreSum: 0, voxels: [:],
                    cameraPositions: [], wallNormal: observation.wallNormal, lastSeen: frameIndex, bounds: bounds
                )
                Self.add(observation, to: &object, frameIndex: frameIndex)
                objects.append(object)
            }
        }
    }

    /// The category once the object's height is known (a high "lamp" is a ceiling light).
    static func category(of observation: LiftedObservation, room: RoomFrame) -> RoomObjectCategory? {
        let bounds = Bounds(observation.points)
        let width = max(bounds.max.x - bounds.min.x, bounds.max.z - bounds.min.z)
        return DetectionTaxonomy.resolvedCategory(
            for: observation.detectionClass,
            bottomAboveFloor: bounds.min.y - room.floorY,
            topBelowCeiling: room.ceilingY.map { $0 - bounds.max.y },
            width: width
        )
    }

    private func bestMatch(for observation: LiftedObservation, category: RoomObjectCategory, bounds: Bounds) -> Int? {
        var best: (index: Int, score: Float)?
        for (index, object) in objects.enumerated() where object.category == category {
            let other = object.bounds
            var score: Float
            if let normal = observation.wallNormal, let objectNormal = object.wallNormal {
                // Flat wall items: same wall, and overlapping on it.
                guard simd_dot(normal, objectNormal) > 0.85 else { continue }
                score = bounds.overlapRatio(other, padding: 0.05)
            } else {
                score = bounds.overlapRatio(other, padding: 0.1)
                // Thin or partly seen objects may not overlap yet; accept close centers too.
                let reach = max(0.35, min(bounds.horizontalSize, other.horizontalSize) * 0.5)
                if score < 0.05, simd_distance(bounds.center.xz, other.center.xz) < reach, bounds.verticalOverlap(other) > 0 {
                    score = 0.05
                }
            }
            if score >= 0.05, score > (best?.score ?? 0) { best = (index, score) }
        }
        return best?.index
    }

    private mutating func merge(_ observation: LiftedObservation, into index: Int) {
        Self.add(observation, to: &objects[index], frameIndex: frameIndex)
    }

    private static func add(_ observation: LiftedObservation, to object: inout TrackedObject, frameIndex: Int) {
        object.hits += 1
        object.scoreSum += observation.score
        object.classVotes[observation.detectionClass.id, default: 0] += observation.score
        object.lastSeen = frameIndex
        if object.cameraPositions.count < 64 { object.cameraPositions.append(observation.cameraPosition) }
        if let normal = observation.wallNormal {
            let summed = (object.wallNormal ?? .zero) + normal
            object.wallNormal = simd_length(summed) > 0 ? simd_normalize(summed) : normal
        }
        for point in observation.points where object.voxels.count < maximumVoxels {
            object.voxels[voxelKey(point)] = point
        }
        object.bounds = object.bounds.union(Bounds(observation.points))
    }

    static func voxelKey(_ point: SIMD3<Float>) -> SIMD3<Int32> {
        SIMD3(Int32((point.x / voxelSize).rounded(.down)), Int32((point.y / voxelSize).rounded(.down)), Int32((point.z / voxelSize).rounded(.down)))
    }

    // MARK: Results

    /// The confirmed objects as the app's room objects, with overlapping duplicates merged.
    func roomObjects(room: RoomFrame) -> [DetectedRoomObject] {
        let fitted = objects.filter(\.isConfirmed).compactMap { object -> (TrackedObject, OrientedRect2D)? in
            guard let box = BoxFitter.fit(object, room: room) else { return nil }
            return (object, box)
        }
        return Self.resolveOverlaps(fitted).map { object, box in
            DetectedRoomObject(
                id: object.id,
                category: object.category,
                confidence: Self.confidence(of: object),
                footprint: box,
                shapeHints: object.leadingClass?.hints
            )
        }
    }

    static func confidence(of object: TrackedObject) -> ScanConfidence {
        if object.hits >= 6 && object.meanScore >= 0.7 { return .high }
        if object.hits >= 3 && object.meanScore >= 0.55 { return .medium }
        return .low
    }

    /// Categories the detector confuses for one another on the same physical object.
    static let confusable: [Set<RoomObjectCategory>] = [
        [.chair, .sofa], [.storage, .refrigerator], [.storage, .washerDryer], [.storage, .dishwasher],
        [.stove, .oven], [.table, .storage], [.bed, .sofa], [.lamp, .ceilingFixture], [.mirror, .wallMounted],
    ]

    /// Merges same-category boxes that turned out to be one object, and drops the weaker of two
    /// confusable categories occupying the same space.
    static func resolveOverlaps(_ fitted: [(TrackedObject, OrientedRect2D)]) -> [(TrackedObject, OrientedRect2D)] {
        var result: [(TrackedObject, OrientedRect2D)] = []
        for candidate in fitted.sorted(by: { $0.0.scoreSum > $1.0.scoreSum }) {
            let duplicate = result.contains { kept in
                let overlap = BoxFitter.overlapRatio(candidate.1, kept.1)
                if kept.0.category == candidate.0.category { return overlap > 0.35 }
                let pair: Set = [kept.0.category, candidate.0.category]
                return confusable.contains(pair) && overlap > 0.5
            }
            if !duplicate { result.append(candidate) }
        }
        return result
    }
}

/// An axis-aligned bounding box of points.
nonisolated struct Bounds: Sendable {
    var min: SIMD3<Float>
    var max: SIMD3<Float>

    init(_ points: [SIMD3<Float>]) {
        var low = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var high = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for point in points {
            low = simd_min(low, point)
            high = simd_max(high, point)
        }
        if points.isEmpty { low = .zero; high = .zero }
        min = low
        max = high
    }

    private init(min: SIMD3<Float>, max: SIMD3<Float>) {
        self.min = min
        self.max = max
    }

    func union(_ other: Bounds) -> Bounds {
        Bounds(min: simd_min(min, other.min), max: simd_max(max, other.max))
    }

    var center: SIMD3<Float> { (min + max) / 2 }
    var horizontalSize: Float { Swift.max(max.x - min.x, max.z - min.z) }

    func verticalOverlap(_ other: Bounds) -> Float {
        Swift.max(0, Swift.min(max.y, other.max.y) - Swift.max(min.y, other.min.y))
    }

    /// Overlap volume over the smaller box's volume, with each box grown by `padding`.
    func overlapRatio(_ other: Bounds, padding: Float) -> Float {
        let a0 = min - padding, a1 = max + padding
        let b0 = other.min - padding, b1 = other.max + padding
        let overlap = simd_max(.zero, simd_min(a1, b1) - simd_max(a0, b0))
        let intersection = overlap.x * overlap.y * overlap.z
        let volumeA = (a1 - a0).x * (a1 - a0).y * (a1 - a0).z
        let volumeB = (b1 - b0).x * (b1 - b0).y * (b1 - b0).z
        let smaller = Swift.min(volumeA, volumeB)
        return smaller > 0 ? intersection / smaller : 0
    }
}

extension SIMD3 where Scalar == Float {
    nonisolated var xz: SIMD2<Float> { SIMD2(x, z) }
}
