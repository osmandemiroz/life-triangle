//
//  DetectionTaxonomy.swift
//  life-triangle
//
//  Which of the bundled detector's 365 Objects365 classes the app cares about,
//  and what each one becomes: a room object category, shape hints, where it is
//  mounted, and how big it can plausibly be. Everything else the detector sees
//  (people, cups, books, shoes…) is ignored.
//

import Foundation

/// Where an object of a class sits, which decides how its 3D box is measured.
nonisolated enum DetectionMounting: Sendable {
    /// Stands on the floor: its box reaches down to the floor.
    case floor
    /// Stands on the floor or on furniture (a lamp, a TV, a microwave).
    case floorOrFurniture
    /// Flat against a wall (a mirror, a picture).
    case wall
    /// Hangs from the ceiling, or stands if it turns out to be low (lamps, fans).
    case ceilingOrFloor
}

/// One detector class the app uses.
nonisolated struct DetectionClass: Sendable {
    /// Objects365 category id (the model's output index).
    let id: Int
    let category: RoomObjectCategory
    var hints: ObjectShapeHints?
    let mounting: DetectionMounting
    /// Detections below this score are dropped.
    let minimumScore: Float
    /// Plausible size range of the object's largest horizontal dimension, m.
    let widthRange: ClosedRange<Float>
    /// Typical front-to-back depth, m, used when the camera only saw the front face.
    let typicalDepth: Float

    /// Usually stands against a wall, so an unseen back is completed to the wall behind it.
    var standsAgainstWall: Bool {
        switch category {
        case .chair, .lamp, .table: return id == DetectionTaxonomy.Objects365.desk
        default: return mounting == .floor || mounting == .floorOrFurniture
        }
    }

    /// Measured from the fused LiDAR mesh (furniture, appliances, standing lamps). Flat wall items
    /// and ceiling fixtures blend into the wall and ceiling mesh, so they're placed from the image.
    var isMeasuredFromMesh: Bool {
        switch mounting {
        case .floor, .floorOrFurniture: return true
        case .ceilingOrFloor: return category == .lamp
        case .wall: return false
        }
    }
}

