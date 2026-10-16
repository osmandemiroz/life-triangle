//
//  SpatialScanEngine.swift
//  life-triangle
//
//  The app's own room scanner, used instead of RoomPlan by default. ARKit
//  provides the camera pose, LiDAR depth, classified planes, and a fused,
//  classified LiDAR mesh of the room; the bundled detector recognizes what
//  is in it. A few times a second the current frame goes to
//  `SpatialScanProcessor`, whose detections vote on the mesh; about once a
//  second the mesh and planes go too, and the room shell and the objects in
//  the mesh are re-estimated. The overlay shows objects once they're
//  established, refining their boxes as more of them is seen.
//
//  Like the RoomPlan scanner, it captures the session's `ARWorldMap` at the
//  end (overlays later line up with the real room) and records keyframes so
//  the 3D model can take the room's real colors. Everything runs on device.
//

import ARKit
import Foundation
import OSLog
import RealityKit
import UIKit

@MainActor
@Observable
final class SpatialScanEngine: RoomScanEngine {

    @ObservationIgnored let arView: ARView
    var cameraView: UIView { arView }

    private(set) var scanState: RoomScanState = .idle
    private(set) var latestInstructionText: String?
    private(set) var wallCount = 0
    private(set) var windowCount = 0
    private(set) var objectCount = 0
    private(set) var recentFinds: [RoomObjectCategory] = []
    private(set) var output: RoomScanOutput?
    private(set) var worldMapData: Data?

    let frameRecorder = RoomFrameRecorder()

    @ObservationIgnored private var processor: SpatialScanProcessor?
    @ObservationIgnored private var overlay: ScanOverlay?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var appearanceTask: Task<RoomAppearanceAnalyzer.Result, Never>?
    /// Set when the user abandons a scan, so late results can't resurrect it.
    @ObservationIgnored private var isCancelled = false
    @ObservationIgnored private var lastAnalyzedTransform: simd_float4x4?
    @ObservationIgnored private var lastAnalyzedTime: ContinuousClock.Instant?
    @ObservationIgnored private var lastLayoutTime: ContinuousClock.Instant?
    @ObservationIgnored private var latestObjects: [DetectedRoomObject] = []
    @ObservationIgnored private var latestWalls: [WallSegment] = []
    @ObservationIgnored private var seenObjectIDs: Set<UUID> = []
    /// Each LiDAR mesh chunk's last-sent signature, so only changed chunks are copied.
    @ObservationIgnored private var meshSignatures: [UUID: Int] = [:]

    /// How often the loop looks at the camera.
    private static let tick: Duration = .milliseconds(200)
    /// How often the mesh and walls are re-analyzed.
    private static let layoutInterval: Duration = .milliseconds(1000)
    /// A frame is analyzed when the camera moved or turned this much since the last one…
    private static let minimumMove: Float = 0.06
    private static let minimumTurn: Float = 5 * .pi / 180
    /// …or when this long has passed anyway.
    private static let maximumInterval: Duration = .milliseconds(1500)

    /// Whether this device has the LiDAR depth the scanner needs.
    static var isSupported: Bool {
        ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
    }

    init() {
        arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        arView.renderOptions = [.disableMotionBlur, .disableDepthOfField, .disablePersonOcclusion, .disableGroundingShadows, .disableFaceMesh, .disableHDR]
    }

