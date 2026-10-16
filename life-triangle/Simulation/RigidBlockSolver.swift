//
//  RigidBlockSolver.swift
//  life-triangle
//
//  The analytic verdict engine: how one freestanding object responds to a
//  floor-motion record. This — not the 3D renderer — decides whether
//  something slides, rocks, topples, or falls off its support. The 3D stage
//  only plays back what this computed.
//
//  Model (a rectangular block of half-width b along its tipping axis, centre
//  of mass at height h):
//
//    α = atan(b/h)            critical tilt; past it, gravity finishes the fall
//    R = √(b² + h²)           pivot corner to centre of mass
//    p = √(3g / 4R)           Housner's frequency parameter (uniform block)
//
//  Initiation, with n = 1 + a_v/g the vertical modulation of weight:
//    slides when  |a_h| > μs·g·n           rocks when  |a_along| > g·n·tan α
//  whichever demand ratio is larger wins (Shenton 1996).
//
//  Sliding (Newmark 1965): relative acceleration = −a_ground − μk·g·n·û, sticking
//  again when the relative velocity reverses and the demand drops below μs·g·n.
//
//  Rocking (Housner 1963, exact — no small-angle approximation):
//    θ̈ = −p² [ n·sin(s·α − θ) + (a_along/g)·cos(s·α − θ) ],   s = side it pivots on
//  At each impact (θ crossing zero) the pivot switches corners and θ̇ is scaled
//  by r = η·(1 − 1.5·sin²α).
//
//  Overturning is judged dynamically — |θ| reaching α while still moving outward
//  — never statically. A short 1 g spike can't tip a bookcase whose static
//  threshold is 0.2 g, because it has no time to rotate it through α; using the
//  static rule alone would cry wolf about nearly everything in a room.
//
//  Walls are hard limits on all of it (see ContactGeometry.swift): a slide stops
//  at the wall, a wall reached before α knocks the block back so it can't
//  overturn that way, and a block that does go over comes to rest against the
//  wall or the furniture it lands on.
//

import Foundation
import simd

/// One object, reduced to what the equations need.
nonisolated struct RigidBlock: Sendable, Hashable {
    /// Half the base dimension along the tipping axis, m.
    var halfWidth: Double
    /// Height of the centre of mass above the object's base, m.
    var comHeight: Double
    var mass: Double
    var staticFriction: Double
    var kineticFriction: Double
    /// Material factor η on Housner's restitution: softer floors absorb more of each impact.
    var restitutionFactor: Double
    /// How far it can slide before passing the edge of what it stands on, m, when all that's known
    /// is roughly how far the edge is.
    var edgeDistance: Double?
    /// The top of the furniture it stands on, in its own frame, when that was scanned: it falls once
    /// its centre slides past it.
    var support: [SIMD2<Double>]?
    /// How far it falls if it goes over the edge, m.
    var dropHeight: Double = 0
    /// The walls and furniture it can run into.
    var contact: ContactShape = .free

    var alpha: Double { atan(halfWidth / max(comHeight, 1e-4)) }
    var pivotRadius: Double { (halfWidth * halfWidth + comHeight * comHeight).squareRoot() }
    var frequencyParameter: Double { (3 * Seismic.g / (4 * max(pivotRadius, 1e-4))).squareRoot() }

    /// Housner's coefficient of restitution. Below zero (very squat blocks) the block can't
    /// sustain rocking at all.
    var restitution: Double {
        (restitutionFactor * (1 - 1.5 * pow(sin(alpha), 2))).clamped(0, 0.98)
    }

    /// Floor acceleration at which rocking can start, in g (on a level floor, no vertical motion).
    var rockingThresholdInG: Double { halfWidth / max(comHeight, 1e-4) }

    /// The smallest sudden change in floor velocity that can rotate the block through α, m/s —
    /// from conservation of angular momentum about the pivot and of energy up to the tipping point.
    /// Overturning needs both this and the acceleration threshold, which is why near-fault pulses
    /// topple things that longer, choppier shaking at the same peak leaves standing.
    var minimumOverturningVelocity: Double {
        let a = alpha
        return (1 / cos(a)) * (8 * Seismic.g * pivotRadius * (1 - cos(a)) / 3).squareRoot()
    }

    /// Whether a wall, or something fixed in place, stops it before it can tip past α toward
    /// `side` (+1/−1), standing where it was scanned.
    func isBlocked(side: Int) -> Bool { contact.roomToTip(side: side) <= alpha }
}

