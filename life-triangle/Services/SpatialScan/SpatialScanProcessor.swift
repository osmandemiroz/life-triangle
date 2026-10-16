//
//  SpatialScanProcessor.swift
//  life-triangle
//
//  Does the scan's heavy work off the main thread, in two rhythms:
//
//  - A few times a second, a camera frame goes through the detector, and its
//    boxes vote on the fused mesh voxels the depth sensor confirms are
//    visible (`MeshMap.vote`). Flat wall items and ceiling fixtures, which
//    blend into the wall and ceiling mesh, are placed from the image instead
//    (`ObjectLifter` + `ObjectTracker`).
//  - About once a second, the latest LiDAR mesh and planes come in: the room
//    shell (and any stairs) is re-estimated, the mesh is segmented into named
//    objects (`ObjectSegmenter`), each is fitted with a box against the walls
//    (`BoxFitter.meshBox`), and the boxes refine the tracked objects
//    (`SceneObjectTracker`), which only shows an object once it's established.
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
    /// Flat wall items, ceiling fixtures, and wall-mounted TVs, placed from the image.
    private var imageTracker = ObjectTracker()
    /// Everything else, found in the mesh.
    private var sceneTracker = SceneObjectTracker()
    private(set) var meshMap = MeshMap()
    private(set) var planes: [PlaneSnapshot] = []
    private(set) var viewpoints: [SIMD3<Float>] = []
    private(set) var layout = RoomLayout.empty
    /// The layout's stairs as room objects, keeping their ids from one layout update to the next.
    private var stairs: [DetectedRoomObject] = []
    private var processedFrames = 0
    private var detectionTime: Duration = .zero
    private var segmentationTime: Duration = .zero
    private var segmentations = 0

    init() throws {
        detector = try RoomObjectDetector()
    }

    /// Takes the latest planes and mesh, re-estimates the room shell, and re-finds the objects in the mesh.
    func updateGeometry(planes: [PlaneSnapshot], mesh: [MeshChunk], liveMeshIDs: Set<UUID>, viewpoint: SIMD3<Float>) -> ScanProgress {
        self.planes = planes
        if viewpoints.last.map({ simd_distance($0, viewpoint) > 0.25 }) ?? true {
            viewpoints.append(viewpoint)
        }
        layout = RoomLayoutEstimator.estimate(planes: planes, viewpoints: viewpoints)
        stairs = Self.stairObjects(for: layout.stairs, previous: stairs)
        meshMap.update(mesh, keeping: liveMeshIDs)
        refreshSceneObjects(final: false)
        return ScanProgress(layout: layout, objects: currentObjects())
    }

    /// Detects the objects in one frame and lets it vote on the mesh.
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
        meshMap.vote(detections, frame: input.depth, orientation: input.orientation, floorY: hasFloor ? room.floorY : nil)

        let fromImage = detections.filter { detection in
            guard let detectionClass = detection.detectionClass else { return false }
            return !detectionClass.isMeasuredFromMesh || detectionClass.category == .television
        }
        let observations = fromImage.compactMap {
            ObjectLifter.lift($0, in: input.depth, walls: room.walls, floorY: hasFloor ? room.floorY : nil)
        }
        imageTracker.integrate(observations, room: room)
        return ScanProgress(layout: layout, objects: currentObjects())
    }

    /// The finished room: its shell, and the objects inside it.
    func finish() -> RoomScanOutput {
        refreshSceneObjects(final: true)
        let objects = Self.insideRoom(currentObjects(), floor: layout.floor)
        if processedFrames > 0 {
            let detection = detectionTime / processedFrames
            let segmentation = segmentations > 0 ? segmentationTime / segmentations : .zero
            AppLog.scan.info("Scan finished: \(self.processedFrames, privacy: .public) frames analyzed (detector \(detection.formatted(.units(allowed: [.milliseconds])), privacy: .public) avg), \(self.meshMap.voxels.count, privacy: .public) mesh voxels (segmentation \(segmentation.formatted(.units(allowed: [.milliseconds])), privacy: .public) avg), \(self.layout.walls.count, privacy: .public) walls, \(objects.count, privacy: .public) objects.")
        }
        return RoomScanOutput(
            surfaces: layout.surfaces(),
            objects: objects,
            suggestedRoomName: RoomScanOutput.suggestedName(for: objects.map(\.category))
        )
    }

    /// Everything needed to replay this scan's object finding offline.
    func capture(output: RoomScanOutput) -> ScanCapture {
        ScanCapture(map: meshMap, planes: planes, viewpoints: viewpoints, output: output)
    }

    private func refreshSceneObjects(final: Bool) {
        guard !meshMap.isEmpty else { return }
        let start = ContinuousClock.now
        let inside = viewpoints.isEmpty ? nil : viewpoints.reduce(.zero, +) / Float(viewpoints.count)
        sceneTracker.update(SceneMeasurer.measure(meshMap, layout: layout, inside: inside), final: final)
        segmentationTime += ContinuousClock.now - start
        segmentations += 1
    }

    /// What the scan has established so far: objects from the mesh, wall and ceiling items from the
    /// image, a wall-mounted TV from the image only when the mesh didn't find one there, and stairs.
    private func currentObjects() -> [DetectedRoomObject] {
        let scene = sceneTracker.confirmed.map { track in
            DetectedRoomObject(
                id: track.id, category: track.category,
                confidence: track.labeledFrames >= 6 && track.labelShare >= 0.6 ? .high : (track.labeledFrames >= 4 ? .medium : .low),
                footprint: track.box, shapeHints: DetectionTaxonomy.classes[track.classID]?.hints
            )
        }
        let image = imageTracker.roomObjects(room: layout.roomFrame).filter { object in
            guard object.category == .television else { return true }
            return !scene.contains { $0.category == .television && BoxFitter.overlapRatio($0.footprint, object.footprint.expanded(by: 0.2)) > 0.1 }
        }
        return scene + image + stairs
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

    /// The LiDAR mesh chunks whose geometry changed since `signatures` (updated in place), and the
    /// ids of every chunk ARKit still has.
    static func meshChunks(in frame: ARFrame, signatures: inout [UUID: Int]) -> (changed: [MeshChunk], live: Set<UUID>) {
        var changed: [MeshChunk] = []
        var live = Set<UUID>()
        for case let anchor as ARMeshAnchor in frame.anchors {
            live.insert(anchor.identifier)
            let geometry = anchor.geometry
            let t = anchor.transform.columns.3
            var hasher = Hasher()
            hasher.combine(geometry.vertices.count)
            hasher.combine(geometry.faces.count)
            hasher.combine(Int(t.x * 1000))
            hasher.combine(Int(t.y * 1000))
            hasher.combine(Int(t.z * 1000))
            let signature = hasher.finalize()
            guard signatures[anchor.identifier] != signature else { continue }
            signatures[anchor.identifier] = signature
            changed.append(meshChunk(from: anchor, signature: signature))
        }
        for id in signatures.keys where !live.contains(id) { signatures[id] = nil }
        return (changed, live)
    }

    static func meshChunk(from anchor: ARMeshAnchor, signature: Int) -> MeshChunk {
        let geometry = anchor.geometry
        let source = geometry.vertices
        var vertices = [SIMD3<Float>](repeating: .zero, count: source.count)
        let base = source.buffer.contents().advanced(by: source.offset)
        for index in 0..<source.count {
            let pointer = base.advanced(by: index * source.stride).assumingMemoryBound(to: Float.self)
            vertices[index] = SIMD3(pointer[0], pointer[1], pointer[2])
        }
        // Each face's classification, given to its three vertices.
        var classes = [UInt8](repeating: 0, count: source.count)
        if let classification = geometry.classification, geometry.faces.indexCountPerPrimitive == 3 {
            let faces = geometry.faces
            let classBase = classification.buffer.contents().advanced(by: classification.offset)
            let indexBase = faces.buffer.contents()
            for face in 0..<faces.count {
                let meshClass = classBase.advanced(by: face * classification.stride).assumingMemoryBound(to: UInt8.self).pointee
                guard meshClass != 0 else { continue }
                for corner in 0..<3 {
                    let offset = (face * 3 + corner) * faces.bytesPerIndex
                    let index = faces.bytesPerIndex == 4
                        ? Int(indexBase.advanced(by: offset).assumingMemoryBound(to: UInt32.self).pointee)
                        : Int(indexBase.advanced(by: offset).assumingMemoryBound(to: UInt16.self).pointee)
                    if index < classes.count { classes[index] = meshClass }
                }
            }
        }
        return MeshChunk(id: anchor.identifier, signature: signature, transform: anchor.transform, vertices: vertices, vertexClasses: classes)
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
