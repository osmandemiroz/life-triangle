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

    /// Rotates `label` (yaw only, so text stays upright) to face `cameraTransform`, and fades
    /// it out beyond `SafetyHeuristics.labelFadeEndDistance`.
    static func updateFacing(_ label: Entity, cameraTransform: Transform, distance: Float) {
        guard let parent = label.parent else { return }
        let labelWorldPosition = label.position(relativeTo: nil)
        let toCamera = SIMD2<Float>(cameraTransform.translation.x - labelWorldPosition.x, cameraTransform.translation.z - labelWorldPosition.z)
        if simd_length(toCamera) > 0.001 {
            let yaw = atan2(toCamera.x, toCamera.y)
            let parentWorldYaw = parent.orientation(relativeTo: nil).angle * (parent.orientation(relativeTo: nil).axis.y >= 0 ? 1 : -1)
            label.setOrientation(simd_quatf(angle: yaw - parentWorldYaw, axis: [0, 1, 0]), relativeTo: parent)
        }

        let start = SafetyHeuristics.labelFadeStartDistance
        let end = SafetyHeuristics.labelFadeEndDistance
        let visible: Bool
        if distance <= start {
            visible = true
        } else if distance >= end {
            visible = false
        } else {
            visible = true
        }
        label.isEnabled = visible
    }
}
