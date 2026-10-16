//
//  SceneMeasurer.swift
//  life-triangle
//
//  One pass of finding the objects in the fused mesh: segment it, fit each
//  piece with a box against the walls, and drop what can't be such a thing.
//  Pure, so live scans, recorded scans, and tests all run the same code.
//

import Foundation

nonisolated enum SceneMeasurer {
    /// The objects in the mesh, each fitted with a box and named by its height (a "lamp" hanging
    /// from the ceiling is a pendant light).
    static func measure(_ map: MeshMap, layout: RoomLayout, inside: SIMD3<Float>?) -> [SceneMeasurement] {
        let room = layout.roomFrame
        return ObjectSegmenter.segment(map, room: room).compactMap { object -> SceneMeasurement? in
            guard let detectionClass = object.detectionClass, object.labelShare >= 0.15,
                  let box = BoxFitter.meshBox(object, room: room, inside: inside) else { return nil }
            let width = max(box.halfWidth, box.halfDepth) * 2
            // Far bigger or smaller than such things come means merged clutter or a fragment.
            guard width <= detectionClass.widthRange.upperBound * 1.6, width >= detectionClass.widthRange.lowerBound * 0.6,
                  box.verticalExtent >= minimumHeight(of: detectionClass.category) else { return nil }
            // A "lamp" hanging from the ceiling is a pendant light.
            guard let category = DetectionTaxonomy.resolvedCategory(
                for: detectionClass, bottomAboveFloor: box.minY - room.floorY,
                topBelowCeiling: room.ceilingY.map { $0 - box.maxY }, width: width
            ) else { return nil }
            return SceneMeasurement(category: category, classID: object.classID, box: box, labeledFrames: object.labeledFrames, labelShare: object.labelShare)
        }
    }

    /// The lowest such a thing is ever built, m: a low coffee table, a stool, a floor-level bed.
    static func minimumHeight(of category: RoomObjectCategory) -> Float {
        switch category {
        case .table: return 0.35
        case .chair, .sofa: return 0.4
        case .bed: return 0.25
        case .refrigerator: return 0.8
        case .washerDryer, .dishwasher, .piano: return 0.6
        case .toilet: return 0.3
        case .bathtub: return 0.35
        default: return 0.1
        }
    }
}
