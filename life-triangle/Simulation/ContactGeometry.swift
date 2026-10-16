//
//  ContactGeometry.swift
//  life-triangle
//
//  What a shaken object can bump into. The rigid-block equations alone know
//  nothing about the room, so without this an object near a wall would slide
//  or tip straight through it. Each object carries the walls around it and the
//  corners of its shape (with whatever stands on it), all in its own frame, and
//  the solver never lets any corner — slid, tilted, or falling — past a wall's
//  scanned surface:
//
//    sliding    the wall takes the push into it; the object only slides along it
//    rocking    a wall it reaches before its tipping angle α knocks it back, so
//               it can't overturn that way (a wall farther off can't stop it)
//    toppling   it comes to rest leaning on the wall, or on the furniture it
//               lands on, instead of lying flat through it
//
//  A corner at (x, y) from the pivot edge — x along the direction it tips, y up —
//  is at x·cos θ + y·sin θ once tilted by θ, so the tilt at which it reaches a
//  wall has a closed form: no searching, cheap enough to check every sample.
//

import Foundation
import simd

/// A wall near an object, in the object's own (along, across) frame.
nonisolated struct WallConstraint: Sendable, Hashable {
    /// Unit vector from the object toward the wall.
    var normal: SIMD2<Double>
    /// How far the object, where it was scanned, can move toward the wall before its nearest corner
    /// touches it, m. Negative only for furniture in its way that has already reached into it.
    var gap: Double
}

/// Furniture a toppling object can land on, in the object's own frame.
nonisolated struct LandingObstacle: Sendable, Hashable {
    /// The obstacle's footprint corners, (along, across) from the object's centre, m.
    var corners: [SIMD2<Double>]
    /// Its bottom and top, measured up from the object's base, m.
    var bottom: Double
    var top: Double
}

