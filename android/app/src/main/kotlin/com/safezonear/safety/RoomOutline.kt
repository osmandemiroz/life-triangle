package com.safezonear.safety

import com.safezonear.model.OrientedRect2D
import com.safezonear.model.Vec2
import kotlin.math.abs
import kotlinx.coroutines.flow.first

/** Tells the inside of a room from the outside, also when it is L-shaped. */
object RoomOutline {
    private val directions = listOf(Vec2(0.9397f, 0.3420f), Vec2(-0.5736f, 0.8192f), Vec2(-0.2588f, -0.9659f))

    /**
     * Whether [point] is inside the [walls]: leaving a room crosses an odd number of them. Null when
     * the outline has a gap, so different ways out disagree.
     */
    fun contains(point: Vec2, walls: List<OrientedRect2D>): Boolean? {
        if (walls.size < 3) return null
        val answers = directions.map { direction -> walls.count { crosses(point, direction, it) } % 2 == 1 }
        return answers.first().takeIf { first -> answers.all { it == first } }
    }

    private fun crosses(point: Vec2, direction: Vec2, wall: OrientedRect2D): Boolean {
        val normal = wall.axisZ
        val facing = direction dot normal
        if (abs(facing) < 1e-6f) return false
        val distance = ((wall.center2 - point) dot normal) / facing
        if (distance <= 0) return false
        // Walls overlap a little at the corners; counting half-open spans keeps a corner from counting twice.
        val along = (point + direction * distance - wall.center2) dot wall.axisX
        return along >= -wall.halfWidth && along < wall.halfWidth
    }

    /** The direction from a wall into the room. */
    fun inward(wall: OrientedRect2D, walls: List<OrientedRect2D>, center: Vec2): Vec2 {
        val normal = wall.axisZ
        val probe = normal * (wall.halfDepth + 0.15f)
        val front = contains(wall.center2 + probe, walls)
        val back = contains(wall.center2 - probe, walls)
        if (front != null && back != null && front != back) return if (front) normal else -normal
        return if (((center - wall.center2) dot normal) >= 0) normal else -normal
    }
}
