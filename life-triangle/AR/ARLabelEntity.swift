//
//  ARLabelEntity.swift
//  life-triangle
//
//  Floating text labels for AR zones: face the camera and fade with distance
//  to reduce clutter (spec §20). Facing/LOD updates are driven by a throttled
//  scene-update subscription in `SafetyARView`, never every raw frame.
//

import RealityKit
import UIKit
import simd

enum ARLabelEntity {

    /// Builds a small floating title/subtitle label, centered on its own origin.
    static func makeLabel(title: String, subtitle: String?) -> Entity {
        let container = Entity()
        container.name = "SafetyLabel"

        let titleEntity = textEntity(title, size: 0.045, alpha: 1.0)
        titleEntity.position.y = subtitle == nil ? 0 : 0.03
        container.addChild(titleEntity)

        if let subtitle {
            let subtitleEntity = textEntity(subtitle, size: 0.028, alpha: 0.85)
            subtitleEntity.position.y = -0.03
            container.addChild(subtitleEntity)
        }

        return container
    }

    private static func textEntity(_ text: String, size: Float, alpha: CGFloat) -> ModelEntity {
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.0008,
            font: .systemFont(ofSize: CGFloat(size), weight: .semibold),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byWordWrapping
        )
        let material = UnlitMaterial(color: UIColor.white.withAlphaComponent(alpha))
        let entity = ModelEntity(mesh: mesh, materials: [material])
        let extents = mesh.bounds.extents
        entity.position.x = -extents.x / 2
        return entity
    }

    /// Rotates `label` (yaw only, so text stays upright) to face `cameraTransform`, and hides
    /// it beyond `SafetyHeuristics.labelFadeEndDistance` to reduce clutter.
    static func updateFacing(_ label: Entity, cameraTransform: Transform, distance: Float) {
        let labelWorldPosition = label.position(relativeTo: nil)
        let toCamera = SIMD2<Float>(cameraTransform.translation.x - labelWorldPosition.x, cameraTransform.translation.z - labelWorldPosition.z)
        if simd_length(toCamera) > 0.001 {
            // Text meshes face +Z; rotating about world Y by this angle turns them toward the camera.
            let yaw = atan2(toCamera.x, toCamera.y)
            label.setOrientation(simd_quatf(angle: yaw, axis: [0, 1, 0]), relativeTo: nil)
        }
        label.isEnabled = distance < SafetyHeuristics.labelFadeEndDistance
    }
}
