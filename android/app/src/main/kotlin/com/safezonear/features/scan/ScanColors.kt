package com.safezonear.features.scan

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.Mat4
import com.safezonear.model.ObjectAppearance
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RGBColor
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.roommodel.FurnitureLayout
import com.safezonear.roommodel.FurnitureOrientation
import com.safezonear.roommodel.FurniturePart
import com.safezonear.roommodel.stableSeed
import com.safezonear.safety.RoomOutline
import com.safezonear.simulation.ObjectArchetype
import com.safezonear.simulation.QuakeBodyBuilder
import com.safezonear.simulation.QuakeRoomInput
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Reads the colors of a scanned room from the pictures taken along the way: every visible spot of a
 * wall or a piece of furniture is looked up in every picture that shows it, and the color most of
 * them agree on wins.
 */
object ScanColors {
    class Result(val objects: Map<String, ObjectAppearance>, val surfaces: Map<String, RGBColor>, val cover: Keyframe?)

    private class Sample(val lab: Vec3, val weight: Float)

    private enum class Role { Body, Top, Front, Accent, Soft, Book }

    private class Spot(val point: Vec3, val normal: Vec3, val role: Role)

    /** [origin] is where the pictures' coordinates put the middle of the room. */
    fun analyze(objects: List<DetectedRoomObject>, surfaces: List<DetectedSurface>, keyframes: List<Keyframe>, origin: Vec2): Result {
        if (keyframes.isEmpty()) return Result(emptyMap(), emptyMap(), null)
        val shift = Vec3(origin.x, 0f, origin.y)
        val sampler = Sampler(keyframes, shift, objects)

        val archetypes = QuakeBodyBuilder.bodies(QuakeRoomInput(name = "", objects = objects, surfaces = surfaces)).associate { it.id to it.archetype }
        val arrangements = FurnitureOrientation.arrangements(objects, surfaces, archetypes)
        val appearances = objects.mapNotNull { item ->
            val arrangement = arrangements.getValue(item.id)
            val layout = FurnitureLayout.make(archetypes[item.id] ?: ObjectArchetype.UnknownObject, item.category, item.shapeHints, arrangement.facing.canonicalSize(item.footprint), arrangement.cornerSide, item.id.stableSeed)
            val place = Mat4.translation(item.footprint.center) * Mat4.rotationY(item.footprint.yaw + arrangement.facing.yaw)
            val byRole = HashMap<Role, MutableList<Sample>>()
            for (spot in spots(layout)) byRole.getOrPut(spot.role) { mutableListOf() } += sampler.at(place.transformPoint(spot.point), place.transformDirection(spot.normal), item.id)
            val total = byRole.values.sumOf { it.size }
            if (total == 0) null else item.id to ObjectAppearance(
                body = dominant(byRole[Role.Body]), top = dominant(byRole[Role.Top]), front = dominant(byRole[Role.Front]),
                accent = dominant(byRole[Role.Accent], minimum = 4), soft = dominant(byRole[Role.Soft]),
                palette = palette(byRole[Role.Book].orEmpty()), sampleCount = total,
            )
        }.toMap()
        return Result(appearances, surfaceColors(surfaces, objects, sampler), cover(objects, surfaces, keyframes, shift))
    }

    /** Points spread over the visible faces of a furniture model, where no other part covers them. */
    private fun spots(layout: FurnitureLayout, limit: Int = 200): List<Spot> {
        val normals = listOf(Vec3.Up, Vec3(1f, 0f, 0f), Vec3(-1f, 0f, 0f), Vec3(0f, 0f, 1f), Vec3(0f, 0f, -1f))
        val spots = buildList {
            layout.parts.forEachIndexed { index, part ->
                val role = when (part.finish) {
                    FurniturePart.Finish.Body -> Role.Body
                    FurniturePart.Finish.Top -> Role.Top
                    FurniturePart.Finish.Front -> Role.Front
                    FurniturePart.Finish.Accent -> Role.Accent
                    FurniturePart.Finish.Soft -> Role.Soft
                    FurniturePart.Finish.Book -> Role.Book
                    else -> return@forEachIndexed
                }
                if (part.yaw != 0f) return@forEachIndexed
                for (normal in normals) {
                    val a = if (normal.x != 0f) Vec3(0f, 0f, 1f) else Vec3(1f, 0f, 0f)
                    val b = if (normal.y != 0f) Vec3(0f, 0f, 1f) else Vec3.Up
                    val width = part.size dot a
                    val height = part.size dot b
                    val columns = (width / 0.1f).roundToInt().coerceIn(1, 6)
                    val rows = (height / 0.1f).roundToInt().coerceIn(1, 6)
                    val face = part.center + normal * (abs(part.size dot normal) / 2)
                    for (column in 0 until columns) for (row in 0 until rows) {
                        // Inset from the edges, where a hand-marked box is least exact.
                        val point = face + a * (width * ((column + 0.5f) / columns - 0.5f) * 0.7f) + b * (height * ((row + 0.5f) / rows - 0.5f) * 0.7f)
                        val probe = point + normal * 0.012f
                        val isCovered = layout.parts.withIndex().any { (other, it) ->
                            other != index && probe.x in it.minCorner.x..it.maxCorner.x && probe.y in it.minCorner.y..it.maxCorner.y && probe.z in it.minCorner.z..it.maxCorner.z
                        }
                        if (!isCovered) add(Spot(point, normal, role))
                    }
                }
            }
        }
        return if (spots.size <= limit) spots else List(limit) { spots[it * spots.size / limit] }
    }

