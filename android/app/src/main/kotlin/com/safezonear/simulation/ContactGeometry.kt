package com.safezonear.simulation

import com.safezonear.model.Vec2d
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

// What a shaken object can bump into. Each object carries the walls around it and the corners of
// its shape (with whatever stands on it), in its own frame, and the solver never lets any corner,
// slid, tilted, or falling, past a wall's surface.
//
// A corner at (x, y) from the pivot edge, x along the direction it tips and y up, is at
// x·cos θ + y·sin θ once tilted by θ, so the tilt at which it reaches a wall has a closed form.
//
// These run at 200–800 Hz for every object in 20 earthquakes, so they work on primitives.

internal val NO_CARRY = DoubleArray(0)
private const val HALF_PI = PI / 2

/** A wall near an object: the unit vector toward it, and how far the object can move that way. */
class WallConstraint(val nx: Double, val ny: Double, val gap: Double)

/** Furniture a toppling object can land on. [corners] are (along, across) pairs from the object's centre. */
class LandingObstacle(val corners: DoubleArray, val bottom: Double, val top: Double) {
    fun lowered(drop: Double) = LandingObstacle(corners, bottom + drop, top + drop)
}

/** Position and velocity on the ground, in the object's own frame, changed in place. */
class SlideState {
    var x = 0.0
    var y = 0.0
    var vx = 0.0
    var vy = 0.0
}