/// Floor motion as felt by one object, resolved onto its own axes.
nonisolated struct BlockExcitation: Sendable {
    let dt: Double
    /// Along the tipping axis, m/s².
    let along: [Double]
    /// Along the other horizontal axis, m/s².
    let across: [Double]
    /// Vertical, m/s².
    let vertical: [Double]

    var count: Int { along.count }
}

/// What the object did, sampled for playback.
nonisolated struct MotionTrack: Sendable {
    let interval: Double
    /// Sliding offset (along, across) in the object's own frame, m.
    var slide: [SIMD2<Float>] = []
    /// Rotation about the tipping edge, rad. Positive tips toward +along.
    var tilt: [Float] = []
    /// How far it has fallen below where it started, m (off a support or off the wall).
    var drop: [Float] = []
    /// From this sample on it has fallen off the furniture it stood on: its motion is its own, no
    /// longer carried by that furniture's.
    var detachIndex: Int?

    /// A track for something that never moves relative to the floor.
    static func still(interval: Double, count: Int) -> MotionTrack {
        MotionTrack(interval: interval, slide: Array(repeating: .zero, count: count), tilt: Array(repeating: 0, count: count), drop: Array(repeating: 0, count: count))
    }
}

nonisolated struct BlockResponse: Sendable {
    enum Outcome: String, Codable, Sendable {
        case stayed
        case slid
        case rocked
        case toppled
        case fellOff
    }

    var outcome: Outcome
    /// Net horizontal displacement relative to the floor, m.
    var slideDistance: Double
    /// Total distance slid, m.
    var slidePath: Double
    /// Largest tilt as a fraction of the tipping angle α. Near 1 means it nearly went over.
    var peakTipRatio: Double
    var failureTime: Double?
    var firstMotionTime: Double?
    var firstRockTime: Double?
    /// The side it toppled toward (+1 or −1 along the tipping axis), 0 if it didn't.
    var tipSide: Int
    var impacts: Int
    var track: MotionTrack?

    var failed: Bool { outcome == .toppled || outcome == .fellOff }
}

nonisolated enum RigidBlockSolver {
    /// Rocking is stiff near impact, so it is integrated at 4× the record rate (800 Hz).
    static let rockingSubsteps = 4
    /// Net slide beyond which an object counts as having "walked" across the floor, m.
    static let walkingDistance = 0.25

    /// One object on its own, for the whole record.
    ///
    /// - Parameter support: for something standing on furniture, how that furniture moves it
    ///   toward its walls, sample by sample — so the two together never reach through a wall.
    static func solve(_ block: RigidBlock, excitation: BlockExcitation, trackInterval: Double? = nil, support: SupportMotion? = nil) -> BlockResponse {
        var simulation = BlockSimulation(block, excitation: excitation, isCarried: !(support?.carry.isEmpty ?? true))
        var recorder = trackInterval.map { MotionRecorder(interval: $0, dt: excitation.dt) }
        for i in 0..<excitation.count {
            recorder?.record(simulation, at: i)
            if simulation.isSettled(recording: recorder != nil) { break }
            let supportFailed = support?.failureTime.map { Double(i) * excitation.dt >= $0 } ?? false
            simulation.step(i, carry: support?.carry(at: i + 1) ?? [], supportFailed: supportFailed)
        }
        return simulation.response(track: recorder?.finished(count: excitation.count))
    }
}

