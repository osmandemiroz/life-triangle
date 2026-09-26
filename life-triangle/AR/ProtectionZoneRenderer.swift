//
//  ProtectionZoneRenderer.swift
//  life-triangle
//
//  Holographic treatment for recommended/potential protection zones: a
//  translucent floor footprint, four soft corner beams, and a floating
//  label. Calm and readable over real furniture — no game-like effects
//  (spec §18, §19).
//

import RealityKit
import UIKit
import simd

enum ProtectionZoneRenderer {

    static func makeEntity(for zone: ProtectionZoneResult, number: Int?) -> Entity {
        let root = Entity()
        root.name = "ProtectionZone"

        let color = tint(for: zone.type.tier)
        let footprint = zone.footprint
        let width = max(footprint.halfWidth * 2, 0.1)
        let depth = max(footprint.halfDepth * 2, 0.1)
        let beamHeight = min(max(footprint.verticalExtent, 0.4), 1.4)

        let floor = makeFloorPlane(width: width, depth: depth, color: color)
        floor.position = [0, 0.01, 0]
        floor.name = "floor"
        root.addChild(floor)

        for corner in cornerOffsets(width: width, depth: depth) {
            let beam = makeBeam(height: beamHeight, color: color)
            beam.position = [corner.x, 0, corner.z]
            root.addChild(beam)
        }

        let title = number.map { "\($0) · \(zone.type.displayName)" } ?? zone.type.displayName
        let label = ARLabelEntity.makeLabel(
            title: title,
            subtitle: String(localized: "Drop · Cover · Hold On")
        )
        label.position = [0, beamHeight + 0.16, 0]
        root.addChild(label)

        root.transform.rotation = simd_quatf(angle: footprint.yaw, axis: [0, 1, 0])
        root.transform.translation = [footprint.centerX, footprint.minY, footprint.centerZ]

        startPulse(on: floor)

        return root
    }

    static func tint(for tier: SafetyTier) -> UIColor {
        switch tier {
        case .recommended: return UIColor(red: 0.16, green: 0.78, blue: 0.55, alpha: 1)
        case .potential, .needsReview: return UIColor(red: 0.95, green: 0.68, blue: 0.20, alpha: 1)
        case .avoid: return UIColor(red: 0.90, green: 0.28, blue: 0.24, alpha: 1)
        }
    }

    private static func makeFloorPlane(width: Float, depth: Float, color: UIColor) -> ModelEntity {
        let mesh = MeshResource.generatePlane(width: width, depth: depth, cornerRadius: min(width, depth) * 0.06)
        let material = UnlitMaterial(color: color.withAlphaComponent(0.30))
        return ModelEntity(mesh: mesh, materials: [material])
    }

    private static func makeBeam(height: Float, color: UIColor) -> ModelEntity {
        let mesh = MeshResource.generateBox(size: [0.016, height, 0.016], cornerRadius: 0.006)
        let material = UnlitMaterial(color: color.withAlphaComponent(0.6))
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.position.y = height / 2
        return entity
    }

    private static func cornerOffsets(width: Float, depth: Float) -> [SIMD3<Float>] {
        [
            SIMD3(-width / 2, 0, -depth / 2),
            SIMD3(width / 2, 0, -depth / 2),
            SIMD3(width / 2, 0, depth / 2),
            SIMD3(-width / 2, 0, depth / 2),
        ]
    }

    /// A slow, subtle scale pulse — deliberately calm rather than game-like (spec §18). Runs as a
    /// RealityKit animation owned by the entity, so it stops when the entity is removed, and is
    /// skipped entirely when Reduce Motion is on.
    private static func startPulse(on entity: ModelEntity) {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let base = entity.transform
        var expanded = base
        expanded.scale = base.scale * SIMD3<Float>(1.035, 1, 1.035)
        let animation = FromToByAnimation<Transform>(
            from: base, to: expanded, duration: 1.8,
            timing: .easeInOut, bindTarget: .transform, repeatMode: .autoReverse
        )
        if let resource = try? AnimationResource.generate(with: animation) {
            entity.playAnimation(resource)
        }
    }
}
