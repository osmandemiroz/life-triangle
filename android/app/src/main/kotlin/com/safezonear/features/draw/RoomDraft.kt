package com.safezonear.features.draw

import com.safezonear.data.adding
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.model.Vec2
import com.safezonear.model.newId
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.serialization.Serializable

/**
 * A rectangular room drawn by hand, for phones that can't scan. Its center is the origin, x runs to
 * the right and z toward the bottom of the plan. Every change returns a new draft that is still a
 * valid room: nothing sticks out of the walls.
 */
@Serializable
data class RoomDraft(
    val width: Float = 4.0f,
    val length: Float = 3.5f,
    val ceilingHeight: Float = 2.6f,
    val openings: List<Opening> = emptyList(),
    val items: List<Item> = emptyList(),
) {
    enum class WallSide {
        Top, Right, Bottom, Left;

        val isVertical: Boolean get() = this == Left || this == Right
    }

    @Serializable
    data class Opening(val id: String = newId(), val kind: OpeningKind, val wall: WallSide, val offset: Float, val width: Float)

    @Serializable
    data class Item(
        val id: String = newId(), val kind: FurnitureKind, val centerX: Float = 0f, val centerZ: Float = 0f,
        val width: Float, val depth: Float, val height: Float, val quarterTurns: Int = 0,
    ) {
        val planWidth: Float get() = if (quarterTurns % 2 == 0) width else depth
        val planDepth: Float get() = if (quarterTurns % 2 == 0) depth else width
        val yaw: Float get() = quarterTurns * (PI.toFloat() / 2)
        val minX get() = centerX - planWidth / 2
        val maxX get() = centerX + planWidth / 2
        val minZ get() = centerZ - planDepth / 2
        val maxZ get() = centerZ + planDepth / 2

        fun overlaps(other: Item, margin: Float = 0.02f): Boolean =
            minX < other.maxX - margin && other.minX < maxX - margin && minZ < other.maxZ - margin && other.minZ < maxZ - margin
    }

    val isEmpty: Boolean get() = items.isEmpty()

    fun item(id: String): Item? = items.firstOrNull { it.id == id }
    fun opening(id: String): Opening? = openings.firstOrNull { it.id == id }

    // Walls

    fun wallLength(side: WallSide): Float = if (side.isVertical) length else width

    /** The point [offset] meters along a wall, from its left or top end. */
    fun point(side: WallSide, offset: Float): Vec2 = when (side) {
        WallSide.Top -> Vec2(-width / 2 + offset, -length / 2)
        WallSide.Bottom -> Vec2(-width / 2 + offset, length / 2)
        WallSide.Left -> Vec2(-width / 2, -length / 2 + offset)
        WallSide.Right -> Vec2(width / 2, -length / 2 + offset)
    }

    private fun nearestSide(x: Float, z: Float): WallSide = WallSide.entries.minBy {
        when (it) {
            WallSide.Top -> abs(z + length / 2)
            WallSide.Bottom -> abs(z - length / 2)
            WallSide.Left -> abs(x + width / 2)
            WallSide.Right -> abs(x - width / 2)
        }
    }

    // Windows and doors

    /** Adds a window or door where there is most free wall, and returns its id. */
    fun adding(kind: OpeningKind): Pair<RoomDraft, String> {
        val preference = if (kind == OpeningKind.Door) listOf(WallSide.Bottom, WallSide.Left, WallSide.Right, WallSide.Top) else listOf(WallSide.Top, WallSide.Right, WallSide.Left, WallSide.Bottom)
        var side = preference.first()
        var best: ClosedFloatingPointRange<Float>? = null
        for (candidate in preference) for (gap in freeStretches(candidate)) {
            if (gap.endInclusive - gap.start > (best?.let { it.endInclusive - it.start } ?: 0f) + 0.3f) {
                best = gap
                side = candidate
            }
        }
        val room = best?.let { it.endInclusive - it.start } ?: wallLength(side)
        val opening = clamped(Opening(kind = kind, wall = side, offset = best?.let { (it.start + it.endInclusive) / 2 } ?: (wallLength(side) / 2), width = min(kind.defaultWidth, max(room - 0.2f, 0.5f))))
        return copy(openings = openings + opening) to opening.id
    }

    private fun freeStretches(side: WallSide): List<ClosedFloatingPointRange<Float>> = buildList {
        var cursor = 0f
        openings.filter { it.wall == side }.sortedBy { it.offset - it.width / 2 }.forEach {
            if (it.offset - it.width / 2 > cursor) add(cursor..(it.offset - it.width / 2))
            cursor = max(cursor, it.offset + it.width / 2)
        }
        if (cursor < wallLength(side)) add(cursor..wallLength(side))
    }

    private fun clamped(opening: Opening): Opening {
        val wall = wallLength(opening.wall)
        val width = min(max(opening.width, 0.4f), max(wall - 0.1f, 0.4f))
        return opening.copy(width = width, offset = min(max(opening.offset, width / 2 + 0.05f), max(wall - width / 2 - 0.05f, width / 2 + 0.05f)))
    }

    private fun changingOpening(openingId: String, change: (Opening) -> Opening) = copy(openings = openings.map { if (it.id == openingId) clamped(change(it)) else it })

    fun movingOpening(id: String, x: Float, z: Float): RoomDraft {
        val side = nearestSide(x, z)
        return changingOpening(id) { it.copy(wall = side, offset = if (side.isVertical) z + length / 2 else x + width / 2) }
    }

    fun resizingOpening(id: String, width: Float) = changingOpening(id) { it.copy(width = width) }

    // Furniture

    /** Adds furniture where it fits best, and returns its id. */
    fun adding(kind: FurnitureKind): Pair<RoomDraft, String> {
        var item = Item(kind = kind, width = kind.width, depth = kind.depth, height = kind.height)
        item = bestPlacement(item.copy(height = min(item.height, maxHeight(item))))
        return copy(items = items + item) to item.id
    }

    private fun changingItem(itemId: String, change: (Item) -> Item) = copy(items = items.map { if (it.id == itemId) clamped(change(it)) else it })

    /** While dragging, [snapping] is off so the piece follows the finger; it is on when dropped. */
    fun movingItem(id: String, x: Float, z: Float, snapping: Boolean) = changingItem(id) {
        val moved = it.copy(centerX = x, centerZ = z)
        when {
            it.kind.placement == FurnitureKind.Placement.Wall -> onNearestWall(moved)
            !snapping -> moved
            it.kind.placement == FurnitureKind.Placement.AgainstWall -> backAgainstWall(snappedToWalls(clamped(moved)))
            else -> snappedToWalls(clamped(moved))
        }
    }

    fun rotatingItem(id: String) = changingItem(id) { item ->
        if (item.kind.placement == FurnitureKind.Placement.Wall) {
            val next = WallSide.entries[(nearestSide(item.centerX, item.centerZ).ordinal + 1) % 4]
            val point = point(next, wallLength(next) / 2)
            onNearestWall(item.copy(centerX = point.x, centerZ = point.y))
        } else item.copy(quarterTurns = (item.quarterTurns + 1) % 4)
    }

    fun resizingItem(id: String, width: Float? = null, depth: Float? = null, height: Float? = null) = changingItem(id) { item ->
        val resized = item.copy(width = width ?: item.width, depth = depth ?: item.depth, height = height?.let { min(it, maxHeight(item)) } ?: item.height)
        if (item.kind.placement == FurnitureKind.Placement.Wall) onNearestWall(resized) else resized
    }

    fun removing(id: String) = copy(items = items.filterNot { it.id == id }, openings = openings.filterNot { it.id == id })

    fun resizing(width: Float? = null, length: Float? = null, ceilingHeight: Float? = null): RoomDraft {
        val room = copy(
            width = width?.coerceIn(SIZE_RANGE) ?: this.width, length = length?.coerceIn(SIZE_RANGE) ?: this.length,
            ceilingHeight = ceilingHeight?.coerceIn(CEILING_RANGE) ?: this.ceilingHeight,
        )
        return room.copy(
            openings = room.openings.map(room::clamped),
            items = room.items.map { item ->
                val lowered = item.copy(height = min(item.height, room.maxHeight(item)))
                room.clamped(if (item.kind.placement == FurnitureKind.Placement.Wall) room.onNearestWall(lowered) else lowered)
            },
        )
    }

    fun maxHeight(item: Item): Float =
        if (item.kind.placement == FurnitureKind.Placement.Ceiling) max(min(1.2f, ceilingHeight - 1.9f), 0.1f)
        else max(ceilingHeight - item.kind.elevation(ceilingHeight, 0f) - 0.05f, 0.1f)

    private fun clamped(item: Item): Item {
        val halfX = min(item.planWidth, width) / 2
        val halfZ = min(item.planDepth, length) / 2
        return item.copy(centerX = min(max(item.centerX, -width / 2 + halfX), width / 2 - halfX), centerZ = min(max(item.centerZ, -length / 2 + halfZ), length / 2 - halfZ))
    }

    private fun snappedToWalls(item: Item): Item {
        var x = item.centerX
        var z = item.centerZ
        if (item.minX + width / 2 < SNAP_DISTANCE) x = -width / 2 + item.planWidth / 2
        if (width / 2 - item.maxX < SNAP_DISTANCE) x = width / 2 - item.planWidth / 2
        if (item.minZ + length / 2 < SNAP_DISTANCE) z = -length / 2 + item.planDepth / 2
        if (length / 2 - item.maxZ < SNAP_DISTANCE) z = length / 2 - item.planDepth / 2
        return item.copy(centerX = x, centerZ = z)
    }

    /** Puts a piece's back flush against a wall, facing into the room. */
    private fun placed(item: Item, side: WallSide): Item {
        val turned = item.copy(quarterTurns = quarterTurns(side))
        return when (side) {
            WallSide.Top -> turned.copy(centerZ = -length / 2 + item.depth / 2)
            WallSide.Bottom -> turned.copy(centerZ = length / 2 - item.depth / 2)
            WallSide.Left -> turned.copy(centerX = -width / 2 + item.depth / 2)
            WallSide.Right -> turned.copy(centerX = width / 2 - item.depth / 2)
        }
    }

    private fun onNearestWall(item: Item): Item = placed(item, nearestSide(item.centerX, item.centerZ))

    /** Turns wall furniture dropped against a wall so its back is to it. */
    private fun backAgainstWall(item: Item): Item {
        val touched = WallSide.entries.filter {
            when (it) {
                WallSide.Top -> abs(item.minZ + length / 2)
                WallSide.Right -> abs(item.maxX - width / 2)
                WallSide.Bottom -> abs(item.maxZ - length / 2)
                WallSide.Left -> abs(item.minX + width / 2)
            } < 0.005f
        }
        if (touched.isEmpty() || touched.any { quarterTurns(it) == item.quarterTurns }) return item
        return clamped(placed(item, touched.minBy {
            when (it) {
                WallSide.Top -> item.centerZ + length / 2
                WallSide.Bottom -> length / 2 - item.centerZ
                WallSide.Left -> item.centerX + width / 2
                WallSide.Right -> width / 2 - item.centerX
            }
        }))
    }

    private fun bestPlacement(item: Item): Item {
        val onFloor = item.kind.placement.isOnFloor
        val others = items.filter { it.kind.placement == item.kind.placement || (it.kind.placement.isOnFloor && onFloor) }
        fun fits(candidate: Item) = others.none(candidate::overlaps) && !(onFloor && blocksDoor(candidate))

        if (item.kind.placement == FurnitureKind.Placement.AgainstWall || item.kind.placement == FurnitureKind.Placement.Wall) {
            for (side in WallSide.entries) {
                val wall = wallLength(side)
                if (item.width > wall) continue
                val steps = floor((wall - item.width) / 0.1f + 0.001f).toInt()
                for (step in 0..steps) {
                    val point = point(side, item.width / 2 + step * 0.1f)
                    val candidate = clamped(placed(item.copy(centerX = point.x, centerZ = point.y), side))
                    if (fits(candidate)) return candidate
                }
            }
            return clamped(placed(item, WallSide.Top))
        }

        // As close to the middle of the room as it fits.
        val points = buildList {
            for (x in 0..floor(width / 0.1f).toInt()) for (z in 0..floor(length / 0.1f).toInt()) add(Vec2(-width / 2 + x * 0.1f, -length / 2 + z * 0.1f))
        }.sortedBy { it.x * it.x + it.y * it.y }
        return points.firstNotNullOfOrNull { point -> clamped(item.copy(centerX = point.x, centerZ = point.y)).takeIf(::fits) } ?: clamped(item)
    }

    /** New furniture never lands in a doorway or its swing. */
    private fun blocksDoor(item: Item): Boolean = openings.any { door ->
        if (door.kind != OpeningKind.Door) return@any false
        val point = point(door.wall, door.offset)
        item.overlaps(Item(kind = FurnitureKind.Chair, centerX = point.x, centerZ = point.y, width = door.width, depth = 1.6f, height = 1f, quarterTurns = if (door.wall.isVertical) 1 else 0))
    }

    // What the rest of the app works with. A drawing is never more than medium confidence.

    fun surfaces(): List<DetectedSurface> = buildList {
        fun add(kind: RoomSurfaceKind, x: Float, z: Float, w: Float, d: Float, minY: Float, maxY: Float, yaw: Float = 0f) =
            add(DetectedSurface(kind = kind, confidence = ScanConfidence.Medium, footprint = OrientedRect2D(x, z, w / 2, d / 2, yaw, minY, maxY)))

        val quarter = PI.toFloat() / 2
        add(RoomSurfaceKind.Floor, 0f, 0f, width, length, -0.01f, 0f)
        add(RoomSurfaceKind.Wall, 0f, -length / 2, width, WALL_THICKNESS, 0f, ceilingHeight)
        add(RoomSurfaceKind.Wall, 0f, length / 2, width, WALL_THICKNESS, 0f, ceilingHeight)
        add(RoomSurfaceKind.Wall, -width / 2, 0f, length, WALL_THICKNESS, 0f, ceilingHeight, quarter)
        add(RoomSurfaceKind.Wall, width / 2, 0f, length, WALL_THICKNESS, 0f, ceilingHeight, quarter)
        for (opening in openings) {
            val point = point(opening.wall, opening.offset)
            add(opening.kind.surface, point.x, point.y, opening.width, WALL_THICKNESS, opening.kind.bottom, min(opening.kind.top, ceilingHeight - 0.05f), if (opening.wall.isVertical) quarter else 0f)
        }
    }

    fun objects(): List<DetectedRoomObject> = items.flatMap { item ->
        val base = item.kind.elevation(ceilingHeight, item.height)
        item.kind.objects(item.id, OrientedRect2D(item.centerX, item.centerZ, item.width / 2, item.depth / 2, item.yaw, base, base + item.height))
    }

    companion object {
        val SIZE_RANGE = 1.5f..12f
        val CEILING_RANGE = 2.2f..4f
        const val WALL_THICKNESS = 0.12f
        const val SNAP_DISTANCE = 0.2f

        /** An average room, with the window and door nearly every room has. */
        val Starter: RoomDraft get() = RoomDraft().adding(OpeningKind.Window).first.adding(OpeningKind.Door).first

        /** Turns that put a piece's back against a wall. */
        fun quarterTurns(side: WallSide): Int = when (side) {
            WallSide.Top -> 0
            WallSide.Left -> 1
            WallSide.Bottom -> 2
            WallSide.Right -> 3
        }
    }
}
