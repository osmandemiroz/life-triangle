//
//  ScanOverlay.swift
//  life-triangle
//
//  Draws the scan as it happens on top of the camera: each recognized object
//  as an outlined box with its name, and each wall found so far as a faint
//  panel with a bright top edge. Updated a few times a second from the
//  processor's progress; boxes are only rebuilt when their size changes.
//

import RealityKit
import UIKit

@MainActor
final class ScanOverlay {
    private let root = AnchorEntity(world: .zero)
    private var objectEntities: [UUID: (entity: Entity, box: OrientedRect2D, category: RoomObjectCategory)] = [:]
    private let wallRoot = Entity()

    private static let edgeThickness: Float = 0.012
    private static let objectColor = UIColor(red: 1, green: 0.55, blue: 0.16, alpha: 1)
    private static let wallColor = UIColor.white
    private static let wallEdgeColor = UIColor(white: 1, alpha: 0.85)

    init(scene: RealityKit.Scene) {
        root.addChild(wallRoot)
        scene.addAnchor(root)
    }

    func update(objects: [DetectedRoomObject], walls: [WallSegment]) {
        updateObjects(objects)
        updateWalls(walls)
    }

    func removeAll() {
        objectEntities.values.forEach { $0.entity.removeFromParent() }
        objectEntities = [:]
        wallRoot.children.removeAll()
    }

    // MARK: Objects

    private func updateObjects(_ objects: [DetectedRoomObject]) {
        let ids = Set(objects.map(\.id))
        for (id, entry) in objectEntities where !ids.contains(id) {
            entry.entity.removeFromParent()
            objectEntities[id] = nil
        }
        for object in objects {
            let box = object.footprint
            if let existing = objectEntities[object.id], existing.category == object.category, Self.sameSize(existing.box, box) {
                existing.entity.transform = Self.transform(for: box)
                objectEntities[object.id]?.box = box
                continue
            }
            objectEntities[object.id]?.entity.removeFromParent()
            let entity = Self.makeObjectEntity(box: box, category: object.category)
            entity.transform = Self.transform(for: box)
            root.addChild(entity)
            objectEntities[object.id] = (entity, box, object.category)
        }
    }

    private static func sameSize(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Bool {
        abs(a.halfWidth - b.halfWidth) < 0.02 && abs(a.halfDepth - b.halfDepth) < 0.02 && abs(a.verticalExtent - b.verticalExtent) < 0.03
    }

    /// Places an entity whose geometry is centered on its origin at the box's center and yaw.
    private static func transform(for box: OrientedRect2D) -> Transform {
        Transform(
            scale: .one,
            rotation: simd_quatf(angle: box.yaw, axis: [0, 1, 0]),
            translation: [box.centerX, (box.minY + box.maxY) / 2, box.centerZ]
        )
    }

    private static func makeObjectEntity(box: OrientedRect2D, category: RoomObjectCategory) -> Entity {
        let entity = Entity()
        let size = SIMD3(box.halfWidth * 2, box.verticalExtent, box.halfDepth * 2)
        let material = UnlitMaterial(color: objectColor)
        let t = edgeThickness
        // The 12 edges of the box.
        for (axis, length) in [(0, size.x), (1, size.y), (2, size.z)] {
            for u: Float in [-0.5, 0.5] {
                for v: Float in [-0.5, 0.5] {
                    var edgeSize = SIMD3<Float>(repeating: t)
                    edgeSize[axis] = length + t
                    var position = SIMD3<Float>.zero
                    let others = [0, 1, 2].filter { $0 != axis }
                    position[others[0]] = u * size[others[0]]
                    position[others[1]] = v * size[others[1]]
                    let edge = ModelEntity(mesh: .generateBox(size: edgeSize), materials: [material])
                    edge.position = position
                    entity.addChild(edge)
                }
            }
        }
        // A faint fill so the box reads as solid from a distance.
        var fill = UnlitMaterial(color: objectColor)
        fill.blending = .transparent(opacity: 0.12)
        entity.addChild(ModelEntity(mesh: .generateBox(size: size), materials: [fill]))

        let text = MeshResource.generateText(
            category.displayName,
            extrusionDepth: 0.002,
            font: .systemFont(ofSize: 0.07, weight: .semibold),
            alignment: .center
        )
        let label = ModelEntity(mesh: text, materials: [UnlitMaterial(color: .white)])
        let bounds = label.visualBounds(relativeTo: nil)
        let labelAnchor = Entity()
        labelAnchor.position = [0, size.y / 2 + 0.08, 0]
        label.position = [-bounds.center.x, 0, 0]
        labelAnchor.addChild(label)
        labelAnchor.components.set(BillboardComponent())
        entity.addChild(labelAnchor)
        return entity
    }

    // MARK: Walls

    private func updateWalls(_ walls: [WallSegment]) {
        wallRoot.children.removeAll()
        var panel = UnlitMaterial(color: Self.wallColor)
        panel.blending = .transparent(opacity: 0.12)
        let edge = UnlitMaterial(color: Self.wallEdgeColor)
        for wall in walls {
            let height = wall.maxY - wall.minY
            let entity = Entity()
            entity.transform = Transform(
                scale: .one,
                rotation: simd_quatf(angle: wall.yaw, axis: [0, 1, 0]),
                translation: [wall.center.x, (wall.minY + wall.maxY) / 2, wall.center.y]
            )
            entity.addChild(ModelEntity(mesh: .generateBox(size: [wall.length, height, 0.005]), materials: [panel]))
            for y in [-height / 2, height / 2] {
                let line = ModelEntity(mesh: .generateBox(size: [wall.length, 0.015, 0.015]), materials: [edge])
                line.position = [0, y, 0]
                entity.addChild(line)
            }
            wallRoot.addChild(entity)
        }
    }
}
