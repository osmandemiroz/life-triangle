//
//  MeshSegmentationTests.swift
//  life-triangleTests
//
//  The scanner's mesh pipeline on a synthetic room: furniture is sampled into
//  a classified mesh like ARKit's, depth maps are rendered from camera
//  positions around the room, the detector's boxes are the objects'
//  projections, and the objects found must come back with their real edges.
//

import Foundation
import simd
import Testing
@testable import life_triangle

/// A furnished 5 × 4 m room, floor at y = 0, walls at x = ±2.5 and z = ±2.
struct SyntheticRoom {
    struct Item {
        var classID: Int
        var box: OrientedRect2D
        /// Which faces the scan saw (an unseen back against a wall, a top above eye level).
        var faces: Set<Face> = Set(Face.allCases)
        var topClass: MeshClass = .none
        var detected = true
    }

    enum Face: CaseIterable { case top, front, back, left, right }

    var items: [Item]
    /// Sensor noise on mesh vertices (m), and how far detector boxes stray (share of their size).
    var meshNoise: Float = 0
    var boxNoise: Float = 0
    static let spacing: Float = 0.02

    static func standard() -> SyntheticRoom {
        typealias O = DetectionTaxonomy.Objects365
        return SyntheticRoom(items: [
            // A dining table, with a chair pushed against its long side.
            Item(classID: O.diningTable, box: Fixtures.rect(x: 0, z: 0, w: 1.4, d: 0.8, minY: 0, maxY: 0.75), topClass: .table),
            Item(classID: O.chair, box: Fixtures.rect(x: 0, z: 0.625, w: 0.45, d: 0.45, minY: 0, maxY: 0.9), topClass: .seat),
            // A sofa 3 cm off the back wall; its back wasn't seen.
            Item(classID: O.couch, box: Fixtures.rect(x: -0.5, z: -1.52, w: 2.0, d: 0.9, minY: 0, maxY: 0.85), faces: [.top, .front, .left, .right], topClass: .seat),
            // A wardrobe 1 cm off the right wall, seen only from the front.
            Item(classID: O.cabinetShelf, box: Fixtures.rect(x: 2.19, z: 1.0, w: 0.6, d: 1.0, minY: 0, maxY: 2.0), faces: [.left]),
            // A floor lamp in a corner.
            Item(classID: O.lamp, box: Fixtures.rect(x: -2.1, z: 1.6, w: 0.4, d: 0.4, minY: 0, maxY: 1.6)),
            // Clutter the detector never names.
            Item(classID: 0, box: Fixtures.rect(x: 1.0, z: -1.0, w: 0.3, d: 0.3, minY: 0, maxY: 0.3), detected: false),
        ])
    }

    // MARK: Mesh

    /// The room as one classified mesh chunk.
    func meshChunk() -> MeshChunk {
        var vertices: [SIMD3<Float>] = []
        var classes: [UInt8] = []
        func add(_ point: SIMD3<Float>, _ meshClass: MeshClass) {
            vertices.append(point)
            classes.append(meshClass.rawValue)
        }
        let s = Self.spacing
        // Floor and walls.
        for x in stride(from: Float(-2.5), through: 2.5, by: s) {
            for z in stride(from: Float(-2), through: 2, by: s) { add([x, 0, z], .floor) }
            for y in stride(from: Float(0), through: 2.4, by: s * 2) { add([x, y, -2], .wall); add([x, y, 2], .wall) }
        }
        for z in stride(from: Float(-2), through: 2, by: s) {
            for y in stride(from: Float(0), through: 2.4, by: s * 2) { add([-2.5, y, z], .wall); add([2.5, y, z], .wall) }
        }
        for item in items {
            for (point, meshClass) in Self.surface(of: item) { add(point, meshClass) }
        }
        if meshNoise > 0 {
            var random = SeededRandom(seed: 7)
            vertices = vertices.map { $0 + SIMD3(random.next(-meshNoise, meshNoise), random.next(-meshNoise, meshNoise), random.next(-meshNoise, meshNoise)) }
        }
        return MeshChunk(id: UUID(), signature: 1, transform: matrix_identity_float4x4, vertices: vertices, vertexClasses: classes)
    }

