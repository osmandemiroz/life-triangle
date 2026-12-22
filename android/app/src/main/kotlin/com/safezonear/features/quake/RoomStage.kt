package com.safezonear.features.quake

import androidx.compose.ui.unit.coerceAtMost
import com.safezonear.gl.DrawItem
import com.safezonear.gl.Mesh
import com.safezonear.gl.SceneFrame
import com.safezonear.model.CameraPose
import com.safezonear.model.Mat4
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RGBColor
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.roommodel.FurnitureOrientation
import com.safezonear.roommodel.RoomModelBuilder
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.QuakeBody
import com.safezonear.simulation.QuakeBodyBuilder
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakePlayback
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.ui.colors
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.tan
import kotlinx.coroutines.flow.firstOrNull

/** Where the camera is around the room. */
data class OrbitCamera(
    val pivot: Vec3,
    val yaw: Float,
    val pitch: Float,
    val distance: Float,
    /** How far below the pivot the camera aims, as an angle, rad. */
    val aimBelow: Float,
) {
    val position: Vec3 get() = pivot + Vec3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance

    val lookTarget: Vec3
        get() = pivot - Vec3(-sin(pitch) * sin(yaw), cos(pitch), -sin(pitch) * cos(yaw)) * (distance * tan(aimBelow))

    /** Part of the way from this camera to another. */
    fun toward(other: OrbitCamera, t: Float): OrbitCamera {
        fun mix(a: Float, b: Float) = a + (b - a) * t
        return OrbitCamera(pivot + (other.pivot - pivot) * t, mix(yaw, other.yaw), mix(pitch, other.pitch), mix(distance, other.distance), mix(aimBelow, other.aimBelow))
    }
}

/**
 * The room as a 3D model: its floor, walls, and furniture, how they are posed during a quake, and how
 * hazards are colored. Making one builds every mesh, so do that off the main thread. After that it's
 * only touched from the main thread, which hands finished frames to the drawing thread.
 */
class RoomStage(input: QuakeRoomInput, private val cutsAwayWalls: Boolean = true) {
    val bodies: List<QuakeBody> = QuakeBodyBuilder.bodies(input)
    val center: Vec3

    /** Half the longer side of the room, m. */
    val radius: Float

    /** Half the diagonal of the room's footprint, m. */
    private val diagonalRadius: Float
    private val roomYaw: Float
    private val height: Float

    private class Wall(val mesh: Mesh, val outward: Vec2)

    private val playOrder = QuakeEngine.hostFirstOrder(bodies)
    private val fixtures = mutableListOf<Mesh>()
    private val walls = mutableListOf<Wall>()
    private val furniture: Map<String, Mesh>
    private val glows: Map<String, Mesh>
    private val floorY = QuakeBodyBuilder.floorHeight(input.objects, input.surfaces)

    private var poses: Map<String, Mat4> = emptyMap()
    private var roomOffset = Vec3(0f, 0f, 0f)
    private var bands: Map<String, HazardBand>? = null
    private var selectedId: String? = null
    private var bandColors: Map<HazardBand, RGBColor> = emptyMap()

