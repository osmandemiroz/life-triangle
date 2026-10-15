//
//  SpatialScanTests.swift
//  life-triangleTests
//
//  The app's own scanner: the embedded detector, image orientation, lifting
//  detections into 3D with depth, fusing them across frames, box fitting, and
//  the room-shell estimate from ARKit planes.
//
//  DetectorFixtureRoom.jpg is "The living room that needs houseplants"
//  (Wikimedia Commons, CC0), downscaled.
//

import CoreML
import CoreVideo
import Foundation
import ImageIO
import simd
import Testing
@testable import life_triangle

private final class TestBundleToken {}

// MARK: - Detector

struct RoomObjectDetectorTests {

    @Test func bundledModelLabelsMatchTheTaxonomy() throws {
        let url = try #require(Bundle.main.url(forResource: RoomObjectDetector.modelName, withExtension: "mlmodelc"))
        let model = try MLModel(contentsOf: url)
        let metadata = model.modelDescription.metadata[.creatorDefinedKey] as? [String: String]
        let labels = try #require(metadata?["labels"]).components(separatedBy: "|")
        #expect(labels.count == 365)
        let expected: [Int: String] = [
            DetectionTaxonomy.Objects365.chair: "Chair", DetectionTaxonomy.Objects365.lamp: "Lamp",
            DetectionTaxonomy.Objects365.cabinetShelf: "Cabinet/shelf", DetectionTaxonomy.Objects365.mirror: "Mirror",
            DetectionTaxonomy.Objects365.pictureFrame: "Picture/Frame", DetectionTaxonomy.Objects365.monitorTV: "Monitor/TV",
            DetectionTaxonomy.Objects365.couch: "Couch", DetectionTaxonomy.Objects365.bed: "Bed",
            DetectionTaxonomy.Objects365.refrigerator: "Refrigerator", DetectionTaxonomy.Objects365.piano: "Piano",
            DetectionTaxonomy.Objects365.fan: "Fan", DetectionTaxonomy.Objects365.dishwasher: "Dishwasher",
            DetectionTaxonomy.Objects365.washingMachine: "Washing Machine/Drying Machine",
            DetectionTaxonomy.Objects365.nightstand: "Nightstand", DetectionTaxonomy.Objects365.coffeeTable: "Coffee Table",
        ]
        for (id, name) in expected {
            #expect(labels[id - 1] == name, "id \(id)")
        }
        // Every class the app reads has a valid id.
        for id in DetectionTaxonomy.classIDs {
            #expect((1...365).contains(id))
        }
    }

    @Test func detectsFurnitureInARealPhoto() throws {
        let detector = try RoomObjectDetector()
        let buffer = try #require(Self.pixelBuffer(named: "DetectorFixtureRoom"))
        let detections = try detector.detect(in: buffer, orientation: .up)
        let categories = Set(detections.compactMap { $0.detectionClass?.category })
        #expect(categories.contains(.chair), "\(detections)")
        #expect(categories.contains(.storage), "\(detections)")
        for detection in detections {
            #expect(detection.minX >= 0 && detection.maxX <= 1 && detection.minY >= 0 && detection.maxY <= 1)
            #expect(detection.score >= (detection.detectionClass?.minimumScore ?? 1))
        }
    }