    /// Points on an item's seen faces. A lamp is a pole under a shade.
    static func surface(of item: Item) -> [(SIMD3<Float>, MeshClass)] {
        let box = item.box
        if item.classID == DetectionTaxonomy.Objects365.lamp {
            var points: [(SIMD3<Float>, MeshClass)] = []
            for y in stride(from: Float(0.02), through: 1.3, by: spacing) {
                for angle in stride(from: Float(0), to: 2 * .pi, by: .pi / 4) {
                    points.append(([box.centerX + 0.02 * cos(angle), y, box.centerZ + 0.02 * sin(angle)], .none))
                }
            }
            let shade = OrientedRect2D(centerX: box.centerX, centerZ: box.centerZ, halfWidth: box.halfWidth, halfDepth: box.halfDepth, yaw: 0, minY: 1.3, maxY: box.maxY)
            return points + boxSurface(shade, faces: Set(Face.allCases), topClass: .none)
        }
        return boxSurface(box, faces: item.faces, topClass: item.topClass)
    }

    static func boxSurface(_ box: OrientedRect2D, faces: Set<Face>, topClass: MeshClass) -> [(SIMD3<Float>, MeshClass)] {
        let (axisX, axisZ) = box.axes
        let center = SIMD2(box.centerX, box.centerZ)
        func world(_ a: Float, _ y: Float, _ b: Float) -> SIMD3<Float> {
            let ground = center + axisX * a + axisZ * b
            return [ground.x, y, ground.y]
        }
        var points: [(SIMD3<Float>, MeshClass)] = []
        let s = spacing
        let w = box.halfWidth, d = box.halfDepth
        for a in stride(from: -w, through: w, by: s) {
            for b in stride(from: -d, through: d, by: s) where faces.contains(.top) { points.append((world(a, box.maxY, b), topClass)) }
            for y in stride(from: box.minY + 0.04, through: box.maxY, by: s) {
                if faces.contains(.front) { points.append((world(a, y, d), .none)) }
                if faces.contains(.back) { points.append((world(a, y, -d), .none)) }
            }
        }
        for b in stride(from: -d, through: d, by: s) {
            for y in stride(from: box.minY + 0.04, through: box.maxY, by: s) {
                if faces.contains(.right) { points.append((world(w, y, b), .none)) }
                if faces.contains(.left) { points.append((world(-w, y, b), .none)) }
            }
        }
        return points
    }

    // MARK: Cameras

    /// A walk around the room at chest height, the phone pointed at each wall and at the middle.
    static func cameras(count: Int = 36) -> [simd_float4x4] {
        (0..<count).map { index in
            let angle = Float(index) / Float(count) * 2 * .pi
            let eye = SIMD3<Float>(0.9 * cos(angle), 1.4, 0.7 * sin(angle))
            // Alternately facing outward (toward the walls) and across the room.
            let outward = SIMD3<Float>(cos(angle), 0, sin(angle))
            let target = index % 2 == 0 ? eye + outward * 2 + SIMD3(0, -0.9, 0) : SIMD3<Float>(-eye.x, 0.4, -eye.z)
            return lookAt(eye: eye, target: target)
        }
    }

    /// An ARKit-style camera transform (looking down −Z, +Y up).
    static func lookAt(eye: SIMD3<Float>, target: SIMD3<Float>) -> simd_float4x4 {
        let zAxis = simd_normalize(eye - target)
        let xAxis = simd_normalize(simd_cross([0, 1, 0], zAxis))
        let yAxis = simd_cross(zAxis, xAxis)
        return simd_float4x4(SIMD4(xAxis, 0), SIMD4(yAxis, 0), SIMD4(zAxis, 0), SIMD4(eye, 1))
    }

