package com.safezonear

import com.safezonear.features.draw.FurnitureKind
import com.safezonear.features.draw.OpeningKind
import com.safezonear.features.scan.Ray
import com.safezonear.features.scan.RoomAlignment
import com.safezonear.features.scan.ScanAim
import com.safezonear.features.scan.ScanDraft
import com.safezonear.features.scan.ScanProblem
import com.safezonear.features.scan.ScanStep
import com.safezonear.features.scan.itemAt
import com.safezonear.features.scan.openingAt
import com.safezonear.gl.ArView
import com.safezonear.model.Mat4
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.safety.RoomOutline
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.tan

/** Scans a pretend room by pointing a pretend camera, exactly as the screen does. */
class ScanDraftTest {
    private val eye = Vec3(0.3f, 1.5f, 0.2f)

    private fun toward(target: Vec3, from: Vec3 = eye) = Ray(from, (target - from).normalized())

    /** The state after pointing at each place in turn and marking it. */
    private fun ScanAim.Result.marking(vararg targets: Vec3, from: Vec3 = eye): ScanAim.Result = targets.fold(this) { state, target ->
        val aim = ScanAim.of(state.draft, state.step, toward(target, from))
        aim.result ?: throw AssertionError("nothing to mark at $target in ${state.step}: ${aim.problem}")
    }

    private fun ScanAim.Result.then(step: ScanStep) = copy(step = step)

    /** A 4 × 3 m room with its middle at the origin, turned by [yaw]. */
    private fun corners(yaw: Float = 0f) = listOf(Vec2(-2f, -1.5f), Vec2(2f, -1.5f), Vec2(2f, 1.5f), Vec2(-2f, 1.5f)).map { Vec3(it.x * cos(yaw) - it.y * sin(yaw), 0f, it.x * sin(yaw) + it.y * cos(yaw)) }

    private fun room(yaw: Float = 0f): ScanAim.Result {
        val c = corners(yaw)
        val closed = ScanAim.Result(ScanDraft(), ScanStep.Corners).marking(c[0], c[1], c[2], c[3], c[0])
        return closed.marking(Vec3((c[0].x + c[1].x) / 2, 2.5f, (c[0].z + c[1].z) / 2))
    }

    @Test fun markingFourCornersAndTheCeilingMakesARoom() {
        val (draft, step) = room()
        assertTrue(draft.isClosed)
        assertEquals(ScanStep.Ready, step)
        assertEquals(2.5f, draft.ceilingHeight, 0.01f)
        val walls = draft.surfaces().filter { it.kind == RoomSurfaceKind.Wall }
        assertEquals(listOf(3f, 3f, 4f, 4f), walls.map { Math.round(it.footprint.halfWidth * 200) / 100f }.sorted())
        assertTrue(draft.surfaces().all { it.confidence == ScanConfidence.Medium })
        val floor = draft.surfaces().single { it.kind == RoomSurfaceKind.Floor }.footprint
        assertEquals(12f, floor.footprintAreaSquareMeters, 0.05f)
    }

    @Test fun aRoomAtAnyAngleIsMeasuredTheSame() {
        for (yaw in listOf(0.4f, 1.2f, -0.9f, 2.6f)) {
            val draft = room(yaw).draft
            assertEquals(listOf(4f, 3f, 4f, 3f), draft.walls.map { Math.round(it.length * 100) / 100f })
            // The middle of the room is the origin, and every wall lies on the outline that was marked.
            for (wall in draft.surfaces().filter { it.kind == RoomSurfaceKind.Wall }) {
                val along = wall.footprint.axisX * wall.footprint.halfWidth
                for (end in listOf(wall.footprint.center2 + along, wall.footprint.center2 - along)) {
                    assertTrue("$yaw: $end", draft.corners.any { (it - draft.center).distanceTo(end) < 0.02f })
                }
            }
        }
    }

    @Test fun shakyCornersAreSquaredUp() {
        val marks = listOf(Vec3(-2f, 0f, -1.5f), Vec3(2.03f, 0f, -1.5f), Vec3(2.15f, 0f, 1.46f), Vec3(-1.9f, 0f, 1.6f), Vec3(-1.95f, 0f, -1.35f))
        val draft = ScanAim.Result(ScanDraft(), ScanStep.Corners).marking(*marks.toTypedArray()).draft
        assertTrue(draft.isClosed)
        draft.walls.zipWithNext().forEach { (a, b) -> assertEquals(0f, a.direction dot b.direction, 0.001f) }
    }

    @Test fun aSlantedWallStaysSlanted() {
        val draft = ScanAim.Result(ScanDraft(), ScanStep.Corners).marking(Vec3(-2f, 0f, -1.5f), Vec3(2f, 0f, -1.5f), Vec3(1f, 0f, 1.5f)).draft
        assertEquals(Vec2(1f, 1.5f).x, draft.corners.last().x, 0.01f)
    }