    @Test func blankImageHasNoDetections() throws {
        let detector = try RoomObjectDetector()
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 640, 480, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &buffer)
        let blank = try #require(buffer)
        CVPixelBufferLockBaseAddress(blank, [])
        memset(CVPixelBufferGetBaseAddress(blank), 128, CVPixelBufferGetDataSize(blank))
        CVPixelBufferUnlockBaseAddress(blank, [])
        #expect(try detector.detect(in: blank, orientation: .up).isEmpty)
    }

    @Test func decodeKeepsBestAppClassAndTurnsBoxToSensorFrame() throws {
        let queries = 2, classes = 366
        let scores = try MLMultiArray(shape: [1, NSNumber(value: queries), NSNumber(value: classes)], dataType: .float32)
        let boxes = try MLMultiArray(shape: [1, NSNumber(value: queries), 4], dataType: .float32)
        for index in 0..<scores.count { scores[index] = 0 }
        // Query 0: a lamp, plus a higher score for a class the app ignores (Person, id 1).
        scores[DetectionTaxonomy.Objects365.lamp] = 0.8
        scores[1] = 0.95
        // Query 1: a chair below its threshold.
        scores[classes + DetectionTaxonomy.Objects365.chair] = 0.3
        // Upright box: center (0.25, 0.5), 0.1 wide, 0.4 tall.
        for (index, value) in [Float(0.25), 0.5, 0.1, 0.4, 0.5, 0.5, 0.2, 0.2].enumerated() { boxes[index] = NSNumber(value: value) }

        let detections = RoomObjectDetector.decode(scores: scores, boxes: boxes, queryCount: queries, classCount: classes, orientation: .right)
        #expect(detections.count == 1)
        let lamp = try #require(detections.first)
        #expect(lamp.classID == DetectionTaxonomy.Objects365.lamp)
        // Portrait: upright x → sensor 1 − y, upright y → sensor x. The tall upright box is wide in the sensor.
        #expect(abs(lamp.centerX - 0.5) < 1e-4)
        #expect(abs(lamp.centerY - 0.75) < 1e-4)
        #expect(abs(lamp.width - 0.4) < 1e-4)
        #expect(abs(lamp.height - 0.1) < 1e-4)
    }

    @Test func duplicateBoxesOfTheSameCategoryCollapse() {
        let a = ImageDetection(classID: DetectionTaxonomy.Objects365.cabinetShelf, score: 0.9, minX: 0.1, minY: 0.1, maxX: 0.5, maxY: 0.5)
        let b = ImageDetection(classID: DetectionTaxonomy.Objects365.nightstand, score: 0.6, minX: 0.11, minY: 0.1, maxX: 0.5, maxY: 0.52)
        let c = ImageDetection(classID: DetectionTaxonomy.Objects365.chair, score: 0.7, minX: 0.1, minY: 0.1, maxX: 0.5, maxY: 0.5)
        let kept = RoomObjectDetector.suppressDuplicates([b, a, c])
        #expect(kept.count == 2)
        #expect(kept.contains(a))
        #expect(kept.contains(c))
    }

    static func pixelBuffer(named name: String) -> CVPixelBuffer? {
        guard let url = Bundle(for: TestBundleToken.self).url(forResource: name, withExtension: "jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true, kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        CVPixelBufferCreate(nil, image.width, image.height, kCVPixelFormatType_32BGRA, attributes, &buffer)
        guard let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        )
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return buffer
    }
}

// MARK: - Orientation

struct SensorOrientationTests {

    @Test func orientationFollowsWorldUp() {
        #expect(SensorOrientation(upInCamera: [-1, 0, 0]) == .right)
        #expect(SensorOrientation(upInCamera: [1, 0.1, 0]) == .left)
        #expect(SensorOrientation(upInCamera: [0.2, 0.9, 0]) == .up)
        #expect(SensorOrientation(upInCamera: [0, -1, 0]) == .down)
    }

    @Test func portraitCornersMapToTheSensorImage() {
        // Upright = sensor turned 90° clockwise: the upright top-left was the sensor's bottom-left.
        #expect(SensorOrientation.right.sensorPoint(fromUpright: [0, 0]) == [0, 1])
        #expect(SensorOrientation.right.sensorPoint(fromUpright: [1, 0]) == [0, 0])
        #expect(SensorOrientation.right.sensorPoint(fromUpright: [1, 1]) == [1, 0])
        #expect(SensorOrientation.left.sensorPoint(fromUpright: [0, 0]) == [1, 0])
        #expect(SensorOrientation.down.sensorPoint(fromUpright: [0.25, 0.75]) == [0.75, 0.25])
        #expect(SensorOrientation.up.sensorPoint(fromUpright: [0.3, 0.6]) == [0.3, 0.6])
    }
}

