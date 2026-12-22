package com.safezonear.features.scan

import com.safezonear.model.DetectedSurface
import com.safezonear.model.Mat4
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.safety.RoomOutline
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin

/** Turns and moves a saved room so it lies on the real one. */
data class RoomAlignment(val yaw: Float, val offset: Vec2) {
    val transform: Mat4 get() = Mat4.translation(Vec3(offset.x, 0f, offset.y)) * Mat4.rotationY(yaw)

    fun apply(point: Vec2): Vec2 = rotate(point, yaw) + offset

    /** From the real room back to the saved one. */
    fun reversed(point: Vec2): Vec2 = rotate(point - offset, -yaw)

    /** The wall to line the room up with, its ends named as seen from inside the room, facing it. */
    data class Reference(val wall: DetectedSurface, val left: Vec2, val right: Vec2)

    sealed interface Result {
        data class Aligned(val alignment: RoomAlignment) : Result

        /** The marked corners are this much too far apart (or, when negative, too close together), m. */
        data class Mismatch(val difference: Float) : Result
    }

    companion object {
        /**
         * Fits the saved ends of a wall to where they were marked. A wrong wall would put the spots in
         * the wrong places, so the lengths have to agree.
         */
        fun match(reference: Reference, markedLeft: Vec2, markedRight: Vec2): Result {
            val saved = reference.right - reference.left
            val marked = markedRight - markedLeft
            val difference = marked.length - saved.length
            if (abs(difference) > max(0.15f, saved.length * 0.08f)) return Result.Mismatch(difference)
            val yaw = angle(marked) - angle(saved)
            // Splitting what's left of the difference between both ends.
            val offset = (markedLeft + markedRight) / 2f - rotate((reference.left + reference.right) / 2f, yaw)
            return Result.Aligned(RoomAlignment(yaw, offset))
        }

        /** The best wall to ask for: long, and easy to recognize by a door or window in it. */
        fun reference(surfaces: List<DetectedSurface>): Reference? {
            val walls = surfaces.filter { it.kind == RoomSurfaceKind.Wall }
            val openings = surfaces.filter { it.kind.isDoor || it.kind == RoomSurfaceKind.Window }
            val wall = walls.maxByOrNull { wall ->
                val hasOpening = openings.any { wall.footprint.expanded(0.2f).containsPoint(it.footprint.centerX, it.footprint.centerZ) }
                wall.footprint.halfWidth * 2 + if (hasOpening) 1f else 0f
            } ?: return null
            val center = walls.fold(Vec2.Zero) { sum, it -> sum + it.footprint.center2 } / walls.size.toFloat()
            val outward = -RoomOutline.inward(wall.footprint, walls.map { it.footprint }, center)
            val left = Vec2(outward.y, -outward.x)
            val reach = left * wall.footprint.halfWidth
            return Reference(wall, wall.footprint.center2 + reach, wall.footprint.center2 - reach)
        }

        private fun angle(direction: Vec2) = atan2(-direction.y, direction.x)

        private fun rotate(point: Vec2, yaw: Float) = Vec2(cos(yaw) * point.x + sin(yaw) * point.y, -sin(yaw) * point.x + cos(yaw) * point.y)
    }
}