    private class Sampler(private val keyframes: List<Keyframe>, private val shift: Vec3, objects: List<DetectedRoomObject>) {
        private val boxes = objects.map { it.id to it.footprint }

        fun at(point: Vec3, normal: Vec3, excluding: String? = null): List<Sample> = keyframes.mapNotNull { frame ->
            val camera = frame.position - shift
            val toCamera = camera - point
            val distance = toCamera.length
            if (distance !in 0.25f..6f) return@mapNotNull null
            val facing = (normal dot toCamera) / distance
            if (facing < 0.2f) return@mapNotNull null
            val color = frame.project(point + shift)?.let { frame.color(it.first) } ?: return@mapNotNull null
            if (boxes.any { (id, box) -> id != excluding && blocks(box, camera, point) }) return@mapNotNull null
            // Glare and deep shadow say little about a color.
            val isExtreme = color.luminance > 0.97f || color.luminance < 0.03f
            Sample(color.lab, facing / (0.5f + distance) * if (isExtreme) 0.15f else 1f)
        }

        /** Whether a box stands between two points. */
        private fun blocks(box: OrientedRect2D, from: Vec3, to: Vec3): Boolean {
            fun local(p: Vec3): Vec3 = Vec2(p.x - box.centerX, p.z - box.centerZ).let { Vec3(it dot box.axisX, p.y, it dot box.axisZ) }
            val a = local(from)
            val step = local(to) - a
            var enter = 0f
            var leave = 0.97f
            fun clip(origin: Float, direction: Float, low: Float, high: Float): Boolean {
                if (abs(direction) < 1e-6f) return origin in low..high
                val t0 = (low - origin) / direction
                val t1 = (high - origin) / direction
                enter = max(enter, min(t0, t1))
                leave = min(leave, max(t0, t1))
                return enter < leave
            }
            return clip(a.x, step.x, -box.halfWidth, box.halfWidth) && clip(a.y, step.y, box.minY, box.maxY) && clip(a.z, step.z, -box.halfDepth, box.halfDepth)
        }
    }