// MARK: - Lifting

struct ObjectLifterTests {
    /// A 256 × 192 depth map from a camera at the origin looking down −Z, with a wall at 3 m and,
    /// optionally, a nearer rectangle (an object) at `objectDepth` over a pixel range.
    static func frame(objectDepth: Float? = 1.5, objectPixels: (x: Range<Int>, y: Range<Int>) = (100..<156, 60..<132)) -> DepthFrame {
        let width = 256, height = 192
        var depth = [Float](repeating: 3, count: width * height)
        if let objectDepth {
            for y in objectPixels.y { for x in objectPixels.x { depth[y * width + x] = objectDepth } }
        }
        return DepthFrame(width: width, height: height, depth: depth, cameraTransform: matrix_identity_float4x4, fx: 200, fy: 200, cx: 128, cy: 96)
    }

    static func detection(_ id: Int, x: ClosedRange<Float>, y: ClosedRange<Float>, score: Float = 0.9) -> ImageDetection {
        ImageDetection(classID: id, score: score, minX: x.lowerBound, minY: y.lowerBound, maxX: x.upperBound, maxY: y.upperBound)
    }

    @Test func backProjectionMatchesThePinholeModel() {
        let frame = Self.frame()
        let point = frame.worldPoint(x: 228, y: 96, depth: 2)
        #expect(abs(point.x - 1) < 1e-4)
        #expect(abs(point.y) < 1e-4)
        #expect(abs(point.z + 2) < 1e-4)
    }

    @Test func takesTheNearLayerNotTheWallBehind() throws {
        let frame = Self.frame()
        // A box slightly bigger than the object, so it also covers wall.
        let box = Self.detection(DetectionTaxonomy.Objects365.cabinetShelf, x: (90 / 256)...(166 / 256), y: (50 / 192)...(142 / 192))
        let observation = try #require(ObjectLifter.lift(box, in: frame, walls: [], floorY: nil))
        let depths = observation.points.map { -$0.z }
        #expect(depths.allSatisfy { abs($0 - 1.5) < 0.1 })
        // The object spans pixels 100–156 at 1.5 m: x from −0.21 to 0.21 m.
        let xs = observation.points.map(\.x)
        #expect(abs((xs.min() ?? 0) + 0.21) < 0.03)
        #expect(abs((xs.max() ?? 0) - 0.21) < 0.03)
    }

    @Test func nearestLayerIgnoresATinyForegroundSpeck() {
        var depths = [Float](repeating: 2.0, count: 200) + [Float](repeating: 3.0, count: 200)
        depths += [0.8, 0.8]
        let layer = ObjectLifter.nearestLayer(depths)
        #expect(layer.map { abs($0.lowerBound - 2.0) < 0.01 } == true)
    }

    @Test func flatWallItemsAreCastOntoTheWall() throws {
        let frame = Self.frame(objectDepth: nil)
        let wall = WallPlane(point: [0, 0, -3], normal: [0, 0, 1], halfLength: 3, minY: -1.5, maxY: 1.5)
        // 0.2 of the image wide at 3 m = 51.2 px / 200 px · 3 m ≈ 0.77 m.
        let mirror = Self.detection(DetectionTaxonomy.Objects365.mirror, x: 0.4...0.6, y: 0.3...0.7)
        let observation = try #require(ObjectLifter.lift(mirror, in: frame, walls: [wall], floorY: nil))
        #expect(observation.wallNormal == [0, 0, 1])
        let onWall = observation.points.filter { abs($0.z + 3) < 0.001 }
        #expect(onWall.count == 5)
        let width = (onWall.map(\.x).max() ?? 0) - (onWall.map(\.x).min() ?? 0)
        #expect(abs(width - 0.768) < 0.01)
    }