/// Samples a simulation's pose for playback.
nonisolated struct MotionRecorder: Sendable {
    let stride: Int
    private var track: MotionTrack

    init(interval: Double, dt: Double) {
        stride = max(Int((interval / dt).rounded()), 1)
        track = MotionTrack(interval: interval)
    }

    /// - Parameter offset: added to its slide — for something that has fallen off its support,
    ///   where the support had carried it, so it no longer rides along.
    mutating func record(_ simulation: BlockSimulation, at index: Int, offset: SIMD2<Double> = .zero) {
        guard index % stride == 0 else { return }
        let slide = simulation.slide + offset
        track.slide.append(SIMD2(Float(slide.x), Float(slide.y)))
        track.tilt.append(Float(simulation.theta))
        track.drop.append(Float(simulation.drop))
    }

    /// The track, holding the final pose for the rest of a record of `count` samples.
    ///
    /// - Parameter detachedAt: the record sample from which it no longer rides on its support.
    func finished(count: Int, detachedAt: Int? = nil) -> MotionTrack {
        var filled = track
        filled.detachIndex = detachedAt.map { ($0 + stride - 1) / stride }
        let expected = (count - 1) / stride + 1
        while filled.tilt.count < expected {
            filled.slide.append(filled.slide.last ?? .zero)
            filled.tilt.append(filled.tilt.last ?? 0)
            filled.drop.append(filled.drop.last ?? 0)
        }
        return filled
    }
}

