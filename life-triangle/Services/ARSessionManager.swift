//
//  ARSessionManager.swift
//  life-triangle
//
//  Owns the AR session backing the Safety Map screen: scene reconstruction,
//  depth occlusion, and relocalization against a previously saved room
//  (spec §6, §18, §28).
//

import ARKit
import RealityKit

@MainActor
@Observable
final class ARSessionManager: NSObject {

    private(set) var trackingState: ARCamera.TrackingState = .notAvailable
    private(set) var relocalizationState: RelocalizationState = .notStarted
    let isSceneReconstructionSupported: Bool = ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)

    private weak var arView: ARView?

    func start(in arView: ARView, savedWorldMapData: Data?) {
        self.arView = arView
        arView.session.delegate = self

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic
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
        arView?.session.pause()
        arView = nil
    }

    /// Captures the current world map for later relocalization, or nil if the session cannot
    /// provide one right now (spec §28).
    func captureWorldMap() async -> Data? {
        guard let session = arView?.session else { return nil }
        return await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
            session.getCurrentWorldMap { worldMap, _ in
                guard let worldMap else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: WorldRelocalizationManager.archive(worldMap: worldMap))
            }
        }
    }
}

extension ARSessionManager: ARSessionDelegate {
    nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        Task { @MainActor in
            self.trackingState = camera.trackingState
            switch camera.trackingState {
            case .normal:
                if self.relocalizationState == .relocalizing {
                    self.relocalizationState = .succeeded
                }
            case .limited(.relocalizing):
                if self.relocalizationState != .succeeded {
                    self.relocalizationState = .relocalizing
                }
            default:
                break
            }
        }
    }

    nonisolated func session(_ session: ARSession, didFailWithError error: any Error) {
        Task { @MainActor in
            if self.relocalizationState == .relocalizing {
                self.relocalizationState = .failed
            }
        }
    }
}