nonisolated struct ContactShape: Sendable, Hashable {
    /// Half its depth along the tipping axis: it pivots on the bottom edge this far from its centre, m.
    var pivotOffset: Double
    /// Half its length across the tipping axis, m.
    var halfLength: Double
    /// Its height, m.
    var height: Double
    /// Corners of the object and of anything standing on it: (along, across, up from its base), m.
    var corners: [SIMD3<Double>]
    var walls: [WallConstraint]
    /// Furniture around it, where it was scanned: it can land on it, and shoves it aside.
    var obstacles: [LandingObstacle]
    /// Built-in and anchored things around it: they stop it like a wall does.
    var barriers: [LandingObstacle] = []

    /// An object in open space.
    static let free = ContactShape(pivotOffset: 0, halfLength: 0, height: 0, corners: [], walls: [], obstacles: [])

    /// Below this much room to tip, an object pressed against a wall can't start rocking toward it, rad.
    static let minimumRockingRoom = 0.01

    /// How much of its speed something keeps when it rocks into a wall.
    static let wallRestitution = 0.3

    var hasWalls: Bool { !walls.isEmpty }

    /// The same shape, with more walls for this step — furniture it can't shove out of its way —
    /// and `carry` padded to match.
    func adding(_ more: [WallConstraint], carry: [Double]) -> (shape: ContactShape, carry: [Double]) {
        guard !more.isEmpty else { return (self, carry) }
        var shape = self
        shape.walls += more
        return (shape, carry.isEmpty ? [] : carry + Array(repeating: 0, count: more.count))
    }

    /// How far the object may still move toward wall `index`, given how far it has slid and how
    /// far whatever it stands on has carried it that way.
    private func room(_ index: Int, slide: SIMD2<Double>, carry: [Double]) -> Double {
        walls[index].gap - simd_dot(walls[index].normal, slide) - (carry.isEmpty ? 0 : carry[index])
    }

    // MARK: Sliding

    /// Stops the object at any wall it has reached and takes away the part of its velocity that
    /// was carrying it into the wall, so it can only slide along it. Returns whether it touched one.
    @discardableResult
    func confine(_ slide: inout SIMD2<Double>, velocity: inout SIMD2<Double>, carry: [Double] = []) -> Bool {
        var touched = false
        // A few passes settle a corner between two walls.
        for _ in 0..<3 {
            var moved = false
            for index in walls.indices {
                let excess = -room(index, slide: slide, carry: carry)
                guard excess > 0 else { continue }
                let normal = walls[index].normal
                slide -= excess * normal
                let into = simd_dot(velocity, normal)
                if into > 0 { velocity -= into * normal }
                moved = true
                touched = true
            }
            if !moved { break }
        }
        return touched
    }

    /// The part of a push that walls the object is already touching don't take up.
    func unresisted(_ push: SIMD2<Double>, slide: SIMD2<Double>, carry: [Double] = []) -> SIMD2<Double> {
        var push = push
        for _ in 0..<2 {
            for index in walls.indices where room(index, slide: slide, carry: carry) < 1e-4 {
                let normal = walls[index].normal
                let into = simd_dot(push, normal)
                if into > 0 { push -= into * normal }
            }
        }
        return push
    }

    // MARK: Tipping

    /// The largest tilt toward `side` (+1/−1 along the tipping axis) before any corner touches a
    /// wall, rad, up to lying flat (π/2).
    func tiltLimit(side: Int, slide: SIMD2<Double>, carry: [Double] = []) -> Double {
        var limit = Double.pi / 2
        let s = Double(side)
        for index in walls.indices {
            let normal = walls[index].normal
            // Toward the wall, along the direction it tips.
            let sigma = normal.x * s
            guard abs(sigma) > 1e-6 else { continue }
            let room = room(index, slide: slide, carry: carry)
            var reach = -Double.infinity
            for corner in corners { reach = max(reach, normal.x * corner.x + normal.y * corner.y) }
            for corner in corners {
                // How far this corner can move toward the wall before the nearest one touches it.
                let slack = room + reach - (normal.x * corner.x + normal.y * corner.y)
                let x = s * corner.x - pivotOffset
                let y = corner.z
                let rho = (x * x + y * y).squareRoot()
                guard rho > 1e-6 else { continue }
                let phi = atan2(x, y)
                let contact: Double?
                if slack <= 1e-9 {
                    // Already touching: any tilt that moves it toward the wall is blocked.
                    contact = sigma * y > 1e-9 ? 0 : nil
                } else if sigma > 0 {
                    // It reaches the wall when σ·(ρ·sin(θ + φ) − x) = slack.
                    let k = (slack / sigma + x) / rho
                    contact = k <= 1 ? max(asin(max(k, -1)) - phi, 0) : nil
                } else {
                    // Only a corner ahead of the pivot swings back toward a wall behind it.
                    let k = (x - slack / -sigma) / rho
                    if k >= -1 && k <= 1 {
                        let angle = Double.pi - asin(k) - phi
                        contact = angle >= 0 ? angle : nil
                    } else {
                        contact = nil
                    }
                }
                if let contact { limit = min(limit, contact) }
            }
        }
        return limit
    }

    /// How far it can tip toward `side` before it meets a wall or something fixed in place, rad.
    func roomToTip(side: Int, slide: SIMD2<Double> = .zero, carry: [Double] = []) -> Double {
        min(tiltLimit(side: side, slide: slide, carry: carry), landingTilt(side: side, slide: slide, on: barriers))
    }

    /// The tilt at which a toppling object lands on the furniture around it, rad (π/2 if it
    /// reaches the floor clear of everything).
    func landingTilt(side: Int, slide: SIMD2<Double>) -> Double {
        min(landingTilt(side: side, slide: slide, on: obstacles), landingTilt(side: side, slide: slide, on: barriers))
    }

    /// The tilt toward `side` at which its face first meets one of `obstacles`, rad.
    func landingTilt(side: Int, slide: SIMD2<Double>, on obstacles: [LandingObstacle]) -> Double {
        var tilt = Double.pi / 2
        let s = Double(side)
        for obstacle in obstacles where obstacle.top > 0.02 {
            // The obstacle's footprint in the strip the object sweeps as it falls, ahead of its face.
            guard let nearest = Self.nearestAhead(obstacle.corners, offset: -slide, side: s, pivot: pivotOffset, halfLength: halfLength) else { continue }
            let d = max(nearest, 0)
            let bottom = max(obstacle.bottom, 0)
            if let contact = Self.contactTilt(distance: d, bottom: bottom, top: obstacle.top, height: height) {
                tilt = min(tilt, contact)
            }
        }
        return tilt
    }

    /// The tilt at which a block of `height`, tipping about its base edge, first touches a box
    /// whose near face is `distance` ahead of that edge and spans `bottom`…`top` above it, rad.
    static func contactTilt(distance d: Double, bottom: Double, top: Double, height: Double) -> Double? {
        if d * d + top * top <= height * height {
            // Its face comes down on the box's near top edge.
            return atan2(d, top)
        }
        if d * d + bottom * bottom <= height * height {
            // Its top edge meets the box's near side.
            return asin(min(d / height, 1))
        }
        return nil
    }

    /// How far ahead of its pivot edge something spanning `bottom`…`top` above its base must stay
    /// for a block of `height` and `depth` (along its tipping axis) leaning at `tilt` not to reach
    /// into it, m — the inverse of `contactTilt`.
    ///
    /// It's the farthest the tilted block's outline reaches within that band of heights: lying
    /// nearly flat, a block is low but long, and still in the way of anything on the floor.
    static func clearance(tilt: Double, bottom: Double, top: Double, height: Double, depth: Double) -> Double {
        guard tilt > 1e-6, top > bottom else { return 0 }
        let s = sin(tilt), c = cos(tilt)
        // Its outline in the tipping plane, from the pivot edge: x ahead of it, y up.
        let outline = [
            SIMD2(0.0, 0.0),
            SIMD2(height * s, height * c),
            SIMD2(height * s - depth * c, height * c + depth * s),
            SIMD2(-depth * c, depth * s),
        ]
        var reach = -Double.infinity
        for index in outline.indices {
            let a = outline[index], b = outline[(index + 1) % outline.count]
            if a.y >= bottom && a.y <= top { reach = max(reach, a.x) }
            for level in [bottom, top] where (a.y - level) * (b.y - level) < 0 {
                reach = max(reach, a.x + (b.x - a.x) * (level - a.y) / (b.y - a.y))
            }
        }
        return max(reach, 0)
    }

    /// Whether a rectangle of `halfExtents` (along, across), centred at `center` and square to the
    /// object's own axes, overlaps a convex polygon (separating axis theorem).
    static func overlaps(halfExtents: SIMD2<Double>, at center: SIMD2<Double>, _ polygon: [SIMD2<Double>]) -> Bool {
        guard polygon.count >= 3 else { return false }
        let rectangle = [SIMD2(-1.0, -1), SIMD2(1.0, -1), SIMD2(1.0, 1), SIMD2(-1.0, 1)].map { center + $0 * halfExtents }
        var axes = [SIMD2(1.0, 0), SIMD2(0.0, 1)]
        for index in polygon.indices {
            let edge = polygon[(index + 1) % polygon.count] - polygon[index]
            axes.append(SIMD2(-edge.y, edge.x))
        }
        for axis in axes {
            let a = rectangle.map { simd_dot($0, axis) }, b = polygon.map { simd_dot($0, axis) }
            if a.max()! <= b.min()! || b.max()! <= a.min()! { return false }
        }
        return true
    }

    /// Whether a point lies inside a convex polygon (corners in order, either way round).
    static func contains(_ polygon: [SIMD2<Double>], _ point: SIMD2<Double>) -> Bool {
        guard polygon.count >= 3 else { return false }
        var sign = 0.0
        for index in polygon.indices {
            let a = polygon[index], b = polygon[(index + 1) % polygon.count]
            let cross = (b.x - a.x) * (point.y - a.y) - (b.y - a.y) * (point.x - a.x)
            if cross == 0 { continue }
            if sign == 0 { sign = cross } else if (cross > 0) != (sign > 0) { return false }
        }
        return true
    }

    /// How far the nearest part of a convex footprint (shifted by `offset`) lies ahead of a pivot
    /// edge `pivot` metres along the tipping axis toward `side`, within the strip |across| ≤
    /// `halfLength` that a tipping object sweeps — 0 if it straddles the edge, nil if no part of it
    /// is in the strip ahead.
    ///
    /// A linear function's extremes over a convex polygon cut by a strip lie at the polygon's
    /// corners inside the strip or where its edges cross the strip's sides, so no clipping is needed.
    static func nearestAhead(_ corners: [SIMD2<Double>], offset: SIMD2<Double>, side s: Double, pivot: Double, halfLength: Double) -> Double? {
        var low = Double.infinity, high = -Double.infinity
        let count = corners.count
        for index in 0..<count {
            let a = corners[index] + offset
            if abs(a.y) <= halfLength {
                low = min(low, s * a.x)
                high = max(high, s * a.x)
            }
            let b = corners[(index + 1) % count] + offset
            for edge in [-halfLength, halfLength] where (a.y - edge) * (b.y - edge) < 0 {
                let x = a.x + (b.x - a.x) * (edge - a.y) / (b.y - a.y)
                low = min(low, s * x)
                high = max(high, s * x)
            }
        }
        guard high >= pivot else { return nil }
        return max(low - pivot, 0)
    }
}