class ContactShape(
    /** Half its depth along the tipping axis: it pivots on the bottom edge this far from its centre, m. */
    val pivotOffset: Double,
    /** Half its length across the tipping axis, m. */
    val halfLength: Double,
    val height: Double,
    /** Corners of the object and of anything standing on it: (along, across, up) triples, m. */
    val corners: DoubleArray,
    val walls: Array<WallConstraint>,
    /** Furniture around it, where it was scanned: it can land on it, and shoves it aside. */
    val obstacles: List<LandingObstacle>,
    /** Built-in and anchored things around it: they stop it like a wall does. */
    val barriers: List<LandingObstacle> = emptyList(),
) {
    val hasWalls: Boolean get() = walls.isNotEmpty()

    /** The same shape with more walls: furniture it can't shove out of its way this step. */
    fun adding(more: List<WallConstraint>): ContactShape =
        if (more.isEmpty()) this else ContactShape(pivotOffset, halfLength, height, corners, walls + more, obstacles, barriers)

    /** How far it may still move toward wall [index], given its slide and how far its support carried it. */
    private fun room(index: Int, x: Double, y: Double, carry: DoubleArray): Double {
        val wall = walls[index]
        return wall.gap - (wall.nx * x + wall.ny * y) - if (index < carry.size) carry[index] else 0.0
    }

    /**
     * Stops the object at any wall it has reached and removes the part of its velocity that was
     * carrying it into the wall, so it can only slide along it.
     */
    fun confine(state: SlideState, carry: DoubleArray = NO_CARRY) {
        // A few passes settle a corner between two walls.
        repeat(3) {
            var moved = false
            for (index in walls.indices) {
                val excess = -room(index, state.x, state.y, carry)
                if (excess <= 0) continue
                val wall = walls[index]
                state.x -= excess * wall.nx
                state.y -= excess * wall.ny
                val into = state.vx * wall.nx + state.vy * wall.ny
                if (into > 0) {
                    state.vx -= into * wall.nx
                    state.vy -= into * wall.ny
                }
                moved = true
            }
            if (!moved) return
        }
    }

    /** The part of a push that walls the object is already touching don't take up. */
    fun unresisted(pushX: Double, pushY: Double, x: Double, y: Double, carry: DoubleArray, out: DoubleArray) {
        var px = pushX
        var py = pushY
        repeat(2) {
            for (index in walls.indices) {
                if (room(index, x, y, carry) >= 1e-4) continue
                val wall = walls[index]
                val into = px * wall.nx + py * wall.ny
                if (into > 0) {
                    px -= into * wall.nx
                    py -= into * wall.ny
                }
            }
        }
        out[0] = px
        out[1] = py
    }

    /** The largest tilt toward [side] (±1) before any corner touches a wall, rad, up to lying flat. */
    fun tiltLimit(side: Int, x: Double, y: Double, carry: DoubleArray = NO_CARRY): Double {
        var limit = HALF_PI
        val s = side.toDouble()
        for (index in walls.indices) {
            val wall = walls[index]
            // Toward the wall, along the direction it tips.
            val sigma = wall.nx * s
            if (abs(sigma) <= 1e-6) continue
            val room = room(index, x, y, carry)
            var reach = Double.NEGATIVE_INFINITY
            for (c in corners.indices step 3) reach = max(reach, wall.nx * corners[c] + wall.ny * corners[c + 1])
            for (c in corners.indices step 3) {
                // How far this corner can move toward the wall before the nearest one touches it.
                val slack = room + reach - (wall.nx * corners[c] + wall.ny * corners[c + 1])
                val cx = s * corners[c] - pivotOffset
                val cy = corners[c + 2]
                val rho = sqrt(cx * cx + cy * cy)
                if (rho <= 1e-6) continue
                val phi = atan2(cx, cy)
                if (slack <= 1e-9) {
                    // Already touching: any tilt that moves it toward the wall is blocked.
                    if (sigma * cy > 1e-9) limit = min(limit, 0.0)
                } else if (sigma > 0) {
                    // It reaches the wall when σ·(ρ·sin(θ + φ) − x) = slack.
                    val k = (slack / sigma + cx) / rho
                    if (k <= 1) limit = min(limit, max(asin(max(k, -1.0)) - phi, 0.0))
                } else {
                    // Only a corner ahead of the pivot swings back toward a wall behind it.
                    val k = (cx - slack / -sigma) / rho
                    if (k >= -1 && k <= 1) {
                        val angle = PI - asin(k) - phi
                        if (angle >= 0) limit = min(limit, angle)
                    }
                }
            }
        }
        return limit
    }

    /** How far it can tip toward [side] before it meets a wall or something fixed in place, rad. */
    fun roomToTip(side: Int, x: Double = 0.0, y: Double = 0.0, carry: DoubleArray = NO_CARRY): Double =
        min(tiltLimit(side, x, y, carry), landingTilt(side, x, y, barriers))

    /** The tilt toward [side] at which its face first meets one of [others], rad. */
    fun landingTilt(side: Int, x: Double, y: Double, others: List<LandingObstacle>): Double {
        var tilt = HALF_PI
        for (i in others.indices) {
            val obstacle = others[i]
            if (obstacle.top <= 0.02) continue
            val nearest = nearestAhead(obstacle.corners, -x, -y, side.toDouble(), pivotOffset, halfLength)
            if (nearest.isNaN()) continue
            val contact = contactTilt(max(nearest, 0.0), max(obstacle.bottom, 0.0), obstacle.top, height)
            if (!contact.isNaN()) tilt = min(tilt, contact)
        }
        return tilt
    }

    companion object {
        /** An object in open space. */
        val Free = ContactShape(0.0, 0.0, 0.0, DoubleArray(0), emptyArray(), emptyList())

        /** Below this much room to tip, an object pressed against a wall can't start rocking toward it. */
        const val MINIMUM_ROCKING_ROOM = 0.01

        /** How much of its speed something keeps when it rocks into a wall. */
        const val WALL_RESTITUTION = 0.3

        /**
         * The tilt at which a block of [height], tipping about its base edge, first touches a box whose
         * near face is [d] ahead of that edge and spans [bottom]…[top] above it, rad. NaN if it never does.
         */
        fun contactTilt(d: Double, bottom: Double, top: Double, height: Double): Double {
            // Its face comes down on the box's near top edge.
            if (d * d + top * top <= height * height) return atan2(d, top)
            // Its top edge meets the box's near side.
            if (d * d + bottom * bottom <= height * height) return asin(min(d / height, 1.0))
            return Double.NaN
        }

        /**
         * How far ahead of its pivot edge something spanning [bottom]…[top] must stay for a block of
         * [height] and [depth] leaning at [tilt] not to reach into it, m: the inverse of [contactTilt].
         */
        fun clearance(tilt: Double, bottom: Double, top: Double, height: Double, depth: Double): Double {
            if (tilt <= 1e-6 || top <= bottom) return 0.0
            val s = sin(tilt)
            val c = cos(tilt)
            // Its outline in the tipping plane, from the pivot edge: x ahead of it, y up.
            val xs = doubleArrayOf(0.0, height * s, height * s - depth * c, -depth * c)
            val ys = doubleArrayOf(0.0, height * c, height * c + depth * s, depth * s)
            var reach = Double.NEGATIVE_INFINITY
            for (i in 0 until 4) {
                val j = (i + 1) % 4
                if (ys[i] in bottom..top) reach = max(reach, xs[i])
                if ((ys[i] - bottom) * (ys[j] - bottom) < 0) reach = max(reach, xs[i] + (xs[j] - xs[i]) * (bottom - ys[i]) / (ys[j] - ys[i]))
                if ((ys[i] - top) * (ys[j] - top) < 0) reach = max(reach, xs[i] + (xs[j] - xs[i]) * (top - ys[i]) / (ys[j] - ys[i]))
            }
            return max(reach, 0.0)
        }

        /** Whether a rectangle square to the object's axes overlaps a convex polygon of (x, y) pairs. */
        fun overlaps(halfX: Double, halfY: Double, x: Double, y: Double, polygon: DoubleArray): Boolean {
            val n = polygon.size / 2
            if (n < 3) return false
            fun separated(ax: Double, ay: Double): Boolean {
                val middle = x * ax + y * ay
                val reach = abs(ax) * halfX + abs(ay) * halfY
                var low = Double.POSITIVE_INFINITY
                var high = Double.NEGATIVE_INFINITY
                for (i in 0 until n) {
                    val d = polygon[i * 2] * ax + polygon[i * 2 + 1] * ay
                    low = min(low, d)
                    high = max(high, d)
                }
                return middle + reach <= low || high <= middle - reach
            }
            if (separated(1.0, 0.0) || separated(0.0, 1.0)) return false
            for (i in 0 until n) {
                val j = (i + 1) % n
                if (separated(-(polygon[j * 2 + 1] - polygon[i * 2 + 1]), polygon[j * 2] - polygon[i * 2])) return false
            }
            return true
        }

        /** Whether a point lies inside a convex polygon of (x, y) pairs, corners in order either way round. */
        fun contains(polygon: DoubleArray, x: Double, y: Double): Boolean {
            val n = polygon.size / 2
            if (n < 3) return false
            var sign = 0.0
            for (i in 0 until n) {
                val j = (i + 1) % n
                val ax = polygon[i * 2]
                val ay = polygon[i * 2 + 1]
                val cross = (polygon[j * 2] - ax) * (y - ay) - (polygon[j * 2 + 1] - ay) * (x - ax)
                if (cross == 0.0) continue
                if (sign == 0.0) sign = cross else if ((cross > 0) != (sign > 0)) return false
            }
            return true
        }

        /**
         * How far the nearest part of a convex footprint, shifted by an offset, lies ahead of a pivot
         * edge toward [s], within the strip |across| ≤ [halfLength] a tipping object sweeps. 0 if it
         * straddles the edge, NaN if no part of it is in the strip ahead.
         */
        fun nearestAhead(corners: DoubleArray, offsetX: Double, offsetY: Double, s: Double, pivot: Double, halfLength: Double): Double {
            var low = Double.POSITIVE_INFINITY
            var high = Double.NEGATIVE_INFINITY
            val n = corners.size / 2
            for (i in 0 until n) {
                val j = (i + 1) % n
                val ax = corners[i * 2] + offsetX
                val ay = corners[i * 2 + 1] + offsetY
                if (abs(ay) <= halfLength) {
                    low = min(low, s * ax)
                    high = max(high, s * ax)
                }
                val bx = corners[j * 2] + offsetX
                val by = corners[j * 2 + 1] + offsetY
                for (k in 0..1) {
                    val edge = if (k == 0) -halfLength else halfLength
                    if ((ay - edge) * (by - edge) < 0) {
                        val px = s * (ax + (bx - ax) * (edge - ay) / (by - ay))
                        low = min(low, px)
                        high = max(high, px)
                    }
                }
            }
            return if (high >= pivot) max(low - pivot, 0.0) else Double.NaN
        }
    }
}

/** How the furniture an object stands on carries it toward the object's walls as it slides and tilts. */
class HostCarry(
    /** Half the host's depth along its tipping axis: where it pivots, m. */
    private val hostPivot: Double,
    /** The object's corners in the host's frame: (along, across, up) triples, m. */
    private val corners: DoubleArray,
    /** The object's wall normals, turned into the host's frame. */
    private val normals: List<Vec2d>,
) {
    /** Per wall, how far the host's slide and tilt have moved the object toward it, m. */
    fun carry(slideX: Double, slideY: Double, tilt: Double): DoubleArray {
        if (normals.isEmpty() || corners.isEmpty()) return NO_CARRY
        val s = if (tilt >= 0) 1.0 else -1.0
        val c = cos(abs(tilt))
        val sn = sin(abs(tilt))
        val row = DoubleArray(normals.size) { Double.NEGATIVE_INFINITY }
        for (i in corners.indices step 3) {
            // Where the host's slide and tilt put this corner, relative to where it was.
            val x = s * corners[i] - hostPivot
            val dx = slideX + s * (x * c + corners[i + 2] * sn - x)
            for (w in normals.indices) row[w] = max(row[w], normals[w].x * dx + normals[w].y * slideY)
        }
        return row
    }
}
