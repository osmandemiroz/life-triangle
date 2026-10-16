//
//  QuakeContactTests.swift
//  life-triangleTests
//
//  Nothing in the earthquake playback may pass through a wall: not an object
//  sliding into it, rocking or toppling toward it, falling off a support, or
//  coming off the wall it hangs on — and not something riding on furniture
//  that moves. The checks pose every object exactly the way the 3D stage does
//  and measure each corner against every wall's scanned surface.
//

import Foundation
import simd
import Testing
@testable import life_triangle

struct QuakePlaybackContactTests {

    /// Deepest a corner may go past a wall surface beyond where it already was at rest, m.
    static let tolerance: Float = 0.005
    /// Deepest one piece of furniture may go into another's box, m — a little more than for walls,
    /// since furniture is measured by its box, not its real shape.
    static let furnitureTolerance: Float = 0.02

    @Test(arguments: [ShakingIntensity.vii, .ix, .x])
    func demoRoomsStayInsideTheirWalls(intensity: ShakingIntensity) {
        for demo in DemoRoom.allCases {
            let report = QuakeEngine.simulate(demo.input, scenario: QuakeScenario(source: .intensity(intensity)))
            let worst = PlaybackGeometry.deepestWallPenetration(report)
            #expect(worst.depth <= Self.tolerance, "\(demo) at \(intensity.romanNumeral): \(worst.name) went \(worst.depth) m into a wall at \(worst.time) s")
        }
    }

    @Test(arguments: [ShakingIntensity.viii, .x], [UInt64(1), 2, 3])
    func objectsCrowdedAgainstWallsStayInside(intensity: ShakingIntensity, seed: UInt64) {
        let report = QuakeEngine.simulate(ContactFixtures.crowdedRoom, scenario: QuakeScenario(source: .intensity(intensity), seed: seed))
        let worst = PlaybackGeometry.deepestWallPenetration(report)
        #expect(worst.depth <= Self.tolerance, "\(intensity.romanNumeral) seed \(seed): \(worst.name) went \(worst.depth) m into a wall at \(worst.time) s")
    }

    @Test(arguments: [ShakingIntensity.vii, .ix, .x])
    func demoFurnitureNeverPassesThroughOtherFurniture(intensity: ShakingIntensity) {
        for demo in DemoRoom.allCases {
            let report = QuakeEngine.simulate(demo.input, scenario: QuakeScenario(source: .intensity(intensity)))
            let worst = PlaybackGeometry.deepestFurnitureOverlap(report)
            #expect(worst.depth <= Self.furnitureTolerance, "\(demo) at \(intensity.romanNumeral): \(worst.name) by \(worst.depth) m at \(worst.time) s")
        }
    }

    /// Chairs on castors slide far: they can only stay out of each other, and out of the sofa,
    /// by colliding.
    @Test(arguments: [ShakingIntensity.viii, .x], [UInt64(1), 2])
    func furnitureThatSlidesIntoFurnitureStopsAgainstIt(intensity: ShakingIntensity, seed: UInt64) {
        let report = QuakeEngine.simulate(ContactFixtures.slidingRoom, scenario: QuakeScenario(source: .intensity(intensity), seed: seed))
        let worst = PlaybackGeometry.deepestFurnitureOverlap(report)
        #expect(worst.depth <= Self.furnitureTolerance, "\(intensity.romanNumeral) seed \(seed): \(worst.name) by \(worst.depth) m at \(worst.time) s")
        let walls = PlaybackGeometry.deepestWallPenetration(report)
        #expect(walls.depth <= Self.tolerance, "\(intensity.romanNumeral) seed \(seed): \(walls.name) went \(walls.depth) m into a wall at \(walls.time) s")
        // They really did slide far enough to run into each other.
        let farthest = report.playback.tracks.values.compactMap { $0.slide.map(simd_length).max() }.max() ?? 0
        #expect(farthest > 0.1)
    }

