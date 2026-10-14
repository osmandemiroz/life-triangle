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
    let edgeDistance: Double?
    /// How much harder an object standing on furniture is shaken than the floor itself.
    let supportAmplification: Double
    let blockedPositive: Bool
    let blockedNegative: Bool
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
            blockedPositive: blockedPositive,
            blockedNegative: blockedNegative,
            edgeDistance: edgeDistance,
            dropHeight: baseHeight
        )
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
}

nonisolated enum QuakeBodyBuilder {

    /// Objects closer than this to a wall can't tip toward it.
    static let wallContactDistance: Float = 0.12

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

        return input.objects.map { object in
            let archetype = archetypes[object.id] ?? .unknownObject
            let traits = archetype.traits
            let footprint = object.footprint
            let baseAboveFloor = max(Double(footprint.minY - floorY), 0)
            let host = hosts[object.id]
            let fixes = input.completedFixes[object.id] ?? []
            let isAnchored = anchored(object, archetype: archetype)

            let placement: QuakeBody.Placement
            if archetype.isBuiltIn {
                placement = .builtIn
            } else if archetype == .wallTelevision || archetype == .wallCabinet {
                placement = .wallMounted
            } else if let host {
                placement = .onFurniture(hostID: host.id)
            } else if baseAboveFloor > 0.15 {
                placement = .raised
            } else {
                placement = .floor
            }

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
            var amplification = 1.0
            if let host {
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

            let (blockedPositive, blockedNegative) = placement == .floor || placement == .raised
                ? backingWalls(footprint: footprint, tipsAlongLocalX: tipsAlongX, halfWidth: Float(halfWidth), walls: walls)
                : (false, false)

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
                supportAmplification: amplification,
                blockedPositive: blockedPositive,
                blockedNegative: blockedNegative,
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

    /// Which faces along the tipping axis sit against a wall.
    static func backingWalls(footprint: OrientedRect2D, tipsAlongLocalX: Bool, halfWidth: Float, walls: [DetectedSurface]) -> (positive: Bool, negative: Bool) {
        let axes = footprint.axes
        let axis = tipsAlongLocalX ? axes.x : axes.z
        let halfLength = tipsAlongLocalX ? footprint.halfDepth : footprint.halfWidth
        func probe(_ side: Float) -> OrientedRect2D {
            let center = SIMD2(footprint.centerX, footprint.centerZ) + axis * (halfWidth + 0.04) * side
            return OrientedRect2D(
                centerX: center.x, centerZ: center.y,
                halfWidth: tipsAlongLocalX ? 0.04 : halfLength * 0.5,
                halfDepth: tipsAlongLocalX ? halfLength * 0.5 : 0.04,
                yaw: footprint.yaw, minY: footprint.minY, maxY: footprint.maxY
            )
        }
        // Only walls running parallel to the face count; a side wall in a corner doesn't stop a fall.
        let parallelWalls = walls.filter { abs(simd_dot($0.footprint.axes.x, axis)) < 0.5 }
        func touchesWall(_ probe: OrientedRect2D) -> Bool {
            parallelWalls.contains { SpatialIntersectionEngine.horizontalDistance(probe, $0.footprint) < wallContactDistance }
        }
        return (touchesWall(probe(1)), touchesWall(probe(-1)))
    }
}
