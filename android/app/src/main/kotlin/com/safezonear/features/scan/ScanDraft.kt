package com.safezonear.features.scan

import androidx.compose.ui.unit.coerceAtMost
import com.safezonear.features.draw.FurnitureKind
import com.safezonear.features.draw.OpeningKind
import com.safezonear.features.draw.RoomDraft
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.model.newId
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.flow.first

/** A line of sight from the camera, in the room's coordinates. */
data class Ray(val origin: Vec3, val direction: Vec3) {
    /** Where it meets the level plane at [height]; null when it points away from it or almost along it. */
    fun atHeight(height: Float): Vec3? {
        if (abs(direction.y) < 0.02f) return null
        val distance = (height - origin.y) / direction.y
        return if (distance in 0.05f..MAX_DISTANCE) origin + direction * distance else null
    }

    /** Where it meets the upright plane through [point] facing [normal]. */
    fun atUpright(point: Vec2, normal: Vec2): Vec3? {
        val facing = Vec2(direction.x, direction.z) dot normal
        if (abs(facing) < 0.02f) return null
        val distance = ((point - Vec2(origin.x, origin.z)) dot normal) / facing
        return if (distance in 0.05f..MAX_DISTANCE) origin + direction * distance else null
    }

    private companion object {
        const val MAX_DISTANCE = 15f
    }
}

val Vec3.onFloor: Vec2 get() = Vec2(x, z)

/**
 * A room being measured with the camera: the user points at each corner of the floor, then at its
 * windows, doors, and furniture. The floor is at height 0. Everything here is plain geometry, so it
 * works the same whatever is doing the tracking.
 */
