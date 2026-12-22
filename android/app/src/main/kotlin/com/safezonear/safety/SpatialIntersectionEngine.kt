package com.safezonear.safety

import com.safezonear.model.OrientedRect2D
import com.safezonear.model.Vec2
import kotlin.math.max
import kotlin.math.min

/** 2D computational geometry: separating-axis tests and segment distances for oriented footprints. */
object SpatialIntersectionEngine {

    /** True if two footprints overlap on the ground plane and in height. */
    fun rectanglesIntersect(a: OrientedRect2D, b: OrientedRect2D) = a.verticalOverlaps(b) && footprintsOverlap(a, b)

    /** Minimum horizontal distance between two footprints' edges; 0 if they intersect. Ignores height. */
    fun horizontalDistance(a: OrientedRect2D, b: OrientedRect2D): Float {
        if (footprintsOverlap(a, b)) return 0f
        var minimum = Float.MAX_VALUE
        val ca = a.corners
        val cb = b.corners
        for (i in 0 until 4) for (j in 0 until 4) {
            minimum = min(minimum, segmentDistance(ca[i], ca[(i + 1) % 4], cb[j], cb[(j + 1) % 4]))
        }
        return minimum
    }

    /** True if two footprints overlap on the ground plane, regardless of height. */
    fun footprintsOverlap(a: OrientedRect2D, b: OrientedRect2D): Boolean {
        val ca = a.corners
        val cb = b.corners
        return !separates(a.axisX, ca, cb) && !separates(a.axisZ, ca, cb) &&
            !separates(b.axisX, ca, cb) && !separates(b.axisZ, ca, cb)
    }

    fun isWithinClearance(a: OrientedRect2D, b: OrientedRect2D, clearance: Float) = horizontalDistance(a, b) < clearance

    private fun separates(axis: Vec2, a: List<Vec2>, b: List<Vec2>): Boolean {
        var minA = Float.MAX_VALUE
        var maxA = -Float.MAX_VALUE
        var minB = Float.MAX_VALUE
        var maxB = -Float.MAX_VALUE
        for (p in a) { val d = p dot axis; minA = min(minA, d); maxA = max(maxA, d) }
        for (p in b) { val d = p dot axis; minB = min(minB, d); maxB = max(maxB, d) }
        return maxA < minB || maxB < minA
    }

    private fun segmentDistance(p1: Vec2, p2: Vec2, p3: Vec2, p4: Vec2): Float {
        if (segmentsIntersect(p1, p2, p3, p4)) return 0f
        return minOf(
            pointToSegment(p1, p3, p4), pointToSegment(p2, p3, p4),
            pointToSegment(p3, p1, p2), pointToSegment(p4, p1, p2),
        )
    }

    fun pointToSegment(p: Vec2, a: Vec2, b: Vec2): Float {
        val ab = b - a
        val lengthSquared = ab.lengthSquared
        if (lengthSquared < 1e-8f) return p.distanceTo(a)
        val t = (((p - a) dot ab) / lengthSquared).coerceIn(0f, 1f)
        return p.distanceTo(a + ab * t)
    }

    private fun cross(o: Vec2, a: Vec2, b: Vec2) = (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)

    private fun segmentsIntersect(p1: Vec2, p2: Vec2, p3: Vec2, p4: Vec2): Boolean {
        val d1 = cross(p3, p4, p1)
        val d2 = cross(p3, p4, p2)
        val d3 = cross(p1, p2, p3)
        val d4 = cross(p1, p2, p4)
        return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))
    }
}
