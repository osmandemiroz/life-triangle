//
//  ObjectArchetype.swift
//  life-triangle
//
//  What a scanned object most likely is, and the physical priors that go with
//  it: how dense it is (bounding-box density, contents included), where its
//  centre of mass sits, what it stands on, whether it has glass, and what
//  else it can cause (gas, water, electricity). RoomPlan measures the size;
//  these priors turn size into weight and balance. The user can always
//  correct the type, and every estimate is shown with its range.
//

import Foundation

nonisolated enum ObjectArchetype: String, Codable, CaseIterable, Hashable, Sendable {
    case bookcase
    case lightShelf
    case displayCabinet
    case wardrobe
    case dresser
    case nightstand
    case tvStand
    case cabinet
    case wallCabinet
    case refrigerator
    case range
    case washer
    case waterHeater
    case piano
    case television
    case wallTelevision
    case diningTable
    case coffeeTable
    case desk
    case chair
    case officeChair
    case sofa
    case bed
    case crib
    case builtIn
    case unknownObject

    var displayName: String {
        switch self {
        case .bookcase: return String(localized: "Bookcase")
        case .lightShelf: return String(localized: "Light shelving")
        case .displayCabinet: return String(localized: "Glass-door cabinet")
        case .wardrobe: return String(localized: "Wardrobe")
        case .dresser: return String(localized: "Chest of drawers")
        case .nightstand: return String(localized: "Nightstand")
        case .tvStand: return String(localized: "TV unit or sideboard")
        case .cabinet: return String(localized: "Cabinet")
        case .wallCabinet: return String(localized: "Wall cabinet")
        case .refrigerator: return String(localized: "Refrigerator")
        case .range: return String(localized: "Stove")
        case .washer: return String(localized: "Washing machine")
        case .waterHeater: return String(localized: "Water heater")
        case .piano: return String(localized: "Upright piano")
        case .television: return String(localized: "TV on a stand")
        case .wallTelevision: return String(localized: "Wall-mounted TV")
        case .diningTable: return String(localized: "Dining table")
        case .coffeeTable: return String(localized: "Coffee table")
        case .desk: return String(localized: "Desk")
        case .chair: return String(localized: "Chair")
        case .officeChair: return String(localized: "Office chair")
        case .sofa: return String(localized: "Sofa")
        case .bed: return String(localized: "Bed")
        case .crib: return String(localized: "Crib")
        case .builtIn: return String(localized: "Built-in fixture")
        case .unknownObject: return String(localized: "Object")
        }
    }

    var symbolName: String {
        switch self {
        case .bookcase, .lightShelf: return "books.vertical"
        case .displayCabinet: return "cabinet"
        case .wardrobe: return "door.left.hand.closed"
        case .dresser, .nightstand: return "archivebox"
        case .tvStand, .cabinet, .wallCabinet: return "cabinet"
        case .refrigerator: return "refrigerator"
        case .range: return "flame"
        case .washer: return "washer"
        case .waterHeater: return "drop.degreesign"
        case .piano: return "pianokeys"
        case .television, .wallTelevision: return "tv"
        case .diningTable, .coffeeTable: return "table.furniture"
        case .desk: return "desktopcomputer"
        case .chair, .officeChair: return "chair"
        case .sofa: return "sofa"
        case .bed: return "bed.double"
        case .crib: return "figure.and.child.holdinghands"
        case .builtIn: return "lock"
        case .unknownObject: return "cube"
        }
    }

    var traits: ArchetypeTraits { ArchetypeTraits.table[self] ?? ArchetypeTraits.table[.unknownObject]! }

    /// Fixed in place (sinks, toilets, baths, dishwashers, fireplaces, stairs): never simulated.
    var isBuiltIn: Bool { self == .builtIn }

    /// Where people lie or sit, which decides how bad a fall nearby would be.
    var occupancy: Occupancy? {
        switch self {
        case .bed, .crib: return .sleeping
        case .sofa, .chair, .officeChair, .desk, .diningTable: return .seated
        default: return nil
        }
    }

    enum Occupancy: Sendable {
        case sleeping
        case seated
    }

    /// Types offered when correcting what an object is, for its RoomPlan category.
    static func choices(for category: RoomObjectCategory) -> [ObjectArchetype] {
        switch category {
        case .storage:
            return [.bookcase, .lightShelf, .displayCabinet, .wardrobe, .dresser, .nightstand, .tvStand, .cabinet, .wallCabinet, .waterHeater, .piano]
        case .refrigerator: return [.refrigerator, .cabinet]
        case .stove, .oven: return [.range, .builtIn]
        case .washerDryer: return [.washer, .builtIn]
        case .television: return [.television, .wallTelevision]
        case .table: return [.diningTable, .coffeeTable, .desk]
        case .chair: return [.chair, .officeChair]
        case .sofa: return [.sofa]
        case .bed: return [.bed, .crib]
        case .piano: return [.piano]
        case .lamp: return [.unknownObject]
        case .sink, .toilet, .bathtub, .dishwasher, .fireplace, .stairs, .ceilingFixture, .mirror, .wallMounted: return [.builtIn]
        case .other: return [.unknownObject, .bookcase, .cabinet, .waterHeater, .piano, .television]
        }
    }
}