    @Test func mirrorWithoutAWallIsNotGuessedFromItsReflection() {
        let frame = Self.frame(objectDepth: 5)
        let mirror = Self.detection(DetectionTaxonomy.Objects365.mirror, x: 0.4...0.6, y: 0.3...0.7)
        #expect(ObjectLifter.lift(mirror, in: frame, walls: [], floorY: nil) == nil)
    }
}

// MARK: - Tracking and box fitting

struct ObjectTrackerTests {
    static func observation(_ id: Int, center: SIMD3<Float>, size: SIMD3<Float>, score: Float = 0.8, camera: SIMD3<Float> = [0, 1.4, 3]) -> LiftedObservation {
        var points: [SIMD3<Float>] = []
        for i in 0...6 { for j in 0...6 { for k in 0...6 {
            points.append(center + size * (SIMD3(Float(i), Float(j), Float(k)) / 6 - 0.5))
        } } }
        return LiftedObservation(detectionClass: DetectionTaxonomy.classes[id]!, score: score, points: points, cameraPosition: camera)
    }

    @Test func repeatedSightingsBecomeOneConfirmedObject() {
        var tracker = ObjectTracker()
        let room = RoomFrame(floorY: 0, ceilingY: 2.6, dominantYaw: 0, walls: [])
        tracker.integrate([Self.observation(DetectionTaxonomy.Objects365.couch, center: [0, 0.4, 0], size: [2, 0.8, 0.9])], room: room)
        #expect(tracker.roomObjects(room: room).isEmpty)
        tracker.integrate([Self.observation(DetectionTaxonomy.Objects365.couch, center: [0.1, 0.4, -0.05], size: [2, 0.8, 0.9])], room: room)
        let objects = tracker.roomObjects(room: room)
        #expect(objects.count == 1)
        #expect(objects.first?.category == .sofa)
        #expect(tracker.objects.first?.hits == 2)
    }

    @Test func differentObjectsStaySeparate() {
        var tracker = ObjectTracker()
        let room = RoomFrame.unknown
        for _ in 0..<2 {
            tracker.integrate([
                Self.observation(DetectionTaxonomy.Objects365.chair, center: [0, 0.45, 0], size: [0.5, 0.9, 0.5]),
                Self.observation(DetectionTaxonomy.Objects365.chair, center: [1.5, 0.45, 0], size: [0.5, 0.9, 0.5]),
                Self.observation(DetectionTaxonomy.Objects365.diningTable, center: [0.75, 0.37, 0.8], size: [1.4, 0.75, 0.8]),
            ], room: room)
        }
        let objects = tracker.roomObjects(room: room)
        #expect(objects.filter { $0.category == .chair }.count == 2)
        #expect(objects.filter { $0.category == .table }.count == 1)
        #expect(objects.first { $0.category == .table }?.shapeHints?.tableKind == .dining)
    }

    @Test func aHighLampIsACeilingFixture() {
        let room = RoomFrame(floorY: 0, ceilingY: 2.6, dominantYaw: nil, walls: [])
        let pendant = Self.observation(DetectionTaxonomy.Objects365.lamp, center: [0, 2.2, 0], size: [0.4, 0.3, 0.4])
        let floorLamp = Self.observation(DetectionTaxonomy.Objects365.lamp, center: [0, 0.8, 0], size: [0.4, 1.6, 0.4])
        #expect(ObjectTracker.category(of: pendant, room: room) == .ceilingFixture)
        #expect(ObjectTracker.category(of: floorLamp, room: room) == .lamp)
        let standingFan = Self.observation(DetectionTaxonomy.Objects365.fan, center: [0, 0.6, 0], size: [0.4, 1.2, 0.4])
        #expect(ObjectTracker.category(of: standingFan, room: room) == nil)
    }