    /// The crowded room's wall TV comes off over the washer, with a chair on castors and a
    /// wardrobe sliding about below it: wherever it falls, it lands on things, not in them —
    /// and nothing slides through it once it lies on the floor.
    @Test(arguments: [ShakingIntensity.viii, .ix, .x], [UInt64(11), 12, 13])
    func whatComesOffTheWallLandsClearOfTheFurniture(intensity: ShakingIntensity, seed: UInt64) {
        let report = QuakeEngine.simulate(ContactFixtures.crowdedRoom, scenario: QuakeScenario(source: .intensity(intensity), seed: seed))
        let worst = PlaybackGeometry.deepestFurnitureOverlap(report)
        #expect(worst.depth <= Self.furnitureTolerance, "\(intensity.romanNumeral) seed \(seed): \(worst.name) by \(worst.depth) m at \(worst.time) s")
    }

    /// The demo bookcase beside the bed, with everything else anchored so it stays where it was
    /// scanned: when the bookcase goes over, it must end up lying across the bed, not inside it.
    @Test(arguments: [ShakingIntensity.ix, .x], [UInt64(1), 2, 3, 4])
    func somethingThatToppledComesToRestOnTopOfWhatItHit(intensity: ShakingIntensity, seed: UInt64) {
        var input = DemoRoom.bedroom.input
        let bookcase = ContactFixtures.demoID(2)
        for object in input.objects where object.id != bookcase {
            input.verifications[object.id] = [.furnitureAnchored: .confirmed]
        }
        let report = QuakeEngine.simulate(input, scenario: QuakeScenario(source: .intensity(intensity), seed: seed))
        let worst = PlaybackGeometry.deepestFinalOverlap(report)
        #expect(worst.depth <= 0.02, "\(intensity.romanNumeral) seed \(seed): \(worst.name) ended \(worst.depth) m inside \(worst.other)")
        // And it really did fall onto the bed, rather than passing the test by not falling.
        #expect(report.playback.events.contains { $0.objectID == bookcase && $0.kind == .toppled })
    }
}

/// The contact rules on a single block, where the answer is known exactly.
struct ContactSolverTests {
    /// A 2 m bookcase, 30 cm deep and 80 cm wide, with a wall `gap` metres beyond its +along face.
    static func bookcase(wallGap gap: Double?, friction: Double = 0.8) -> RigidBlock {
        let corners = [-0.15, 0.15].flatMap { a in [-0.4, 0.4].flatMap { c in [0.0, 2.0].map { SIMD3(a, c, $0) } } }
        let walls = gap.map { [WallConstraint(normal: [1, 0], gap: $0)] } ?? []
        return RigidBlock(
            halfWidth: 0.15, comHeight: 1.0, mass: 60, staticFriction: friction, kineticFriction: friction * 0.8, restitutionFactor: 0.9,
            contact: ContactShape(pivotOffset: 0.15, halfLength: 0.4, height: 2.0, corners: corners, walls: walls, obstacles: [])
        )
    }

    /// A floor that lurches toward −along for `duration` seconds at `g` gs, throwing the block toward the wall.
    static func lurch(g: Double, duration: Double, total: Double = 6) -> BlockExcitation {
        let dt = 0.005
        let count = Int(total / dt)
        let along = (0..<count).map { Double($0) * dt < duration ? -g * Seismic.g : 0 }
        return BlockExcitation(dt: dt, along: along, across: Array(repeating: 0, count: count), vertical: Array(repeating: 0, count: count))
    }

    @Test func tiltRoomIsWhereTheTopCornerMeetsTheWall() {
        let block = Self.bookcase(wallGap: 0.3)
        #expect(abs(block.contact.tiltLimit(side: 1, slide: .zero) - asin(0.3 / 2.0)) < 1e-9)
        // Tipping away from the wall, nothing stops it short of lying flat.
        #expect(block.contact.tiltLimit(side: -1, slide: .zero) == .pi / 2)
        // Slid 10 cm toward the wall, it has less room.
        #expect(abs(block.contact.tiltLimit(side: 1, slide: [0.1, 0]) - asin(0.2 / 2.0)) < 1e-9)
    }