    /// A depth map of the mesh from a camera (nearest surface per pixel).
    static func render(_ chunk: MeshChunk, camera: simd_float4x4) -> DepthFrame {
        let width = 256, height = 192
        let fx: Float = 160, fy: Float = 160, cx: Float = 128, cy: Float = 96
        var depth = [Float](repeating: .nan, count: width * height)
        let view = camera.inverse
        for point in chunk.vertices {
            let local = view * SIMD4(point, 1)
            let z = -local.z
            guard z > 0.1 else { continue }
            let u = Int(fx * local.x / z + cx), v = Int(cy - fy * local.y / z)
            for dy in 0...1 {
                for dx in 0...1 {
                    let x = u + dx, y = v + dy
                    guard x >= 0, y >= 0, x < width, y < height else { continue }
                    let index = y * width + x
                    if !(depth[index] <= z) { depth[index] = z }
                }
            }
        }
        return DepthFrame(width: width, height: height, depth: depth, cameraTransform: camera, fx: fx, fy: fy, cx: cx, cy: cy)
    }

    /// The detector's boxes from a camera: each named item's projected box.
    func detections(in frame: DepthFrame) -> [ImageDetection] {
        let view = frame.cameraTransform.inverse
        return items.filter(\.detected).compactMap { item in
            let box = item.box
            var low = SIMD2<Float>(repeating: .greatestFiniteMagnitude), high = SIMD2<Float>(repeating: -.greatestFiniteMagnitude)
            for corner in box.corners {
                for y in [box.minY, box.maxY] {
                    let local = view * SIMD4(corner.x, y, corner.y, 1)
                    let z = -local.z
                    guard z > 0.1 else { return nil }
                    let pixel = SIMD2((frame.fx * local.x / z + frame.cx) / Float(frame.width), (frame.cy - frame.fy * local.y / z) / Float(frame.height))
                    low = simd_min(low, pixel)
                    high = simd_max(high, pixel)
                }
            }
            if boxNoise > 0 {
                // A detector's box is never exact: each edge strays, and confidence varies.
                var random = SeededRandom(seed: UInt64(abs(Int(frame.cameraTransform.columns.3.x * 1000) &+ item.classID &* 31)))
                let size = high - low
                low += SIMD2(random.next(-boxNoise, boxNoise), random.next(-boxNoise, boxNoise)) * size
                high += SIMD2(random.next(-boxNoise, boxNoise), random.next(-boxNoise, boxNoise)) * size
            }
            low = simd_max(low, .zero)
            high = simd_min(high, .one)
            guard high.x - low.x > 0.02, high.y - low.y > 0.02 else { return nil }
            let score: Float = boxNoise > 0 ? 0.6 + 0.3 * Float(abs(item.classID &* 7919 &+ Int(low.x * 1000)) % 100) / 100 : 0.85
            return ImageDetection(classID: item.classID, score: score, minX: low.x, minY: low.y, maxX: high.x, maxY: high.y)
        }
    }

    /// Floor and wall planes, as ARKit would report them.
    static func planes() -> [PlaneSnapshot] {
        [
            PlaneSnapshot(kind: .floor, isVertical: false, normal: [0, 1, 0], boundary: [[-2.4, 0, -1.9], [2.4, 0, -1.9], [2.4, 0, 1.9], [-2.4, 0, 1.9]]),
            RoomLayoutEstimatorTests.plane(.wall, from: [-2.4, -2], to: [2.4, -2], bottom: 0.2, top: 2.0, normal: [0, 1]),
            RoomLayoutEstimatorTests.plane(.wall, from: [-2.4, 2], to: [2.4, 2], bottom: 0.2, top: 2.0, normal: [0, -1]),
            RoomLayoutEstimatorTests.plane(.wall, from: [-2.5, -1.9], to: [-2.5, 1.9], bottom: 0.2, top: 2.0, normal: [1, 0]),
            RoomLayoutEstimatorTests.plane(.wall, from: [2.5, -1.9], to: [2.5, 1.9], bottom: 0.2, top: 2.0, normal: [-1, 0]),
        ]
    }

