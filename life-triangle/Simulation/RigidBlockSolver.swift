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

import Foundation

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
    /// A wall within a few centimetres of the face stops it tipping toward that face.
    var blockedPositive: Bool = false
    var blockedNegative: Bool = false
    /// How far it can slide before passing the edge of the furniture it stands on, m.
    var edgeDistance: Double?
    /// How far it falls if it goes over the edge, m.
    var dropHeight: Double = 0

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

    func isBlocked(side: Int) -> Bool { side > 0 ? blockedPositive : blockedNegative }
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

    private enum Mode {
        case rest
        case slide
        case rock
        case toppling
        case fallingOff
        case finished
    }

    static func solve(_ block: RigidBlock, excitation: BlockExcitation, trackInterval: Double? = nil) -> BlockResponse {
        let g = Seismic.g
        let dt = excitation.dt
        let count = excitation.count
        let alpha = block.alpha
        let tanAlpha = tan(alpha)
        let p2 = pow(block.frequencyParameter, 2)
        let restitution = block.restitution
        let h = dt / Double(rockingSubsteps)

        var mode = Mode.rest
        var slide = SIMD2<Double>.zero
        var velocity = SIMD2<Double>.zero
        var theta = 0.0
        var omega = 0.0
        var pivot = 0
        var drop = 0.0
        var dropVelocity = 0.0

        var outcome = BlockResponse.Outcome.stayed
        var peakTip = 0.0
        var path = 0.0
        var impacts = 0
        var failureTime: Double?
        var firstMotion: Double?
        var firstRock: Double?
        var tipSide = 0
        var hasRocked = false
        var hasSlid = false

        let recordStride = trackInterval.map { max(Int(($0 / dt).rounded()), 1) }
        var track = trackInterval.map { MotionTrack(interval: $0) }

        func record() {
            guard track != nil else { return }
            track!.slide.append(SIMD2(Float(slide.x), Float(slide.y)))
            track!.tilt.append(Float(theta))
            track!.drop.append(Float(drop))
        }

        /// Housner's rocking equation about the current pivot.
        func rockingAcceleration(_ angle: Double, along: Double, vertical: Double) -> Double {
            let s = Double(pivot)
            let normal = max(1 + vertical / g, 0.05)
            return -p2 * (normal * sin(s * alpha - angle) + (along / g) * cos(s * alpha - angle))
        }

        for i in 0..<count {
            if let recordStride, i % recordStride == 0 { record() }
            if mode == .finished { break }
            if (mode == .toppling || mode == .fallingOff) && track == nil { break }

            let t = Double(i) * dt
            let along = excitation.along[i]
            let across = excitation.across[i]
            let vertical = excitation.vertical[i]
            let normal = max(1 + vertical / g, 0.05)
            let horizontal = (along * along + across * across).squareRoot()

            switch mode {
            case .rest:
                let slideCapacity = block.staticFriction * g * normal
                let rockCapacity = tanAlpha * g * normal
                // The block tips away from the direction the floor accelerates.
                let rockSide = along > 0 ? -1 : 1
                let rockDemand = abs(along) / max(rockCapacity, 1e-9)
                let slideDemand = horizontal / max(slideCapacity, 1e-9)
                if rockDemand > 1, rockDemand >= slideDemand, !block.isBlocked(side: rockSide) {
                    mode = .rock
                    pivot = rockSide
                    theta = 0
                    omega = 0
                    firstRock = firstRock ?? t
                    firstMotion = firstMotion ?? t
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
                    if horizontal <= block.staticFriction * g * normal {
                        velocity = .zero
                        mode = .rest
                        break
                    }
                    let direction = -ground / max(horizontal, 1e-9)
                    next = direction * max(horizontal - kineticCapacity, 0) * dt
                } else {
                    let unit = velocity / speed
                    next = velocity + (-ground - kineticCapacity * unit) * dt
                    // Friction can stop the slide but never reverse it.
                    if next.x * velocity.x + next.y * velocity.y <= 0 { next = .zero }
                }
                let step = 0.5 * (velocity + next) * dt
                slide += step
                path += (step.x * step.x + step.y * step.y).squareRoot()
                velocity = next

                if let edge = block.edgeDistance, (slide.x * slide.x + slide.y * slide.y).squareRoot() > edge {
                    mode = .fallingOff
                    outcome = .fellOff
                    failureTime = t
                    break
                }
                // While sliding, friction can only tip the block if it exceeds the restoring moment.
                let rockSide = along > 0 ? -1 : 1
                if block.kineticFriction >= tanAlpha, abs(along) > tanAlpha * g * normal, !block.isBlocked(side: rockSide) {
                    mode = .rock
                    pivot = rockSide
                    theta = 0
                    omega = 0
                    velocity = .zero
                    firstRock = firstRock ?? t
                }

            case .rock:
                hasRocked = true
                let nextAlong = i + 1 < count ? excitation.along[i + 1] : along
                let nextVertical = i + 1 < count ? excitation.vertical[i + 1] : vertical
                substeps: for step in 0..<rockingSubsteps {
                    let f0 = Double(step) / Double(rockingSubsteps)
                    let f1 = Double(step + 1) / Double(rockingSubsteps)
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
                    peakTip = max(peakTip, abs(theta) / alpha)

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
                        if abs(omega) < 1e-3 || block.isBlocked(side: pivot) {
                            omega = 0
                            mode = .rest
                            break substeps
                        }
                    } else if s * theta >= alpha && s * omega > 0 {
                        mode = .toppling
                        outcome = .toppled
                        tipSide = pivot
                        failureTime = t + Double(step + 1) * h
                        break substeps
                    }
                }

            case .toppling:
                // Gravity finishes the fall: Housner's equation with the floor motion removed, until
                // the object lies on its face.
                for _ in 0..<rockingSubsteps {
                    let s = Double(pivot)
                    omega += -p2 * sin(s * alpha - theta) * h
                    theta += omega * h
                    if abs(theta) >= .pi / 2 {
                        theta = s * .pi / 2
                        mode = .finished
                        break
                    }
                }

            case .fallingOff:
                // Over the edge: keeps its horizontal speed, drops, and turns over as it lands.
                let fallTime = (2 * max(block.dropHeight, 0.05) / g).squareRoot()
                dropVelocity += g * dt
                drop = min(drop + dropVelocity * dt, max(block.dropHeight, 0))
                slide += velocity * dt
                let progress = min(drop / max(block.dropHeight, 0.05), 1)
                let side = slide.x >= 0 ? 1.0 : -1.0
                theta = side * progress * .pi / 2
                if drop >= block.dropHeight || Double(i) * dt - (failureTime ?? 0) > fallTime * 1.5 {
                    mode = .finished
                }

            case .finished:
                break
            }
        }

        if outcome == .stayed {
            if hasRocked && peakTip > 0.02 { outcome = .rocked }
            else if hasSlid && (slide.x * slide.x + slide.y * slide.y).squareRoot() > 0.005 { outcome = .slid }
        }

        // Hold the final pose for the rest of the record.
        if var filled = track, let recordStride {
            let expected = (count - 1) / recordStride + 1
            while filled.tilt.count < expected {
                filled.slide.append(filled.slide.last ?? .zero)
                filled.tilt.append(filled.tilt.last ?? 0)
                filled.drop.append(filled.drop.last ?? 0)
            }
            track = filled
        }

        return BlockResponse(
            outcome: outcome,
            slideDistance: (slide.x * slide.x + slide.y * slide.y).squareRoot(),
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