    init {
        val corners = (input.surfaces.map { it.footprint } + input.objects.map { it.footprint }).flatMap { it.corners }
        val minX = corners.minOfOrNull { it.x } ?: -1.5f
        val maxX = corners.maxOfOrNull { it.x } ?: 1.5f
        val minZ = corners.minOfOrNull { it.y } ?: -1.5f
        val maxZ = corners.maxOfOrNull { it.y } ?: 1.5f
        center = Vec3((minX + maxX) / 2, floorY, (minZ + maxZ) / 2)
        radius = max(max(maxX - minX, maxZ - minZ) / 2, 1.5f)
        diagonalRadius = max(hypot(maxX - minX, maxZ - minZ) / 2, 2f)

        val wallSurfaces = input.surfaces.filter { it.kind == RoomSurfaceKind.Wall }
        roomYaw = wallSurfaces.maxByOrNull { it.footprint.halfWidth }?.footprint?.yaw ?: 0f
        height = wallSurfaces.maxOfOrNull { it.footprint.maxY - floorY } ?: 2.4f

        val floors = input.surfaces.filter { it.kind == RoomSurfaceKind.Floor }
        if (floors.isEmpty()) fixtures += RoomModelBuilder.floor(OrientedRect2D(center.x, center.z, radius, radius, roomYaw, floorY - 0.01f, floorY), null)
        floors.forEach { fixtures += RoomModelBuilder.floor(it.footprint.copy(maxY = floorY), it.color) }

        val placed = mutableSetOf<String>()
        val outline = wallSurfaces.map { it.footprint }
        wallSurfaces.forEach { wall ->
            val holes = RoomModelBuilder.holes(wall, input.surfaces).filter { placed.add(it.id) }
            val inward = RoomModelBuilder.inwardNormal(wall.footprint, outline, Vec2(center.x, center.z))
            walls += Wall(RoomModelBuilder.wall(wall, holes, inward), -inward)
        }
        // Windows and doors that sit in no wall.
        input.surfaces.filterNot { it.id in placed }.forEach { surface -> RoomModelBuilder.freestanding(surface)?.let(fixtures::add) }

        val objects = input.objects.associateBy { it.id }
        val arrangements = FurnitureOrientation.arrangements(input.objects, input.surfaces, bodies.associate { it.id to it.archetype })
        furniture = bodies.associate { body -> body.id to RoomModelBuilder.furniture(objects.getValue(body.id), body.archetype, arrangements.getValue(body.id)) }
        glows = bodies.associate { it.id to RoomModelBuilder.glow(it.footprint) }
        resetPose()
    }

    // Appearance

    /**
     * Colors hazards by band after a run, keeping each object's own materials recognizable underneath,
     * or shows everything in its natural color when [bands] is null.
     */
    fun tint(bands: Map<String, HazardBand>?, selected: String?, colors: Map<HazardBand, RGBColor>) {
        this.bands = bands
        selectedId = selected
        bandColors = colors
    }

    // Playback

    /** Poses the room and every object for a moment in the simulation's record. */
    fun apply(playback: QuakePlayback, time: Double, shake: Boolean) {
        val (index, fraction) = playback.position(time)
        fun FloatArray.at(offset: Int, stride: Int): Float {
            val now = index * stride + offset
            val next = (now + stride).coerceAtMost(lastIndex)
            return if (now > lastIndex) 0f else this[now] + (this[next] - this[now]) * fraction
        }
        roomOffset = if (shake) Vec3(playback.roomOffset.at(0, 2), 0f, playback.roomOffset.at(1, 2)) else Vec3(0f, 0f, 0f)

        val current = HashMap<String, Mat4>(playOrder.size * 2)
        for (body in playOrder) {
            val track = playback.tracks[body.id]
            var pose = body.restMatrix
            if (track != null) pose = pose * body.motionMatrix(track.slide.at(0, 2), track.slide.at(1, 2), track.tilt.at(0, 1), track.drop.at(0, 1))
            // Whatever stands on another object rides along with it, until it falls off.
            val fellOff = track?.detachIndex?.let { index >= it } ?: false
            val host = body.hostId?.let { id -> bodies.firstOrNull { it.id == id } }
            if (!fellOff && host != null) current[host.id]?.let { pose = it * host.restMatrix.rigidInverse() * pose }
            current[body.id] = pose
        }
        poses = current
    }

    /** Back to how the room was measured. */
    fun resetPose() {
        roomOffset = Vec3(0f, 0f, 0f)
        poses = bodies.associate { it.id to it.restMatrix }
    }

    // Camera

    /**
     * A three-quarter view that fits the whole room across the screen's width ([aspect] is width over
     * height), sitting in the upper part of the screen, clear of the panel.
     */
    fun defaultCamera(aspect: Float, aimBelow: Float, margin: Float): OrbitCamera {
        val halfVertical = VERTICAL_FOV / 2 * PI.toFloat() / 180
        val halfHorizontal = atan(tan(halfVertical) * max(aspect, 0.3f))
        // Wide views are limited by height instead.
        val fitsWidth = diagonalRadius * 1.12f / tan(halfHorizontal)
        val fitsHeight = diagonalRadius * 0.95f / tan(halfVertical)
        val distance = (if (aspect > 1) max(fitsWidth, fitsHeight) else fitsWidth) * margin
        return OrbitCamera(center + Vec3(0f, 0.8f, 0f), roomYaw + PI.toFloat() / 4, 0.8f, distance, aimBelow)
    }