// MARK: - Riding on furniture

/// How the furniture an object stands on moves it toward each of the object's walls.
nonisolated struct SupportMotion: Sendable {
    /// Per record sample, per wall (in the order of the object's walls): how far the support has
    /// carried the object toward that wall, m.
    var carry: [[Double]]
    /// When the support went over, s. From then on the object rides it, fixed in place on it.
    var failureTime: Double?

    func carry(at index: Int) -> [Double] {
        guard !carry.isEmpty else { return [] }
        return carry[min(max(index, 0), carry.count - 1)]
    }
}

/// How the furniture an object stands on carries it toward the object's walls as it slides and tilts.
nonisolated struct HostCarry: Sendable {
    /// Half the host's depth along its tipping axis: where it pivots, m.
    var hostPivot: Double
    /// The object's corners in the host's frame: (along, across, up from the host's base), m.
    var corners: [SIMD3<Double>]
    /// The object's wall normals, turned into the host's frame.
    var normals: [SIMD2<Double>]

    /// Per wall, how far the host's slide and tilt have moved the object toward it, m.
    func carry(slide: SIMD2<Double>, tilt: Double) -> [Double] {
        guard !normals.isEmpty, !corners.isEmpty else { return [] }
        let s = tilt >= 0 ? 1.0 : -1.0
        let c = cos(abs(tilt)), sn = sin(abs(tilt))
        var row = Array(repeating: -Double.infinity, count: normals.count)
        for corner in corners {
            // Where the host's slide and tilt put this corner, relative to where it was.
            let x = s * corner.x - hostPivot
            let moved = x * c + corner.z * sn
            let displacement = slide + SIMD2(s * (moved - x), 0)
            for (w, normal) in normals.enumerated() {
                row[w] = max(row[w], simd_dot(normal, displacement))
            }
        }
        return row
    }
}
