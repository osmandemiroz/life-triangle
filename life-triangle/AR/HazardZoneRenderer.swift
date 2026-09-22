//
//  HazardZoneRenderer.swift
//  life-triangle
//
//  Holographic treatment for hazard volumes: a translucent red/orange floor
//  exclusion area with thin warning stripes (spec §18, §20).
//

import RealityKit
import UIKit
import simd

enum HazardZoneRenderer {

    static func makeEntity(for hazard: HazardZoneResult) -> Entity {
        let root = Entity()
        root.name = "HazardZone"

        let color = UIColor(red: 0.90, green: 0.28, blue: 0.24, alpha: 1)
        let footprint = hazard.footprint
        let width = max(footprint.halfWidth * 2, 0.1)
        let depth = max(footprint.halfDepth * 2, 0.1)

        let floor = makeFloorPlane(width: width, depth: depth, color: color)
        floor.position = [0, 0.008, 0]
        root.addChild(floor)

        let stripes = makeWarningStripes(width: width, depth: depth, color: color)
        stripes.position = [0, 0.012, 0]
        root.addChild(stripes)

        let labelHeight = min(max(footprint.verticalExtent, 0.5), 1.6)
        let label = ARLabelEntity.makeLabel(
            title: hazard.kind.displayName,
            subtitle: String(localized: "Avoid During Shaking")
        )
        label.position = [0, labelHeight + 0.12, 0]
        root.addChild(label)

        root.transform.rotation = simd_quatf(angle: footprint.yaw, axis: [0, 1, 0])
        root.transform.translation = [footprint.centerX, footprint.minY, footprint.centerZ]

        return root
    }

    private static func makeFloorPlane(width: Float, depth: Float, color: UIColor) -> ModelEntity {
        let mesh = MeshResource.generatePlane(width: width, depth: depth)
        let material = UnlitMaterial(color: color.withAlphaComponent(0.22))
        return ModelEntity(mesh: mesh, materials: [material])
    }

    private static func makeWarningStripes(width: Float, depth: Float, color: UIColor) -> Entity {
        let container = Entity()
        let stripeCount = max(3, Int(width / 0.3))
        let thickness: Float = 0.014
        for i in 0..<stripeCount {
            let t = stripeCount > 1 ? Float(i) / Float(stripeCount - 1) : 0.5
            let x = -width / 2 + t * width
            let mesh = MeshResource.generateBox(size: [thickness, thickness, depth])
            let material = UnlitMaterial(color: color.withAlphaComponent(0.65))
            let entity = ModelEntity(mesh: mesh, materials: [material])
            entity.position = [x, 0, 0]
            container.addChild(entity)
        }
        return container
    }
}