    @Test func aSlideStopsAtTheWall() {
        let squat = RigidBlock(
            halfWidth: 0.5, comHeight: 0.2, mass: 40, staticFriction: 0.2, kineticFriction: 0.16, restitutionFactor: 0.9,
            contact: ContactShape(pivotOffset: 0.5, halfLength: 0.5, height: 0.4, corners: [], walls: [WallConstraint(normal: [1, 0], gap: 0.05)], obstacles: [])
        )
        var open = squat
        open.contact.walls = []
        let excitation = Self.lurch(g: 0.6, duration: 1.0)
        let free = RigidBlockSolver.solve(open, excitation: excitation, trackInterval: 0.005)
        let walled = RigidBlockSolver.solve(squat, excitation: excitation, trackInterval: 0.005)
        #expect(free.slideDistance > 0.5)
        #expect((walled.track?.slide.map(\.x).max() ?? 1) <= 0.05 + 1e-6)
    }

    @Test func aWallWithinItsTippingReachStopsItOverturning() {
        let excitation = Self.lurch(g: 0.5, duration: 1.0)
        let free = RigidBlockSolver.solve(Self.bookcase(wallGap: nil), excitation: excitation)
        #expect(free.outcome == .toppled && free.tipSide == 1)

        let walled = RigidBlockSolver.solve(Self.bookcase(wallGap: 0.1), excitation: excitation, trackInterval: 0.005)
        #expect(walled.outcome != .toppled)
        #expect((walled.track?.tilt.max() ?? 1) <= Float(asin(0.1 / 2.0)) + 1e-5)
        #expect(Self.bookcase(wallGap: 0.1).isBlocked(side: 1))
        #expect(!Self.bookcase(wallGap: 0.1).isBlocked(side: -1))
    }

    @Test func pastItsTippingPointItEndsLeaningOnTheWall() {
        let response = RigidBlockSolver.solve(Self.bookcase(wallGap: 1.0), excitation: Self.lurch(g: 0.5, duration: 1.0), trackInterval: 0.005)
        #expect(response.outcome == .toppled)
        let finalTilt = Double(response.track?.tilt.last ?? 0)
        #expect(abs(finalTilt - asin(1.0 / 2.0)) < 1e-4)
    }

    /// A TV on a chest of drawers whose top runs 31 cm ahead of it and 19 cm behind: sliding 21 cm
    /// forward leaves its centre over the top, so it stays on; sliding far enough, it goes over.
    @Test func itFallsOffOnlyOnceItsCentrePassesTheEdgeItSlidToward() {
        var television = RigidBlock(halfWidth: 0.11, comHeight: 0.27, mass: 15, staticFriction: 0.2, kineticFriction: 0.16, restitutionFactor: 0.85)
        television.dropHeight = 0.85
        var onTop = television
        onTop.support = [[-0.31, -0.5], [0.19, -0.5], [0.19, 0.5], [-0.31, 0.5]]

        // A floor lurch toward +along throws it toward −along, the far edge.
        let short = Self.lurch(g: -0.5, duration: 0.2)
        let slid = RigidBlockSolver.solve(television, excitation: short).slideDistance
        #expect(slid > 0.19 && slid < 0.31)
        #expect(RigidBlockSolver.solve(onTop, excitation: short).outcome != .fellOff)

        #expect(RigidBlockSolver.solve(onTop, excitation: Self.lurch(g: -0.5, duration: 0.4)).outcome == .fellOff)
    }

