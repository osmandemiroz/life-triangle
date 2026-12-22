package com.safezonear.roommodel

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.safety.SpatialIntersectionEngine
import com.safezonear.simulation.ObjectArchetype
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * An object's measured box doesn't say which way it faces. These rules pick the front the way a person
 * would: a wardrobe's back is against the wall, a bed's headboard is at the wall end, a chair faces its
 * table, a sofa faces the TV. They only affect how the 3D model is drawn.
 */
object FurnitureOrientation {
    /** Furthest a face can be from a wall and still count as standing against it, m. */
    private const val WALL_CONTACT = 0.6f

    /** [cornerSide] is the end of the model an L-shaped sofa's corner is at: -1 at its -X end, +1 at its +X end. */
    data class Arrangement(val facing: ObjectFacing, val cornerSide: Float)

    fun arrangements(objects: List<DetectedRoomObject>, surfaces: List<DetectedSurface>, archetypes: Map<String, ObjectArchetype>): Map<String, Arrangement> {
        val walls = surfaces.filter { it.kind == RoomSurfaceKind.Wall }.map { it.footprint }
        val center = roomCenter(objects, walls)
        return objects.associate { item ->
            val facing = facing(item, archetypes[item.id] ?: ObjectArchetype.UnknownObject, walls, objects, center)
            item.id to Arrangement(facing, cornerSide(item, facing, walls))
        }
    }

    fun roomCenter(objects: List<DetectedRoomObject>, walls: List<OrientedRect2D>): Vec2 {
        val corners = walls.ifEmpty { objects.map { it.footprint } }.flatMap { it.corners }
        if (corners.isEmpty()) return Vec2(0f, 0f)
        return Vec2((corners.minOf { it.x } + corners.maxOf { it.x }) / 2, (corners.minOf { it.y } + corners.maxOf { it.y }) / 2)
    }

    fun facing(item: DetectedRoomObject, archetype: ObjectArchetype, walls: List<OrientedRect2D>, objects: List<DetectedRoomObject>, roomCenter: Vec2): ObjectFacing {
        val footprint = item.footprint
        val center = footprint.center2
        val longAlongX = footprint.halfWidth >= footprint.halfDepth
        val nearlySquare = min(footprint.halfWidth, footprint.halfDepth) / max(max(footprint.halfWidth, footprint.halfDepth), 0.01f) > 0.85f
        val alongX = listOf(ObjectFacing.PositiveX, ObjectFacing.NegativeX)
        val alongZ = listOf(ObjectFacing.PositiveZ, ObjectFacing.NegativeZ)
        val shortSides = if (longAlongX) alongZ else alongX
        val longEnds = if (longAlongX) alongX else alongZ
        val all = ObjectFacing.entries

        fun toward(target: Vec2, candidates: List<ObjectFacing>): ObjectFacing {
            val direction = target - center
            return if (direction.length <= 0.01f) candidates[0] else candidates.maxBy { it.direction(footprint) dot direction }
        }

        /** Faces away from the nearest wall behind it, if one is close enough. */
        fun awayFromWall(candidates: List<ObjectFacing>): ObjectFacing? =
            candidates.map { it to wallDistance(it, footprint, walls) }.minBy { it.second }.takeIf { it.second < WALL_CONTACT }?.first

        val sides = if (nearlySquare) all else shortSides
        return when {
            archetype == ObjectArchetype.DiningTable || archetype == ObjectArchetype.CoffeeTable || item.category == RoomObjectCategory.Bathtub -> ObjectFacing.PositiveZ
            archetype == ObjectArchetype.Bed || archetype == ObjectArchetype.Crib || item.category == RoomObjectCategory.Stairs -> awayFromWall(longEnds) ?: toward(roomCenter, longEnds)
            archetype == ObjectArchetype.Sofa -> awayFromWall(sides) ?: run {
                val television = objects.filter { it.category == RoomObjectCategory.Television }.minByOrNull { it.footprint.center2.distanceTo(center) }
                toward(television?.footprint?.center2?.takeIf { it.distanceTo(center) < 7f } ?: roomCenter, sides)
            }
            archetype == ObjectArchetype.Chair || archetype == ObjectArchetype.OfficeChair -> {
                val table = objects.filter { it.category == RoomObjectCategory.Table && it.id != item.id }.minByOrNull { SpatialIntersectionEngine.horizontalDistance(it.footprint, footprint) }
                if (table != null && SpatialIntersectionEngine.horizontalDistance(table.footprint, footprint) < 0.9f) toward(table.footprint.center2, all)
                else awayFromWall(all) ?: toward(roomCenter, all)
            }
            else -> awayFromWall(sides) ?: toward(roomCenter, sides)
        }
    }

    /** For an L-shaped sofa, the side whose end is closer to a wall holds the corner. */
    private fun cornerSide(item: DetectedRoomObject, facing: ObjectFacing, walls: List<OrientedRect2D>): Float {
        // The object's local direction that the model's +X end points along.
        val right = when (facing) {
            ObjectFacing.PositiveZ -> ObjectFacing.PositiveX
            ObjectFacing.NegativeZ -> ObjectFacing.NegativeX
            ObjectFacing.PositiveX -> ObjectFacing.NegativeZ
            ObjectFacing.NegativeX -> ObjectFacing.PositiveZ
        }
        return if (wallDistance(right.opposite, item.footprint, walls) < wallDistance(right, item.footprint, walls)) 1f else -1f
    }

    /** How far the object's face opposite [front] is from the nearest wall parallel to it, m. */
    fun wallDistance(front: ObjectFacing, footprint: OrientedRect2D, walls: List<OrientedRect2D>): Float {
        val back = front.opposite
        val direction = back.direction(footprint)
        val face = footprint.center2 + direction * back.halfExtent(footprint)
        val probe = OrientedRect2D.of(
            face.x, face.y,
            if (back.swapsAxes) 0.01f else footprint.halfWidth * 0.8f,
            if (back.swapsAxes) footprint.halfDepth * 0.8f else 0.01f,
            footprint.yaw, footprint.minY, footprint.maxY,
        )
        // Only a wall running along the face, and actually behind it, counts.
        return walls.filter { abs(it.axisX dot direction) < 0.5f && ((it.center2 - face) dot direction) > -0.15f }
            .minOfOrNull { SpatialIntersectionEngine.horizontalDistance(probe, it) } ?: Float.POSITIVE_INFINITY
    }
}