    /// Scans the room: builds the mesh map and lets each camera vote.
    func scan(cameras: [simd_float4x4] = SyntheticRoom.cameras()) -> (map: MeshMap, layout: RoomLayout, inside: SIMD3<Float>) {
        let chunk = meshChunk()
        var map = MeshMap()
        map.update([chunk], keeping: [chunk.id])
        for camera in cameras {
            let frame = Self.render(chunk, camera: camera)
            map.vote(detections(in: frame), frame: frame, floorY: 0)
        }
        let viewpoints = cameras.map { SIMD3($0.columns.3.x, $0.columns.3.y, $0.columns.3.z) }
        let layout = RoomLayoutEstimator.estimate(planes: Self.planes(), viewpoints: viewpoints)
        return (map, layout, viewpoints.reduce(.zero, +) / Float(viewpoints.count))
    }
}

struct MeshSegmentationTests {

    @Test func findsEachObjectWithItsRealEdges() throws {
        let room = SyntheticRoom.standard()
        let (map, layout, inside) = room.scan()
        let start = ContinuousClock.now
        let measurements = SceneMeasurer.measure(map, layout: layout, inside: inside)
        let elapsed = ContinuousClock.now - start
        #expect(elapsed < .seconds(1), "segmentation took \(elapsed)")

        let categories = measurements.map(\.category).sorted { $0.rawValue < $1.rawValue }
        #expect(categories == [.chair, .lamp, .sofa, .storage, .table], "\(measurements.map { ($0.category, $0.box) })")

        func box(_ category: RoomObjectCategory) throws -> OrientedRect2D {
            try #require(measurements.first { $0.category == category }?.box)
        }
        func expectClose(_ measured: OrientedRect2D, _ truth: OrientedRect2D, edge: Float = 0.06, sourceLocation: SourceLocation = #_sourceLocation) {
            // Compare sides along the world axes, whichever way the box's own axes were chosen.
            let (mx, mz) = Self.worldExtents(measured), (tx, tz) = Self.worldExtents(truth)
            #expect(abs(mx.lowerBound - tx.lowerBound) < edge && abs(mx.upperBound - tx.upperBound) < edge, "x \(mx) vs \(tx)", sourceLocation: sourceLocation)
            #expect(abs(mz.lowerBound - tz.lowerBound) < edge && abs(mz.upperBound - tz.upperBound) < edge, "z \(mz) vs \(tz)", sourceLocation: sourceLocation)
            #expect(abs(measured.maxY - truth.maxY) < edge, "top \(measured.maxY) vs \(truth.maxY)", sourceLocation: sourceLocation)
            #expect(abs(measured.minY - truth.minY) < 0.02, sourceLocation: sourceLocation)
        }
        let items = room.items
        expectClose(try box(.table), items[0].box)
        expectClose(try box(.chair), items[1].box)
        expectClose(try box(.lamp), items[4].box, edge: 0.08)

        // The sofa's unseen back is pressed to the wall behind it (1 cm short).
        var sofaTruth = items[2].box
        sofaTruth.centerZ -= 0.01
        sofaTruth.halfDepth += 0.01
        expectClose(try box(.sofa), sofaTruth)

        // The wardrobe was seen only from the front; its depth reaches back to the wall.
        let wardrobe = try box(.storage)
        let (wx, _) = Self.worldExtents(wardrobe)
        #expect(abs(wx.lowerBound - 1.89) < 0.04)
        #expect(abs(wx.upperBound - 2.49) < 0.03)
        #expect(abs(wardrobe.maxY - 2.0) < 0.06)
    }