    @Test func aBlockRidingFurnitureIsPushedBackFromTheWall() {
        // Its support carries it 20 cm toward a wall only 5 cm away: the wall holds it back.
        let block = Self.bookcase(wallGap: 0.05, friction: 2)
        let count = 400
        let quiet = BlockExcitation(dt: 0.005, along: Array(repeating: 0, count: count), across: Array(repeating: 0, count: count), vertical: Array(repeating: 0, count: count))
        let carry = (0..<count).map { [min(Double($0) * 0.001, 0.2)] }
        let response = RigidBlockSolver.solve(block, excitation: quiet, trackInterval: 0.005, support: SupportMotion(carry: carry, failureTime: nil))
        let worst = (0..<count).map { Double(response.track!.slide[$0].x) + carry[$0][0] }.max() ?? 1
        #expect(worst <= 0.05 + 1e-4)
    }
}

// MARK: - Posing the playback like the 3D stage

enum PlaybackGeometry {
    struct Penetration {
        var depth: Float = 0
        var name = ""
        var time = 0.0
    }

    struct Overlap {
        var depth: Float = 0
        var name = ""
        var other = ""
    }

    /// Every object's world transform at one playback sample, composed exactly as `QuakeStage.apply`
    /// does: its own track on top of its rest pose, carried by whatever it stands on.
    static func poses(bodies: [QuakeBody], playback: QuakePlayback, index: Int) -> [UUID: simd_float4x4] {
        var current: [UUID: simd_float4x4] = [:]
        for body in QuakeEngine.hostFirstOrder(bodies) {
            var matrix = body.restMatrix
            let track = playback.tracks[body.id]
            if let track, index < track.tilt.count {
                matrix = matrix * body.motionMatrix(slide: track.slide[index], tilt: track.tilt[index], drop: track.drop[index])
            }
            let fellOff = track?.detachIndex.map { index >= $0 } ?? false
            if !fellOff, let hostID = body.hostID, let hostNow = current[hostID], let host = bodies.first(where: { $0.id == hostID }) {
                matrix = hostNow * host.restMatrix.inverse * matrix
            }
            current[body.id] = matrix
        }
        return current
    }

    /// The object's box, corners and points along its edges, in its own entity frame.
    static func outline(of body: QuakeBody) -> [SIMD3<Float>] {
        let f = body.footprint
        let half = SIMD3(f.halfWidth, f.verticalExtent / 2, f.halfDepth)
        var points: [SIMD3<Float>] = []
        let steps: [Float] = [-1, -0.5, 0, 0.5, 1]
        for x in steps {
            for y in steps {
                for z in steps where abs(x) == 1 || abs(y) == 1 || abs(z) == 1 {
                    // Only points on the box's edges: at least two coordinates at a face.
                    let atFace = [x, y, z].filter { abs($0) == 1 }.count
                    if atFace >= 2 { points.append(SIMD3(x, y, z) * half) }
                }
            }
        }
        return points
    }

    private static func world(_ point: SIMD3<Float>, _ matrix: simd_float4x4) -> SIMD3<Float> {
        let p = matrix * SIMD4(point, 1)
        return SIMD3(p.x, p.y, p.z)
    }