data class ScanDraft(
    val corners: List<Vec2> = emptyList(),
    val isClosed: Boolean = false,
    val ceilingHeight: Float = DEFAULT_CEILING,
    val openings: List<Opening> = emptyList(),
    val items: List<Item> = emptyList(),
) {
    /** A straight wall between two marked corners. */
    data class Wall(val start: Vec2, val end: Vec2) {
        val length: Float get() = start.distanceTo(end)
        val direction: Vec2 get() = (end - start) / max(length, 1e-6f)
        val normal: Vec2 get() = direction.let { Vec2(-it.y, it.x) }
        fun point(along: Float): Vec2 = start + direction * along
    }

    /** A point on a wall: how far along it, and how high. */
    data class WallPoint(val wall: Int, val along: Float, val height: Float)

    data class Opening(val id: String = newId(), val kind: OpeningKind, val wall: Int, val from: Float, val to: Float, val bottom: Float, val top: Float)

    data class Item(val id: String = newId(), val kind: FurnitureKind, val footprint: OrientedRect2D)

    val walls: List<Wall>
        get() = corners.zipWithNext(::Wall) + (if (isClosed) listOf(Wall(corners.last(), corners.first())) else emptyList())

    val canClose: Boolean get() = !isClosed && corners.size >= 3 && isValidWall(corners.first())
    val windowCount: Int get() = openings.count { it.kind.isGlass }

    // Corners

    /**
     * Where a corner goes when the camera points at [target]: exactly there, unless that is almost the
     * first corner again, or almost square to the wall before it. Most rooms are square, and hands shake.
     */
    fun aligned(target: Vec2): Vec2 {
        if (corners.size >= 3 && target.distanceTo(corners.first()) < CLOSING_DISTANCE) return corners.first()
        if (corners.size < 2) return target
        val along = Wall(corners[0], corners[1]).direction
        val across = Vec2(-along.y, along.x)
        val previous = corners.last()
        fun local(point: Vec2) = (point - corners[0]).let { Vec2(it dot along, it dot across) }
        val from = local(previous)
        val step = local(target) - from
        var (u, v) = local(target)
        if (abs(step.y) < abs(step.x) * SQUARE_TOLERANCE) {
            v = from.y
            // Ending level with the first corner makes the last wall square too.
            if (abs(u) < CORNER_TOLERANCE) u = 0f
        } else if (abs(step.x) < abs(step.y) * SQUARE_TOLERANCE) {
            u = from.x
            if (abs(v) < CORNER_TOLERANCE) v = 0f
        }
        return corners[0] + along * u + across * v
    }

    /** Whether a wall from the last corner to [corner] is long enough and crosses no other wall. */
    fun isValidWall(corner: Vec2): Boolean {
        val previous = corners.lastOrNull() ?: return true
        if (previous.distanceTo(corner) < MINIMUM_WALL) return false
        val isClosing = corner == corners.first()
        return corners.zipWithNext().dropLast(1).drop(if (isClosing) 1 else 0).none { (a, b) -> cross(previous, corner, a, b) }
    }

    private fun cross(a: Vec2, b: Vec2, c: Vec2, d: Vec2): Boolean {
        fun side(p: Vec2, q: Vec2, r: Vec2) = (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
        return side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0
    }

    /** Adds a corner, or closes the room when it is the first one again. Null when the wall can't be right. */
    fun addingCorner(corner: Vec2): ScanDraft? = when {
        !isValidWall(corner) -> null
        corners.size >= 3 && corner == corners.first() -> copy(isClosed = true)
        else -> copy(corners = corners + corner)
    }

    fun closing(): ScanDraft = if (canClose) copy(isClosed = true) else this

    // Pointing at walls

    /** The wall the camera points at, and where. */
    fun wallPoint(ray: Ray): WallPoint? = walls.mapIndexedNotNull { index, wall ->
        val hit = ray.atUpright(wall.start, wall.normal) ?: return@mapIndexedNotNull null
        val along = (hit.onFloor - wall.start) dot wall.direction
        if (along < -EDGE_TOLERANCE || along > wall.length + EDGE_TOLERANCE) null
        else WallPoint(index, along.coerceIn(0f, wall.length), hit.y) to hit.distanceTo(ray.origin)
        // A wall right at the camera means standing on the line that was marked, not looking at it.
    }.filter { it.second > 0.3f }.minByOrNull { it.second }?.first

    /** Like [wallPoint], but stays on [wall] when the camera swings past its end. */
    fun pointOn(wall: Int, ray: Ray): WallPoint? {
        val line = walls.getOrNull(wall) ?: return null
        val hit = ray.atUpright(line.start, line.normal) ?: return null
        return WallPoint(wall, ((hit.onFloor - line.start) dot line.direction).coerceIn(0f, line.length), hit.y)
    }

    fun position(point: WallPoint): Vec3 = walls[point.wall].point(point.along).let { Vec3(it.x, point.height, it.y) }

    fun withCeiling(height: Float) = copy(ceilingHeight = height.coerceIn(CEILING_RANGE))

    /** A window or door between two opposite corners. Null when they are too close together. */
    fun opening(kind: OpeningKind, from: WallPoint, to: WallPoint): Opening? {
        val left = min(from.along, to.along)
        val right = max(from.along, to.along)
        var bottom = min(from.height, to.height).coerceAtLeast(0f)
        val top = max(from.height, to.height).coerceAtMost(ceilingHeight - 0.02f)
        if (kind != OpeningKind.Window && bottom < 0.4f) bottom = 0f
        if (right - left < 0.25f || top - bottom < 0.25f || from.wall != to.wall) return null
        return Opening(kind = kind, wall = from.wall, from = left, to = right, bottom = bottom, top = top)
    }

    // Furniture

    fun contains(point: Vec2, margin: Float = 0.25f): Boolean {
        if (!isClosed) return true
        var inside = false
        for (wall in walls) {
            val (a, b) = wall
            if ((a.y > point.y) != (b.y > point.y) && point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x) inside = !inside
        }
        return inside || walls.any { wall ->
            val along = ((point - wall.start) dot wall.direction).coerceIn(0f, wall.length)
            wall.point(along).distanceTo(point) < margin
        }
    }

    /**
     * A piece from the two ends of its front edge on the floor. It reaches back, away from the camera,
     * as far as [back] when that was marked, else to the wall behind it when there is one within reach,
     * else as deep as such pieces usually are.
     */
    fun standing(kind: FurnitureKind, a: Vec2, b: Vec2, camera: Vec2, back: Vec2? = null, height: Float = kind.height): Item? {
        val width = a.distanceTo(b)
        if (width < 0.15f) return null
        val middle = (a + b) / 2f
        var along = (b - a) / width
        var away = Vec2(-along.y, along.x)
        if (((middle - camera) dot away) < 0) away = -away
        var depth = back?.let { (it - middle) dot away }?.let { if (it > 0.1f) it else return null } ?: kind.depth
        if (back == null && kind.placement == FurnitureKind.Placement.AgainstWall) {
            walls.mapNotNull { wall ->
                val normal = if ((wall.normal dot away) < 0) -wall.normal else wall.normal
                val distance = (wall.start - middle) dot normal
                val reach = (middle - wall.start) dot wall.direction
                if ((normal dot away) < 0.94f || reach < -0.1f || reach > wall.length + 0.1f || distance < 0.1f || distance > max(kind.depth * 1.6f, kind.depth + 0.35f)) null else normal to distance
            }.minByOrNull { it.second }?.let { (normal, distance) ->
                // Straight against the wall, the way furniture stands.
                away = normal
                along = Vec2(-normal.y, normal.x)
                depth = distance
            }
        }
        val center = middle + away * (depth / 2)
        if (!contains(center)) return null
        // Its front faces the camera.
        return Item(kind = kind, footprint = OrientedRect2D.of(center.x, center.y, width / 2, depth / 2, atan2(-away.x, -away.y), 0f, height.coerceIn(0.1f, max(ceilingHeight - 0.02f, 0.1f))))
    }

    /** How high the camera points on the front of a standing piece. */
    fun heightOn(item: Item, ray: Ray): Float? {
        val front = item.footprint.axisZ
        return ray.atUpright(item.footprint.center2 + front * item.footprint.halfDepth, front)?.y?.coerceIn(0.1f, ceilingHeight - 0.02f)
    }

    /** A small piece of its usual size, turned toward the camera. */
    fun placed(kind: FurnitureKind, at: Vec2, camera: Vec2): Item? {
        if (!contains(at)) return null
        val toward = camera - at
        val base = kind.elevation(ceilingHeight, kind.height)
        return Item(kind = kind, footprint = OrientedRect2D.of(at.x, at.y, kind.width / 2, kind.depth / 2, atan2(toward.x, toward.y), base, base + kind.height))
    }

    /** A TV, mirror, or picture between two opposite corners on a wall. */
    fun hanging(kind: FurnitureKind, from: WallPoint, to: WallPoint, camera: Vec2): Item? {
        val wall = walls.getOrNull(from.wall) ?: return null
        val width = abs(to.along - from.along)
        val bottom = min(from.height, to.height).coerceAtLeast(0f)
        val top = max(from.height, to.height).coerceAtMost(ceilingHeight)
        if (from.wall != to.wall || width < 0.1f || top - bottom < 0.1f) return null
        val middle = wall.point((from.along + to.along) / 2)
        val inward = if (((camera - middle) dot wall.normal) < 0) -wall.normal else wall.normal
        val center = middle + inward * (kind.depth / 2)
        return Item(kind = kind, footprint = OrientedRect2D.of(center.x, center.y, width / 2, kind.depth / 2, atan2(inward.x, inward.y), bottom, top))
    }

    // The finished room, centered on the origin. Marked by hand, so never more than medium confidence.

    val center: Vec2
        get() = if (corners.isEmpty()) Vec2.Zero else Vec2((corners.minOf { it.x } + corners.maxOf { it.x }) / 2, (corners.minOf { it.y } + corners.maxOf { it.y }) / 2)

    fun surfaces(): List<DetectedSurface> = buildList {
        val origin = center
        fun surface(kind: RoomSurfaceKind, middle: Vec2, direction: Vec2, length: Float, bottom: Float, top: Float) = add(
            DetectedSurface(
                kind = kind, confidence = ScanConfidence.Medium,
                footprint = OrientedRect2D.of(middle.x - origin.x, middle.y - origin.y, length / 2, RoomDraft.WALL_THICKNESS / 2, atan2(-direction.y, direction.x), bottom, top),
            ),
        )

        val walls = walls
        walls.maxByOrNull { it.length }?.let { longest ->
            // The floor is the rectangle around the room, lined up with its longest wall.
            val u = longest.direction
            val v = longest.normal
            val us = corners.map { (it - origin) dot u }
            val vs = corners.map { (it - origin) dot v }
            val middle = u * ((us.min() + us.max()) / 2) + v * ((vs.min() + vs.max()) / 2)
            add(DetectedSurface(kind = RoomSurfaceKind.Floor, confidence = ScanConfidence.Medium, footprint = OrientedRect2D.of(middle.x, middle.y, (us.max() - us.min()) / 2, (vs.max() - vs.min()) / 2, atan2(-u.y, u.x), -0.01f, 0f)))
        }
        for (wall in walls) surface(RoomSurfaceKind.Wall, (wall.start + wall.end) / 2f, wall.direction, wall.length, 0f, ceilingHeight)
        for (opening in openings) {
            val wall = walls.getOrNull(opening.wall) ?: continue
            surface(opening.kind.surface, wall.point((opening.from + opening.to) / 2), wall.direction, opening.to - opening.from, opening.bottom, opening.top)
        }
    }

    fun objects(): List<DetectedRoomObject> {
        val origin = center
        return items.flatMap { it.kind.objects(it.id, it.footprint.copy(centerX = it.footprint.centerX - origin.x, centerZ = it.footprint.centerZ - origin.y)) }
    }

    companion object {
        const val DEFAULT_CEILING = 2.6f
        val CEILING_RANGE = 1.9f..6f
        const val MINIMUM_WALL = 0.2f
        private const val CLOSING_DISTANCE = 0.3f
        private const val CORNER_TOLERANCE = 0.18f
        private const val EDGE_TOLERANCE = 0.12f
        /** About 9 degrees. */
        private const val SQUARE_TOLERANCE = 0.16f
    }
}