    @Test fun wallsMayNotCrossOrBeTooShort() {
        val three = ScanAim.Result(ScanDraft(), ScanStep.Corners).marking(Vec3(-2f, 0f, -1.5f), Vec3(2f, 0f, -1.5f), Vec3(2f, 0f, 1.5f))
        assertEquals(ScanProblem.CrossesWall, ScanAim.of(three.draft, three.step, toward(Vec3(0.2f, 0f, -2.4f))).problem)
        assertEquals(ScanProblem.TooShort, ScanAim.of(three.draft, three.step, toward(Vec3(2f, 0f, 1.42f))).problem)
        assertEquals(ScanProblem.PointAtFloor, ScanAim.of(three.draft, three.step, toward(Vec3(2f, 2f, 1.5f))).problem)
    }

    @Test fun aWindowGoesWhereItsCornersWereMarked() {
        val draft = room().then(ScanStep.Opening(OpeningKind.Window)).marking(Vec3(-0.6f, 2.1f, -1.5f), Vec3(0.8f, 0.9f, -1.5f)).draft
        val window = draft.surfaces().single { it.kind == RoomSurfaceKind.Window }.footprint
        assertEquals(1.4f, window.halfWidth * 2, 0.01f)
        assertEquals(0.9f, window.minY, 0.01f)
        assertEquals(2.1f, window.maxY, 0.01f)
        assertEquals(0.1f, window.centerX, 0.01f)
        assertEquals(-1.5f, window.centerZ, 0.01f)
        assertNotNull(draft.openingAt(toward(Vec3(0.1f, 1.5f, -1.5f))))
    }

    @Test fun aDoorReachesTheFloor() {
        val draft = room().then(ScanStep.Opening(OpeningKind.Door)).marking(Vec3(2f, 0.12f, 0.2f), Vec3(2f, 2.05f, 1.1f)).draft
        val door = draft.surfaces().single { it.kind.isDoor }.footprint
        assertEquals(0f, door.minY, 0f)
        assertEquals(0.9f, door.halfWidth * 2, 0.02f)
    }

    @Test fun aWardrobeStandsBackAgainstTheWall() {
        // Marked slightly askew, half a meter in front of the far wall.
        val draft = room().then(ScanStep.placing(FurnitureKind.Wardrobe)).marking(Vec3(-1.6f, 0f, -0.93f), Vec3(-0.4f, 0f, -0.88f), Vec3(-1f, 2f, -0.9f)).draft
        val wardrobe = draft.objects().single()
        val rect = wardrobe.footprint
        assertEquals(RoomObjectCategory.Storage, wardrobe.category)
        assertEquals(1.2f, rect.halfWidth * 2, 0.02f)
        assertEquals(2f, rect.maxY, 0.06f)
        assertEquals(-1.5f, rect.corners.minOf { it.y }, 0.02f)
        assertEquals("its front faces the room", 1f, rect.axisZ.y, 0.01f)
        assertEquals(wardrobe.id, draft.itemAt(toward(Vec3(-1f, 1f, -0.9f)))?.id)
        assertNull(draft.itemAt(toward(Vec3(1.5f, 1f, 1.4f))))
    }

    @Test fun freestandingFurnitureKeepsItsUsualDepth() {
        val draft = room().then(ScanStep.placing(FurnitureKind.CoffeeTable)).marking(Vec3(-0.5f, 0f, -0.4f), Vec3(0.5f, 0f, -0.4f), Vec3(0f, 0.42f, -0.4f)).draft
        val rect = draft.objects().single().footprint
        assertEquals(FurnitureKind.CoffeeTable.depth, rect.halfDepth * 2, 0.01f)
        assertEquals("behind its front edge, seen from the camera", -0.4f - rect.halfDepth, rect.centerZ, 0.01f)
        assertEquals(0.42f, rect.maxY, 0.05f)
    }

    @Test fun smallPiecesNeedOneMark() {
        val chair = room().then(ScanStep.placing(FurnitureKind.Chair)).marking(Vec3(1f, 0f, 0.5f))
        assertEquals(ScanStep.Ready, chair.step)
        assertEquals(1f, chair.draft.objects().single().footprint.centerX, 0.01f)
        val light = room().then(ScanStep.placing(FurnitureKind.CeilingLight)).marking(Vec3(0f, 2.5f, -0.6f)).draft.objects().single().footprint
        assertTrue(light.maxY <= 2.5f && light.minY > 1.8f)
    }

    @Test fun aTelevisionHangsOnTheWallItWasMarkedOn() {
        val rect = room().then(ScanStep.placing(FurnitureKind.WallTv)).marking(Vec3(-2f, 1.7f, 0.5f), Vec3(-2f, 1.05f, -0.6f)).draft.objects().single().footprint
        assertEquals(1.1f, rect.halfWidth * 2, 0.02f)
        assertEquals("facing the room", 1f, rect.axisZ.x, 0.01f)
        assertTrue(rect.centerX > -2f && rect.centerX < -1.9f)
    }

    @Test fun nothingIsPlacedOutsideTheRoom() {
        val ready = room().draft
        assertEquals(ScanProblem.OutsideRoom, ScanAim.of(ready, ScanStep.placing(FurnitureKind.Chair), toward(Vec3(3f, 0f, 0f))).problem)
        assertEquals(ScanProblem.OutsideRoom, ScanAim.of(ready, ScanStep.placing(FurnitureKind.Sofa), toward(Vec3(3f, 0f, 0f))).problem)
    }

