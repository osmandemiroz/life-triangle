//
//  SpatialScanProcessor.swift
//  life-triangle
//
//  Does the scan's heavy work off the main thread: runs the detector on a
//  camera frame, places each detection in the room with the depth map, fuses
//  it into the tracked objects, and keeps the room layout (and any stairs in
//  it) up to date as ARKit finds more planes. One frame at a time; the engine
//  skips frames while busy.
//

import ARKit
import Foundation
import OSLog

/// One camera frame's inputs, copied out of an `ARFrame` on the main thread. The pixel buffer
/// isn't marked Sendable, but it is handed over once and only read afterwards.
nonisolated struct ScanFrameInput: @unchecked Sendable {
    let image: CVPixelBuffer
    let depth: DepthFrame
    let orientation: SensorOrientation
}

/// What the live scan screen shows.
nonisolated struct ScanProgress: Sendable {
    var layout: RoomLayout
    var objects: [DetectedRoomObject]
}

actor SpatialScanProcessor {
    private let detector: RoomObjectDetector
    private var tracker = ObjectTracker()
    private var planes: [PlaneSnapshot] = []
    private var viewpoints: [SIMD3<Float>] = []
    private(set) var layout = RoomLayout.empty
    /// The layout's stairs as room objects, keeping their ids from one layout update to the next.
    private var stairs: [DetectedRoomObject] = []
    private var processedFrames = 0
    private var detectionTime: Duration = .zero

    init() throws {
        detector = try RoomObjectDetector()
    }

    /// Replaces the planes ARKit has found and re-estimates the room shell.
    func updateLayout(planes: [PlaneSnapshot], viewpoint: SIMD3<Float>) -> RoomLayout {
        self.planes = planes
        if viewpoints.last.map({ simd_distance($0, viewpoint) > 0.25 }) ?? true {
            viewpoints.append(viewpoint)
        }
        layout = RoomLayoutEstimator.estimate(planes: planes, viewpoints: viewpoints)
        stairs = Self.stairObjects(for: layout.stairs, previous: stairs)
        return layout
    }

    /// Detects, places, and fuses the objects in one frame.
    func process(_ input: ScanFrameInput) -> ScanProgress {
        let start = ContinuousClock.now
        let detections: [ImageDetection]
        do {
            detections = try detector.detect(in: input.image, orientation: input.orientation)
        } catch {
            AppLog.scan.error("Object detection failed: \(error.localizedDescription, privacy: .public)")
            detections = []
        }
        detectionTime += ContinuousClock.now - start
        processedFrames += 1

        let room = layout.roomFrame
        let hasFloor = !planes.filter { $0.kind == .floor }.isEmpty
        let observations = detections.compactMap {
            ObjectLifter.lift($0, in: input.depth, walls: room.walls, floorY: hasFloor ? room.floorY : nil)
        }
        tracker.integrate(observations, room: room)
        return ScanProgress(layout: layout, objects: tracker.roomObjects(room: room) + stairs)
    }

    /// The finished room: its shell, and the objects inside it.
    func finish() -> RoomScanOutput {
        let room = layout.roomFrame
        let objects = Self.insideRoom(tracker.roomObjects(room: room) + stairs, floor: layout.floor)
        if processedFrames > 0 {
            let average = detectionTime / processedFrames
            AppLog.scan.info("Scan finished: \(self.processedFrames, privacy: .public) frames analyzed (detector average \(average.formatted(.units(allowed: [.milliseconds])), privacy: .public)), \(self.layout.walls.count, privacy: .public) walls, \(objects.count, privacy: .public) objects.")
        }
        return RoomScanOutput(
            surfaces: layout.surfaces(),
            objects: objects,
            suggestedRoomName: RoomScanOutput.suggestedName(for: objects.map(\.category))
        )
    }

    /// Stairs as room objects. Each keeps the id of the flight it overlaps from the last update, so
    /// the live overlay moves its box instead of counting it as a new find.
    static func stairObjects(for runs: [StairRun], previous: [DetectedRoomObject]) -> [DetectedRoomObject] {
        var unmatched = previous
        return runs.map { run in
            let match = unmatched.firstIndex { BoxFitter.overlapRatio($0.footprint, run.footprint) > 0.25 }
            return run.roomObject(id: match.map { unmatched.remove(at: $0).id } ?? UUID())
        }
    }

    /// Drops objects seen through a doorway, well outside the room's walls.
    static func insideRoom(_ objects: [DetectedRoomObject], floor: OrientedRect2D?) -> [DetectedRoomObject] {
        guard let floor else { return objects }
        let grown = floor.expanded(by: 0.4)
        return objects.filter { grown.containsPoint(x: $0.footprint.centerX, z: $0.footprint.centerZ) }
    }
}