    func startSession() {
        guard Self.isSupported else {
            scanState = .failed(String(localized: "This device doesn't have the LiDAR scanner room scanning needs."))
            return
        }
        isCancelled = false
        output = nil
        worldMapData = nil
        wallCount = 0
        windowCount = 0
        objectCount = 0
        recentFinds = []
        latestInstructionText = nil
        latestObjects = []
        latestWalls = []
        seenObjectIDs = []
        lastAnalyzedTransform = nil
        lastAnalyzedTime = nil
        lastLayoutTime = nil
        meshSignatures = [:]
        appearanceTask?.cancel()
        appearanceTask = nil
        loop?.cancel()
        processor = nil
        if overlay == nil { overlay = ScanOverlay(scene: arView.scene) }
        overlay?.removeAll()
        scanState = .scanning

        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
            configuration.sceneReconstruction = .meshWithClassification
        }
        configuration.frameSemantics.insert(.sceneDepth)
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            configuration.frameSemantics.insert(.smoothedSceneDepth)
        }
        configuration.isLightEstimationEnabled = true
        configuration.environmentTexturing = .none
        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])

        let session = arView.session
        Task {
            await frameRecorder.reset()
            guard scanState == .scanning else { return }
            frameRecorder.start(session: session)
        }
        loop = Task { [weak self] in
            // Loading the model takes a moment; do it off the main thread while tracking starts.
            let loaded = await Task.detached(priority: .userInitiated) { () -> Result<SpatialScanProcessor, Error> in
                Result { try SpatialScanProcessor() }
            }.value
            guard let self, !Task.isCancelled, self.scanState == .scanning else { return }
            switch loaded {
            case .success(let processor):
                self.processor = processor
                await self.run(processor)
            case .failure(let error):
                AppLog.scan.error("The object detector couldn't be loaded: \(error.localizedDescription, privacy: .public)")
                self.arView.session.pause()
                self.scanState = .failed(String(localized: "The on-device object detector couldn't be loaded."))
            }
        }
    }

    func finishSession() {
        guard scanState == .scanning else { return }
        scanState = .processing
        loop?.cancel()
        loop = nil
        frameRecorder.stop()
        // The last planes and mesh ARKit has, copied out before any await so the frame isn't held.
        let finalGeometry = captureGeometry()
        Task {
            if let processor, let geometry = finalGeometry {
                _ = await processor.updateGeometry(planes: geometry.planes, mesh: geometry.mesh, liveMeshIDs: geometry.liveMeshIDs, viewpoint: geometry.position)
            }
            worldMapData = await captureWorldMap()
            if worldMapData == nil {
                AppLog.scan.notice("No world map was available at the end of the scan; AR overlays will be unavailable for this room.")
            }
            guard !isCancelled else { return }
            arView.session.pause()
            guard let processor else {
                scanState = .failed(String(localized: "The scan ended before anything was measured."))
                return
            }
            let output = await processor.finish()
            guard !isCancelled else { return }
            #if DEBUG
            if UserDefaults.standard.bool(forKey: ScanCapture.enabledKey) {
                let capture = await processor.capture(output: output)
                Task.detached(priority: .utility) { capture.save() }
            }
            #endif
            self.output = output
            overlay?.update(objects: output.objects, walls: [])
            startAppearanceAnalysis(for: output)
            scanState = .completed
        }
    }

    func cancelSession() {
        isCancelled = true
        loop?.cancel()
        loop = nil
        frameRecorder.stop()
        appearanceTask?.cancel()
        appearanceTask = nil
        if scanState == .scanning || scanState == .processing {
            arView.session.pause()
        }
        overlay?.removeAll()
        scanState = .idle
    }

    func appearance() async -> RoomAppearanceAnalyzer.Result? {
        await appearanceTask?.value
    }

    // MARK: Scan loop

    private func run(_ processor: SpatialScanProcessor) async {
        while !Task.isCancelled, scanState == .scanning {
            try? await Task.sleep(for: Self.tick)
            guard !Task.isCancelled, scanState == .scanning else { return }
            let now = ContinuousClock.now

            // Everything is copied out of the frame here, so no ARFrame is held across an await.
            guard let snapshot = captureSnapshot(at: now) else { continue }
            latestInstructionText = snapshot.instruction

            if let geometry = snapshot.geometry {
                lastLayoutTime = now
                let progress = await processor.updateGeometry(planes: geometry.planes, mesh: geometry.mesh, liveMeshIDs: geometry.liveMeshIDs, viewpoint: snapshot.position)
                guard scanState == .scanning else { return }
                apply(progress.layout)
                apply(progress)
            }
            if let input = snapshot.input {
                lastAnalyzedTime = now
                lastAnalyzedTransform = input.depth.cameraTransform
                let progress = await processor.process(input)
                guard scanState == .scanning else { return }
                apply(progress)
            }
        }
    }

    private struct Snapshot {
        var position: SIMD3<Float>
        var instruction: String
        var geometry: Geometry?
        var input: ScanFrameInput?
    }

    private struct Geometry {
        var planes: [PlaneSnapshot]
        var mesh: [MeshChunk]
        var liveMeshIDs: Set<UUID>
        var position: SIMD3<Float>
    }

    /// The current planes and the mesh chunks that changed since last time.
    private func captureGeometry() -> Geometry? {
        guard let frame = arView.session.currentFrame else { return nil }
        let mesh = ScanFrameCapture.meshChunks(in: frame, signatures: &meshSignatures)
        return Geometry(planes: ScanFrameCapture.planes(in: frame), mesh: mesh.changed, liveMeshIDs: mesh.live, position: Self.position(of: frame.camera.transform))
    }

    private func captureSnapshot(at now: ContinuousClock.Instant) -> Snapshot? {
        guard let frame = arView.session.currentFrame else { return nil }
        let transform = frame.camera.transform
        var snapshot = Snapshot(position: Self.position(of: transform), instruction: instruction(for: frame))
        if lastLayoutTime.map({ now - $0 >= Self.layoutInterval }) ?? true {
            let mesh = ScanFrameCapture.meshChunks(in: frame, signatures: &meshSignatures)
            snapshot.geometry = Geometry(planes: ScanFrameCapture.planes(in: frame), mesh: mesh.changed, liveMeshIDs: mesh.live, position: snapshot.position)
        }
        if shouldAnalyze(transform, at: now) {
            snapshot.input = ScanFrameCapture.input(from: frame)
        }
        return snapshot
    }

    private func shouldAnalyze(_ transform: simd_float4x4, at now: ContinuousClock.Instant) -> Bool {
        guard let previous = lastAnalyzedTransform, let time = lastAnalyzedTime else { return true }
        if now - time >= Self.maximumInterval { return true }
        let moved = simd_distance(Self.position(of: transform), Self.position(of: previous))
        let forward = -SIMD3(transform.columns.2.x, transform.columns.2.y, transform.columns.2.z)
        let previousForward = -SIMD3(previous.columns.2.x, previous.columns.2.y, previous.columns.2.z)
        let turned = acos(min(max(simd_dot(forward, previousForward), -1), 1))
        return moved > Self.minimumMove || turned > Self.minimumTurn
    }

    private func apply(_ layout: RoomLayout) {
        wallCount = layout.walls.count
        windowCount = layout.windowCount
        latestWalls = layout.walls
        overlay?.update(objects: latestObjects, walls: latestWalls)
    }

    private func apply(_ progress: ScanProgress) {
        objectCount = progress.objects.count
        latestObjects = progress.objects
        for object in progress.objects where !seenObjectIDs.contains(object.id) {
            seenObjectIDs.insert(object.id)
            recentFinds.removeAll { $0 == object.category }
            recentFinds.insert(object.category, at: 0)
        }
        if recentFinds.count > 4 { recentFinds.removeLast(recentFinds.count - 4) }
        overlay?.update(objects: latestObjects, walls: latestWalls)
    }

    // MARK: Coaching

    private func instruction(for frame: ARFrame) -> String {
        switch frame.camera.trackingState {
        case .notAvailable:
            return String(localized: "Keep scanning")
        case .limited(let reason):
            switch reason {
            case .excessiveMotion: return String(localized: "Move more slowly")
            case .insufficientFeatures: return String(localized: "Point at a more detailed surface")
            default: return String(localized: "Move your phone slowly to get started")
            }
        case .normal:
            break
        }
        if let light = frame.lightEstimate, light.ambientIntensity < 250 {
            return String(localized: "Turn on more lights")
        }
        if let depth = frame.sceneDepth, let distance = Self.centerDistance(depth.depthMap), distance < 0.45 {
            return String(localized: "Move slightly away from the wall")
        }
        if wallCount < 3 {
            return String(localized: "Point the camera at each wall in turn")
        }
        if objectCount == 0 {
            return String(localized: "Point at furniture, lamps, mirrors, and pictures")
        }
        return String(localized: "Walk around large furniture to measure its full size")
    }

    /// The depth at the middle of the depth map, m.
    private static func centerDistance(_ buffer: CVPixelBuffer) -> Float? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_DepthFloat32,
              let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let row = (base + CVPixelBufferGetHeight(buffer) / 2 * CVPixelBufferGetBytesPerRow(buffer)).assumingMemoryBound(to: Float32.self)
        let value = row[CVPixelBufferGetWidth(buffer) / 2]
        return value.isFinite && value > 0 ? value : nil
    }

    // MARK: Finishing

    private func startAppearanceAnalysis(for output: RoomScanOutput) {
        let recorder = frameRecorder
        appearanceTask = Task {
            let keyframes = await recorder.keyframes()
            let result = await RoomAppearanceAnalyzer.analyze(objects: output.objects, surfaces: output.surfaces, keyframes: keyframes)
            AppLog.scan.info("Measured colors for \(result.objects.count, privacy: .public) of \(output.objects.count, privacy: .public) objects from \(keyframes.count, privacy: .public) frames.")
            return result
        }
    }

    private func captureWorldMap() async -> Data? {
        let session = arView.session
        return await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
            session.getCurrentWorldMap { @Sendable worldMap, _ in
                continuation.resume(returning: worldMap.flatMap { WorldRelocalizationManager.archive(worldMap: $0) })
            }
        }
    }

    private static func position(of transform: simd_float4x4) -> SIMD3<Float> {
        SIMD3(transform.columns.3.x, transform.columns.3.y, transform.columns.3.z)
    }
}
