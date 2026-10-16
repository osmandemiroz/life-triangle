//
//  ObjectSegmenter.swift
//  life-triangle
//
//  Finds objects in the fused mesh. Everything that isn't wall, floor,
//  ceiling, door, or window is grouped into connected pieces of geometry,
//  and each piece is named by the detector votes its voxels collected over
//  the scan. A piece holding two kinds of object (a chair pushed against a
//  table, a TV on its stand) is split between them by growing each label
//  outward through the geometry. Pieces the detector never consistently
//  named — clutter, bags, plants — are left out, as RoomPlan does.
//

import Foundation
import simd

/// One object found in the mesh.
nonisolated struct SegmentedObject: Sendable {
    var category: RoomObjectCategory
    /// The Objects365 class with the most votes, for shape hints and size priors.
    var classID: Int
    /// Voxel centroids: points on the object's surface, as sharp as the mesh.
    var points: [SIMD3<Float>]
    /// Heights of the voxels ARKit classified as a table or seat surface.
    var surfaceHeights: [Float]
    /// Most frames any one of its voxels was labeled in.
    var labeledFrames: Int
    /// Share of its voxels' sightings that fell inside a matching detection box.
    var labelShare: Float

    var detectionClass: DetectionClass? { DetectionTaxonomy.classes[classID] }
}

