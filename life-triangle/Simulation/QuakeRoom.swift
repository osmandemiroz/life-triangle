//
//  QuakeRoom.swift
//  life-triangle
//
//  Turns a scanned room into the bodies the earthquake simulator shakes:
//  what each object is, how heavy it is, where its weight sits, what it
//  stands on, whether a wall stops it tipping one way, and whether the user
//  has anchored it. Dimensions come from the scan and are never adjusted.
//

import Foundation
import simd

/// Everything the simulator needs about one room, as plain values (no SwiftData, no RoomPlan),
/// so a saved room, a demo room, and a unit test all run through the same code.
nonisolated struct QuakeRoomInput: Sendable {
    var name: String
    var objects: [DetectedRoomObject]
    var surfaces: [DetectedSurface]
    var verifications: VerificationMap = [:]
    var archetypeOverrides: [UUID: ObjectArchetype] = [:]
    var building: BuildingProfile = .default
    /// Fixes the user has marked done, per object.
    var completedFixes: [UUID: Set<FixKind>] = [:]
    /// A seamless floor texture (PNG) cut from the scan's camera images, for the 3D model only.
    var floorTexture: Data?
    /// The real-world size of one tile of `floorTexture`, m.
    var floorTextureTileSize: Float = 0.8
}

nonisolated struct QuakeBody: Identifiable, Sendable {
    enum Placement: Hashable, Sendable {
        /// Standing on the floor.
        case floor
        /// Standing on top of another scanned object.
        case onFurniture(hostID: UUID)
        /// Raised on something the scan didn't capture, such as a counter.
        case raised
        /// Hung on a wall.
        case wallMounted
        /// Fixed in place; not simulated.
        case builtIn
    }

    let id: UUID
    let category: RoomObjectCategory
    let archetype: ObjectArchetype
    let footprint: OrientedRect2D
    let floorY: Float
    let placement: Placement

    /// Whether the object tips about its local X axis (its thinner horizontal dimension is X).
    let tipsAlongLocalX: Bool
    /// Half the base dimension it tips across, m.
    let halfWidth: Double
    /// Half the other horizontal dimension, m.
    let halfLength: Double
    let height: Double
    var comHeightFraction: Double
    var mass: MassEstimate
    var staticFriction: Double
    var restitutionFactor: Double
    /// How high its base sits above the floor, m.
    let baseHeight: Double
    /// How far it can slide before passing the edge of something the scan didn't capture, m.
    let edgeDistance: Double?
    /// The top of the furniture it stands on, in its own frame: it falls once its centre slides past it.
    let supportOutline: [SIMD2<Double>]?
    /// How much harder an object standing on furniture is shaken than the floor itself.
    let supportAmplification: Double
    /// A wall stops it before it can tip past its tipping point toward this side of its tipping axis.
    let blockedPositive: Bool
    let blockedNegative: Bool
    /// The walls and furniture around it, and the shape that can touch them.
    let contact: ContactShape
    /// How far down the floor is from its base, m — it may land on something on the way.
    let dropHeight: Double
    var isAnchored: Bool
    /// Pull-out capacity of a wall mounting, newtons.
    let mountCapacity: Double?
    var appliedFixes: Set<FixKind>

    var comHeight: Double { height * comHeightFraction }
    var topHeight: Double { baseHeight + height }
    var isSimulated: Bool { placement != .builtIn }
    var hostID: UUID? {
        if case .onFurniture(let hostID) = placement { return hostID }
        return nil
    }

    /// Unit vector of the tipping axis in the ground plane (world X/Z).
    var tippingAxis: SIMD2<Float> {
        let axes = footprint.axes
        return tipsAlongLocalX ? axes.x : axes.z
    }

    var crossAxis: SIMD2<Float> {
        let axes = footprint.axes
        return tipsAlongLocalX ? axes.z : axes.x
    }

    var rigidBlock: RigidBlock {
        RigidBlock(
            halfWidth: halfWidth,
            comHeight: comHeight,
            mass: mass.kg,
            staticFriction: staticFriction,
            kineticFriction: staticFriction * 0.8,
            restitutionFactor: restitutionFactor,
            edgeDistance: edgeDistance,
            support: supportOutline,
            dropHeight: dropHeight,
            contact: contact
        )
    }

    /// A point on the floor plan in its own frame: (along its tipping axis, across it) from its centre.
    func localPoint(_ point: SIMD2<Float>) -> SIMD2<Double> {
        localDirection(point - SIMD2(footprint.centerX, footprint.centerZ))
    }

    func localDirection(_ vector: SIMD2<Float>) -> SIMD2<Double> {
        SIMD2(Double(simd_dot(vector, tippingAxis)), Double(simd_dot(vector, crossAxis)))
    }

    func worldDirection(_ vector: SIMD2<Double>) -> SIMD2<Float> {
        tippingAxis * Float(vector.x) + crossAxis * Float(vector.y)
    }

    /// Height-to-depth ratio, the plainest measure of how tippy something is.
    var slenderness: Double { height / max(halfWidth * 2, 0.01) }

    /// Energy released if it fails, J — taken from geometry, never from which simulated runs
    /// happened to fail (that would make consequence fall as shaking rises).
    var failureEnergy: Double {
        let g = Seismic.g
        switch placement {
        case .builtIn:
            return 0
        case .wallMounted:
            return mass.kg * g * (baseHeight + comHeight)
        case .onFurniture, .raised:
            return mass.kg * g * (baseHeight + comHeight - min(halfWidth, comHeight))
        case .floor:
            let block = rigidBlock
            return mass.kg * g * max(block.pivotRadius - halfWidth, 0)
        }
    }

    /// The floor area it could land on when it falls toward `side` (+1/−1 along its tipping axis).
    func strikeZone(side: Int) -> OrientedRect2D {
        let reach = Float(placement == .floor ? height : height + baseHeight * 0.5)
        let offset = Float(halfWidth) + reach / 2
        let center = SIMD2(footprint.centerX, footprint.centerZ) + tippingAxis * offset * Float(side)
        return OrientedRect2D(
            centerX: center.x, centerZ: center.y,
            halfWidth: tipsAlongLocalX ? reach / 2 : Float(halfLength),
            halfDepth: tipsAlongLocalX ? Float(halfLength) : reach / 2,
            yaw: footprint.yaw, minY: floorY, maxY: floorY + 0.1
        )
    }

    /// Where it could land, on every side it is free to fall toward.
    var strikeZones: [OrientedRect2D] {
        switch placement {
        case .builtIn:
            return []
        case .wallMounted:
            // Falls more or less straight down from the wall, spreading a little.
            return [footprint.expanded(by: 0.6)]
        default:
            var zones: [OrientedRect2D] = []
            if !blockedPositive { zones.append(strikeZone(side: 1)) }
            if !blockedNegative { zones.append(strikeZone(side: -1)) }
            if hostID != nil || placement == .raised { zones.append(footprint.expanded(by: Float(0.2 + baseHeight * 0.4))) }
            return zones
        }
    }

    // MARK: Pose

    /// How the 3D view places it at rest: centred on its scanned box, turned to its heading.
    var restMatrix: simd_float4x4 {
        var matrix = simd_float4x4(simd_quatf(angle: footprint.yaw, axis: [0, 1, 0]))
        matrix.columns.3 = SIMD4(footprint.centerX, (footprint.minY + footprint.maxY) / 2, footprint.centerZ, 1)
        return matrix
    }

    /// Its motion from rest, in its own frame: slide, then rock about whichever bottom edge it is
    /// pivoting on, then drop. The 3D view and the tests that check it share this.
    func motionMatrix(slide: SIMD2<Float>, tilt: Float, drop: Float) -> simd_float4x4 {
        let halfHeight = footprint.verticalExtent / 2
        let side: Float = tilt >= 0 ? 1 : -1
        let translation: SIMD3<Float>
        let pivot: SIMD3<Float>
        let rotation: simd_quatf
        if tipsAlongLocalX {
            translation = [slide.x, -drop, slide.y]
            pivot = [side * footprint.halfWidth, -halfHeight, 0]
            rotation = simd_quatf(angle: -tilt, axis: [0, 0, 1])
        } else {
            translation = [slide.y, -drop, slide.x]
            pivot = [0, -halfHeight, side * footprint.halfDepth]
            rotation = simd_quatf(angle: tilt, axis: [1, 0, 0])
        }
        return Self.translation(translation) * Self.translation(pivot) * simd_float4x4(rotation) * Self.translation(-pivot)
    }

    private static func translation(_ v: SIMD3<Float>) -> simd_float4x4 {
        var matrix = matrix_identity_float4x4
        matrix.columns.3 = SIMD4(v.x, v.y, v.z, 1)
        return matrix
    }
}

