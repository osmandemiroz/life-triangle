//
//  RoomDraft.swift
//  life-triangle
//
//  A room drawn by hand — its size, windows, doors, and furniture — for
//  iPhones without a LiDAR scanner (most non-Pro models). It becomes the same
//  walls, openings, and objects a scan produces, so protection spots,
//  hazards, the earthquake simulator, and the fix-it plan all work the same
//  way. Nothing here is detected: everything is what the person drew, so it
//  is stored at medium confidence and never presented as a scan (spec §7).
//
//  The plan's frame: x runs left → right, z runs top → bottom, and the room's
//  centre is the origin. Furniture turns in quarter turns only, which keeps
//  drawing quick and every footprint square to the walls.
//

import Foundation

nonisolated struct RoomDraft: Equatable, Sendable {
    /// Inside width, left wall to right wall, m.
    var width: Float = 4.0
    /// Inside length, top wall to bottom wall, m.
    var length: Float = 3.5
    var ceilingHeight: Float = 2.6
    var openings: [Opening] = []
    var items: [Item] = []

    static let sizeRange: ClosedRange<Float> = 1.5...12
    static let ceilingRange: ClosedRange<Float> = 2.2...4.0
    static let wallThickness: Float = 0.12
    /// How close (m) to a wall something has to be dropped to snap flush against it.
    static let snapDistance: Float = 0.2

    /// A new room starts with one window and one door — most rooms have both, and they are easy
    /// to move or delete.
    static var starter: RoomDraft {
        var draft = RoomDraft()
        draft.addOpening(.window)
        draft.addOpening(.door)
        return draft
    }

    var isEmpty: Bool { items.isEmpty }

    // MARK: Walls

    enum WallSide: Int, CaseIterable, Sendable {
        case top, right, bottom, left
    }

    func wallLength(_ side: WallSide) -> Float {
        switch side {
        case .top, .bottom: return width
        case .left, .right: return length
        }
    }

    /// The quarter turns that put a piece of furniture's back against this wall (its front, local
    /// +z, faces into the room).
    static func quarterTurns(facingAwayFrom side: WallSide) -> Int {
        switch side {
        case .top: return 0
        case .left: return 1
        case .bottom: return 2
        case .right: return 3
        }
    }

    /// The point `offset` metres along a wall, measured from its top or left end.
    func point(on side: WallSide, offset: Float) -> (x: Float, z: Float) {
        switch side {
        case .top: return (-width / 2 + offset, -length / 2)
        case .bottom: return (-width / 2 + offset, length / 2)
        case .left: return (-width / 2, -length / 2 + offset)
        case .right: return (width / 2, -length / 2 + offset)
        }
    }

    /// The wall nearest a point, and how far along it the point lies.
    func nearestWall(toX x: Float, z: Float) -> (side: WallSide, offset: Float) {
        let distances: [(WallSide, Float)] = [
            (.top, abs(z + length / 2)),
            (.bottom, abs(z - length / 2)),
            (.left, abs(x + width / 2)),
            (.right, abs(x - width / 2)),
        ]
        let side = distances.min { $0.1 < $1.1 }!.0
        switch side {
        case .top, .bottom: return (side, x + width / 2)
        case .left, .right: return (side, z + length / 2)
        }
    }

    // MARK: Openings

    nonisolated struct Opening: Identifiable, Equatable, Sendable {
        enum Kind: CaseIterable, Sendable {
            case window
            /// A glazed balcony or patio door: glass from the floor up, so it is treated as a window.
            case glassDoor
            case door

            var defaultWidth: Float {
                switch self {
                case .window: return 1.2
                case .glassDoor: return 0.9
                case .door: return 0.9
                }
            }

            var bottom: Float {
                switch self {
                case .window: return 0.9
                case .glassDoor, .door: return 0
                }
            }

            var top: Float {
                switch self {
                case .window: return 2.1
                case .glassDoor: return 2.2
                case .door: return 2.1
                }
            }

            var isGlass: Bool { self != .door }

            var displayName: String {
                switch self {
                case .window: return String(localized: "Window")
                case .glassDoor: return String(localized: "Glass Door")
                case .door: return String(localized: "Door")
                }
            }

            var symbolName: String {
                switch self {
                case .window: return "window.vertical.closed"
                case .glassDoor: return "door.sliding.left.hand.closed"
                case .door: return "door.left.hand.closed"
                }
            }
        }

        var id = UUID()
        var kind: Kind
        var wall: WallSide
        /// Centre along the wall from its top or left end, m.
        var offset: Float
        var width: Float
    }

    /// Adds an opening in the widest free stretch of wall, and returns its ID.
    @discardableResult
    mutating func addOpening(_ kind: Opening.Kind) -> UUID {
        // Windows go on the top wall first and doors on the bottom, like most floor plans.
        let preference: [WallSide] = kind == .door ? [.bottom, .left, .right, .top] : [.top, .right, .left, .bottom]
        var best: (side: WallSide, start: Float, end: Float)?
        for side in preference {
            for gap in freeStretches(on: side) where gap.end - gap.start > (best.map { $0.end - $0.start } ?? 0) + 0.3 {
                best = (side, gap.start, gap.end)
            }
        }
        let side = best?.side ?? preference[0]
        let gapWidth = best.map { $0.end - $0.start } ?? wallLength(side)
        let width = min(kind.defaultWidth, max(gapWidth - 0.2, 0.5))
        let offset = best.map { ($0.start + $0.end) / 2 } ?? wallLength(side) / 2
        let opening = Opening(kind: kind, wall: side, offset: offset, width: width)
        openings.append(clamped(opening))
        return opening.id
    }

    /// Stretches of a wall not taken by an opening, as (start, end) offsets.
    private func freeStretches(on side: WallSide) -> [(start: Float, end: Float)] {
        let taken = openings.filter { $0.wall == side }
            .map { ($0.offset - $0.width / 2, $0.offset + $0.width / 2) }
            .sorted { $0.0 < $1.0 }
        var stretches: [(start: Float, end: Float)] = []
        var cursor: Float = 0
        for (start, end) in taken {
            if start > cursor { stretches.append((cursor, start)) }
            cursor = max(cursor, end)
        }
        if cursor < wallLength(side) { stretches.append((cursor, wallLength(side))) }
        return stretches
    }

    /// Keeps an opening on its wall and narrower than it.
    func clamped(_ opening: Opening) -> Opening {
        var opening = opening
        let wall = wallLength(opening.wall)
        opening.width = min(max(opening.width, 0.4), max(wall - 0.1, 0.4))
        let half = opening.width / 2
        opening.offset = min(max(opening.offset, half + 0.05), max(wall - half - 0.05, half + 0.05))
        return opening
    }

    /// Moves an opening to the wall point nearest (x, z).
    mutating func moveOpening(_ id: UUID, toX x: Float, z: Float) {
        guard let index = openings.firstIndex(where: { $0.id == id }) else { return }
        let nearest = nearestWall(toX: x, z: z)
        openings[index].wall = nearest.side
        openings[index].offset = nearest.offset
        openings[index] = clamped(openings[index])
    }

    // MARK: Furniture

    nonisolated struct Item: Identifiable, Equatable, Sendable {
        var id = UUID()
        var kind: FurnitureKind
        var centerX: Float
        var centerZ: Float
        /// Along the item's own left–right axis, m.
        var width: Float
        /// Front to back, m.
        var depth: Float
        var height: Float
        /// 0…3 quarter turns; 0 has the back toward the top wall.
        var quarterTurns: Int = 0

        /// The extent on the plan after turning: (along x, along z).
        var planSize: (x: Float, z: Float) {
            quarterTurns.isMultiple(of: 2) ? (width, depth) : (depth, width)
        }

        var yaw: Float { Float(quarterTurns) * .pi / 2 }

        /// The plan rectangle as (minX, minZ, maxX, maxZ).
        var planBounds: (minX: Float, minZ: Float, maxX: Float, maxZ: Float) {
            let size = planSize
            return (centerX - size.x / 2, centerZ - size.z / 2, centerX + size.x / 2, centerZ + size.z / 2)
        }

        func overlaps(_ other: Item, margin: Float = 0.02) -> Bool {
            let a = planBounds
            let b = other.planBounds
            return a.minX < b.maxX - margin && b.minX < a.maxX - margin && a.minZ < b.maxZ - margin && b.minZ < a.maxZ - margin
        }
    }

    /// Adds a piece of furniture where it's likely to go — against a free stretch of wall for
    /// wall furniture, in open floor otherwise — and returns its ID.
    @discardableResult
    mutating func addItem(_ kind: FurnitureKind) -> UUID {
        let size = kind.defaultSize
        var item = Item(kind: kind, centerX: 0, centerZ: 0, width: size.width, depth: size.depth, height: size.height)
        item.height = min(item.height, maxHeight(for: item))
        item = bestPlacement(for: item)
        items.append(item)
        return item.id
    }

    mutating func moveItem(_ id: UUID, toX x: Float, z: Float, snapping: Bool) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]
        item.centerX = x
        item.centerZ = z
        if item.kind.placement == .wall {
            item = onNearestWall(item)
        } else if snapping {
            item = snappedToWalls(clamped(item))
            if item.kind.placement == .againstWall {
                item = backAgainstWall(item)
            }
        }
        items[index] = clamped(item)
    }

    /// Walls the item's footprint is flush against.
    private func wallsTouched(by item: Item) -> [WallSide] {
        let bounds = item.planBounds
        let tolerance: Float = 0.005
        var sides: [WallSide] = []
        if abs(bounds.minZ + length / 2) < tolerance { sides.append(.top) }
        if abs(bounds.maxX - width / 2) < tolerance { sides.append(.right) }
        if abs(bounds.maxZ - length / 2) < tolerance { sides.append(.bottom) }
        if abs(bounds.minX + width / 2) < tolerance { sides.append(.left) }
        return sides
    }

    /// Turns a wardrobe, bed, or sofa dropped against a wall so its back is to that wall, the way
    /// such furniture stands. Left alone if it's already backed onto one of the walls it touches.
    private func backAgainstWall(_ item: Item) -> Item {
        let touched = wallsTouched(by: item)
        guard !touched.isEmpty,
              !touched.contains(where: { Self.quarterTurns(facingAwayFrom: $0) == item.quarterTurns })
        else { return item }
        // In a corner, the wall the item's centre is closest to.
        let side = touched.min { distance(from: item, to: $0) < distance(from: item, to: $1) }!
        var turned = item
        turned.quarterTurns = Self.quarterTurns(facingAwayFrom: side)
        let size = turned.planSize
        switch side {
        case .top: turned.centerZ = -length / 2 + size.z / 2
        case .bottom: turned.centerZ = length / 2 - size.z / 2
        case .left: turned.centerX = -width / 2 + size.x / 2
        case .right: turned.centerX = width / 2 - size.x / 2
        }
        return clamped(turned)
    }

    private func distance(from item: Item, to side: WallSide) -> Float {
        switch side {
        case .top: return item.centerZ + length / 2
        case .bottom: return length / 2 - item.centerZ
        case .left: return item.centerX + width / 2
        case .right: return width / 2 - item.centerX
        }
    }

    mutating func rotateItem(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]
        if item.kind.placement == .wall {
            // Wall pieces stay on a wall: turning moves them to the next one.
            let next = WallSide(rawValue: (nearestWall(toX: item.centerX, z: item.centerZ).side.rawValue + 1) % 4)!
            let point = point(on: next, offset: wallLength(next) / 2)
            item.centerX = point.x
            item.centerZ = point.z
            item = onNearestWall(item)
        } else {
            item.quarterTurns = (item.quarterTurns + 1) % 4
        }
        items[index] = clamped(item)
    }

    mutating func resizeItem(_ id: UUID, width: Float? = nil, depth: Float? = nil, height: Float? = nil) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]
        if let width { item.width = width }
        if let depth { item.depth = depth }
        if let height { item.height = min(height, maxHeight(for: item)) }
        if item.kind.placement == .wall { item = onNearestWall(item) }
        items[index] = clamped(item)
    }

    mutating func remove(itemID id: UUID) { items.removeAll { $0.id == id } }
    mutating func remove(openingID id: UUID) { openings.removeAll { $0.id == id } }

    /// Changes the room's size and keeps everything inside it.
    mutating func resize(width: Float? = nil, length: Float? = nil, ceilingHeight: Float? = nil) {
        if let width { self.width = min(max(width, Self.sizeRange.lowerBound), Self.sizeRange.upperBound) }
        if let length { self.length = min(max(length, Self.sizeRange.lowerBound), Self.sizeRange.upperBound) }
        if let ceilingHeight { self.ceilingHeight = min(max(ceilingHeight, Self.ceilingRange.lowerBound), Self.ceilingRange.upperBound) }
        openings = openings.map(clamped)
        items = items.map { item in
            var item = item
            item.height = min(item.height, maxHeight(for: item))
            if item.kind.placement == .wall { item = onNearestWall(item) }
            return clamped(item)
        }
    }

    /// The tallest an item can be under this ceiling, m.
    func maxHeight(for item: Item) -> Float {
        if item.kind.placement == .ceiling {
            // A pendant or fan hangs down at most to just above head height.
            return max(min(1.2, ceilingHeight - 1.9), 0.1)
        }
        return max(ceilingHeight - item.kind.elevation(ceiling: ceilingHeight, height: 0) - 0.05, 0.1)
    }

    /// Keeps an item's footprint inside the walls.
    func clamped(_ item: Item) -> Item {
        var item = item
        let size = item.planSize
        let halfX = min(size.x, width) / 2
        let halfZ = min(size.z, length) / 2
        item.centerX = min(max(item.centerX, -width / 2 + halfX), width / 2 - halfX)
        item.centerZ = min(max(item.centerZ, -length / 2 + halfZ), length / 2 - halfZ)
        return item
    }

    /// Pushes an item flush against any wall it was dropped close to.
    private func snappedToWalls(_ item: Item) -> Item {
        var item = item
        let bounds = item.planBounds
        let size = item.planSize
        if bounds.minX - -width / 2 < Self.snapDistance { item.centerX = -width / 2 + size.x / 2 }
        if width / 2 - bounds.maxX < Self.snapDistance { item.centerX = width / 2 - size.x / 2 }
        if bounds.minZ - -length / 2 < Self.snapDistance { item.centerZ = -length / 2 + size.z / 2 }
        if length / 2 - bounds.maxZ < Self.snapDistance { item.centerZ = length / 2 - size.z / 2 }
        return item
    }

    /// Hangs a wall piece flat on the wall nearest its centre, facing into the room.
    private func onNearestWall(_ item: Item) -> Item {
        var item = item
        let nearest = nearestWall(toX: item.centerX, z: item.centerZ)
        item.quarterTurns = Self.quarterTurns(facingAwayFrom: nearest.side)
        let inset = item.depth / 2
        switch nearest.side {
        case .top: item.centerZ = -length / 2 + inset
        case .bottom: item.centerZ = length / 2 - inset
        case .left: item.centerX = -width / 2 + inset
        case .right: item.centerX = width / 2 - inset
        }
        return item
    }

    private func bestPlacement(for item: Item) -> Item {
        let others = items.filter { $0.kind.placement == item.kind.placement || ($0.kind.placement.isOnFloor && item.kind.placement.isOnFloor) }
        func fits(_ candidate: Item) -> Bool {
            !others.contains { candidate.overlaps($0) } && !(candidate.kind.placement.isOnFloor && blocksDoor(candidate))
        }

        switch item.kind.placement {
        case .againstWall, .wall:
            for side in WallSide.allCases {
                var candidate = item
                candidate.quarterTurns = Self.quarterTurns(facingAwayFrom: side)
                let along = side == .top || side == .bottom ? candidate.planSize.x : candidate.planSize.z
                let wall = wallLength(side)
                guard along <= wall else { continue }
                for step in stride(from: along / 2, through: wall - along / 2, by: 0.1) {
                    let point = point(on: side, offset: step)
                    candidate.centerX = point.x
                    candidate.centerZ = point.z
                    candidate = item.kind.placement == .wall ? onNearestWall(candidate) : snappedToWalls(clamped(candidate))
                    candidate = clamped(candidate)
                    if fits(candidate) { return candidate }
                }
            }
            var fallback = item
            fallback.centerZ = -length / 2
            return clamped(item.kind.placement == .wall ? onNearestWall(fallback) : snappedToWalls(clamped(fallback)))

        case .floor, .ceiling:
            // Open floor nearest the middle of the room.
            var candidates: [(x: Float, z: Float)] = []
            for x in stride(from: -width / 2, through: width / 2, by: 0.1) {
                for z in stride(from: -length / 2, through: length / 2, by: 0.1) {
                    candidates.append((x, z))
                }
            }
            candidates.sort { ($0.x * $0.x + $0.z * $0.z) < ($1.x * $1.x + $1.z * $1.z) }
            for point in candidates {
                var candidate = item
                candidate.centerX = point.x
                candidate.centerZ = point.z
                candidate = clamped(candidate)
                if fits(candidate) { return candidate }
            }
            return clamped(item)
        }
    }

    /// True when an item stands in the swing of a door, where furniture rarely goes.
    private func blocksDoor(_ item: Item) -> Bool {
        openings.filter { $0.kind == .door }.contains { door in
            let point = point(on: door.wall, offset: door.offset)
            let reach: Float = 0.8
            var swing = Item(kind: .chair, centerX: point.x, centerZ: point.z, width: door.width, depth: reach * 2, height: 1)
            if door.wall == .left || door.wall == .right { swing.quarterTurns = 1 }
            return item.overlaps(swing)
        }
    }

    // MARK: Geometry

    /// The walls, floor, windows, and doors, as the safety engine and simulator read them.
    func surfaces() -> [DetectedSurface] {
        let t = Self.wallThickness
        var result = [
            DetectedSurface(kind: .floor, confidence: .medium, footprint: rect(x: 0, z: 0, w: width, d: length, minY: -0.01, maxY: 0)),
            DetectedSurface(kind: .wall, confidence: .medium, footprint: rect(x: 0, z: -length / 2, w: width, d: t, minY: 0, maxY: ceilingHeight)),
            DetectedSurface(kind: .wall, confidence: .medium, footprint: rect(x: 0, z: length / 2, w: width, d: t, minY: 0, maxY: ceilingHeight)),
            DetectedSurface(kind: .wall, confidence: .medium, footprint: rect(x: -width / 2, z: 0, w: length, d: t, minY: 0, maxY: ceilingHeight, yaw: .pi / 2)),
            DetectedSurface(kind: .wall, confidence: .medium, footprint: rect(x: width / 2, z: 0, w: length, d: t, minY: 0, maxY: ceilingHeight, yaw: .pi / 2)),
        ]
        for opening in openings {
            let point = point(on: opening.wall, offset: opening.offset)
            let yaw: Float = opening.wall == .left || opening.wall == .right ? .pi / 2 : 0
            let kind: RoomSurfaceKind = opening.kind.isGlass ? .window : .door(isOpen: false)
            let top = min(opening.kind.top, ceilingHeight - 0.05)
            result.append(DetectedSurface(kind: kind, confidence: .medium, footprint: rect(x: point.x, z: point.z, w: opening.width, d: t, minY: opening.kind.bottom, maxY: top, yaw: yaw)))
        }
        return result
    }

    /// The furniture, as the safety engine and simulator read it. A TV on a stand becomes two
    /// objects — the stand, and the TV standing on it — so the simulator can topple one off the other.
    func objects() -> [DetectedRoomObject] {
        items.flatMap { item -> [DetectedRoomObject] in
            let base = item.kind.elevation(ceiling: ceilingHeight, height: item.height)
            let main = DetectedRoomObject(
                id: item.id,
                category: item.kind.category,
                confidence: .medium,
                footprint: rect(x: item.centerX, z: item.centerZ, w: item.width, d: item.depth, minY: base, maxY: base + item.height, yaw: item.yaw),
                shapeHints: item.kind.shapeHints
            )
            guard item.kind == .tvOnStand else { return [main] }
            let screenWidth = min(max(item.width * 0.8, 0.6), item.width)
            let screen = DetectedRoomObject(
                category: .television,
                confidence: .medium,
                footprint: rect(x: item.centerX, z: item.centerZ, w: screenWidth, d: min(0.2, item.depth), minY: base + item.height, maxY: base + item.height + screenWidth * 0.58, yaw: item.yaw)
            )
            return [main, screen]
        }
    }

    private func rect(x: Float, z: Float, w: Float, d: Float, minY: Float, maxY: Float, yaw: Float = 0) -> OrientedRect2D {
        OrientedRect2D(centerX: x, centerZ: z, halfWidth: w / 2, halfDepth: d / 2, yaw: yaw, minY: minY, maxY: maxY)
    }
}