    @Test func overlappingConfusableCategoriesKeepTheStrongerOne() {
        var tracker = ObjectTracker()
        let room = RoomFrame.unknown
        for _ in 0..<3 {
            tracker.integrate([Self.observation(DetectionTaxonomy.Objects365.couch, center: [0, 0.4, 0], size: [2, 0.8, 0.9], score: 0.9)], room: room)
        }
        for _ in 0..<2 {
            tracker.integrate([Self.observation(DetectionTaxonomy.Objects365.chair, center: [0.6, 0.4, 0], size: [0.7, 0.8, 0.9], score: 0.6)], room: room)
        }
        let objects = tracker.roomObjects(room: room)
        #expect(objects.map(\.category) == [.sofa])
    }

    @Test func boxIsSquaredToTheRoomAndReachesTheFloor() throws {
        let yaw: Float = 0.5
        let (axisX, axisZ) = BoxFitter.axes(yaw: yaw)
        // A cabinet 1.0 wide, 0.45 deep, from 0.05 to 1.8 m (its lowest points weren't seen).
        var points: [SIMD3<Float>] = []
        for i in 0...10 { for j in 0...10 { for k in 0...10 {
            let a = (Float(i) / 10 - 0.5) * 1.0, b = (Float(k) / 10 - 0.5) * 0.45
            let ground = axisX * a + axisZ * b
            points.append([ground.x, 0.05 + Float(j) / 10 * 1.75, ground.y])
        } } }
        var tracker = ObjectTracker()
        let room = RoomFrame(floorY: 0, ceilingY: nil, dominantYaw: yaw, walls: [])
        let observation = LiftedObservation(detectionClass: DetectionTaxonomy.classes[DetectionTaxonomy.Objects365.cabinetShelf]!, score: 0.9, points: points, cameraPosition: [0, 1.4, 3])
        tracker.integrate([observation, observation], room: room)
        let box = try #require(tracker.roomObjects(room: room).first?.footprint)
        #expect(abs(box.yaw - yaw) < 1e-4)
        #expect(abs(box.halfWidth * 2 - 0.97) < 0.05)
        #expect(abs(box.halfDepth * 2 - 0.44) < 0.05)
        #expect(box.minY == 0)
        #expect(abs(box.maxY - 1.77) < 0.05)
    }

    @Test func frontOnlySofaGetsItsTypicalDepthButStopsAtTheWall() throws {
        // Only the sofa's front face was seen (z = 0), from a camera in front of it; a wall is 0.5 m behind.
        var points: [SIMD3<Float>] = []
        for i in 0...20 { for j in 0...8 { points.append([Float(i) / 10 - 1, 0.1 + Float(j) / 10, 0]) } }
        let wall = WallPlane(point: [0, 1.3, -0.5], normal: [0, 0, 1], halfLength: 3, minY: 0, maxY: 2.6)
        let room = RoomFrame(floorY: 0, ceilingY: 2.6, dominantYaw: 0, walls: [wall])
        let observation = LiftedObservation(detectionClass: DetectionTaxonomy.classes[DetectionTaxonomy.Objects365.couch]!, score: 0.9, points: points, cameraPosition: [0, 1.4, 3])
        var tracker = ObjectTracker()
        tracker.integrate([observation, observation], room: room)
        let box = try #require(tracker.roomObjects(room: room).first?.footprint)
        let depth = box.halfDepth * 2
        #expect(depth > 0.4)
        #expect(box.centerZ - box.halfDepth >= -0.5)
    }
}

// MARK: - Room layout

struct RoomLayoutEstimatorTests {
    /// A vertical rectangle on the wall line from `a` to `b`, from `bottom` to `top`.
    static func plane(_ kind: PlaneSnapshot.Kind, from a: SIMD2<Float>, to b: SIMD2<Float>, bottom: Float, top: Float, normal: SIMD2<Float>) -> PlaneSnapshot {
        PlaneSnapshot(kind: kind, isVertical: true, normal: [normal.x, 0, normal.y], boundary: [
            [a.x, bottom, a.y], [b.x, bottom, b.y], [b.x, top, b.y], [a.x, top, a.y],
        ])
    }

