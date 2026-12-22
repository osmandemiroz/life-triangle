package com.safezonear

import com.safezonear.model.DetectedSurface
import com.safezonear.model.Mat4
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.simulation.DemoRoom
import com.safezonear.simulation.PlaybackEvent
import com.safezonear.simulation.QuakeBody
import com.safezonear.simulation.QuakeBodyBuilder
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakePlayback
import com.safezonear.simulation.QuakeReport
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.simulation.QuakeScenario
import com.safezonear.simulation.ShakingIntensity
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max

/** What the 3D view shows must look possible: nothing passes through walls or other furniture. */
class QuakeContactTest {
    private val walls = 0.005f

    /** A little more than for walls, since furniture is measured by its box, not its real shape. */
    private val furniture = 0.02f

    private fun run(input: QuakeRoomInput, intensity: ShakingIntensity, seed: Int? = null): QuakeReport = runBlocking {
        QuakeEngine.run(input, if (seed == null) QuakeScenario.of(intensity) else QuakeScenario(intensity, seed = seed.toULong()))
    }

    private fun check(report: QuakeReport, where: String) {
        val wall = PlaybackGeometry.deepestWallPenetration(report)
        assertTrue("$where: ${wall.second} went ${wall.first} m into a wall", wall.first <= walls)
        val overlap = PlaybackGeometry.deepestFurnitureOverlap(report)
        assertTrue("$where: ${overlap.second} by ${overlap.first} m", overlap.first <= furniture)
    }

    @Test fun demoRoomsStayInsideTheirWallsAndOutOfEachOther() {
        for (room in DemoRoom.entries) for (intensity in listOf(ShakingIntensity.VII, ShakingIntensity.IX, ShakingIntensity.X)) check(run(room.input, intensity), "$room $intensity")
    }

    @Test fun objectsCrowdedAgainstWallsStayInside() {
        for (intensity in listOf(ShakingIntensity.VIII, ShakingIntensity.X)) for (seed in listOf(1, 2, 11)) check(run(Fixtures.crowdedRoom, intensity, seed), "crowded $intensity seed $seed")
    }

    @Test fun furnitureThatSlidesIntoFurnitureStopsAgainstIt() {
        for (intensity in listOf(ShakingIntensity.VIII, ShakingIntensity.X)) for (seed in 1..2) {
            val report = run(Fixtures.slidingRoom, intensity, seed)
            check(report, "sliding $intensity seed $seed")
            val farthest = report.playback.tracks.values.maxOf { track -> (0 until track.tilt.size).maxOfOrNull { hypot(track.slide[it * 2], track.slide[it * 2 + 1]) } ?: 0f }
            assertTrue("They slid only $farthest m", farthest > 0.1f)
        }
    }

    /** With everything else anchored, the bookcase must end up lying across the bed, not inside it. */
    @Test fun aToppledBookcaseRestsOnWhatItHit() {
        val demo = DemoRoom.Bedroom.input
        val bookcase = DemoRoom.id(2)
        val input = demo.copy(verifications = demo.objects.filter { it.id != bookcase }.associate { it.id to mapOf(VerificationQuestionKind.FurnitureAnchored to VerificationState.Confirmed) })
        for (intensity in listOf(ShakingIntensity.IX, ShakingIntensity.X)) for (seed in 1..2) {
            val report = run(input, intensity, seed)
            check(report, "bookcase $intensity seed $seed")
            assertTrue(report.playback.events.any { it.objectId == bookcase && it.kind == PlaybackEvent.Kind.Toppled })
        }
    }
}

/** Measures a playback the way the 3D view draws it. */
object PlaybackGeometry {
    /** Every object's place at one sample: its own track on its rest pose, carried by what it stands on. */
    fun poses(bodies: List<QuakeBody>, playback: QuakePlayback, index: Int): Map<String, Mat4> {
        val byId = bodies.associateBy { it.id }
        val poses = HashMap<String, Mat4>()
        for (body in QuakeEngine.hostFirstOrder(bodies)) {
            val track = playback.tracks[body.id]
            var matrix = body.restMatrix
            if (track != null && index < track.tilt.size) matrix = matrix * body.motionMatrix(track.slide[index * 2], track.slide[index * 2 + 1], track.tilt[index], track.drop[index])
            val fellOff = track?.detachIndex?.let { index >= it } ?: false
            val host = body.hostId?.let(byId::get)
            if (!fellOff && host != null) matrix = poses.getValue(host.id) * host.restMatrix.rigidInverse() * matrix
            poses[body.id] = matrix
        }
        return poses
    }