/// What an object stands on, which sets its friction with the floor.
nonisolated enum Footing: String, Sendable {
    case wood
    case rubber
    case applianceFeet
    case felt
    case upholstery
    case castors

    /// Static friction coefficient against a floor finish. Rounded values from engineering
    /// friction tables for dry contact; kinetic friction is taken as 80 % of static.
    func staticFriction(on finish: FloorFinish) -> Double {
        switch (self, finish) {
        case (.wood, .carpet): return 0.60
        case (.wood, .wood): return 0.35
        case (.wood, .laminate): return 0.30
        case (.wood, .tile): return 0.35
        case (.wood, .concrete): return 0.45
        case (.rubber, .carpet): return 0.80
        case (.rubber, .wood): return 0.80
        case (.rubber, .laminate): return 0.65
        case (.rubber, .tile): return 0.70
        case (.rubber, .concrete): return 0.80
        case (.applianceFeet, .carpet): return 0.55
        case (.applianceFeet, .wood): return 0.30
        case (.applianceFeet, .laminate): return 0.30
        case (.applianceFeet, .tile): return 0.35
        case (.applianceFeet, .concrete): return 0.45
        case (.felt, .carpet): return 0.50
        case (.felt, .wood): return 0.22
        case (.felt, .laminate): return 0.22
        case (.felt, .tile): return 0.25
        case (.felt, .concrete): return 0.30
        case (.upholstery, .carpet): return 0.70
        case (.upholstery, .wood): return 0.45
        case (.upholstery, .laminate): return 0.40
        case (.upholstery, .tile): return 0.45
        case (.upholstery, .concrete): return 0.55
        case (.castors, .carpet): return 0.05
        case (.castors, _): return 0.03
        }
    }
}

/// What else can go wrong when the object moves.
nonisolated enum SecondaryHazard: String, Sendable {
    case none
    case gas
    case water
    case electrical

    /// Contribution to the consequence score, 0–1.
    var severity: Double {
        switch self {
        case .none: return 0
        case .gas: return 1.0
        case .water: return 0.6
        case .electrical: return 0.5
        }
    }
}

