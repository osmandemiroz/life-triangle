//
//  MeshMap.swift
//  life-triangle
//
//  The scan's fused 3D geometry, with what the detector says each part is.
//  ARKit fuses every LiDAR frame into a mesh (each face classified wall,
//  floor, ceiling, table, seat, window, door, or none); the mesh's vertices
//  are binned into 4 cm voxels, each keeping the mean position of its
//  vertices, so object edges are as sharp as the mesh itself. Every analyzed
//  camera frame then votes: each voxel the depth sensor confirms is visible
//  is counted as seen, and if it falls inside a detection box it gets that
//  class's score. Over many views, a voxel's votes say reliably what it
//  belongs to, even though any one 2D box also covers background.
//
//  This mirrors how Apple describes RoomPlan's pipeline (machinelearning.apple.com/research/roomplan):
//  a semantic point cloud accumulated across the scan, with objects found in 3D.
//

import Foundation
import simd

/// ARKit's mesh face classification (`ARMeshClassification` raw values).
nonisolated enum MeshClass: UInt8, Codable, Sendable {
    case none = 0, wall, floor, ceiling, table, seat, window, door

    /// Part of the room's shell rather than an object in it.
    var isStructure: Bool {
        switch self {
        case .wall, .floor, .ceiling, .window, .door: return true
        default: return false
        }
    }
}

/// One `ARMeshAnchor`'s geometry, copied out on the main thread.
nonisolated struct MeshChunk: Sendable {
    let id: UUID
    /// Changes when ARKit updates the chunk, so unchanged chunks aren't re-processed.
    let signature: Int
    let transform: simd_float4x4
    /// Vertex positions in the chunk's own coordinates.
    let vertices: [SIMD3<Float>]
    /// Each vertex's `MeshClass` raw value, from a face it belongs to.
    let vertexClasses: [UInt8]
}

nonisolated struct VoxelKey: Hashable, Codable, Sendable {
    var x: Int32
    var y: Int32
    var z: Int32

    // Hashed as one packed integer: keys are hashed millions of times a second during a scan.
    func hash(into hasher: inout Hasher) {
        hasher.combine(Int64(x) &* 73_856_093 ^ Int64(y) &* 19_349_663 ^ Int64(z) &* 83_492_791)
    }

    init(x: Int32, y: Int32, z: Int32) {
        self.x = x
        self.y = y
        self.z = z
    }

    init(_ point: SIMD3<Float>, size: Float = MeshMap.voxelSize) {
        x = Int32((point.x / size).rounded(.down))
        y = Int32((point.y / size).rounded(.down))
        z = Int32((point.z / size).rounded(.down))
    }

    /// Offsets to the 26 voxels touching one.
    static let neighborOffsets: [SIMD3<Int32>] = {
        var result: [SIMD3<Int32>] = []
        for dx: Int32 in -1...1 {
            for dy: Int32 in -1...1 {
                for dz: Int32 in -1...1 where dx != 0 || dy != 0 || dz != 0 { result.append(SIMD3(dx, dy, dz)) }
            }
        }
        return result
    }()

    func offset(by delta: SIMD3<Int32>) -> VoxelKey {
        VoxelKey(x: x &+ delta.x, y: y &+ delta.y, z: z &+ delta.z)
    }
}

/// The mesh vertices that fell in one voxel.
nonisolated struct MeshVoxel: Codable, Sendable {
    var sum: SIMD3<Float> = .zero
    var count: Int32 = 0
    /// Vertex count per `MeshClass`.
    var classCounts: SIMD8<UInt16> = .zero

    var centroid: SIMD3<Float> { count > 0 ? sum / Float(count) : .zero }

    var meshClass: MeshClass {
        var best = 0
        for index in 1..<8 where classCounts[index] > classCounts[best] { best = index }
        return MeshClass(rawValue: UInt8(best)) ?? .none
    }

    mutating func add(_ point: SIMD3<Float>, meshClass: UInt8) {
        sum += point
        count += 1
        let index = Int(min(meshClass, 7))
        classCounts[index] = classCounts[index] &+ 1
    }

    mutating func merge(_ other: MeshVoxel) {
        sum += other.sum
        count += other.count
        classCounts &+= other.classCounts
    }
}