    static func floor(width: Float, depth: Float, y: Float) -> PlaneSnapshot {
        PlaneSnapshot(kind: .floor, isVertical: false, normal: [0, 1, 0], boundary: [
            [-width / 2, y, -depth / 2], [width / 2, y, -depth / 2], [width / 2, y, depth / 2], [-width / 2, y, depth / 2],
        ])
    }

    /// A 4 × 3 m room centered on the origin, scanned in patches that don't quite meet, with
    /// normals a few degrees off.
    static func room() -> [PlaneSnapshot] {
        let tilt: Float = 3 * .pi / 180
        return [
            floor(width: 3.2, depth: 2.2, y: -1.4),
            // North wall (z = −1.5), in two patches with a gap.
            plane(.wall, from: [-1.7, -1.5], to: [-0.2, -1.52], bottom: -1.0, top: 0.8, normal: [sin(tilt), cos(tilt)]),
            plane(.wall, from: [0.1, -1.5], to: [1.6, -1.49], bottom: -1.2, top: 0.6, normal: [0, 1]),
            // South wall (z = 1.5), normal flipped (ARKit can report either side).
            plane(.wall, from: [-1.6, 1.5], to: [1.7, 1.5], bottom: -1.0, top: 0.9, normal: [0, 1]),
            // East and west walls.
            plane(.wall, from: [2, -1.2], to: [2, 1.3], bottom: -1.1, top: 0.7, normal: [-cos(tilt), sin(tilt)]),
            plane(.other, from: [-2, -1.3], to: [-2, 1.2], bottom: -1.3, top: 0.8, normal: [1, 0]),
            // A window in the east wall and a door in the south wall.
            plane(.window, from: [1.98, -0.5], to: [1.98, 0.5], bottom: -0.4, top: 0.8, normal: [-1, 0]),
            plane(.door, from: [-1.2, 1.49], to: [-0.4, 1.49], bottom: -1.3, top: 0.65, normal: [0, -1]),
        ]
    }

    @Test func buildsASquaredClosedRoom() throws {
        let layout = RoomLayoutEstimator.estimate(planes: Self.room(), viewpoints: [[0, 0, 0], [0.5, 0, 0.3]])
        #expect(abs(layout.floorY + 1.4) < 1e-4)
        #expect(layout.walls.count == 4)
        let yaw = try #require(layout.dominantYaw)
        for wall in layout.walls {
            // Squared to the room's axes.
            let offAxis = atan2(sin(4 * (wall.yaw - yaw)), cos(4 * (wall.yaw - yaw)))
            #expect(abs(offAxis) < 1e-3)
            // Normals point into the room (toward the viewpoints).
            #expect(simd_dot(-wall.center, wall.normal) > 0)
            #expect(wall.minY == layout.floorY)
            #expect(abs(wall.maxY - (layout.floorY + RoomLayoutEstimator.defaultRoomHeight)) < 1e-4)
        }
        let lengths = layout.walls.map(\.length).sorted()
        // Corners joined: the walls span the full 4 × 3 m outline.
        #expect(abs(lengths[0] - 3) < 0.1 && abs(lengths[1] - 3) < 0.1)
        #expect(abs(lengths[2] - 4) < 0.1 && abs(lengths[3] - 4) < 0.1)
        let floor = try #require(layout.floor)
        #expect(abs(floor.footprintAreaSquareMeters - 12) < 0.6)
    }

    @Test func doorsAndWindowsSnapIntoTheirWalls() throws {
        let layout = RoomLayoutEstimator.estimate(planes: Self.room(), viewpoints: [[0, 0, 0]])
        let window = try #require(layout.openings.first { !$0.isDoor })
        let door = try #require(layout.openings.first { $0.isDoor })
        let east = try #require(layout.walls.first { $0.center.x > 1.5 })
        #expect(abs(simd_dot(window.center, east.normal) - east.offset) < 1e-3)
        #expect(abs(window.width - 1) < 0.05)
        #expect(door.minY == layout.floorY)
        let surfaces = layout.surfaces()
        #expect(surfaces.filter { if case .wall = $0.kind { return true } else { return false } }.count == 4)
        #expect(surfaces.contains { if case .floor = $0.kind { return true } else { return false } })
    }