    @Test func holdsUpUnderSensorNoiseAndLooseBoxes() throws {
        var room = SyntheticRoom.standard()
        room.meshNoise = 0.015
        room.boxNoise = 0.1
        let (map, layout, inside) = room.scan()
        let measurements = SceneMeasurer.measure(map, layout: layout, inside: inside)
        let categories = measurements.map(\.category).sorted { $0.rawValue < $1.rawValue }
        // Every object found, and the clutter still not mistaken for one.
        #expect(categories == [.chair, .lamp, .sofa, .storage, .table], "\(measurements.map { ($0.category, $0.box) })")
        for (category, item) in [(RoomObjectCategory.table, room.items[0]), (.chair, room.items[1])] {
            let box = try #require(measurements.first { $0.category == category }?.box)
            let (mx, mz) = Self.worldExtents(box), (tx, tz) = Self.worldExtents(item.box)
            #expect(abs(mx.lowerBound - tx.lowerBound) < 0.05 && abs(mx.upperBound - tx.upperBound) < 0.05, "\(category) x \(mx) vs \(tx)")
            #expect(abs(mz.lowerBound - tz.lowerBound) < 0.05 && abs(mz.upperBound - tz.upperBound) < 0.05, "\(category) z \(mz) vs \(tz)")
        }
    }

    @Test func chairsSideBySideStayTwoChairs() {
        typealias O = DetectionTaxonomy.Objects365
        let room = SyntheticRoom(items: [
            .init(classID: O.chair, box: Fixtures.rect(x: -0.26, z: 0.8, w: 0.45, d: 0.45, minY: 0, maxY: 0.9), topClass: .seat),
            .init(classID: O.chair, box: Fixtures.rect(x: 0.26, z: 0.8, w: 0.45, d: 0.45, minY: 0, maxY: 0.9), topClass: .seat),
        ])
        let (map, layout, inside) = room.scan()
        let chairs = SceneMeasurer.measure(map, layout: layout, inside: inside).filter { $0.category == .chair }
        #expect(chairs.count == 2, "\(chairs.map(\.box))")
    }

    @Test func oneGlanceIsNotEnough() {
        let room = SyntheticRoom.standard()
        let (map, layout, inside) = room.scan(cameras: Array(SyntheticRoom.cameras().prefix(1)))
        #expect(SceneMeasurer.measure(map, layout: layout, inside: inside).isEmpty)
    }

    @Test func objectsAreShownOnlyOnceEstablishedAndRefineSmoothly() {
        let truth = Fixtures.rect(x: 0, z: 0, w: 1.0, d: 0.5, minY: 0, maxY: 0.8)
        var shifted = truth
        shifted.centerX += 0.1
        var tracker = SceneObjectTracker()
        let measurement = SceneMeasurement(category: .storage, classID: DetectionTaxonomy.Objects365.cabinetShelf, box: truth, labeledFrames: 5, labelShare: 0.7)
        tracker.update([measurement])
        #expect(tracker.confirmed.isEmpty)
        var moved = measurement
        moved.box = shifted
        tracker.update([moved])
        #expect(tracker.confirmed.count == 1)
        let track = tracker.tracks[0]
        // Part of the way, not a jump.
        #expect(track.box.centerX > 0.01 && track.box.centerX < 0.09)
        // A missed update doesn't make an established object vanish.
        tracker.update([])
        #expect(tracker.confirmed.count == 1)
        #expect(tracker.confirmed.first?.id == track.id)
    }

    @Test func weaklyNamedObjectsAreNotConfirmed() {
        var tracker = SceneObjectTracker()
        let weak = SceneMeasurement(category: .chair, classID: DetectionTaxonomy.Objects365.chair, box: Fixtures.rect(), labeledFrames: 2, labelShare: 0.9)
        tracker.update([weak])
        tracker.update([weak])
        tracker.update([weak])
        #expect(tracker.confirmed.isEmpty)
    }