/// What the detector has said about one voxel. Fixed-size, so tens of thousands of voxels don't
/// each carry a dictionary.
nonisolated struct VoxelVotes: Codable, Sendable {
    /// Analyzed frames in which the voxel was visible.
    var seen: UInt16 = 0
    /// Of those, frames in which it was inside a detection box.
    var labeled: UInt16 = 0
    /// Up to four Objects365 class ids (0 = empty slot) and their summed scores.
    var classIDs: SIMD4<Int16> = .zero
    var scores: SIMD4<Float> = .zero

    var totalScore: Float { scores.sum() }

    mutating func add(classID: Int, score: Float) {
        let id = Int16(clamping: classID)
        for slot in 0..<4 where classIDs[slot] == id {
            scores[slot] += score
            return
        }
        // A new class takes an empty slot, or the weakest one if it already outscores it.
        var weakest = 0
        for slot in 1..<4 where scores[slot] < scores[weakest] { weakest = slot }
        if classIDs[weakest] == 0 || scores[weakest] < score {
            classIDs[weakest] = id
            scores[weakest] = score
        }
    }

    /// Each class id with its summed score.
    var entries: [(classID: Int, score: Float)] {
        (0..<4).compactMap { classIDs[$0] == 0 ? nil : (Int(classIDs[$0]), scores[$0]) }
    }
}