    private fun surfaceColors(surfaces: List<DetectedSurface>, objects: List<DetectedRoomObject>, sampler: Sampler): Map<String, RGBColor> {
        val walls = surfaces.filter { it.kind == RoomSurfaceKind.Wall }
        val holes = surfaces.filter { it.kind != RoomSurfaceKind.Wall && it.kind != RoomSurfaceKind.Floor }.map { it.footprint.expanded(0.08f) }
        val outline = walls.map { it.footprint }
        val center = FurnitureOrientation.roomCenter(objects, outline)
        val colors = HashMap<String, RGBColor>()
        val everyWall = mutableListOf<Sample>()

        fun upright(panel: OrientedRect2D, reach: Float, spacing: Float, bottom: Float, top: Float, skips: (Vec2, Float) -> Boolean): List<Sample> {
            val normal = RoomOutline.inward(panel, outline, center)
            return buildList {
                var u = -panel.halfWidth * reach
                while (u <= panel.halfWidth * reach) {
                    val middle = panel.center2 + panel.axisX * u
                    var y = bottom
                    while (y <= top) {
                        val point = middle + normal * (panel.halfDepth + 0.02f)
                        if (!skips(middle, y)) addAll(sampler.at(Vec3(point.x, y, point.y), Vec3(normal.x, 0f, normal.y)))
                        y += spacing
                    }
                    u += spacing
                }
            }
        }

        for (wall in walls) {
            val samples = upright(wall.footprint, 0.9f, 0.3f, 0.3f, min(wall.footprint.maxY - 0.15f, 2.3f)) { at, y -> holes.any { it.containsPoint(at.x, at.y) && y in it.minY..it.maxY } }
            everyWall += samples
            dominant(samples, minimum = 10)?.let { colors[wall.id] = it }
        }
        dominant(everyWall, minimum = 10)?.let { overall -> walls.forEach { colors.putIfAbsent(it.id, overall) } }
        for (door in surfaces.filter { it.kind.isDoor }) dominant(upright(door.footprint, 0.7f, 0.18f, 0.2f, door.footprint.maxY - 0.2f) { _, _ -> false })?.let { colors[door.id] = it }

        for (floor in surfaces.filter { it.kind == RoomSurfaceKind.Floor }) {
            val area = floor.footprint
            val covered = objects.map { it.footprint.expanded(0.08f) }
            val samples = buildList {
                var u = -area.halfWidth + 0.15f
                while (u < area.halfWidth) {
                    var v = -area.halfDepth + 0.15f
                    while (v < area.halfDepth) {
                        val point = area.center2 + area.axisX * u + area.axisZ * v
                        if (covered.none { it.containsPoint(point.x, point.y) }) addAll(sampler.at(Vec3(point.x, 0.004f, point.y), Vec3.Up))
                        v += 0.3f
                    }
                    u += 0.3f
                }
            }
            dominant(samples, minimum = 10)?.let { colors[floor.id] = it }
        }
        return colors
    }

    /** The picture that shows the most of the room. */
    private fun cover(objects: List<DetectedRoomObject>, surfaces: List<DetectedSurface>, keyframes: List<Keyframe>, shift: Vec3): Keyframe? {
        fun Keyframe.shows(point: Vec3) = project(point + shift)?.let { (at, depth) -> depth < 7 && at.x in 0.06f..0.94f && at.y in 0.06f..0.94f } ?: false
        return keyframes.filter { it.photo != null }.maxByOrNull { frame ->
            objects.sumOf { if (frame.shows(it.footprint.center)) 1.0 + min(it.footprint.footprintAreaSquareMeters, 2f) * 0.5 else 0.0 } +
                surfaces.count { it.kind == RoomSurfaceKind.Wall && frame.shows(it.footprint.center) } * 0.4
        }
    }

    // Colors, compared the way eyes do

    private fun dominant(samples: List<Sample>?, minimum: Int = 6): RGBColor? {
        if (samples == null || samples.size < minimum) return null
        return clusters(samples, if (samples.size >= 24) 3 else 2).maxByOrNull { it.weight }?.let { RGBColor.fromLab(it.lab) }
    }

    private fun palette(samples: List<Sample>): List<RGBColor> {
        if (samples.size < 8) return emptyList()
        val found = clusters(samples, min(5, samples.size / 4)).sortedByDescending { it.weight }
        val total = found.sumOf { it.weight.toDouble() }
        val colors = mutableListOf<RGBColor>()
        for (cluster in found) {
            val color = RGBColor.fromLab(cluster.lab)
            if (cluster.weight > total * 0.06 && colors.all { it.distanceTo(color) > 12 }) colors += color
        }
        return colors
    }

    /** Groups samples around [count] typical colors. */
    private fun clusters(all: List<Sample>, count: Int): List<Sample> {
        // Plenty for a color, however large the wall is.
        val samples = if (all.size <= 1500) all else List(1500) { all[it * all.size / 1500] }
        val total = max(samples.sumOf { it.weight.toDouble() }.toFloat(), 1e-4f)
        val centers = mutableListOf(samples.fold(Vec3.Zero) { sum, it -> sum + it.lab * (it.weight / total) })
        while (centers.size < count) centers += samples.maxBy { sample -> centers.minOf { it.distanceTo(sample.lab) } * sample.weight }.lab
        val group = IntArray(samples.size)
        val sums = Array(centers.size) { Vec3.Zero }
        val weights = FloatArray(centers.size)
        repeat(10) {
            sums.fill(Vec3.Zero)
            weights.fill(0f)
            samples.forEachIndexed { index, sample ->
                val nearest = centers.indices.minBy { centers[it].distanceTo(sample.lab) }
                group[index] = nearest
                sums[nearest] += sample.lab * sample.weight
                weights[nearest] += sample.weight
            }
            for (index in centers.indices) if (weights[index] > 0) centers[index] = sums[index] / weights[index]
        }
        return centers.mapIndexed { index, center -> Sample(center, weights[index]) }
    }
}