    /** The box's corners and points along its edges, in its own frame. */
    private fun outline(body: QuakeBody): List<Vec3> {
        val f = body.footprint
        val steps = listOf(-1f, -0.5f, 0f, 0.5f, 1f)
        return steps.flatMap { x -> steps.flatMap { y -> steps.mapNotNull { z -> if (listOf(x, y, z).count { abs(it) == 1f } >= 2) Vec3(x * f.halfWidth, y * f.verticalExtent / 2, z * f.halfDepth) else null } } }
    }

    fun deepestWallPenetration(report: QuakeReport): Pair<Float, String> {
        val bodies = QuakeBodyBuilder.bodies(report.input)
        val outlines = bodies.associate { it.id to outline(it) }
        val walls = report.input.surfaces.filter { it.kind == RoomSurfaceKind.Wall }

        fun depth(body: QuakeBody, wall: DetectedSurface, matrix: Mat4): Float {
            val f = wall.footprint
            val normal = f.axisZ
            val roomSide = if (((body.footprint.center2 - f.center2) dot normal) >= 0) 1f else -1f
            var deepest = -Float.MAX_VALUE
            for (local in outlines.getValue(body.id)) {
                val p = matrix.transformPoint(local)
                val offset = Vec2(p.x, p.z) - f.center2
                if (abs(offset dot f.axisX) > f.halfWidth || p.y < f.minY - 0.01f || p.y > f.maxY) continue
                deepest = max(deepest, -roomSide * (offset dot normal))
            }
            return deepest
        }

        val rest = bodies.associate { body -> body.id to walls.map { max(depth(body, it, body.restMatrix), 0f) } }
        var worst = 0f to ""
        for (index in 0 until report.playback.sampleCount step 2) {
            val poses = poses(bodies, report.playback, index)
            for (body in bodies) if (body.isSimulated) walls.forEachIndexed { w, wall ->
                val excess = depth(body, wall, poses.getValue(body.id)) - rest.getValue(body.id)[w]
                if (excess > worst.first) worst = excess to "${body.archetype} at ${index * report.playback.interval} s"
            }
        }
        return worst
    }

    /** Leaves out what stands on what, and pairs the scan already put inside each other. */
    fun deepestFurnitureOverlap(report: QuakeReport): Pair<Float, String> {
        val bodies = QuakeBodyBuilder.bodies(report.input)
        val outlines = bodies.associate { it.id to outline(it) }
        fun depth(a: QuakeBody, matrixA: Mat4, b: QuakeBody, matrixB: Mat4): Float {
            if (matrixA.translation.distanceTo(matrixB.translation) > 4f) return 0f
            val toB = matrixB.rigidInverse() * matrixA
            val f = b.footprint
            return outlines.getValue(a.id).maxOf { local ->
                val p = toB.transformPoint(local)
                minOf(f.halfWidth - abs(p.x), f.verticalExtent / 2 - abs(p.y), f.halfDepth - abs(p.z))
            }.coerceAtLeast(0f)
        }
        val pairs = bodies.flatMap { a -> bodies.map { b -> Pair(a, b) } }.filter { (a, b) ->
            a.isSimulated && a !== b && a.hostId != b.id && b.hostId != a.id && !(a.hostId != null && a.hostId == b.hostId) && depth(a, a.restMatrix, b, b.restMatrix) <= 0.005f
        }
        var worst = 0f to ""
        for (index in 0 until report.playback.sampleCount step 2) {
            val poses = poses(bodies, report.playback, index)
            for ((a, b) in pairs) {
                val d = depth(a, poses.getValue(a.id), b, poses.getValue(b.id))
                if (d > worst.first) worst = d to "${a.archetype} in ${b.archetype} at ${index * report.playback.interval} s"
            }
        }
        return worst
    }
}