nonisolated enum DetectionTaxonomy {

    /// Objects365 ids, from the label list baked into SafeZoneDetector.mlpackage.
    enum Objects365 {
        static let chair = 3
        static let lamp = 7
        static let desk = 10
        static let cabinetShelf = 13
        static let pictureFrame = 17
        static let mirror = 80
        static let monitorTV = 38
        static let stool = 48
        static let couch = 51
        static let bed = 76
        static let sink = 82
        static let airConditioner = 84
        static let clock = 95
        static let diningTable = 99
        static let whiteboard = 102
        static let lantern = 109
        static let fan = 111
        static let nightstand = 122
        static let refrigerator = 134
        static let oven = 135
        static let piano = 143
        static let gasStove = 150
        static let toilet = 154
        static let coffeeTable = 168
        static let sideTable = 169
        static let bathtub = 192
        static let washingMachine = 221
        static let inductionCooker = 269
        static let dishwasher = 311
    }

    static let classes: [Int: DetectionClass] = {
        typealias O = Objects365
        let list: [DetectionClass] = [
            DetectionClass(id: O.cabinetShelf, category: .storage, mounting: .floorOrFurniture, minimumScore: 0.45, widthRange: 0.3...3.5, typicalDepth: 0.42),
            DetectionClass(id: O.nightstand, category: .storage, mounting: .floor, minimumScore: 0.45, widthRange: 0.3...0.9, typicalDepth: 0.4),
            DetectionClass(id: O.refrigerator, category: .refrigerator, mounting: .floor, minimumScore: 0.45, widthRange: 0.45...1.2, typicalDepth: 0.65),
            DetectionClass(id: O.gasStove, category: .stove, mounting: .floorOrFurniture, minimumScore: 0.5, widthRange: 0.3...1.2, typicalDepth: 0.55),
            DetectionClass(id: O.inductionCooker, category: .stove, mounting: .floorOrFurniture, minimumScore: 0.55, widthRange: 0.3...1.0, typicalDepth: 0.5),
            DetectionClass(id: O.oven, category: .oven, mounting: .floorOrFurniture, minimumScore: 0.5, widthRange: 0.4...1.0, typicalDepth: 0.55),
            DetectionClass(id: O.bed, category: .bed, mounting: .floor, minimumScore: 0.45, widthRange: 0.7...2.4, typicalDepth: 1.9),
            DetectionClass(id: O.sink, category: .sink, mounting: .floorOrFurniture, minimumScore: 0.5, widthRange: 0.3...1.5, typicalDepth: 0.5),
            DetectionClass(id: O.washingMachine, category: .washerDryer, mounting: .floor, minimumScore: 0.5, widthRange: 0.5...0.75, typicalDepth: 0.58),
            DetectionClass(id: O.toilet, category: .toilet, mounting: .floor, minimumScore: 0.5, widthRange: 0.3...0.8, typicalDepth: 0.65),
            DetectionClass(id: O.bathtub, category: .bathtub, mounting: .floor, minimumScore: 0.5, widthRange: 0.9...2.0, typicalDepth: 0.75),
            DetectionClass(id: O.dishwasher, category: .dishwasher, mounting: .floor, minimumScore: 0.55, widthRange: 0.4...0.7, typicalDepth: 0.58),
            DetectionClass(id: O.diningTable, category: .table, hints: ObjectShapeHints(tableKind: .dining), mounting: .floor, minimumScore: 0.45, widthRange: 0.6...3.0, typicalDepth: 0.8),
            DetectionClass(id: O.coffeeTable, category: .table, hints: ObjectShapeHints(tableKind: .coffee), mounting: .floor, minimumScore: 0.45, widthRange: 0.4...1.6, typicalDepth: 0.6),
            DetectionClass(id: O.sideTable, category: .table, mounting: .floor, minimumScore: 0.5, widthRange: 0.3...1.0, typicalDepth: 0.45),
            DetectionClass(id: O.desk, category: .table, hints: ObjectShapeHints(tableKind: .desk), mounting: .floor, minimumScore: 0.45, widthRange: 0.6...2.4, typicalDepth: 0.65),
            DetectionClass(id: O.couch, category: .sofa, mounting: .floor, minimumScore: 0.45, widthRange: 0.6...3.5, typicalDepth: 0.9),
            DetectionClass(id: O.chair, category: .chair, mounting: .floor, minimumScore: 0.5, widthRange: 0.35...1.0, typicalDepth: 0.5),
            DetectionClass(id: O.stool, category: .chair, hints: ObjectShapeHints(chairKind: .stool), mounting: .floor, minimumScore: 0.5, widthRange: 0.25...0.6, typicalDepth: 0.35),
            DetectionClass(id: O.monitorTV, category: .television, mounting: .floorOrFurniture, minimumScore: 0.5, widthRange: 0.55...2.2, typicalDepth: 0.08),
            DetectionClass(id: O.piano, category: .piano, mounting: .floor, minimumScore: 0.5, widthRange: 1.0...2.0, typicalDepth: 0.6),
            DetectionClass(id: O.lamp, category: .lamp, mounting: .ceilingOrFloor, minimumScore: 0.5, widthRange: 0.12...1.0, typicalDepth: 0.35),
            DetectionClass(id: O.lantern, category: .ceilingFixture, mounting: .ceilingOrFloor, minimumScore: 0.55, widthRange: 0.15...1.2, typicalDepth: 0.4),
            DetectionClass(id: O.fan, category: .ceilingFixture, mounting: .ceilingOrFloor, minimumScore: 0.55, widthRange: 0.25...1.6, typicalDepth: 0.5),
            DetectionClass(id: O.mirror, category: .mirror, mounting: .wall, minimumScore: 0.5, widthRange: 0.25...3.0, typicalDepth: 0.04),
            DetectionClass(id: O.pictureFrame, category: .wallMounted, mounting: .wall, minimumScore: 0.5, widthRange: 0.2...3.0, typicalDepth: 0.04),
            DetectionClass(id: O.clock, category: .wallMounted, mounting: .wall, minimumScore: 0.55, widthRange: 0.2...1.0, typicalDepth: 0.06),
            DetectionClass(id: O.whiteboard, category: .wallMounted, mounting: .wall, minimumScore: 0.55, widthRange: 0.4...3.0, typicalDepth: 0.03),
            DetectionClass(id: O.airConditioner, category: .wallMounted, mounting: .wall, minimumScore: 0.55, widthRange: 0.5...1.4, typicalDepth: 0.25),
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }()

    /// The Objects365 ids the app reads, sorted, for scanning the model's score rows.
    static let classIDs: [Int] = classes.keys.sorted()

    /// A room object found by the detector may become something else once its 3D position is
    /// known: a "lamp" at the ceiling is a pendant light, a "fan" on the floor is a standing fan
    /// (not a hazard the app tracks), a "monitor" smaller than a TV is a computer screen.
    static func resolvedCategory(for detectionClass: DetectionClass, bottomAboveFloor: Float, topBelowCeiling: Float?, width: Float) -> RoomObjectCategory? {
        switch detectionClass.mounting {
        case .ceilingOrFloor:
            let nearCeiling = (topBelowCeiling.map { $0 < 0.45 } ?? false) || bottomAboveFloor > 1.7
            if nearCeiling { return .ceilingFixture }
            return detectionClass.category == .lamp ? .lamp : nil
        default:
            if detectionClass.category == .television && width < 0.55 { return nil }
            return detectionClass.category
        }
    }
}