    /// The deepest any part of any object goes past the scanned surface of a wall it started in
    /// front of, beyond what it already did at rest.
    static func deepestWallPenetration(_ report: QuakeReport) -> Penetration {
        let bodies = QuakeBodyBuilder.bodies(for: report.input)
        let walls = report.input.surfaces.filter { if case .wall = $0.kind { return true } else { return false } }
        let outlines = Dictionary(uniqueKeysWithValues: bodies.map { ($0.id, outline(of: $0)) })
        let playback = report.playback

        // Penetration of each object into each wall at rest, from scan noise.
        func depth(_ body: QuakeBody, _ wall: DetectedSurface, _ matrix: simd_float4x4) -> Float {
            let f = wall.footprint
            let center = SIMD2(f.centerX, f.centerZ)
            let normal = f.axes.z
            let roomSide: Float = simd_dot(SIMD2(body.footprint.centerX, body.footprint.centerZ) - center, normal) >= 0 ? 1 : -1
            var deepest = -Float.greatestFiniteMagnitude
            for local in outlines[body.id] ?? [] {
                let p = world(local, matrix)
                let offset = SIMD2(p.x, p.z) - center
                guard abs(simd_dot(offset, f.axes.x)) <= f.halfWidth, p.y >= f.minY - 0.01, p.y <= f.maxY else { continue }
                deepest = max(deepest, -roomSide * simd_dot(offset, normal))
            }
            return deepest
        }

        var rest: [UUID: [Float]] = [:]
        for body in bodies {
            rest[body.id] = walls.map { max(depth(body, $0, body.restMatrix), 0) }
        }

        var worst = Penetration()
        for index in 0..<playback.sampleCount {
            let poses = poses(bodies: bodies, playback: playback, index: index)
            for body in bodies where body.isSimulated {
                guard let matrix = poses[body.id] else { continue }
                for (w, wall) in walls.enumerated() {
                    let excess = depth(body, wall, matrix) - (rest[body.id]?[w] ?? 0)
                    if excess > worst.depth {
                        worst = Penetration(depth: excess, name: body.archetype.rawValue, time: Double(index) * playback.interval)
                    }
                }
            }
        }
        return worst
    }

    /// The deepest any object goes inside another's box at any moment — leaving out what stands
    /// on what, and pairs the scan already put inside each other.
    static func deepestFurnitureOverlap(_ report: QuakeReport) -> Penetration {
        let bodies = QuakeBodyBuilder.bodies(for: report.input)
        let playback = report.playback
        let outlines = Dictionary(uniqueKeysWithValues: bodies.map { ($0.id, outline(of: $0)) })
        func depth(_ a: QuakeBody, _ matrixA: simd_float4x4, inside b: QuakeBody, _ matrixB: simd_float4x4) -> Float {
            let toB = matrixB.inverse
            let f = b.footprint
            let half = SIMD3(f.halfWidth, f.verticalExtent / 2, f.halfDepth)
            var deepest: Float = 0
            for local in outlines[a.id] ?? [] {
                let inside = half - abs(world(world(local, matrixA), toB))
                deepest = max(deepest, min(inside.x, inside.y, inside.z))
            }
            return deepest
        }
        let pairs = bodies.flatMap { a in bodies.map { (a, $0) } }.filter { a, b in
            a.isSimulated && a.id != b.id && a.hostID != b.id && b.hostID != a.id && !(a.hostID != nil && a.hostID == b.hostID)
                && depth(a, a.restMatrix, inside: b, b.restMatrix) <= 0.005
        }
        var worst = Penetration()
        for index in 0..<playback.sampleCount {
            let poses = poses(bodies: bodies, playback: playback, index: index)
            for (a, b) in pairs {
                guard let matrixA = poses[a.id], let matrixB = poses[b.id] else { continue }
                let d = depth(a, matrixA, inside: b, matrixB)
                if d > worst.depth {
                    worst = Penetration(depth: d, name: "\(a.archetype.rawValue) in \(b.archetype.rawValue)", time: Double(index) * playback.interval)
                }
            }
        }
        return worst
    }

    /// Whether something that fell ended up inside another object's box.
    static func deepestFinalOverlap(_ report: QuakeReport) -> Overlap {
        let bodies = QuakeBodyBuilder.bodies(for: report.input)
        let playback = report.playback
        let last = playback.sampleCount - 1
        let poses = poses(bodies: bodies, playback: playback, index: last)
        var worst = Overlap()
        for event in playback.events where event.kind == .toppled {
            guard let body = bodies.first(where: { $0.id == event.objectID }), let matrix = poses[body.id] else { continue }
            for other in bodies where other.id != body.id && other.hostID != body.id && body.hostID != other.id {
                guard let otherMatrix = poses[other.id] else { continue }
                let toOther = otherMatrix.inverse
                let f = other.footprint
                let half = SIMD3(f.halfWidth, f.verticalExtent / 2, f.halfDepth)
                for local in outline(of: body) {
                    let p = world(world(local, matrix), toOther)
                    let inside = half - abs(p)
                    let depth = min(inside.x, inside.y, inside.z)
                    if depth > worst.depth {
                        worst = Overlap(depth: depth, name: body.archetype.rawValue, other: other.archetype.rawValue)
                    }
                }
            }
        }
        return worst
    }
}