    fun frame(camera: OrbitCamera, aspect: Float): SceneFrame =
        frame(Mat4.lookAt(camera.position, camera.lookTarget), Mat4.perspective(VERTICAL_FOV, aspect, 0.05f, 200f), camera.position)

    /** Exactly what a photo's camera saw, so the model lines up with it. */
    fun frame(pose: CameraPose): SceneFrame {
        val transform = pose.transform
        return frame(transform.rigidInverse(), Mat4.perspective(pose.verticalFovDegrees, pose.aspectRatio, 0.05f, 200f), transform.translation)
    }

    private fun frame(view: Mat4, projection: Mat4, eye: Vec3): SceneFrame {
        val room = Mat4.translation(roomOffset)
        val toCamera = Vec2(eye.x - center.x, eye.z - center.z).let { if (it.length > 0.01f) it / it.length else Vec2(0f, 1f) }
        val items = ArrayList<DrawItem>(fixtures.size + walls.size + bodies.size * 2)
        fixtures.forEach { items += DrawItem(it, room) }
        walls.forEach { wall ->
            // Walls between the camera and the room fade, like a dollhouse. They cast no shadow either way:
            // the room would sit in the dark.
            val isFaded = cutsAwayWalls && (wall.outward dot toCamera) > 0.2f
            items += DrawItem(wall.mesh, room, opacity = if (isFaded) 0.1f else 1f, castsShadow = false)
        }
        for (body in bodies) {
            val mesh = furniture[body.id] ?: continue
            val band = bands?.get(body.id)
            val isSelected = body.id == selectedId
            val color = band?.takeIf { it.isHazard || isSelected }?.let(bandColors::get)
            val pose = room * (poses[body.id] ?: body.restMatrix)
            items += DrawItem(mesh, if (isSelected) pose * GROWN else pose, tint = color, tintAmount = if (isSelected) 0.7f else 0.5f)
            if (color != null) {
                val f = body.footprint
                val place = room * Mat4.translation(Vec3(f.centerX, floorY + 0.006f, f.centerZ)) * Mat4.rotationY(f.yaw)
                items += DrawItem(glows.getValue(body.id), place, tint = color, tintAmount = 1f, opacity = if (isSelected) 0.7f else 0.45f, isUnlit = true)
            }
        }
        return SceneFrame(view, projection, eye, items, center + Vec3(0f, height * 0.4f, 0f), max(diagonalRadius, height * 0.7f))
    }

    // Tapping

    /** The object under a point on screen, given from -1 to 1 across and up. */
    fun bodyAt(x: Float, y: Float, camera: OrbitCamera, aspect: Float): String? {
        val eye = camera.position
        val toWorld = Mat4.lookAt(eye, camera.lookTarget).rigidInverse()
        val reach = tan(VERTICAL_FOV / 2 * PI.toFloat() / 180)
        val ray = toWorld.transformDirection(Vec3(x * reach * aspect, y * reach, -1f)).normalized()
        return bodies.mapNotNull { body ->
            val inverse = (poses[body.id] ?: body.restMatrix).rigidInverse()
            val f = body.footprint
            val half = Vec3(max(f.halfWidth, 0.03f), max(f.verticalExtent / 2, 0.03f), max(f.halfDepth, 0.03f))
            hit(inverse.transformPoint(eye), inverse.transformDirection(ray), half)?.let { body.id to it }
        }.minByOrNull { it.second }?.first
    }

    /** How far along a ray it enters a box centred on the origin. */
    private fun hit(origin: Vec3, direction: Vec3, half: Vec3): Float? {
        var near = 0f
        var far = Float.MAX_VALUE
        fun axis(o: Float, d: Float, h: Float): Boolean {
            if (abs(d) < 1e-6f) return abs(o) <= h
            val a = (-h - o) / d
            val b = (h - o) / d
            near = max(near, min(a, b))
            far = min(far, max(a, b))
            return near <= far
        }
        return if (axis(origin.x, direction.x, half.x) && axis(origin.y, direction.y, half.y) && axis(origin.z, direction.z, half.z)) near else null
    }

    companion object {
        const val VERTICAL_FOV = 60f
        private val GROWN = Mat4.scale(Vec3(1.04f, 1.04f, 1.04f))
    }
}
