//
//  SpatialIntersectionEngine.swift
//  life-triangle
//
//  Real 2D computational geometry (Separating Axis Theorem for oriented-rectangle
//  intersection, segment-distance for clearance) — deliberately not "if table != nil"
//  style heuristics (spec §16).
//

import simd

nonisolated enum SpatialIntersectionEngine {

    /// True if two oriented footprints overlap (and their vertical extents overlap).
    static func rectanglesIntersect(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Bool {
        guard a.verticalOverlaps(b) else { return false }
        return satOverlap(a, b)
    }

    /// Minimum horizontal (ground-plane) distance between two footprints' boundaries.
    /// Returns 0 if they intersect. Ignores vertical extent — used for clearance checks
    /// that should apply regardless of height (e.g. "stay away from windows").
    static func horizontalDistance(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Float {
        if satOverlap(a, b) { return 0 }
        var minDistance = Float.greatestFiniteMagnitude
        let edgesA = edges(of: a)
        let edgesB = edges(of: b)
        for edgeA in edgesA {
            for edgeB in edgesB {
                minDistance = min(minDistance, segmentDistance(edgeA.0, edgeA.1, edgeB.0, edgeB.1))
            }
        }
        return minDistance
    }

    /// True if two footprints overlap on the ground plane, regardless of height. Used for hazards
    /// that can fall or break downward onto whatever is beneath them.
    static func footprintsOverlap(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Bool {
        satOverlap(a, b)
    }

    /// True if `a` is within `clearance` meters of `b` (or overlapping it).
    static func isWithinClearance(_ a: OrientedRect2D, of b: OrientedRect2D, clearance: Float) -> Bool {
        horizontalDistance(a, b) < clearance
    }

    // MARK: - Separating Axis Theorem

    private static func satOverlap(_ a: OrientedRect2D, _ b: OrientedRect2D) -> Bool {
        let axes = [a.axes.x, a.axes.z, b.axes.x, b.axes.z]
        let cornersA = a.corners
        let cornersB = b.corners
        for axis in axes {
            let (minA, maxA) = project(cornersA, onto: axis)
            let (minB, maxB) = project(cornersB, onto: axis)
            if maxA < minB || maxB < minA { return false }
        }
        return true
    }

    private static func project(_ points: [SIMD2<Float>], onto axis: SIMD2<Float>) -> (Float, Float) {
        var minV = Float.greatestFiniteMagnitude
        var maxV = -Float.greatestFiniteMagnitude
        for p in points {
            let d = simd_dot(p, axis)
            minV = min(minV, d)
            maxV = max(maxV, d)
        }
        return (minV, maxV)
    }

    private static func edges(of rect: OrientedRect2D) -> [(SIMD2<Float>, SIMD2<Float>)] {
        let c = rect.corners
        return [(c[0], c[1]), (c[1], c[2]), (c[2], c[3]), (c[3], c[0])]
    }

    // MARK: - Segment distance

    private static func segmentDistance(_ p1: SIMD2<Float>, _ p2: SIMD2<Float>, _ p3: SIMD2<Float>, _ p4: SIMD2<Float>) -> Float {
        if segmentsIntersect(p1, p2, p3, p4) { return 0 }
        return min(
            min(pointToSegmentDistance(p1, p3, p4), pointToSegmentDistance(p2, p3, p4)),
            min(pointToSegmentDistance(p3, p1, p2), pointToSegmentDistance(p4, p1, p2))
        )
    }

    private static func pointToSegmentDistance(_ p: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
        let ab = b - a
        let lengthSquared = simd_dot(ab, ab)
        if lengthSquared < 1e-8 { return simd_distance(p, a) }
        let t = max(0, min(1, simd_dot(p - a, ab) / lengthSquared))
        return simd_distance(p, a + ab * t)
    }

    private static func segmentsIntersect(_ p1: SIMD2<Float>, _ p2: SIMD2<Float>, _ p3: SIMD2<Float>, _ p4: SIMD2<Float>) -> Bool {
        func cross(_ o: SIMD2<Float>, _ a: SIMD2<Float>, _ b: SIMD2<Float>) -> Float {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }
        let d1 = cross(p3, p4, p1)
        let d2 = cross(p3, p4, p2)
        let d3 = cross(p1, p2, p3)
        let d4 = cross(p1, p2, p4)
        return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))
    }
}