    @Test func withoutAFloorPlaneTheFloorIsBelowTheCamera() {
        let layout = RoomLayoutEstimator.estimate(planes: [], viewpoints: [[0, 1.5, 0], [1, 1.4, 0]])
        #expect(abs(layout.floorY - (1.4 - 1.35)) < 1e-4)
        #expect(layout.walls.isEmpty)
    }
}

// MARK: - Hazards for detector-only categories

struct DetectedHazardTests {
    let wall = Fixtures.interiorWall(x: 0, z: -2)

    @Test func mirrorHazardReachesTheFloor() {
        let mirror = DetectedRoomObject(category: .mirror, confidence: .high, footprint: Fixtures.rect(x: 0, z: -1.95, w: 0.8, d: 0.04, minY: 1.0, maxY: 1.8))
        let hazards = HazardAssessmentEngine.generateHazards(objects: [mirror], surfaces: [wall], manualHazards: [], verifications: [:])
        let hazard = hazards.first { $0.relatedObjectID == mirror.id }
        #expect(hazard?.kind == .manualMirror)
        #expect(hazard?.footprint.minY == wall.footprint.minY)
    }

    @Test func smallPicturesAreNotHazards() {
        let small = DetectedRoomObject(category: .wallMounted, confidence: .high, footprint: Fixtures.rect(x: 0, z: -1.95, w: 0.25, d: 0.03, minY: 1.4, maxY: 1.6))
        let large = DetectedRoomObject(category: .wallMounted, confidence: .high, footprint: Fixtures.rect(x: 1, z: -1.95, w: 1.0, d: 0.03, minY: 1.2, maxY: 1.9))
        let hazards = HazardAssessmentEngine.generateHazards(objects: [small, large], surfaces: [wall], manualHazards: [], verifications: [:])
        #expect(!hazards.contains { $0.relatedObjectID == small.id })
        #expect(hazards.first { $0.relatedObjectID == large.id }?.kind == .manualHeavyDecor)
    }

    @Test func onlyTallLampsCanTopple() {
        let floorLamp = DetectedRoomObject(category: .lamp, confidence: .high, footprint: Fixtures.rect(x: 0, z: 0, w: 0.4, d: 0.4, minY: 0, maxY: 1.6))
        let tableLamp = DetectedRoomObject(category: .lamp, confidence: .high, footprint: Fixtures.rect(x: 2, z: 0, w: 0.3, d: 0.3, minY: 0.7, maxY: 1.2))
        let hazards = HazardAssessmentEngine.generateHazards(objects: [floorLamp, tableLamp], surfaces: [], manualHazards: [], verifications: [:])
        #expect(hazards.first { $0.relatedObjectID == floorLamp.id }?.kind == .tallFurnitureTipping)
        #expect(!hazards.contains { $0.relatedObjectID == tableLamp.id })
    }

    @Test func pianoIsATippingHazardAndCeilingLightsAreHangingObjects() {
        let piano = DetectedRoomObject(category: .piano, confidence: .high, footprint: Fixtures.rect(x: 0, z: 0, w: 1.5, d: 0.6, minY: 0, maxY: 1.25))
        let pendant = DetectedRoomObject(category: .ceilingFixture, confidence: .high, footprint: Fixtures.rect(x: 2, z: 0, w: 0.5, d: 0.5, minY: 2.0, maxY: 2.6))
        let hazards = HazardAssessmentEngine.generateHazards(objects: [piano, pendant], surfaces: [wall], manualHazards: [], verifications: [:])
        #expect(hazards.first { $0.relatedObjectID == piano.id }?.kind == .tallFurnitureTipping)
        let hanging = hazards.first { $0.relatedObjectID == pendant.id }
        #expect(hanging?.kind == .manualHangingObject)
        #expect(hanging?.footprint.minY == wall.footprint.minY)
    }
}