nonisolated enum ObjectSegmenter {
    /// A voxel needs this many labeled sightings, and this share of its sightings labeled, to
    /// count as named.
    static let minimumLabeledFrames: UInt16 = 2
    static let minimumVoxelShare: Float = 0.25
    /// Pieces smaller than this many voxels are noise.
    static let minimumVoxels = 12
    /// A piece is named when at least this share of its voxels are.
    static let minimumNamedShare: Float = 0.15
    /// A second kind of object in a piece must hold this share of its named voxels to be split off.
    static let splitShare: Float = 0.18

    /// The candidate voxels as flat arrays, with a key → index map: segmentation runs about once a
    /// second on tens of thousands of voxels, so it touches each voxel's data by index rather than
    /// through repeated dictionary lookups.
    struct Cloud {
        var keys: [VoxelKey] = []
        var points: [SIMD3<Float>] = []
        var meshClasses: [MeshClass] = []
        var votes: [VoxelVotes?] = []
        var labels: [(category: RoomObjectCategory, classID: Int)?] = []
        /// Each voxel's touching voxels, as ranges into `adjacency` (computed once per pass).
        var adjacency: [Int32] = []
        var adjacencyStart: [Int32] = []

        var count: Int { keys.count }

        /// Finds every voxel's neighbors with a dense grid over the voxels' bounding volume (plain
        /// array indexing), falling back to a hash map for an unusually large volume.
        mutating func buildAdjacency() {
            adjacency.removeAll(keepingCapacity: true)
            adjacencyStart.removeAll(keepingCapacity: true)
            guard let first = keys.first else { adjacencyStart = [0]; return }
            var low = SIMD3(first.x, first.y, first.z), high = low
            for key in keys {
                let k = SIMD3(key.x, key.y, key.z)
                low = simd_min(low, k)
                high = simd_max(high, k)
            }
            // One empty cell of padding on every side, so neighbor lookups never leave the grid.
            low &-= 1
            high &+= 1
            let size = SIMD3<Int>(Int(high.x - low.x) + 1, Int(high.y - low.y) + 1, Int(high.z - low.z) + 1)
            let cellCount = size.x * size.y * size.z
            adjacency.reserveCapacity(keys.count * 8)
            adjacencyStart.reserveCapacity(keys.count + 1)
            if cellCount <= 16_000_000 {
                var grid = [Int32](repeating: -1, count: cellCount)
                func cell(_ key: VoxelKey) -> Int {
                    (Int(key.x - low.x) * size.y + Int(key.y - low.y)) * size.z + Int(key.z - low.z)
                }
                for (position, key) in keys.enumerated() { grid[cell(key)] = Int32(position) }
                let deltas = VoxelKey.neighborOffsets.map { (Int($0.x) * size.y + Int($0.y)) * size.z + Int($0.z) }
                for key in keys {
                    adjacencyStart.append(Int32(adjacency.count))
                    let base = cell(key)
                    for delta in deltas where grid[base + delta] >= 0 { adjacency.append(grid[base + delta]) }
                }
            } else {
                var index: [VoxelKey: Int32] = [:]
                for (position, key) in keys.enumerated() { index[key] = Int32(position) }
                for key in keys {
                    adjacencyStart.append(Int32(adjacency.count))
                    for delta in VoxelKey.neighborOffsets {
                        if let neighbor = index[key.offset(by: delta)] { adjacency.append(neighbor) }
                    }
                }
            }
            adjacencyStart.append(Int32(adjacency.count))
        }

        func neighbors(of voxel: Int) -> ArraySlice<Int32> {
            adjacency[Int(adjacencyStart[voxel])..<Int(adjacencyStart[voxel + 1])]
        }
    }

    static func segment(_ map: MeshMap, room: RoomFrame) -> [SegmentedObject] {
        // 1. Candidate voxels: not the room's shell, above the floor, below the ceiling, off the
        //    walls; with what each is, if its votes agree.
        var cloud = Cloud()
        let floorLimit = room.floorY + 0.03
        let ceilingLimit = room.ceilingY.map { $0 - 0.05 } ?? .greatestFiniteMagnitude
        for position in map.objectKeys.indices {
            let point = map.objectPoints[position]
            guard point.y > floorLimit, point.y < ceilingLimit else { continue }
            if room.walls.contains(where: { isOnWall(point, $0) }) { continue }
            let key = map.objectKeys[position]
            let votes = map.votes[key]
            cloud.keys.append(key)
            cloud.points.append(point)
            cloud.meshClasses.append(map.objectClasses[position])
            cloud.votes.append(votes)
            cloud.labels.append(votes.flatMap(label(of:)))
        }
        cloud.buildAdjacency()

        // 2. Connected pieces, each named or split by its labels. Pieces too weakly named to stand
        //    alone may still join a neighboring object of the kind their votes lean to.
        var result: [SegmentedObject] = []
        var weak: [SegmentedObject] = []
        var componentOf = [Int32](repeating: -1, count: cloud.count)
        var owner = [Int8](repeating: -1, count: cloud.count)
        var componentNumber: Int32 = 0
        for start in 0..<cloud.count where componentOf[start] < 0 {
            var component: [Int] = []
            var queue = [start]
            componentOf[start] = componentNumber
            while let voxel = queue.popLast() {
                component.append(voxel)
                for neighbor in cloud.neighbors(of: voxel) where componentOf[Int(neighbor)] < 0 {
                    componentOf[Int(neighbor)] = componentNumber
                    queue.append(Int(neighbor))
                }
            }
            defer { componentNumber += 1 }
            guard component.count >= 4 else { continue }
            let found = objects(in: component, number: componentNumber, componentOf: componentOf, owner: &owner, cloud: cloud, yaw: room.dominantYaw ?? 0)
            if found.isEmpty, let leaning = weaklyNamed(component, cloud: cloud) {
                weak.append(leaning)
            } else {
                result += found
            }
        }
        var merged = mergeParts(result)
        for piece in weak {
            if let index = merged.firstIndex(where: { $0.category == piece.category && isPart(piece, of: $0) }) {
                merged[index].points += piece.points
                merged[index].surfaceHeights += piece.surfaceHeights
            }
        }
        return merged.flatMap { splitInstances($0, yaw: room.dominantYaw ?? 0) }.filter { $0.points.count >= minimumVoxels }
    }

    /// Kinds where neighbors often stand close enough for their geometry to join (chairs in a row,
    /// a pair of lamps), but which are never one long object.
    static let separableKinds: Set<RoomObjectCategory> = [.chair, .lamp]

    /// Splits a piece holding several things of one kind where its footprint, seen from above,
    /// has a clear gap: an emptier strip along one of the room's axes, with a plausibly sized
    /// thing on each side. Recursive, so a row of chairs comes apart chair by chair.
    static func splitInstances(_ object: SegmentedObject, yaw: Float, depth: Int = 0) -> [SegmentedObject] {
        guard separableKinds.contains(object.category), depth < 4, let detectionClass = object.detectionClass else { return [object] }
        let minimumWidth = detectionClass.widthRange.lowerBound * 0.7
        let (axisX, axisZ) = BoxFitter.axes(yaw: yaw)
        let binSize = MeshMap.voxelSize
        var best: (axis: SIMD2<Float>, cut: Float, depthOfGap: Float)?
        for (axis, across) in [(axisX, axisZ), (axisZ, axisX)] {
            let coordinates = object.points.map { simd_dot($0.xz, axis) }
            guard let low = coordinates.min(), let high = coordinates.max(), high - low >= minimumWidth * 2 else { continue }
            let count = Int(((high - low) / binSize).rounded(.up)) + 1
            // How much of each strip across the piece is occupied, seen from above: counting
            // occupied cells rather than points, so a box's walls don't look like peaks around an
            // empty middle.
            var cells = Set<SIMD2<Int32>>()
            for (point, value) in zip(object.points, coordinates) {
                cells.insert(SIMD2(Int32(min(count - 1, Int((value - low) / binSize))), Int32((simd_dot(point.xz, across) / binSize).rounded(.down))))
            }
            var histogram = [Int](repeating: 0, count: count)
            for cell in cells { histogram[Int(cell.x)] += 1 }
            let edgeBins = Int((minimumWidth / binSize).rounded(.up))
            guard count > edgeBins * 2 else { continue }
            for bin in edgeBins..<(count - edgeBins) {
                let leftPeak = histogram[..<bin].max() ?? 0
                let rightPeak = histogram[(bin + 1)...].max() ?? 0
                let gap = Float(histogram[bin]) / Float(max(1, min(leftPeak, rightPeak)))
                if gap <= 0.25, gap < (best?.depthOfGap ?? .greatestFiniteMagnitude) {
                    best = (axis, low + (Float(bin) + 0.5) * binSize, gap)
                }
            }
        }
        guard let best else { return [object] }
        let left = object.points.filter { simd_dot($0.xz, best.axis) < best.cut }
        let right = object.points.filter { simd_dot($0.xz, best.axis) >= best.cut }
        return [left, right].flatMap { points -> [SegmentedObject] in
            var part = object
            part.points = points
            part.surfaceHeights = object.surfaceHeights.isEmpty ? [] : object.surfaceHeights
            return splitInstances(part, yaw: yaw, depth: depth + 1)
        }
    }

    /// The kind a piece's votes lean to, when they lean clearly but not enough to name it.
    static func weaklyNamed(_ component: [Int], cloud: Cloud) -> SegmentedObject? {
        var scores: [RoomObjectCategory: Float] = [:]
        var bestClass: [RoomObjectCategory: Int] = [:]
        for voxel in component {
            guard let entry = cloud.votes[voxel] else { continue }
            for (classID, score) in entry.entries {
                guard let detectionClass = DetectionTaxonomy.classes[classID], detectionClass.isMeasuredFromMesh else { continue }
                scores[detectionClass.category, default: 0] += score
                bestClass[detectionClass.category] = classID
            }
        }
        let total = scores.values.reduce(0, +)
        guard let (category, score) = scores.max(by: { $0.value < $1.value }), score >= 1, score >= total * 0.6 else { return nil }
        return SegmentedObject(category: category, classID: bestClass[category] ?? 0, points: component.map { cloud.points[$0] }, surfaceHeights: [], labeledFrames: 0, labelShare: 0)
    }

    /// Whether a piece is part of an object: one above the other, overlapping from above by at least
    /// a third of the narrower one, and close in height. Two chairs side by side are not.
    static func isPart(_ piece: SegmentedObject, of object: SegmentedObject) -> Bool {
        let a = Bounds(piece.points), b = Bounds(object.points)
        let overlapX = min(a.max.x, b.max.x) - max(a.min.x, b.min.x)
        let overlapZ = min(a.max.z, b.max.z) - max(a.min.z, b.min.z)
        let narrowX = max(min(a.max.x - a.min.x, b.max.x - b.min.x), 0.04)
        let narrowZ = max(min(a.max.z - a.min.z, b.max.z - b.min.z), 0.04)
        let gapY = max(a.min.y, b.min.y) - min(a.max.y, b.max.y)
        return overlapX >= narrowX / 3 && overlapZ >= narrowZ / 3 && gapY < 0.2
    }

    /// Joins pieces of one object the mesh left apart (a lamp's shade above its thin pole, a
    /// chair's back above its seat): same category, overlapping from above, close in height.
    static func mergeParts(_ objects: [SegmentedObject]) -> [SegmentedObject] {
        var merged: [SegmentedObject] = []
        for object in objects.sorted(by: { $0.points.count > $1.points.count }) {
            if let index = merged.firstIndex(where: { $0.category == object.category && isPart(object, of: $0) }) {
                var whole = merged[index]
                let total = Float(whole.points.count + object.points.count)
                whole.labelShare = (whole.labelShare * Float(whole.points.count) + object.labelShare * Float(object.points.count)) / total
                whole.points += object.points
                whole.surfaceHeights += object.surfaceHeights
                whole.labeledFrames = max(whole.labeledFrames, object.labeledFrames)
                merged[index] = whole
            } else {
                merged.append(object)
            }
        }
        return merged
    }

    /// The voxel's category, from its votes for classes measured from the mesh. Runs for every
    /// voted voxel on each pass, so it works in a few fixed slots rather than a dictionary.
    static func label(of votes: VoxelVotes) -> (category: RoomObjectCategory, classID: Int)? {
        guard votes.labeled >= minimumLabeledFrames, votes.seen > 0 else { return nil }
        var categories: [RoomObjectCategory] = []
        var totals: [Float] = []
        var bestClass: [Int] = []
        var bestScore: [Float] = []
        for slot in 0..<4 where votes.classIDs[slot] != 0 {
            let classID = Int(votes.classIDs[slot])
            let score = votes.scores[slot]
            guard let detectionClass = DetectionTaxonomy.classes[classID], detectionClass.isMeasuredFromMesh else { continue }
            if let index = categories.firstIndex(of: detectionClass.category) {
                totals[index] += score
                if score > bestScore[index] { bestScore[index] = score; bestClass[index] = classID }
            } else {
                categories.append(detectionClass.category)
                totals.append(score)
                bestClass.append(classID)
                bestScore.append(score)
            }
        }
        guard let winner = totals.indices.max(by: { totals[$0] < totals[$1] }) else { return nil }
        // Votes are confidence × centrality (each ≤ 1) per sighting, so this is roughly how often,
        // and how squarely, boxes of this category covered the voxel.
        guard totals[winner] / Float(votes.seen) >= minimumVoxelShare else { return nil }
        return (categories[winner], bestClass[winner])
    }

    /// Where two objects touch, the labels' growth can carry one into the other (a chair's label
    /// spreading along the table edge it's pushed against). Each object's core — the middle 90% of
    /// its voxels along the room's axes — decides: a voxel outside its own object's core but inside
    /// another's moves to that object. Repeated until it settles.
    static func refineBoundaries(_ component: [Int], owner: inout [Int8], kindCount: Int, cloud: Cloud, yaw: Float) {
        let (axisX, axisZ) = BoxFitter.axes(yaw: yaw)
        let coordinates = component.map { voxel -> SIMD3<Float> in
            let point = cloud.points[voxel]
            return SIMD3(simd_dot(point.xz, axisX), point.y, simd_dot(point.xz, axisZ))
        }
        func inside(_ point: SIMD3<Float>, _ core: (low: SIMD3<Float>, high: SIMD3<Float>), margin: Float) -> Bool {
            all(point .>= core.low - margin) && all(point .<= core.high + margin)
        }
        for _ in 0..<4 {
            var cores = [(low: SIMD3<Float>, high: SIMD3<Float>)?](repeating: nil, count: kindCount)
            for kind in 0..<kindCount {
                let points = zip(component, coordinates).compactMap { owner[$0.0] == Int8(kind) ? $0.1 : nil }
                guard points.count >= 8 else { continue }
                let x = BoxFitter.percentileRange(points.map(\.x), low: 0.05, high: 0.95)
                let y = BoxFitter.percentileRange(points.map(\.y), low: 0.05, high: 0.95)
                let z = BoxFitter.percentileRange(points.map(\.z), low: 0.05, high: 0.95)
                cores[kind] = (SIMD3(x.lowerBound, y.lowerBound, z.lowerBound), SIMD3(x.upperBound, y.upperBound, z.upperBound))
            }
            var moved = 0
            for (voxel, point) in zip(component, coordinates) {
                let kind = Int(owner[voxel])
                guard kind >= 0, let own = cores[kind], !inside(point, own, margin: 0.02) else { continue }
                if let other = (0..<kindCount).first(where: { $0 != kind && cores[$0].map { inside(point, $0, margin: 0) } == true }) {
                    owner[voxel] = Int8(other)
                    moved += 1
                }
            }
            if moved == 0 { break }
        }
    }

    static func isOnWall(_ point: SIMD3<Float>, _ wall: WallPlane) -> Bool {
        let offset = simd_dot(point - wall.point, wall.normal)
        guard abs(offset) < 0.03 else { return false }
        let along = SIMD3<Float>(-wall.normal.z, 0, wall.normal.x)
        return abs(simd_dot(point - wall.point, along)) <= wall.halfLength
    }

    /// The named objects in one connected piece. `owner` is scratch space shared across pieces.
    static func objects(in component: [Int], number: Int32, componentOf: [Int32], owner: inout [Int8], cloud: Cloud, yaw: Float) -> [SegmentedObject] {
        var mass: [RoomObjectCategory: Int] = [:]
        for voxel in component {
            if let label = cloud.labels[voxel] { mass[label.category, default: 0] += 1 }
        }
        let named = mass.values.reduce(0, +)
        guard named >= max(3, Int(Float(component.count) * minimumNamedShare)) else { return [] }
        let kinds = mass.filter { $0.value >= max(3, Int(Float(named) * splitShare)) }.map(\.key)
        guard !kinds.isEmpty else { return [] }

        // Assign every voxel of the piece to one kind: the nearest labeled voxel's, through the geometry.
        var frontier: [Int] = []
        for voxel in component {
            owner[voxel] = -1
            if let label = cloud.labels[voxel], let kind = kinds.firstIndex(of: label.category) {
                owner[voxel] = Int8(kind)
                frontier.append(voxel)
            }
        }
        while !frontier.isEmpty {
            var next: [Int] = []
            for voxel in frontier {
                let kind = owner[voxel]
                for neighbor in cloud.neighbors(of: voxel) where componentOf[Int(neighbor)] == number && owner[Int(neighbor)] < 0 {
                    owner[Int(neighbor)] = kind
                    next.append(Int(neighbor))
                }
            }
            frontier = next
        }
        if kinds.count > 1 {
            refineBoundaries(component, owner: &owner, kindCount: kinds.count, cloud: cloud, yaw: yaw)
        }

        return kinds.enumerated().compactMap { kind, category -> SegmentedObject? in
            let members = component.filter { owner[$0] == Int8(kind) }
            guard members.count >= 4 else { return nil }
            var points: [SIMD3<Float>] = []
            var surfaceHeights: [Float] = []
            var classScores: [Int: Float] = [:]
            var labeledFrames = 0
            var seen: Float = 0
            var matching: Float = 0
            points.reserveCapacity(members.count)
            for voxel in members {
                let point = cloud.points[voxel]
                points.append(point)
                if cloud.meshClasses[voxel] == .table || cloud.meshClasses[voxel] == .seat { surfaceHeights.append(point.y) }
                guard let entry = cloud.votes[voxel] else { continue }
                seen += Float(entry.seen)
                labeledFrames = max(labeledFrames, Int(entry.labeled))
                for (classID, score) in entry.entries where DetectionTaxonomy.classes[classID]?.category == category {
                    classScores[classID, default: 0] += score
                    matching += score
                }
            }
            guard let classID = classScores.max(by: { $0.value < $1.value })?.key else { return nil }
            return SegmentedObject(
                category: category, classID: classID, points: points, surfaceHeights: surfaceHeights,
                labeledFrames: labeledFrames, labelShare: seen > 0 ? min(1, matching / seen) : 0
            )
        }
    }
}