nonisolated struct ArchetypeTraits: Sendable {
    enum MassModel: Sendable {
        /// `mass = density × bounding-box volume`, clamped to plausible bounds.
        case volume(density: Double, low: Double, high: Double)
        /// Flat screens: `mass = kg per m² of screen × area + base`.
        case screenArea(kgPerSquareMeter: Double, base: Double)
    }

    let massModel: MassModel
    /// Plausible total mass bounds, kg.
    let massBounds: ClosedRange<Double>
    /// Height of the centre of mass as a fraction of the object's height.
    let comHeightFraction: Double
    let footing: Footing
    /// Laceration risk from glass or ceramics, 0–1.
    let glassSeverity: Double
    let secondaryHazard: SecondaryHazard
    /// Can shed its contents (open shelves, cabinets with doors).
    let holdsContents: Bool
    /// A stand or base keeps the object from tipping on its thinnest dimension; metres of
    /// half-depth assumed when the scanned box is thinner than that (flat-panel TV stands).
    let minimumBaseHalfDepth: Double

    init(_ massModel: MassModel, bounds: ClosedRange<Double>, com: Double, footing: Footing, glass: Double = 0, secondary: SecondaryHazard = .none, holdsContents: Bool = false, minimumBaseHalfDepth: Double = 0) {
        self.massModel = massModel
        self.massBounds = bounds
        self.comHeightFraction = com
        self.footing = footing
        self.glassSeverity = glass
        self.secondaryHazard = secondary
        self.holdsContents = holdsContents
        self.minimumBaseHalfDepth = minimumBaseHalfDepth
    }

    /// Bounding-box densities include contents (books, clothes, food) because the box is what
    /// RoomPlan measures and contents are what make furniture heavy.
    static let table: [ObjectArchetype: ArchetypeTraits] = [
        .bookcase: ArchetypeTraits(.volume(density: 200, low: 150, high: 280), bounds: 15...320, com: 0.50, footing: .wood, holdsContents: true),
        .lightShelf: ArchetypeTraits(.volume(density: 70, low: 50, high: 95), bounds: 5...120, com: 0.45, footing: .wood, holdsContents: true),
        .displayCabinet: ArchetypeTraits(.volume(density: 150, low: 110, high: 200), bounds: 20...300, com: 0.52, footing: .wood, glass: 1.0, holdsContents: true),
        .wardrobe: ArchetypeTraits(.volume(density: 110, low: 80, high: 160), bounds: 30...350, com: 0.45, footing: .wood),
        .dresser: ArchetypeTraits(.volume(density: 160, low: 110, high: 220), bounds: 15...200, com: 0.38, footing: .wood),
        .nightstand: ArchetypeTraits(.volume(density: 150, low: 100, high: 220), bounds: 4...60, com: 0.42, footing: .wood),
        .tvStand: ArchetypeTraits(.volume(density: 140, low: 90, high: 200), bounds: 10...150, com: 0.42, footing: .wood),
        .cabinet: ArchetypeTraits(.volume(density: 150, low: 100, high: 220), bounds: 10...250, com: 0.45, footing: .wood, holdsContents: true),
        .wallCabinet: ArchetypeTraits(.volume(density: 120, low: 80, high: 170), bounds: 8...90, com: 0.50, footing: .wood, glass: 0.6, holdsContents: true),
        .refrigerator: ArchetypeTraits(.volume(density: 130, low: 100, high: 180), bounds: 30...250, com: 0.45, footing: .applianceFeet, secondary: .electrical),
        .range: ArchetypeTraits(.volume(density: 180, low: 130, high: 240), bounds: 30...160, com: 0.45, footing: .applianceFeet, secondary: .gas),
        .washer: ArchetypeTraits(.volume(density: 230, low: 190, high: 290), bounds: 45...120, com: 0.40, footing: .rubber, secondary: .water),
        .waterHeater: ArchetypeTraits(.volume(density: 500, low: 400, high: 600), bounds: 40...350, com: 0.50, footing: .applianceFeet, secondary: .gas),
        .piano: ArchetypeTraits(.volume(density: 240, low: 180, high: 300), bounds: 120...350, com: 0.45, footing: .castors),
        .television: ArchetypeTraits(.screenArea(kgPerSquareMeter: 16, base: 2), bounds: 3...60, com: 0.45, footing: .felt, glass: 0.5, secondary: .electrical, minimumBaseHalfDepth: 0.10),
        .wallTelevision: ArchetypeTraits(.screenArea(kgPerSquareMeter: 16, base: 2), bounds: 3...60, com: 0.50, footing: .felt, glass: 0.5, secondary: .electrical),
        .diningTable: ArchetypeTraits(.volume(density: 50, low: 35, high: 80), bounds: 10...150, com: 0.70, footing: .wood),
        .coffeeTable: ArchetypeTraits(.volume(density: 90, low: 60, high: 150), bounds: 5...80, com: 0.55, footing: .wood),
        .desk: ArchetypeTraits(.volume(density: 65, low: 45, high: 100), bounds: 10...120, com: 0.65, footing: .wood),
        .chair: ArchetypeTraits(.volume(density: 30, low: 20, high: 50), bounds: 2...25, com: 0.45, footing: .felt),
        .officeChair: ArchetypeTraits(.volume(density: 33, low: 25, high: 55), bounds: 8...30, com: 0.35, footing: .castors),
        .sofa: ArchetypeTraits(.volume(density: 50, low: 35, high: 70), bounds: 20...200, com: 0.40, footing: .upholstery),
        .bed: ArchetypeTraits(.volume(density: 55, low: 40, high: 80), bounds: 25...250, com: 0.50, footing: .upholstery),
        .crib: ArchetypeTraits(.volume(density: 35, low: 25, high: 50), bounds: 10...40, com: 0.45, footing: .wood),
        .builtIn: ArchetypeTraits(.volume(density: 150, low: 100, high: 220), bounds: 5...500, com: 0.45, footing: .applianceFeet),
        .unknownObject: ArchetypeTraits(.volume(density: 150, low: 80, high: 250), bounds: 1...200, com: 0.50, footing: .wood),
    ]
}