// MARK: - Furniture catalog

/// What can be drawn into a room: the furniture and fittings that matter in an earthquake, with
/// typical sizes to start from.
nonisolated enum FurnitureKind: String, CaseIterable, Identifiable, Sendable {
    case bed
    case singleBed
    case wardrobe
    case bookcase
    case dresser
    case nightstand
    case desk
    case diningTable
    case coffeeTable
    case sofa
    case armchair
    case chair
    case tvOnStand
    case wallTV
    case refrigerator
    case washer
    case piano
    case mirror
    case wallDecor
    case floorLamp
    case ceilingLight

    var id: String { rawValue }

    enum Placement: Sendable {
        /// Back against a wall: wardrobes, beds, sofas.
        case againstWall
        /// Anywhere on the floor.
        case floor
        /// Hung on a wall: mirrors, pictures, a wall-mounted TV.
        case wall
        /// Hung from the ceiling.
        case ceiling

        var isOnFloor: Bool { self == .againstWall || self == .floor }
    }

    var placement: Placement {
        switch self {
        case .bed, .singleBed, .wardrobe, .bookcase, .dresser, .nightstand, .desk, .sofa, .tvOnStand, .refrigerator, .washer, .piano:
            return .againstWall
        case .diningTable, .coffeeTable, .armchair, .chair, .floorLamp:
            return .floor
        case .wallTV, .mirror, .wallDecor:
            return .wall
        case .ceilingLight:
            return .ceiling
        }
    }

    var category: RoomObjectCategory {
        switch self {
        case .bed, .singleBed: return .bed
        case .wardrobe, .bookcase, .dresser, .nightstand, .tvOnStand: return .storage
        case .desk, .diningTable, .coffeeTable: return .table
        case .sofa, .armchair: return .sofa
        case .chair: return .chair
        case .wallTV: return .television
        case .refrigerator: return .refrigerator
        case .washer: return .washerDryer
        case .piano: return .piano
        case .mirror: return .mirror
        case .wallDecor: return .wallMounted
        case .floorLamp: return .lamp
        case .ceilingLight: return .ceilingFixture
        }
    }

    var shapeHints: ObjectShapeHints? {
        switch self {
        case .wardrobe, .dresser, .nightstand, .tvOnStand: return ObjectShapeHints(storageKind: .cabinet)
        case .bookcase: return ObjectShapeHints(storageKind: .shelf)
        case .desk: return ObjectShapeHints(tableShape: .rectangular, tableKind: .desk)
        case .diningTable: return ObjectShapeHints(tableShape: .rectangular, tableKind: .dining)
        case .coffeeTable: return ObjectShapeHints(tableKind: .coffee)
        case .sofa: return ObjectShapeHints(sofaKind: .rectangular)
        case .armchair: return ObjectShapeHints(sofaKind: .singleSeat)
        case .chair: return ObjectShapeHints(chairKind: .dining, chairHasBack: true)
        default: return nil
        }
    }

    /// Width × depth × height, m.
    var defaultSize: (width: Float, depth: Float, height: Float) {
        switch self {
        case .bed: return (1.6, 2.0, 0.55)
        case .singleBed: return (0.9, 2.0, 0.5)
        case .wardrobe: return (1.2, 0.6, 2.0)
        case .bookcase: return (0.8, 0.3, 1.9)
        case .dresser: return (0.9, 0.45, 0.85)
        case .nightstand: return (0.45, 0.4, 0.55)
        case .desk: return (1.2, 0.6, 0.75)
        case .diningTable: return (1.4, 0.85, 0.75)
        case .coffeeTable: return (1.0, 0.55, 0.42)
        case .sofa: return (2.0, 0.9, 0.85)
        case .armchair: return (0.85, 0.85, 0.85)
        case .chair: return (0.45, 0.5, 0.9)
        case .tvOnStand: return (1.4, 0.4, 0.5)
        case .wallTV: return (1.1, 0.08, 0.65)
        case .refrigerator: return (0.7, 0.7, 1.85)
        case .washer: return (0.6, 0.6, 0.85)
        case .piano: return (1.5, 0.6, 1.25)
        case .mirror: return (0.6, 0.04, 0.9)
        case .wallDecor: return (0.8, 0.05, 0.6)
        case .floorLamp: return (0.35, 0.35, 1.6)
        case .ceilingLight: return (0.6, 0.6, 0.4)
        }
    }

    /// How far above the floor the item's base is, m. Ceiling fittings hang just below the ceiling.
    func elevation(ceiling: Float, height: Float) -> Float {
        switch self {
        case .wallTV: return 1.0
        case .mirror: return 0.9
        case .wallDecor: return 1.3
        case .ceilingLight: return max(ceiling - height - 0.05, 0)
        default: return 0
        }
    }

    /// Whether the depth can be changed. Things hung on a wall are flat.
    var hasAdjustableDepth: Bool { placement != .wall }

    var displayName: String {
        switch self {
        case .bed: return String(localized: "Double Bed")
        case .singleBed: return String(localized: "Single Bed")
        case .wardrobe: return String(localized: "Wardrobe")
        case .bookcase: return String(localized: "Bookcase")
        case .dresser: return String(localized: "Dresser")
        case .nightstand: return String(localized: "Nightstand")
        case .desk: return String(localized: "Desk")
        case .diningTable: return String(localized: "Dining Table")
        case .coffeeTable: return String(localized: "Coffee Table")
        case .sofa: return String(localized: "Sofa")
        case .armchair: return String(localized: "Armchair")
        case .chair: return String(localized: "Chair")
        case .tvOnStand: return String(localized: "TV on a Stand")
        case .wallTV: return String(localized: "Wall-Mounted TV")
        case .refrigerator: return String(localized: "Refrigerator")
        case .washer: return String(localized: "Washer / Dryer")
        case .piano: return String(localized: "Piano")
        case .mirror: return String(localized: "Mirror")
        case .wallDecor: return String(localized: "Picture or Wall Shelf")
        case .floorLamp: return String(localized: "Floor Lamp")
        case .ceilingLight: return String(localized: "Ceiling Light or Fan")
        }
    }

    var symbolName: String {
        switch self {
        case .bed: return "bed.double"
        case .singleBed: return "bed.double.fill"
        case .wardrobe: return "cabinet"
        case .bookcase: return "books.vertical"
        case .dresser: return "archivebox"
        case .nightstand: return "lamp.table"
        case .desk: return "desktopcomputer"
        case .diningTable: return "table.furniture"
        case .coffeeTable: return "cup.and.saucer"
        case .sofa: return "sofa"
        case .armchair: return "chair.lounge"
        case .chair: return "chair"
        case .tvOnStand: return "tv"
        case .wallTV: return "tv.inset.filled"
        case .refrigerator: return "refrigerator"
        case .washer: return "washer"
        case .piano: return "pianokeys"
        case .mirror: return "mirror.side.left"
        case .wallDecor: return "photo.artframe"
        case .floorLamp: return "lamp.floor"
        case .ceilingLight: return "lamp.ceiling"
        }
    }

    /// Tall, heavy furniture: the things most worth drawing, because they can tip over.
    var isTall: Bool {
        defaultSize.height >= 1.2 && placement.isOnFloor
    }
}