nonisolated struct MeshMap: Sendable {
    static let voxelSize: Float = 0.04
    /// The depth layer a box's votes go to must hold this share of its depth samples, so a small
    /// thing in front of the object doesn't take its votes.
    static let layerShare: Float = 0.15

    private var chunks: [UUID: (signature: Int, voxels: [VoxelKey: MeshVoxel])] = [:]
    /// All chunks merged.
    private(set) var voxels: [VoxelKey: MeshVoxel] = [:]
    private(set) var votes: [VoxelKey: VoxelVotes] = [:]
    /// The voxels that aren't the room's shell — the only ones voting and segmentation look at —
    /// as flat arrays, refreshed when the mesh changes.
    private(set) var objectKeys: [VoxelKey] = []
    private(set) var objectPoints: [SIMD3<Float>] = []
    private(set) var objectClasses: [MeshClass] = []

    var isEmpty: Bool { voxels.isEmpty }

    init() {}

    /// For replaying a recorded scan, and tests.
    init(voxels: [VoxelKey: MeshVoxel], votes: [VoxelKey: VoxelVotes]) {
        self.voxels = voxels
        self.votes = votes
        indexObjectVoxels()
    }

    private mutating func indexObjectVoxels() {
        objectKeys.removeAll(keepingCapacity: true)
        objectPoints.removeAll(keepingCapacity: true)
        objectClasses.removeAll(keepingCapacity: true)
        for (key, voxel) in voxels {
            let meshClass = voxel.meshClass
            guard !meshClass.isStructure else { continue }
            objectKeys.append(key)
            objectPoints.append(voxel.centroid)
            objectClasses.append(meshClass)
        }
    }

    /// Takes in new and updated mesh chunks and forgets removed ones. Returns whether anything changed.
    @discardableResult
    mutating func update(_ updated: [MeshChunk], keeping liveIDs: Set<UUID>) -> Bool {
        var changed = false
        for id in chunks.keys where !liveIDs.contains(id) {
            chunks[id] = nil
            changed = true
        }
        for chunk in updated where chunks[chunk.id]?.signature != chunk.signature {
            chunks[chunk.id] = (chunk.signature, Self.voxelize(chunk))
            changed = true
        }
        guard changed else { return false }
        var merged: [VoxelKey: MeshVoxel] = [:]
        merged.reserveCapacity(voxels.count + 1024)
        for chunk in chunks.values {
            for (key, voxel) in chunk.voxels {
                merged[key, default: MeshVoxel()].merge(voxel)
            }
        }
        voxels = merged
        indexObjectVoxels()
        return true
    }

    static func voxelize(_ chunk: MeshChunk) -> [VoxelKey: MeshVoxel] {
        var result: [VoxelKey: MeshVoxel] = [:]
        result.reserveCapacity(chunk.vertices.count / 3)
        let transform = chunk.transform
        for (index, local) in chunk.vertices.enumerated() {
            let world4 = transform * SIMD4(local, 1)
            let world = SIMD3(world4.x, world4.y, world4.z)
            let meshClass = index < chunk.vertexClasses.count ? chunk.vertexClasses[index] : 0
            result[VoxelKey(world), default: MeshVoxel()].add(world, meshClass: meshClass)
        }
        return result
    }

    /// How much a box's vote counts at a point: 1 at its center, falling to 0.14 at the middle of
    /// its left or right edge and 0.45 at its top or bottom. A box's object fills its middle; what
    /// shows near its sides is often a neighboring object standing beside it at the same depth,
    /// while tall thin things (a lamp's shade over its pole) reach the top and bottom of their box.
    /// "Up" in the sensor image depends on how the phone was held.
    static func centrality(of point: SIMD2<Float>, in box: ImageDetection, orientation: SensorOrientation) -> Float {
        let dx = (point.x - box.centerX) / max(box.width / 2, 1e-4)
        let dy = (point.y - box.centerY) / max(box.height / 2, 1e-4)
        let portrait = orientation == .right || orientation == .left
        let (sideways, vertical) = portrait ? (dy, dx) : (dx, dy)
        return exp(-2 * sideways * sideways - 0.8 * vertical * vertical)
    }

    /// Lets one analyzed frame vote: each visible non-structural voxel counts as seen, and every
    /// detection box containing it — if the voxel is at the depth of the thing that box shows, not
    /// the wall or clutter behind it — adds that class's score, weighted by how central the voxel is
    /// in the box. Where boxes overlap (a chair beside a table) both vote; across views, each voxel
    /// ends up with the class whose boxes center on it most consistently.
    mutating func vote(_ detections: [ImageDetection], frame: DepthFrame, orientation: SensorOrientation = .up, floorY: Float? = nil) {
        let view = frame.cameraTransform.inverse
        let width = Float(frame.width), height = Float(frame.height)
        let boxes: [(detection: ImageDetection, layer: ClosedRange<Float>?)] = detections
            .map { ($0, ObjectLifter.depthLayer($0, frame: frame, floorY: floorY, minimumShare: Self.layerShare).map { ($0.lowerBound - 0.1)...($0.upperBound + 0.1) }) }
        for (key, point) in zip(objectKeys, objectPoints) {
            let local = view * SIMD4(point, 1)
            let depth = -local.z
            guard depth > 0.2, depth < 6 else { continue }
            let u: Float = frame.fx * local.x / depth + frame.cx
            let v: Float = frame.cy - frame.fy * local.y / depth
            guard u >= 0, v >= 0, u < width, v < height else { continue }
            // Visible only where the depth sensor sees this surface, not something in front of it.
            let measured = frame.depth(atX: Int(u), y: Int(v))
            let tolerance: Float = max(0.08, depth * 0.03)
            guard measured.isFinite, abs(measured - depth) < tolerance else { continue }
            var entry = votes[key] ?? VoxelVotes()
            entry.seen &+= 1
            let normalized = SIMD2<Float>(u / width, v / height)
            var labeled = false
            for box in boxes where box.detection.contains(normalized) && (box.layer?.contains(depth) ?? true) {
                entry.add(classID: box.detection.classID, score: box.detection.score * Self.centrality(of: normalized, in: box.detection, orientation: orientation))
                labeled = true
            }
            if labeled { entry.labeled &+= 1 }
            votes[key] = entry
        }
    }
}