/// A mass estimate with its plausible range, kg.
nonisolated struct MassEstimate: Hashable, Sendable {
    var kg: Double
    var low: Double
    var high: Double

    /// Lognormal spread that makes `low…high` roughly ±2σ.
    var logSigma: Double {
        guard low > 0, high > low else { return 0.1 }
        return (log(high) - log(low)) / 4
    }
}

nonisolated enum ArchetypeClassifier {

    /// The most likely archetype for a scanned object, from its RoomPlan category and its shape.
    /// `baseAboveFloor` is how high its bottom sits, and `hasSupportBelow` whether another scanned
    /// object is directly under it.
    /// RoomPlan's shape `hints`, when present, settle what the size alone can't: a swivel chair is
    /// an office chair, a coffee table is a coffee table, tall open shelving is a bookcase.
    static func classify(category: RoomObjectCategory, footprint: OrientedRect2D, baseAboveFloor: Float, hasSupportBelow: Bool, roomUse: RoomUse, hints: ObjectShapeHints? = nil) -> ObjectArchetype {
        let height = footprint.verticalExtent
        let thin = min(footprint.halfWidth, footprint.halfDepth) * 2
        let area = footprint.footprintAreaSquareMeters

        switch category {
        case .storage:
            if baseAboveFloor > 0.4 && !hasSupportBelow { return .wallCabinet }
            if height >= 1.4 && hints?.storageKind == .shelf { return .bookcase }
            if height >= 1.4 { return thin <= 0.45 ? .bookcase : .wardrobe }
            if height >= 0.75 {
                if thin < 0.38 { return .bookcase }
                return thin <= 0.65 ? .dresser : .cabinet
            }
            return area < 0.3 ? .nightstand : .tvStand
        case .refrigerator:
            return .refrigerator
        case .stove:
            return .range
        case .oven:
            return baseAboveFloor > 0.3 ? .builtIn : .range
        case .washerDryer:
            return .washer
        case .television:
            return baseAboveFloor > 0.5 && !hasSupportBelow ? .wallTelevision : .television
        case .table:
            if hints?.tableKind == .coffee { return .coffeeTable }
            if hints?.tableKind == .desk { return .desk }
            return height < 0.55 ? .coffeeTable : .diningTable
        case .chair:
            if hints?.chairKind == .swivel || hints?.chairHasStarBase == true { return .officeChair }
            return .chair
        case .sofa:
            return .sofa
        case .bed:
            return roomUse == .childRoom && area < 1.0 ? .crib : .bed
        case .piano:
            return .piano
        // Wall and ceiling fixtures don't slide or rock on the floor; their hazard is falling,
        // which the safety map covers.
        case .sink, .toilet, .bathtub, .dishwasher, .fireplace, .stairs, .ceilingFixture, .mirror, .wallMounted:
            return .builtIn
        case .lamp, .other:
            return .unknownObject
        }
    }

    /// Estimated mass from the measured box.
    static func mass(for archetype: ObjectArchetype, footprint: OrientedRect2D) -> MassEstimate {
        let traits = archetype.traits
        let width = Double(footprint.halfWidth * 2)
        let depth = Double(footprint.halfDepth * 2)
        let height = Double(footprint.verticalExtent)
        let bounds = traits.massBounds

        func clampMass(_ value: Double) -> Double { value.clamped(bounds.lowerBound, bounds.upperBound) }

        switch traits.massModel {
        case let .volume(density, low, high):
            let volume = max(width * depth * height, 0.001)
            return MassEstimate(kg: clampMass(density * volume), low: clampMass(low * volume), high: clampMass(high * volume))
        case let .screenArea(kgPerSquareMeter, base):
            // The screen's area is its two largest dimensions.
            let dimensions = [width, depth, height].sorted()
            let area = dimensions[1] * dimensions[2]
            let kg = clampMass(kgPerSquareMeter * area + base)
            return MassEstimate(kg: kg, low: clampMass(kg * 0.7), high: clampMass(kg * 1.4))
        }
    }
}