    @Test fun anLShapedRoomKnowsItsInside() {
        val l = listOf(Vec3(-2f, 0f, -2f), Vec3(2f, 0f, -2f), Vec3(2f, 0f, 0f), Vec3(0f, 0f, 0f), Vec3(0f, 0f, 2f), Vec3(-2f, 0f, 2f), Vec3(-2f, 0f, -2f))
        val draft = ScanAim.Result(ScanDraft(), ScanStep.Corners).marking(*l.toTypedArray(), from = Vec3(-1f, 1.5f, -1f)).draft
        assertEquals(6, draft.walls.size)
        assertFalse(draft.contains(Vec2(1.2f, 1.2f)))
        val walls = draft.surfaces().filter { it.kind == RoomSurfaceKind.Wall }.map { it.footprint }
        assertEquals(true, RoomOutline.contains(Vec2(-1f, 1f), walls))
        assertEquals(false, RoomOutline.contains(Vec2(1f, 1f), walls))
        for (wall in walls) {
            val inside = wall.center2 + RoomOutline.inward(wall, walls, Vec2.Zero) * 0.3f
            assertEquals("$wall", true, RoomOutline.contains(inside, walls))
        }
    }

    // The camera

    private fun view(position: Vec3, yaw: Float, pitch: Float): ArView {
        val near = 0.05f
        val far = 60f
        val f = 1 / tan(PI.toFloat() / 6)
        val aspect = 1080f / 2400f
        val projection = FloatArray(16)
        projection[0] = f / aspect
        projection[5] = f
        projection[8] = 0.03f
        projection[9] = -0.02f
        projection[10] = (far + near) / (near - far)
        projection[11] = -1f
        projection[14] = 2 * far * near / (near - far)
        return ArView(Mat4(projection), Mat4.translation(position) * Mat4.rotationY(yaw) * Mat4.rotation(pitch, Vec3(1f, 0f, 0f)), 1080, 2400)
    }

    @Test fun aRayThroughAPixelComesBackToThatPixel() {
        val view = view(Vec3(0.4f, 1.6f, 1.1f), 0.7f, -0.5f)
        for ((x, y) in listOf(540f to 1200f, 100f to 300f, 1000f to 2300f)) {
            val ray = view.ray(x, y)
            val back = view.project(ray.origin + ray.direction * 2.5f)!!
            assertEquals(x, back.x, 0.5f)
            assertEquals(y, back.y, 0.5f)
        }
        assertNull(view.project(view.position - view.ray().direction))
    }

    @Test fun lookingDownHitsTheFloorInFront() {
        val hit = view(Vec3(0f, 1.5f, 0f), 0f, -PI.toFloat() / 4).let { it.ray(540f + 0.03f * 540, 1200f + 0.02f * 1200) }.atHeight(0f)!!
        assertEquals(0f, hit.y, 0.001f)
        assertTrue("$hit", hit.z in -1.7f..-1.3f && abs(hit.x) < 0.1f)
    }

    // Lining a saved room up with the real one

    @Test fun aSavedRoomLinesUpWithTheRealOne() {
        val space = room(0.8f).draft.surfaces()
        val reference = RoomAlignment.reference(space)!!
        assertEquals(4f, reference.left.distanceTo(reference.right), 0.02f)
        // Facing the wall from inside, A is on the left.
        val outward = (reference.left + reference.right) / 2f
        val across = reference.right - reference.left
        assertTrue(outward.x * across.y - outward.y * across.x > 0)

        val turn = 1.9f
        fun real(p: Vec2) = Vec2(cos(turn) * p.x + sin(turn) * p.y + 3f, -sin(turn) * p.x + cos(turn) * p.y - 1f)
        val result = RoomAlignment.match(reference, real(reference.left), real(reference.right)) as RoomAlignment.Result.Aligned
        for (point in listOf(Vec2(0f, 0f), Vec2(1.2f, -0.7f), Vec2(-0.4f, 1.3f))) {
            assertEquals(0f, result.alignment.apply(point).distanceTo(real(point)), 0.001f)
            assertEquals(0f, result.alignment.reversed(real(point)).distanceTo(point), 0.001f)
            val placed = result.alignment.transform.transformPoint(Vec3(point.x, 0.4f, point.y))
            assertEquals(0f, placed.distanceTo(Vec3(real(point).x, 0.4f, real(point).y)), 0.001f)
        }
    }

    @Test fun theWrongWallIsRejected() {
        val reference = RoomAlignment.reference(room().draft.surfaces())!!
        val short = RoomAlignment.match(reference, Vec2(0f, 0f), Vec2(3f, 0f))
        assertEquals(-1f, (short as RoomAlignment.Result.Mismatch).difference, 0.02f)
        assertTrue(RoomAlignment.match(reference, Vec2(0f, 0f), Vec2(4.1f, 0f)) is RoomAlignment.Result.Aligned)
    }
}