    @Test func minimumAreaYawFollowsATurnedTable() {
        let yaw: Float = 0.35
        let box = Fixtures.rect(x: 1, z: -1, w: 1.6, d: 0.9, yaw: yaw)
        let points = SyntheticRoom.boxSurface(box, faces: [.top], topClass: .table).map { $0.0.xz }
        let measured = BoxFitter.minimumAreaYaw(points)
        let difference = atan2(sin(4 * (measured - yaw)), cos(4 * (measured - yaw))) / 4
        #expect(abs(difference) < 0.02)
        // Within 12° of the room's axes it is squared to them; further off it stays as measured.
        #expect(BoxFitter.squaredYaw(0.1, to: 0) == 0)
        #expect(BoxFitter.squaredYaw(0.35, to: 0) == 0.35)
        #expect(abs(BoxFitter.squaredYaw(.pi / 2 + 0.05, to: 0) - .pi / 2) < 1e-5)
    }

    @Test func boxThroughAWallIsClipped() throws {
        // A cabinet whose measured back pokes 10 cm through the wall at z = −2.
        let room = SyntheticRoom(items: [])
        let (_, layout, inside) = room.scan(cameras: [])
        var points: [SIMD3<Float>] = []
        for x in stride(from: Float(-0.5), through: 0.5, by: 0.04) {
            for z in stride(from: Float(-2.1), through: -1.6, by: 0.04) {
                for y in stride(from: Float(0.1), through: 0.9, by: 0.1) { points.append([x, y, z]) }
            }
        }
        let object = SegmentedObject(category: .storage, classID: DetectionTaxonomy.Objects365.cabinetShelf, points: points, surfaceHeights: [], labeledFrames: 5, labelShare: 0.8)
        let box = try #require(BoxFitter.meshBox(object, room: layout.roomFrame, inside: inside))
        let (_, z) = Self.worldExtents(box)
        #expect(z.lowerBound >= -2.0)
        #expect(abs(z.lowerBound + 1.99) < 0.02)
    }

    @Test func captureRoundTripsAndReplays() throws {
        let room = SyntheticRoom.standard()
        let (map, layout, inside) = room.scan()
        let output = RoomScanOutput(surfaces: layout.surfaces(), objects: [], suggestedRoomName: nil)
        let capture = ScanCapture(map: map, planes: SyntheticRoom.planes(), viewpoints: SyntheticRoom.cameras().map { SIMD3($0.columns.3.x, $0.columns.3.y, $0.columns.3.z) }, output: output)
        let decoded = try JSONDecoder().decode(ScanCapture.self, from: JSONEncoder().encode(capture))
        #expect(decoded.voxels.count == map.voxels.count)
        let replayed = decoded.replay().measurements.map(\.category).sorted { $0.rawValue < $1.rawValue }
        let direct = SceneMeasurer.measure(map, layout: layout, inside: inside).map(\.category).sorted { $0.rawValue < $1.rawValue }
        #expect(replayed == direct)
    }

    @Test func votesKeepTheTopClasses() {
        var votes = VoxelVotes()
        votes.add(classID: 3, score: 0.5)
        votes.add(classID: 3, score: 0.4)
        for id in 10..<14 { votes.add(classID: id, score: 0.1) }
        votes.add(classID: 20, score: 0.8)
        let entries = Dictionary(uniqueKeysWithValues: votes.entries.map { ($0.classID, $0.score) })
        #expect(abs((entries[3] ?? 0) - 0.9) < 1e-5)
        #expect(entries[20] == 0.8)
        #expect(entries.count == 4)
    }

    /// The box's extent along world X and Z.
    static func worldExtents(_ box: OrientedRect2D) -> (x: ClosedRange<Float>, z: ClosedRange<Float>) {
        let corners = box.corners
        return ((corners.map(\.x).min() ?? 0)...(corners.map(\.x).max() ?? 0), (corners.map(\.y).min() ?? 0)...(corners.map(\.y).max() ?? 0))
    }
}