// MARK: - Fixtures

enum ContactFixtures {
    /// A small room on a high floor with everything pushed up against the walls: a bookcase just
    /// beyond the old 18 cm "touching" distance, one turned at an angle in a corner, a dresser
    /// flush to a wall with a TV on it, things on castors and rubber feet, and a TV and a
    /// cabinet on the walls.
    static var crowdedRoom: QuakeRoomInput {
        let w: Float = 3.0, d: Float = 3.0, h: Float = 2.6
        let surfaces = [
            DetectedSurface(id: id(90), kind: .floor, confidence: .high, footprint: rect(x: 0, z: 0, w: w, d: d, minY: -0.01, maxY: 0)),
            DetectedSurface(id: id(91), kind: .wall, confidence: .high, footprint: rect(x: 0, z: -d / 2, w: w, d: 0.12, minY: 0, maxY: h)),
            DetectedSurface(id: id(92), kind: .wall, confidence: .high, footprint: rect(x: 0, z: d / 2, w: w, d: 0.12, minY: 0, maxY: h)),
            DetectedSurface(id: id(93), kind: .wall, confidence: .high, footprint: rect(x: -w / 2, z: 0, w: d, d: 0.12, minY: 0, maxY: h, yaw: .pi / 2)),
            DetectedSurface(id: id(94), kind: .wall, confidence: .high, footprint: rect(x: w / 2, z: 0, w: d, d: 0.12, minY: 0, maxY: h, yaw: .pi / 2)),
        ]
        let objects = [
            // 22 cm from the north wall, tipping toward it.
            DetectedRoomObject(id: id(1), category: .storage, confidence: .high, footprint: rect(x: -0.2, z: -1.5 + 0.22 + 0.15, w: 0.9, d: 0.3, minY: 0, maxY: 2.0), shapeHints: ObjectShapeHints(storageKind: .shelf)),
            // Turned 25° in the north-west corner, 7 cm from the west wall at its nearest corner.
            DetectedRoomObject(id: id(2), category: .storage, confidence: .high, footprint: rect(x: -1.12, z: -0.75, w: 0.3, d: 0.8, minY: 0, maxY: 1.9, yaw: 0.44), shapeHints: ObjectShapeHints(storageKind: .shelf)),
            // Flush to the east wall, with a TV on it 9 cm from the wall.
            DetectedRoomObject(id: id(3), category: .storage, confidence: .high, footprint: rect(x: 1.5 - 0.01 - 0.25, z: 0.6, w: 0.5, d: 1.0, minY: 0, maxY: 0.85)),
            DetectedRoomObject(id: id(4), category: .television, confidence: .high, footprint: rect(x: 1.5 - 0.09 - 0.11, z: 0.6, w: 0.22, d: 1.0, minY: 0.85, maxY: 1.45)),
            // On castors, 4 cm from the south wall.
            DetectedRoomObject(id: id(5), category: .chair, confidence: .high, footprint: rect(x: -0.45, z: 1.5 - 0.04 - 0.3, w: 0.6, d: 0.6, minY: 0, maxY: 1.1), shapeHints: ObjectShapeHints(chairKind: .swivel)),
            // Rubber feet, 3 cm from the south wall and 5 cm from the west.
            DetectedRoomObject(id: id(6), category: .washerDryer, confidence: .high, footprint: rect(x: -1.5 + 0.05 + 0.3, z: 1.5 - 0.03 - 0.3, w: 0.6, d: 0.6, minY: 0, maxY: 0.85)),
            // Hung on the west wall partly above the washer, and a cabinet on the north wall.
            DetectedRoomObject(id: id(7), category: .television, confidence: .high, footprint: rect(x: -1.5 + 0.035, z: 0.55, w: 0.06, d: 1.1, minY: 1.0, maxY: 1.65)),
            DetectedRoomObject(id: id(8), category: .storage, confidence: .high, footprint: rect(x: 0.75, z: -1.5 + 0.18, w: 0.8, d: 0.35, minY: 1.5, maxY: 2.2)),
            // A tall wardrobe 45 cm off the south wall, tipping toward it.
            DetectedRoomObject(id: id(9), category: .storage, confidence: .high, footprint: rect(x: 0.45, z: 1.5 - 0.45 - 0.3, w: 1.0, d: 0.6, minY: 0, maxY: 2.1)),
        ]
        let building = BuildingProfile(floorLevel: 9, storeys: 10, structure: .reinforcedConcrete, floorFinish: .laminate, soil: .soft, roomUse: .bedroom)
        return QuakeRoomInput(name: "Crowded room", objects: objects, surfaces: surfaces, building: building)
    }

