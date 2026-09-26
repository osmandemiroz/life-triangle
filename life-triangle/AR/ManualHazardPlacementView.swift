//
//  ManualHazardPlacementView.swift
//  life-triangle
//
//  Tap-to-place AR marker for hazards (and protection points) RoomPlan
//  cannot reliably classify on its own — mirrors, glass furniture, hanging
//  objects (spec §8, §22 Screen 5).
//
//  Markers are stored in the room's scan coordinates, so taps are only
//  accepted after the session has relocalized against the room's saved
//  world map (spec §28). Before that, a tap would record a position in an
//  unrelated coordinate system.
//

import ARKit
import RealityKit
import SwiftUI

struct ManualHazardPlacementView: UIViewRepresentable {
    let sessionManager: ARSessionManager
    let worldMapData: Data?
    var markerColor: UIColor = .systemOrange
    @Binding var placedPosition: Vector3D?

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        sessionManager.start(in: arView, savedWorldMapData: worldMapData)
        ARCoachingOverlayView.install(on: arView)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        arView.addGestureRecognizer(tap)
        context.coordinator.arView = arView
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.placedPosition = $placedPosition
        context.coordinator.markerColor = markerColor
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(sessionManager: sessionManager, placedPosition: $placedPosition, markerColor: markerColor)
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.sessionManager.stop()
    }

    @MainActor
    final class Coordinator: NSObject {
        weak var arView: ARView?
        let sessionManager: ARSessionManager
        var placedPosition: Binding<Vector3D?>
        var markerColor: UIColor
        private var markerAnchor: AnchorEntity?

        init(sessionManager: ARSessionManager, placedPosition: Binding<Vector3D?>, markerColor: UIColor) {
            self.sessionManager = sessionManager
            self.placedPosition = placedPosition
            self.markerColor = markerColor
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard sessionManager.isAligned, let arView else { return }
            let point = recognizer.location(in: arView)
            let results = arView.raycast(from: point, allowing: .estimatedPlane, alignment: .any)
            guard let result = results.first else { return }

            markerAnchor?.removeFromParent()
            let anchor = AnchorEntity(world: result.worldTransform)
            anchor.addChild(makeMarker())
            arView.scene.addAnchor(anchor)
            markerAnchor = anchor

            let t = result.worldTransform.columns.3
            placedPosition.wrappedValue = Vector3D(x: t.x, y: t.y, z: t.z)
        }

        private func makeMarker() -> Entity {
            let marker = Entity()
            let sphere = ModelEntity(mesh: .generateSphere(radius: 0.05), materials: [UnlitMaterial(color: markerColor)])
            sphere.position.y = 0.05
            let ring = ModelEntity(
                mesh: .generateCylinder(height: 0.004, radius: 0.18),
                materials: [UnlitMaterial(color: markerColor.withAlphaComponent(0.35))]
            )
            marker.addChild(ring)
            marker.addChild(sphere)
            return marker
        }
    }
}
