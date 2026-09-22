//
//  RoomDollhouseView.swift
//  life-triangle
//
//  A lightweight, real (non-AR, model-viewer-mode RealityKit) 3D preview of
//  the scanned room for the Review screen (spec §22 Screen 4). Built directly
//  from stored surface/object footprints — no fabricated geometry.
//

import RealityKit
import SwiftUI
import UIKit

struct RoomDollhouseView: UIViewRepresentable {
    let surfaces: [DetectedSurface]
    let objects: [DetectedRoomObject]

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        arView.environment.background = .color(.clear)
        buildScene(in: arView)
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        arView.addGestureRecognizer(pan)
        context.coordinator.arView = arView
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    private func buildScene(in arView: ARView) {
        let anchor = AnchorEntity(world: matrix_identity_float4x4)
        arView.scene.addAnchor(anchor)

        for surface in surfaces { anchor.addChild(makeSurfaceEntity(surface)) }
        for object in objects { anchor.addChild(makeObjectEntity(object)) }

        let radius = boundingRadius()

        let cameraAnchor = Entity()
        cameraAnchor.name = "DollhouseCamera"
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = 42
        cameraAnchor.addChild(camera)
        cameraAnchor.position = [0, radius * 1.5, radius * 2.2]
        camera.look(at: [0, radius * 0.2, 0], from: cameraAnchor.position, relativeTo: nil)
        anchor.addChild(cameraAnchor)

        let light = DirectionalLight()
        light.light.intensity = 5000
        light.look(at: [0, 0, 0], from: [radius, radius * 2, radius], relativeTo: nil)
        anchor.addChild(light)
    }

    private func boundingRadius() -> Float {
        let footprints = surfaces.map(\.footprint) + objects.map(\.footprint)
        guard !footprints.isEmpty else { return 2 }
        let maxX = footprints.map { abs($0.centerX) + $0.halfWidth }.max() ?? 2
        let maxZ = footprints.map { abs($0.centerZ) + $0.halfDepth }.max() ?? 2
        return max(max(maxX, maxZ), 1.5)
    }

    private func makeSurfaceEntity(_ surface: DetectedSurface) -> Entity {
        let footprint = surface.footprint
        let color: UIColor
        switch surface.kind {
        case .wall: color = UIColor.white.withAlphaComponent(0.9)
        case .window: color = UIColor.cyan.withAlphaComponent(0.55)
        case .door: color = UIColor.systemBrown.withAlphaComponent(0.85)
        case .opening: color = UIColor.systemGray.withAlphaComponent(0.35)
        case .floor: color = UIColor.systemGray2.withAlphaComponent(0.5)
        case .other: color = UIColor.systemGray.withAlphaComponent(0.6)
        }
        return makeBox(footprint: footprint, color: color, cornerRadius: 0)
    }

    private func makeObjectEntity(_ object: DetectedRoomObject) -> Entity {
        makeBox(footprint: object.footprint, color: UIColor.systemTeal.withAlphaComponent(0.85), cornerRadius: 0.02)
    }

    private func makeBox(footprint: OrientedRect2D, color: UIColor, cornerRadius: Float) -> Entity {
        let size = SIMD3<Float>(
            max(footprint.halfWidth * 2, 0.05),
            max(footprint.verticalExtent, 0.05),
            max(footprint.halfDepth * 2, 0.05)
        )
        let mesh = MeshResource.generateBox(size: size, cornerRadius: cornerRadius)
        let material = SimpleMaterial(color: color, isMetallic: false)
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.transform.rotation = simd_quatf(angle: footprint.yaw, axis: [0, 1, 0])
        entity.transform.translation = [footprint.centerX, (footprint.minY + footprint.maxY) / 2, footprint.centerZ]
        return entity
    }

    @MainActor
    final class Coordinator: NSObject {
        weak var arView: ARView?
        private var yaw: Float = 0
        private var pitch: Float = 0.35

        @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let arView,
                  let anchor = arView.scene.anchors.first,
                  let cameraAnchor = anchor.children.first(where: { $0.name == "DollhouseCamera" })
            else { return }

            let translation = recognizer.translation(in: arView)
            yaw -= Float(translation.x) * 0.01
            pitch = max(-0.2, min(1.2, pitch + Float(translation.y) * 0.005))
            recognizer.setTranslation(.zero, in: arView)

            let radius = max(simd_length(cameraAnchor.position), 1.5)
            let x = radius * sin(yaw) * cos(pitch)
            let z = radius * cos(yaw) * cos(pitch)
            let y = radius * sin(pitch)
            cameraAnchor.position = [x, y, z]
            if let camera = cameraAnchor.children.first {
                camera.look(at: [0, 0, 0], from: cameraAnchor.position, relativeTo: nil)
            }
        }
    }
}