    /// Three office chairs on castors 10 cm apart in a row, with a sofa just behind them: they slide
    /// a long way, so they can only stay apart by running into each other.
    static var slidingRoom: QuakeRoomInput {
        let half: Float = 1.8, h: Float = 2.6
        let surfaces = [
            DetectedSurface(id: id(190), kind: .floor, confidence: .high, footprint: rect(x: 0, z: 0, w: half * 2, d: half * 2, minY: -0.01, maxY: 0)),
            DetectedSurface(id: id(191), kind: .wall, confidence: .high, footprint: rect(x: 0, z: -half, w: half * 2, d: 0.12, minY: 0, maxY: h)),
            DetectedSurface(id: id(192), kind: .wall, confidence: .high, footprint: rect(x: 0, z: half, w: half * 2, d: 0.12, minY: 0, maxY: h)),
            DetectedSurface(id: id(193), kind: .wall, confidence: .high, footprint: rect(x: -half, z: 0, w: half * 2, d: 0.12, minY: 0, maxY: h, yaw: .pi / 2)),
            DetectedSurface(id: id(194), kind: .wall, confidence: .high, footprint: rect(x: half, z: 0, w: half * 2, d: 0.12, minY: 0, maxY: h, yaw: .pi / 2)),
        ]
        let chairs = [-0.7, 0, 0.7].enumerated().map { index, x in
            DetectedRoomObject(id: id(101 + index), category: .chair, confidence: .high, footprint: rect(x: Float(x), z: 0, w: 0.6, d: 0.6, minY: 0, maxY: 1.1), shapeHints: ObjectShapeHints(chairKind: .swivel))
        }
        let sofa = DetectedRoomObject(id: id(110), category: .sofa, confidence: .high, footprint: rect(x: 0, z: 0.9, w: 2.0, d: 0.9, minY: 0, maxY: 0.85), shapeHints: ObjectShapeHints(sofaKind: .rectangular))
        let building = BuildingProfile(floorLevel: 9, storeys: 10, structure: .reinforcedConcrete, floorFinish: .laminate, soil: .soft, roomUse: .office)
        return QuakeRoomInput(name: "Sliding room", objects: chairs + [sofa], surfaces: surfaces, building: building)
    }

    static func rect(x: Float, z: Float, w: Float, d: Float, minY: Float, maxY: Float, yaw: Float = 0) -> OrientedRect2D {
        OrientedRect2D(centerX: x, centerZ: z, halfWidth: w / 2, halfDepth: d / 2, yaw: yaw, minY: minY, maxY: maxY)
    }

    static func id(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "C0E7AC70-0000-0000-0000-%012d", number))!
    }

    /// An object in one of the demo rooms, by the number `DemoRoom` gives it.
    static func demoID(_ number: Int) -> UUID {
        UUID(uuidString: String(format: "DE300000-0000-0000-0000-%012d", number))!
    }
}
