//
//  ManualHazardPlacementView.swift
//  life-triangle
//
//  Tap-to-place AR marker for hazards (and protection points) RoomPlan
//  cannot reliably classify on its own — mirrors, glass furniture, hanging
//  objects (spec §8, §22 Screen 5).
//

import ARKit
import RealityKit
import SwiftUI

struct ManualHazardPlacementView: UIViewRepresentable {
    var markerColor: UIColor = .systemOrange
    @Binding var placedPosition: Vector3D?

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        let configuration = ARWorldTrackingConfiguration()
        configuration.planeDetection = [.horizontal, .vertical]
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
            configuration.sceneReconstruction = .meshWithClassification
        }
        arView.session.run(configuration)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        arView.addGestureRecognizer(tap)
        context.coordinator.arView = arView
        context.coordinator.placedPosition = $placedPosition
        context.coordinator.markerColor = markerColor
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.markerColor = markerColor
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        uiView.session.pause()
    }

    @MainActor
    final class Coordinator: NSObject {
        weak var arView: ARView?
        var placedPosition: Binding<Vector3D?>?
        var markerColor: UIColor = .systemOrange
        private var markerAnchor: AnchorEntity?

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            let point = recognizer.location(in: arView)
            let results = arView.raycast(from: point, allowing: .estimatedPlane, alignment: .any)
            guard let result = results.first else { return }

            markerAnchor?.removeFromParent()
            let anchor = AnchorEntity(world: result.worldTransform)
            anchor.addChild(makeMarker())
            arView.scene.addAnchor(anchor)
            markerAnchor = anchor

            let t = result.worldTransform.columns.3
            placedPosition?.wrappedValue = Vector3D(x: t.x, y: t.y, z: t.z)
        }

        private func makeMarker() -> Entity {
            let mesh = MeshResource.generateSphere(radius: 0.05)
            let material = UnlitMaterial(color: markerColor)
            return ModelEntity(mesh: mesh, materials: [material])
        }
    }
}