/// One object's motion, advanced a record sample at a time — on its own, or stepped together with
/// the rest of the room so the furniture can't pass through itself.
nonisolated struct BlockSimulation: Sendable {
    enum Mode: Sendable {
        /// Hanging on a wall until its fixings give.
        case mounted
        case rest
        case slide
        case rock
        case toppling
        case fallingOff
        case finished
    }

    let block: RigidBlock
    private let excitation: BlockExcitation
    /// It stands on furniture that moves it toward its walls.
    let isCarried: Bool

    private let g = Seismic.g
    private let alpha: Double
    private let tanAlpha: Double
    private let p2: Double
    private let restitution: Double
    private let h: Double

    private(set) var mode: Mode
    private(set) var slide = SIMD2<Double>.zero
    private(set) var velocity = SIMD2<Double>.zero
    private(set) var theta = 0.0
    private var omega = 0.0
    private var pivot = 0
    private(set) var drop = 0.0
    private var dropVelocity = 0.0
    /// How far it can tip each way before reaching a wall or something fixed, from where it now is.
    private var tiltRoom = (positive: Double.pi / 2, negative: Double.pi / 2)
    /// Where a topple ends: against a wall, on furniture, or flat on the floor.
    private var toppleStart = 0.0
    private var landing = Double.pi / 2
    private var toppleEnd = Double.pi / 2
    private var fallSide = 1

    private var outcome = BlockResponse.Outcome.stayed
    private var peakTip = 0.0
    private var path = 0.0
    private var impacts = 0
    private(set) var failureTime: Double?
    private var firstMotion: Double?
    private var firstRock: Double?
    private var tipSide = 0
    private var hasRocked = false
    private var hasSlid = false

    init(_ block: RigidBlock, excitation: BlockExcitation, isCarried: Bool = false, mounted: Bool = false) {
        self.block = block
        mode = mounted ? .mounted : .rest
        self.excitation = excitation
        self.isCarried = isCarried && block.contact.hasWalls
        alpha = block.alpha
        tanAlpha = tan(block.alpha)
        p2 = pow(block.frequencyParameter, 2)
        restitution = block.restitution
        h = excitation.dt / Double(RigidBlockSolver.rockingSubsteps)
    }

    var hasFailed: Bool { outcome == .toppled || outcome == .fellOff }

    /// Standing upright on its base, at rest or sliding — the only state in which it shoves and is shoved.
    var isUpright: Bool { theta == 0 && drop == 0 && (mode == .rest || mode == .slide) }

    /// It may go over, or is already going over or falling, this step: where it lands matters.
    var mayLand: Bool {
        switch mode {
        case .toppling, .fallingOff: return true
        case .rock: return abs(theta) >= 0.5 * alpha
        default: return false
        }
    }

    /// Its centre has slid past the edge of what it stands on.
    private var isOffItsSupport: Bool {
        if let support = block.support { return !ContactShape.contains(support, slide) }
        if let edge = block.edgeDistance { return simd_length(slide) > edge }
        return false
    }

    /// Its fixings gave: it comes off the wall at `t`, falling away from it.
    mutating func release(at t: Double) {
        guard mode == .mounted else { return }
        mode = .fallingOff
        failureTime = t
        fallSide = roomToTip(side: 1, carry: []) >= roomToTip(side: -1, carry: []) ? 1 : -1
        pivot = fallSide
    }

    /// Nothing it does from here on changes the result — or, when recording, what's shown.
    func isSettled(recording: Bool) -> Bool {
        if mode == .finished { return !(isCarried && recording) }
        return (mode == .toppling || mode == .fallingOff) && !recording
    }

    // MARK: Stepping

    /// Housner's rocking equation about the current pivot.
    private func rockingAcceleration(_ angle: Double, along: Double, vertical: Double) -> Double {
        let s = Double(pivot)
        let normal = max(1 + vertical / g, 0.05)
        return -p2 * (normal * sin(s * alpha - angle) + (along / g) * cos(s * alpha - angle))
    }

    private func room(_ side: Int) -> Double { side > 0 ? tiltRoom.positive : tiltRoom.negative }

    /// How far it can tip toward `side` before it reaches a wall or something fixed in place.
    private func roomToTip(side: Int, carry: [Double]) -> Double {
        block.contact.roomToTip(side: side, slide: slide, carry: carry)
    }

    private mutating func measureTiltRoom(carry: [Double]) {
        guard block.contact.hasWalls || !block.contact.barriers.isEmpty else { return }
        tiltRoom = (roomToTip(side: 1, carry: carry), roomToTip(side: -1, carry: carry))
    }

    private func canRock(side: Int, carry: [Double]) -> Bool {
        roomToTip(side: side, carry: carry) > ContactShape.minimumRockingRoom
    }

    /// Where it would land toppling toward `side`: on the furniture around it, or something fixed.
    private func landingTilt(side: Int, obstacles: [LandingObstacle]?) -> Double {
        let contact = block.contact
        return min(
            contact.landingTilt(side: side, slide: slide, on: obstacles ?? contact.obstacles),
            contact.landingTilt(side: side, slide: slide, on: contact.barriers)
        )
    }

    private mutating func startRocking(side: Int, at t: Double, carry: [Double]) {
        mode = .rock
        pivot = side
        theta = 0
        omega = 0
        velocity = .zero
        measureTiltRoom(carry: carry)
        firstRock = firstRock ?? t
        firstMotion = firstMotion ?? t
    }

    /// Advances one record sample.
    ///
    /// - Parameters:
    ///   - carry: how far its support will have carried it toward each of its walls by the end of this step.
    ///   - supportFailed: its support has gone over; from now on it rides along, fixed in place on it.
    ///   - obstacles: where the furniture around it is now, when that furniture moves; otherwise it
    ///     lands on the furniture where it was scanned.
    ///   - blockers: furniture it can't shove out of its way, as walls it slides against this step.
    mutating func step(_ i: Int, carry: [Double] = [], supportFailed: Bool = false, obstacles: [LandingObstacle]? = nil, blockers: [WallConstraint] = []) {
        let contact = block.contact
        let (sliding, slidingCarry) = contact.adding(blockers, carry: carry)
        let count = excitation.count
        let dt = excitation.dt
        let t = Double(i) * dt
        let along = excitation.along[i]
        let across = excitation.across[i]
        let vertical = excitation.vertical[i]
        let normal = max(1 + vertical / g, 0.05)
        let horizontal = (along * along + across * across).squareRoot()

        if supportFailed, mode != .finished {
            mode = .finished
            velocity = .zero
            omega = 0
        }

        switch mode {
        case .mounted:
            break

        case .rest:
            let slideCapacity = block.staticFriction * g * normal
            let rockCapacity = tanAlpha * g * normal
            // The block tips away from the direction the floor accelerates.
            let rockSide = along > 0 ? -1 : 1
            let rockDemand = abs(along) / max(rockCapacity, 1e-9)
            var slideDemand = horizontal / max(slideCapacity, 1e-9)
            // A wall it's pressed against takes the part of the push that's into the wall.
            if slideDemand > 1, sliding.hasWalls {
                slideDemand = simd_length(sliding.unresisted(-SIMD2(along, across), slide: slide, carry: slidingCarry)) / max(slideCapacity, 1e-9)
            }
            if rockDemand > 1, rockDemand >= slideDemand, canRock(side: rockSide, carry: carry) {
                startRocking(side: rockSide, at: t, carry: carry)
            } else if slideDemand > 1 {
                mode = .slide
                firstMotion = firstMotion ?? t
            }

        case .slide:
            hasSlid = true
            let ground = SIMD2(along, across)
            let kineticCapacity = block.kineticFriction * g * normal
            let speed = (velocity.x * velocity.x + velocity.y * velocity.y).squareRoot()
            var next = velocity
            if speed < 1e-6 {
                let push = sliding.unresisted(-ground, slide: slide, carry: slidingCarry)
                let pushMagnitude = simd_length(push)
                if pushMagnitude <= block.staticFriction * g * normal {
                    velocity = .zero
                    mode = .rest
                    break
                }
                next = push / pushMagnitude * max(pushMagnitude - kineticCapacity, 0) * dt
            } else {
                let unit = velocity / speed
                next = velocity + (-ground - kineticCapacity * unit) * dt
                // Friction can stop the slide but never reverse it.
                if next.x * velocity.x + next.y * velocity.y <= 0 { next = .zero }
            }
            let before = slide
            slide += 0.5 * (velocity + next) * dt
            velocity = next
            // A wall stops it dead in the direction it hit; it can keep sliding along it. Walls
            // have the last word over furniture in the way.
            sliding.confine(&slide, velocity: &velocity, carry: slidingCarry)
            if !blockers.isEmpty { contact.confine(&slide, velocity: &velocity, carry: carry) }
            path += simd_length(slide - before)

            if isOffItsSupport {
                mode = .fallingOff
                outcome = .fellOff
                failureTime = t
                fallSide = slide.x >= 0 ? 1 : -1
                pivot = fallSide
                break
            }
            // While sliding, friction can only tip the block if it exceeds the restoring moment.
            let rockSide = along > 0 ? -1 : 1
            if block.kineticFriction >= tanAlpha, abs(along) > tanAlpha * g * normal, canRock(side: rockSide, carry: carry) {
                startRocking(side: rockSide, at: t, carry: carry)
            }

        case .rock:
            hasRocked = true
            // The walls only move relative to it when its support does.
            if isCarried { measureTiltRoom(carry: carry) }
            let nextAlong = i + 1 < count ? excitation.along[i + 1] : along
            let nextVertical = i + 1 < count ? excitation.vertical[i + 1] : vertical
            substeps: for step in 0..<RigidBlockSolver.rockingSubsteps {
                let f0 = Double(step) / Double(RigidBlockSolver.rockingSubsteps)
                let f1 = Double(step + 1) / Double(RigidBlockSolver.rockingSubsteps)
                let fm = (f0 + f1) / 2
                let a0 = along + (nextAlong - along) * f0, v0 = vertical + (nextVertical - vertical) * f0
                let am = along + (nextAlong - along) * fm, vm = vertical + (nextVertical - vertical) * fm
                let a1 = along + (nextAlong - along) * f1, v1 = vertical + (nextVertical - vertical) * f1

                let k1t = omega, k1w = rockingAcceleration(theta, along: a0, vertical: v0)
                let k2t = omega + 0.5 * h * k1w, k2w = rockingAcceleration(theta + 0.5 * h * k1t, along: am, vertical: vm)
                let k3t = omega + 0.5 * h * k2w, k3w = rockingAcceleration(theta + 0.5 * h * k2t, along: am, vertical: vm)
                let k4t = omega + h * k3w, k4w = rockingAcceleration(theta + h * k3t, along: a1, vertical: v1)
                let previousTheta = theta
                theta += h / 6 * (k1t + 2 * k2t + 2 * k3t + k4t)
                omega += h / 6 * (k1w + 2 * k2w + 2 * k3w + k4w)

                let s = Double(pivot)

                if s * theta < 0 {
                    // Back through upright. If it had really lifted, that's an impact on the
                    // other corner; if it never got going, it simply settles.
                    guard s * previousTheta > 1e-9 else {
                        theta = 0
                        omega = 0
                        mode = .rest
                        break substeps
                    }
                    impacts += 1
                    theta = 0
                    omega *= restitution
                    pivot = -pivot
                    if abs(omega) < 1e-3 || room(pivot) <= ContactShape.minimumRockingRoom {
                        omega = 0
                        mode = .rest
                        break substeps
                    }
                } else if s * theta >= alpha && s * omega > 0 && room(pivot) > alpha {
                    mode = .toppling
                    outcome = .toppled
                    tipSide = pivot
                    failureTime = t + Double(step + 1) * h
                    toppleStart = s * theta
                    landing = landingTilt(side: pivot, obstacles: obstacles)
                    toppleEnd = max(min(room(pivot), landing), toppleStart)
                    peakTip = max(peakTip, abs(theta) / alpha)
                    break substeps
                } else if s * theta > room(pivot) {
                    // It hit a wall before its tipping point: the wall knocks it back.
                    theta = s * room(pivot)
                    if s * omega > 0 { omega *= -ContactShape.wallRestitution }
                }
                peakTip = max(peakTip, abs(theta) / alpha)
            }

        case .toppling:
            // Gravity finishes the fall: Housner's equation with the floor motion removed, until
            // it lies on its face, leans on a wall, or lands on the furniture in the way — which
            // may itself be moving.
            if isCarried || obstacles != nil {
                if obstacles != nil { landing = landingTilt(side: pivot, obstacles: obstacles) }
                let wallRoom = isCarried ? roomToTip(side: pivot, carry: carry) : room(pivot)
                toppleEnd = max(min(wallRoom, landing), toppleStart)
            }
            for _ in 0..<RigidBlockSolver.rockingSubsteps {
                let s = Double(pivot)
                omega += -p2 * sin(s * alpha - theta) * h
                theta += omega * h
                if s * theta >= toppleEnd {
                    theta = s * toppleEnd
                    omega = 0
                    if !isCarried && obstacles == nil { mode = .finished }
                    break
                }
                // Past its tipping point gravity only takes it further over.
                if s * theta < toppleStart {
                    theta = s * toppleStart
                    omega = max(s * omega, 0) * s
                }
            }

        case .fallingOff:
            // Over the edge: keeps its horizontal speed, drops, and turns over as it lands —
            // stopped by any wall it meets on the way.
            let fallTime = (2 * max(block.dropHeight, 0.05) / g).squareRoot()
            slide += velocity * dt
            sliding.confine(&slide, velocity: &velocity, carry: slidingCarry)
            if !blockers.isEmpty { contact.confine(&slide, velocity: &velocity, carry: carry) }
            // It lands on whatever is beneath it — the floor, or furniture lower down.
            let around = obstacles ?? contact.obstacles
            var landsAt = max(block.dropHeight, 0)
            for obstacle in around where obstacle.top < 0.02 && -obstacle.top < landsAt
                && ContactShape.overlaps(halfExtents: SIMD2(contact.pivotOffset, contact.halfLength), at: slide, obstacle.corners) {
                landsAt = max(-obstacle.top, 0)
            }
            dropVelocity += g * dt
            drop = min(drop + dropVelocity * dt, landsAt)
            let progress = min(drop / max(landsAt, 0.05), 1)
            let wallRoom = contact.hasWalls ? contact.tiltLimit(side: fallSide, slide: slide, carry: carry) : .pi / 2
            // It turns over onto whatever is beside where it lands.
            let lowered = around.map { LandingObstacle(corners: $0.corners, bottom: $0.bottom + drop, top: $0.top + drop) }
            let landingRoom = max(contact.landingTilt(side: fallSide, slide: slide, on: lowered), 0)
            theta = Double(fallSide) * min(progress * .pi / 2, wallRoom, landingRoom)
            if drop >= landsAt || Double(i) * dt - (failureTime ?? 0) > fallTime * 1.5 {
                mode = .finished
            }

        case .finished:
            break
        }

        // Its support may have carried it into a wall: the wall pushes it back across the
        // support's top, and straightens it if it was leaning that way.
        follow(carry: carry)
    }

    // MARK: Being pushed

    /// Something ran into it: it moves by `offset` (in its own frame) and, if the push set it
    /// going, carries on at `newVelocity` — never through a wall, or into something it can't shove.
    mutating func shove(by offset: SIMD2<Double>, velocity newVelocity: SIMD2<Double>, blockers: [WallConstraint] = []) {
        slide += offset
        velocity = newVelocity
        if mode == .rest && simd_length(newVelocity) > 1e-6 {
            mode = .slide
            hasSlid = true
        }
        block.contact.adding(blockers, carry: []).shape.confine(&slide, velocity: &velocity)
        // Walls have the last word.
        block.contact.confine(&slide, velocity: &velocity)
    }

    /// Something it can't push aside stops it tipping past `limit`. Rocking, it bounces off; once
    /// over, it leans on it — held up, but never pushed back past the point where it went over.
    mutating func stopTilt(at limit: Double) {
        let s: Double = theta >= 0 ? 1 : -1
        switch mode {
        case .rock:
            guard abs(theta) > limit else { return }
            theta = s * max(limit, 0)
            if s * omega > 0 { omega *= -ContactShape.wallRestitution }
        case .toppling:
            guard abs(theta) > limit else { return }
            if limit < toppleStart {
                // Caught short of its tipping point by something that won't give way: its weight
                // swings it back, so it didn't go over after all — it's rocking again.
                mode = .rock
                outcome = .stayed
                failureTime = nil
                tipSide = 0
                theta = s * max(limit, 0)
                omega = 0
                tiltRoom = (positive: Double.pi / 2, negative: Double.pi / 2)
                measureTiltRoom(carry: [])
            } else {
                theta = s * limit
                omega = 0
            }
        default:
            return
        }
    }

    /// Keeps it clear of its walls wherever its support has carried it.
    mutating func follow(carry: [Double]) {
        guard isCarried else { return }
        block.contact.confine(&slide, velocity: &velocity, carry: carry)
        if theta != 0 {
            let side = theta > 0 ? 1 : -1
            let limit = block.contact.tiltLimit(side: side, slide: slide, carry: carry)
            if abs(theta) > limit {
                theta = Double(side) * limit
                if Double(side) * omega > 0 { omega = 0 }
            }
        }
    }

    // MARK: Result

    func response(track: MotionTrack?) -> BlockResponse {
        var outcome = self.outcome
        if outcome == .stayed {
            if hasRocked && peakTip > 0.02 { outcome = .rocked }
            else if hasSlid && simd_length(slide) > 0.005 { outcome = .slid }
        }
        return BlockResponse(
            outcome: outcome,
            slideDistance: simd_length(slide),
            slidePath: path,
            peakTipRatio: min(peakTip, outcome == .toppled ? 1 : peakTip),
            failureTime: failureTime,
            firstMotionTime: firstMotion,
            firstRockTime: firstRock,
            tipSide: tipSide,
            impacts: impacts,
            track: track
        )
    }
}
