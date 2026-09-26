//
//  ARSessionManager.swift
//  life-triangle
//
//  Owns the AR session behind the AR Safety Map and manual marker placement:
//  scene reconstruction, depth occlusion, and relocalization against the
//  world map captured with the room's scan (spec §6, §18, §28).
//
//  A room's geometry lives in the coordinate system of the AR session that
//  scanned it. A fresh session has an unrelated origin, so nothing may be
//  shown or placed until relocalization against the saved map succeeds.
//

import ARKit
import OSLog
import RealityKit

@MainActor
@Observable
final class ARSessionManager: NSObject {

    private(set) var trackingState: ARCamera.TrackingState = .notAvailable
    private(set) var relocalizationState: RelocalizationState = .notStarted
    let isSceneReconstructionSupported: Bool = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)

    /// Held strongly so a refreshed world map can still be captured while the view is being torn down.
    private var session: ARSession?

    /// True once overlays can be trusted to line up with the real room.
    var isAligned: Bool { relocalizationState == .succeeded }

    func start(in arView: ARView, savedWorldMapData: Data?) {
        session = arView.session
        arView.session.delegate = self

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic
        configuration.planeDetection = [.horizontal, .vertical]
        if isSceneReconstructionSupported {
            configuration.sceneReconstruction = .meshWithClassification
            arView.environment.sceneUnderstanding.options.insert(.occlusion)
        }

        if let savedWorldMapData, let worldMap = WorldRelocalizationManager.unarchive(savedWorldMapData) {
            configuration.initialWorldMap = worldMap
            relocalizationState = .relocalizing
        } else {
            relocalizationState = .noSavedMap
        }

        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    func stop() {
        session?.pause()
        session = nil
    }

    /// Captures the current world map for later relocalization, or nil if the session cannot
    /// provide one right now or was never aligned with the room (spec §28).
    func captureAlignedWorldMap() async -> Data? {
        guard isAligned, let session else { return nil }
        return await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
            session.getCurrentWorldMap { @Sendable worldMap, _ in
                continuation.resume(returning: worldMap.flatMap { WorldRelocalizationManager.archive(worldMap: $0) })
            }
        }
    }
}

extension ARSessionManager: ARSessionDelegate {
    nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        let trackingState = camera.trackingState
        Task { @MainActor in
            self.trackingState = trackingState
            switch trackingState {
            case .normal:
                if self.relocalizationState == .relocalizing {
                    self.relocalizationState = .succeeded
                }
            case .limited(.relocalizing):
                if self.relocalizationState != .succeeded && self.relocalizationState != .noSavedMap {
                    self.relocalizationState = .relocalizing
                }
            default:
                break
            }
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: any Error) {
        let message = error.localizedDescription
        Task { @MainActor in
            AppLog.ar.error("AR session failed: \(message, privacy: .public)")
            self.relocalizationState = .failed
        }
    }
}