nonisolated enum ScanFrameCapture {

    /// Copies what the processor needs out of a frame, or nil without depth or good tracking.
    static func input(from frame: ARFrame) -> ScanFrameInput? {
        guard case .normal = frame.camera.trackingState,
              let depthData = frame.smoothedSceneDepth ?? frame.sceneDepth,
              let depth = copyDepth(depthData.depthMap, confidence: depthData.confidenceMap) else { return nil }
        let camera = frame.camera
        let depthFrame = DepthFrame(
            width: depth.width, height: depth.height, depth: depth.values,
            cameraTransform: camera.transform, intrinsics: camera.intrinsics,
            imageWidth: Float(camera.imageResolution.width), imageHeight: Float(camera.imageResolution.height)
        )
        // World up in the camera's own frame decides which way the image is upright.
        let rotation = simd_float3x3(
            SIMD3(camera.transform.columns.0.x, camera.transform.columns.0.y, camera.transform.columns.0.z),
            SIMD3(camera.transform.columns.1.x, camera.transform.columns.1.y, camera.transform.columns.1.z),
            SIMD3(camera.transform.columns.2.x, camera.transform.columns.2.y, camera.transform.columns.2.z)
        )
        let upInCamera = rotation.transpose * SIMD3<Float>(0, 1, 0)
        return ScanFrameInput(image: frame.capturedImage, depth: depthFrame, orientation: SensorOrientation(upInCamera: upInCamera))
    }

    /// The planes ARKit has found so far.
    static func planes(in frame: ARFrame) -> [PlaneSnapshot] {
        frame.anchors.compactMap { anchor -> PlaneSnapshot? in
            guard let plane = anchor as? ARPlaneAnchor else { return nil }
            let transform = plane.transform
            let boundary = plane.geometry.boundaryVertices.map { vertex -> SIMD3<Float> in
                let world = transform * SIMD4(vertex, 1)
                return SIMD3(world.x, world.y, world.z)
            }
            return PlaneSnapshot(
                kind: kind(of: plane.classification),
                isVertical: plane.alignment == .vertical,
                normal: SIMD3(transform.columns.1.x, transform.columns.1.y, transform.columns.1.z),
                boundary: boundary
            )
        }
    }

    static func kind(of classification: ARPlaneAnchor.Classification) -> PlaneSnapshot.Kind {
        switch classification {
        case .wall: return .wall
        case .floor: return .floor
        case .ceiling: return .ceiling
        case .door: return .door
        case .window: return .window
        case .table: return .table
        case .seat: return .seat
        default: return .other
        }
    }

    /// The depth map at full resolution, with low-confidence readings replaced by NaN.
    static func copyDepth(_ buffer: CVPixelBuffer, confidence: CVPixelBuffer?) -> (values: [Float], width: Int, height: Int)? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        if let confidence { CVPixelBufferLockBaseAddress(confidence, .readOnly) }
        defer { if let confidence { CVPixelBufferUnlockBaseAddress(confidence, .readOnly) } }

        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_DepthFloat32,
              let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let confidenceBase = confidence.flatMap { CVPixelBufferGetBaseAddress($0) }?.assumingMemoryBound(to: UInt8.self)
        let confidenceStride = confidence.map { CVPixelBufferGetBytesPerRow($0) } ?? 0
        let minimum = UInt8(ARConfidenceLevel.medium.rawValue)

        var values = [Float](repeating: .nan, count: width * height)
        for y in 0..<height {
            let row = (base + y * stride).assumingMemoryBound(to: Float32.self)
            for x in 0..<width {
                if let confidenceBase, confidenceBase[y * confidenceStride + x] < minimum { continue }
                values[y * width + x] = row[x]
            }
        }
        return (values, width, height)
    }
}