nonisolated enum QuakeBodyBuilder {

    /// How far past a wall's scanned ends it still counts as being in the way, m — scanned walls
    /// rarely meet exactly at the corners.
    static let wallEndMargin: Float = 0.15

    static func floorHeight(objects: [DetectedRoomObject], surfaces: [DetectedSurface]) -> Float {
        let floors = surfaces.filter { if case .floor = $0.kind { return true } else { return false } }
        if !floors.isEmpty { return floors.map(\.footprint.maxY).min() ?? 0 }
        let candidates = objects.map(\.footprint.minY) + surfaces.filter { if case .wall = $0.kind { return true } else { return false } }.map(\.footprint.minY)
        return candidates.min() ?? 0
    }

    static func bodies(for input: QuakeRoomInput) -> [QuakeBody] {
        let floorY = floorHeight(objects: input.objects, surfaces: input.surfaces)
        let walls = input.surfaces.filter { if case .wall = $0.kind { return true } else { return false } }

        // First pass: what each object is, so hosts can be judged by their own type.
        var archetypes: [UUID: ObjectArchetype] = [:]
        var hosts: [UUID: DetectedRoomObject] = [:]
        for object in input.objects {
            let host = support(for: object, among: input.objects, floorY: floorY)
            hosts[object.id] = host
            archetypes[object.id] = input.archetypeOverrides[object.id] ?? ArchetypeClassifier.classify(
                category: object.category,
                footprint: object.footprint,
                baseAboveFloor: object.footprint.minY - floorY,
                hasSupportBelow: host != nil,
                roomUse: input.building.roomUse,
                hints: object.shapeHints
            )
        }

        func anchored(_ object: DetectedRoomObject, archetype: ObjectArchetype) -> Bool {
            let answers = input.verifications[object.id] ?? [:]
            if answers[.furnitureAnchored] == .confirmed || answers[.televisionMounted] == .confirmed { return true }
            return !(input.completedFixes[object.id] ?? []).isDisjoint(with: FixKind.anchoringFixes)
        }

        // Where each one stands, so furniture can account for what stands on it.
        var placements: [UUID: QuakeBody.Placement] = [:]
        var standing: [UUID: [DetectedRoomObject]] = [:]
        for object in input.objects {
            let placement = placement(of: object, archetype: archetypes[object.id] ?? .unknownObject, host: hosts[object.id], floorY: floorY)
            placements[object.id] = placement
            if case .onFurniture(let hostID) = placement { standing[hostID, default: []].append(object) }
        }

        return input.objects.map { object in
            let archetype = archetypes[object.id] ?? .unknownObject
            let traits = archetype.traits
            let footprint = object.footprint
            let baseAboveFloor = max(Double(footprint.minY - floorY), 0)
            let host = hosts[object.id]
            let fixes = input.completedFixes[object.id] ?? []
            let isAnchored = anchored(object, archetype: archetype)
            let placement = placements[object.id] ?? .floor

            let tipsAlongX = footprint.halfWidth <= footprint.halfDepth
            let thinHalf = Double(min(footprint.halfWidth, footprint.halfDepth))
            let longHalf = Double(max(footprint.halfWidth, footprint.halfDepth))
            let halfWidth = max(thinHalf, traits.minimumBaseHalfDepth)

            var comFraction = traits.comHeightFraction
            if fixes.contains(.heavyItemsLow) { comFraction = max(comFraction - 0.08, 0.3) }

            var mass = ArchetypeClassifier.mass(for: archetype, footprint: footprint)

            // Friction: the footing on the floor finish, or a generic base on a furniture top.
            var friction: Double
            switch placement {
            case .onFurniture, .raised: friction = 0.40
            default: friction = traits.footing.staticFriction(on: input.building.floorFinish)
            }
            if fixes.contains(.nonSlipPads) { friction = max(friction, 0.9) }
            if fixes.contains(.lockCastors) { friction = max(friction, 0.5) }
            if fixes.contains(.quakePutty) && mass.kg <= 5 { friction = max(friction, 1.2) }

            let restitution: Double
            switch placement {
            case .onFurniture, .raised: restitution = 0.85
            default: restitution = input.building.floorFinish == .carpet ? 0.70 : 0.92
            }

            var edgeDistance: Double?
            var supportOutline: [SIMD2<Double>]?
            var amplification = 1.0
            if let host {
                // It goes over the edge in whichever direction it slides off, not after as far as
                // the nearest edge is.
                let axes = footprint.axes
                let along = tipsAlongX ? axes.x : axes.z, across = tipsAlongX ? axes.z : axes.x
                supportOutline = host.footprint.corners.map { point in
                    let offset = point - SIMD2(footprint.centerX, footprint.centerZ)
                    return SIMD2(Double(simd_dot(offset, along)), Double(simd_dot(offset, across)))
                }
                edgeDistance = distanceToEdge(of: host.footprint, from: footprint)
                let hostArchetype = archetypes[host.id] ?? .unknownObject
                let hostAnchored = anchored(host, archetype: hostArchetype)
                if hostAnchored || hostArchetype.isBuiltIn {
                    amplification = 1.0
                } else if host.footprint.verticalExtent >= 1.2 {
                    amplification = 1.4
                } else {
                    amplification = 1.2
                }
            } else if placement == .raised {
                edgeDistance = 0.15
                amplification = 1.1
            }

            let carrying = standing[object.id] ?? []
            let carriedIDs = Set(carrying.map(\.id))
            // Built-in and anchored things stay put; everything else can be shoved.
            let around = input.objects.filter { $0.id != object.id && $0.id != host?.id && !carriedIDs.contains($0.id) }
            let isFixed = { (other: DetectedRoomObject) -> Bool in
                let otherArchetype = archetypes[other.id] ?? .unknownObject
                return otherArchetype.isBuiltIn || anchored(other, archetype: otherArchetype)
            }
            let contact = placement == .builtIn ? ContactShape.free : contactShape(
                for: object, tipsAlongLocalX: tipsAlongX, carrying: carrying, walls: walls,
                obstacles: around.filter { !isFixed($0) }, barriers: around.filter(isFixed)
            )
            // A wall, or something fixed, that it would reach before its tipping point stops it
            // overturning that way.
            let tippingAngle = atan(halfWidth / max(Double(footprint.verticalExtent) * comFraction, 1e-4))
            let canBeBlocked = placement != .builtIn && placement != .wallMounted
            let blockedPositive = canBeBlocked && contact.roomToTip(side: 1) <= tippingAngle
            let blockedNegative = canBeBlocked && contact.roomToTip(side: -1) <= tippingAngle

            // How far down the floor is; what it lands on on the way is found as it falls.
            let dropHeight = placement == .floor ? 0 : baseAboveFloor

            var mountCapacity: Double?
            if placement == .wallMounted {
                switch archetype {
                case .wallTelevision: mountCapacity = isAnchored || fixes.contains(.studMount) ? 2500 : 400
                default: mountCapacity = 1500
                }
            }

            // A mass estimate for an object standing on another includes nothing of its host.
            mass.kg = max(mass.kg, 0.5)

            return QuakeBody(
                id: object.id,
                category: object.category,
                archetype: archetype,
                footprint: footprint,
                floorY: floorY,
                placement: placement,
                tipsAlongLocalX: tipsAlongX,
                halfWidth: halfWidth,
                halfLength: longHalf,
                height: Double(footprint.verticalExtent),
                comHeightFraction: comFraction,
                mass: mass,
                staticFriction: friction,
                restitutionFactor: restitution,
                baseHeight: placement == .floor ? 0 : baseAboveFloor,
                edgeDistance: edgeDistance,
                supportOutline: supportOutline,
                supportAmplification: amplification,
                blockedPositive: blockedPositive,
                blockedNegative: blockedNegative,
                contact: contact,
                dropHeight: dropHeight,
                isAnchored: isAnchored,
                mountCapacity: mountCapacity,
                appliedFixes: fixes
            )
        }
    }

    /// The scanned object this one stands on, if any: its top within a few centimetres of this
    /// object's base, with this object's centre inside its footprint.
    static func support(for object: DetectedRoomObject, among objects: [DetectedRoomObject], floorY: Float) -> DetectedRoomObject? {
        guard object.footprint.minY - floorY > 0.05 else { return nil }
        return objects
            .filter { candidate in
                candidate.id != object.id
                    && abs(candidate.footprint.maxY - object.footprint.minY) < 0.15
                    && candidate.footprint.maxY < object.footprint.maxY
                    && candidate.footprint.containsPoint(x: object.footprint.centerX, z: object.footprint.centerZ)
            }
            .min { abs($0.footprint.maxY - object.footprint.minY) < abs($1.footprint.maxY - object.footprint.minY) }
    }

    /// How far an object's centre is from the nearest edge of the surface it stands on, m.
    static func distanceToEdge(of support: OrientedRect2D, from object: OrientedRect2D) -> Double {
        let (ax, az) = support.axes
        let dx = object.centerX - support.centerX
        let dz = object.centerZ - support.centerZ
        let localX = dx * ax.x + dz * ax.y
        let localZ = dx * az.x + dz * az.y
        return Double(max(min(support.halfWidth - abs(localX), support.halfDepth - abs(localZ)), 0.01))
    }

    static func placement(of object: DetectedRoomObject, archetype: ObjectArchetype, host: DetectedRoomObject?, floorY: Float) -> QuakeBody.Placement {
        if archetype.isBuiltIn { return .builtIn }
        if archetype == .wallTelevision || archetype == .wallCabinet { return .wallMounted }
        if let host { return .onFurniture(hostID: host.id) }
        return object.footprint.minY - floorY > 0.15 ? .raised : .floor
    }

    /// The object's shape — with whatever stands on it, which goes wherever it goes — and the walls
    /// and furniture around it, all in its own frame.
    ///
    /// A wall's footprint is centred on the surface the scan measured, so that surface, not the
    /// footprint's nominal thickness, is what the object must stay in front of.
    static func contactShape(for object: DetectedRoomObject, tipsAlongLocalX: Bool, carrying: [DetectedRoomObject], walls: [DetectedSurface], obstacles: [DetectedRoomObject], barriers: [DetectedRoomObject] = []) -> ContactShape {
        let footprint = object.footprint
        let axes = footprint.axes
        let along = tipsAlongLocalX ? axes.x : axes.z
        let across = tipsAlongLocalX ? axes.z : axes.x
        let center = SIMD2(footprint.centerX, footprint.centerZ)
        let base = footprint.minY
        func local(_ point: SIMD2<Float>) -> SIMD2<Double> {
            let offset = point - center
            return SIMD2(Double(simd_dot(offset, along)), Double(simd_dot(offset, across)))
        }

        let boxes = [object] + carrying
        var corners: [SIMD3<Double>] = []
        for box in boxes {
            let bottom = Double(box.footprint.minY - base)
            let top = Double(box.footprint.maxY - base)
            for point in box.footprint.corners {
                let p = local(point)
                corners.append(SIMD3(p.x, p.y, max(bottom, 0)))
                corners.append(SIMD3(p.x, p.y, top))
            }
        }
        let outline = boxes.flatMap(\.footprint.corners)
        let top = boxes.map(\.footprint.maxY).max() ?? footprint.maxY

        var constraints: [WallConstraint] = []
        for wall in walls {
            let w = wall.footprint
            guard w.maxY > base + 0.05, w.minY < top else { continue }
            let wallCenter = SIMD2(w.centerX, w.centerZ)
            // Only a wall that runs past the object can stop it.
            let spans = outline.map { simd_dot($0 - wallCenter, w.axes.x) }
            guard let low = spans.min(), let high = spans.max(),
                  high >= -w.halfWidth - wallEndMargin, low <= w.halfWidth + wallEndMargin else { continue }
            let offset = simd_dot(center - wallCenter, w.axes.z)
            let toward = offset >= 0 ? -w.axes.z : w.axes.z
            let reach = outline.map { simd_dot($0 - center, toward) }.max() ?? 0
            constraints.append(WallConstraint(
                normal: SIMD2(Double(simd_dot(toward, along)), Double(simd_dot(toward, across))),
                gap: Double(max(abs(offset) - reach, 0))
            ))
        }

        // Furniture close enough to land on if it topples.
        let height = footprint.verticalExtent
        func landing(_ others: [DetectedRoomObject]) -> [LandingObstacle] {
            others
                .filter { SpatialIntersectionEngine.horizontalDistance(footprint, $0.footprint) < height + 0.1 }
                .map { LandingObstacle(corners: $0.footprint.corners.map(local), bottom: Double($0.footprint.minY - base), top: Double($0.footprint.maxY - base)) }
        }

        return ContactShape(
            pivotOffset: Double(tipsAlongLocalX ? footprint.halfWidth : footprint.halfDepth),
            halfLength: Double(tipsAlongLocalX ? footprint.halfDepth : footprint.halfWidth),
            height: Double(height),
            corners: corners,
            walls: constraints,
            obstacles: landing(obstacles),
            barriers: landing(barriers)
        )
    }
}
