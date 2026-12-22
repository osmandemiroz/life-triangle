package com.safezonear

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import com.safezonear.features.map.ConvexHull
import com.safezonear.features.map.FloorPlanProjection
import com.safezonear.features.scan.Keyframe
import com.safezonear.features.scan.ScanColors
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.Mat4
import com.safezonear.model.ObjectShapeHints
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RGBColor
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.roommodel.FurnitureLayout
import com.safezonear.roommodel.FurnitureOrientation
import com.safezonear.roommodel.FurniturePart
import com.safezonear.roommodel.ObjectFacing
import com.safezonear.simulation.ObjectArchetype
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.tan

class FurnitureLayoutTest {
    private val sizes = listOf(Vec3(0.4f, 0.45f, 0.4f), Vec3(1.8f, 0.85f, 0.9f), Vec3(0.9f, 1.9f, 0.35f), Vec3(1.6f, 0.55f, 2.05f), Vec3(0.6f, 2f, 0.6f))
    private val hints = listOf(
        null, ObjectShapeHints(tableShape = ObjectShapeHints.TableShape.Round), ObjectShapeHints(tableShape = ObjectShapeHints.TableShape.LShaped),
        ObjectShapeHints(chairKind = ObjectShapeHints.ChairKind.Swivel), ObjectShapeHints(chairKind = ObjectShapeHints.ChairKind.Stool),
        ObjectShapeHints(sofaKind = ObjectShapeHints.SofaKind.LShaped), ObjectShapeHints(storageKind = ObjectShapeHints.StorageKind.Shelf),
    )

    @Test fun everyPartStaysInsideTheMeasuredBox() {
        for (archetype in ObjectArchetype.entries) for (category in RoomObjectCategory.entries) for (size in sizes) for (hint in hints) for (side in listOf(-1f, 1f)) {
            val parts = FurnitureLayout.make(archetype, category, hint, size, side, 7).parts
            assertTrue("$archetype $category $size has no parts", parts.isNotEmpty())
            for (part in parts.filter { it.yaw == 0f }) {
                val low = part.minCorner + size / 2f
                val high = size / 2f - part.maxCorner
                assertTrue("$archetype $category ${part.finish} pokes out of $size", minOf(low.x, low.y, low.z, high.x, high.y, high.z) >= -0.001f)
            }
        }
    }

    @Test fun aBookcaseHasBooksAndLooksTheSameEveryTime() {
        fun make() = FurnitureLayout.make(ObjectArchetype.Bookcase, RoomObjectCategory.Storage, null, Vec3(0.9f, 1.9f, 0.35f), seed = 3)
        assertTrue(make().parts.any { it.finish == FurniturePart.Finish.Book })
        assertEquals(make().parts, make().parts)
    }

    @Test fun aRoundTableIsACylinderOnAPedestal() {
        val parts = FurnitureLayout.make(ObjectArchetype.DiningTable, RoomObjectCategory.Table, hints[1], Vec3(1f, 0.75f, 1f)).parts
        assertTrue(parts.count { it.shape is FurniturePart.Shape.Cylinder } >= 2)
        assertTrue(parts.any { it.finish == FurniturePart.Finish.Top })
    }
}

private val roomWalls = listOf(
    Fixtures.rect(0f, -2f, 5f, 0.12f, maxY = 2.5f), Fixtures.rect(0f, 2f, 5f, 0.12f, maxY = 2.5f),
    Fixtures.rect(-2.5f, 0f, 4f, 0.12f, maxY = 2.5f, yaw = HALF_PI), Fixtures.rect(2.5f, 0f, 4f, 0.12f, maxY = 2.5f, yaw = HALF_PI),
)

private fun furniture(category: RoomObjectCategory, footprint: OrientedRect2D) = DetectedRoomObject(category = category, confidence = ScanConfidence.High, footprint = footprint)

class FurnitureOrientationTest {
    private fun facing(item: DetectedRoomObject, archetype: ObjectArchetype, vararg others: DetectedRoomObject): Vec2 =
        FurnitureOrientation.facing(item, archetype, roomWalls, others.toList() + item, Vec2.Zero).direction(item.footprint)

    private fun assertFaces(expected: Vec2, actual: Vec2) = assertEquals("$actual", 0f, expected.distanceTo(actual), 0.01f)

    @Test fun furnitureTurnsItsBackToTheWall() {
        assertFaces(Vec2(0f, 1f), facing(furniture(RoomObjectCategory.Storage, Fixtures.rect(0.5f, -1.65f, 1.2f, 0.6f, maxY = 2f)), ObjectArchetype.Wardrobe))
        assertFaces(Vec2(-1f, 0f), facing(furniture(RoomObjectCategory.Storage, Fixtures.rect(2.15f, 0.3f, 1.2f, 0.6f, maxY = 2f, yaw = HALF_PI)), ObjectArchetype.Wardrobe))
        assertFaces(Vec2(0f, 1f), facing(furniture(RoomObjectCategory.Bed, Fixtures.rect(0f, -0.95f, 1.6f, 2.05f, maxY = 0.55f)), ObjectArchetype.Bed))
    }

    @Test fun aChairFacesItsTable() {
        val chair = furniture(RoomObjectCategory.Chair, Fixtures.rect(0f, 0.75f, 0.45f, 0.5f, maxY = 0.9f))
        assertFaces(Vec2(0f, -1f), facing(chair, ObjectArchetype.Chair, Fixtures.table(0f, 0f, 1.4f, 0.8f)))
    }

    @Test fun anLShapedSofasCornerIsOnTheSideNearTheWall() {
        val sofa = furniture(RoomObjectCategory.Sofa, Fixtures.rect(-1.3f, -1.45f, 2.3f, 1f, maxY = 0.85f))
        val surfaces = roomWalls.map { DetectedSurface(kind = RoomSurfaceKind.Wall, confidence = ScanConfidence.High, footprint = it) }
        val arrangement = FurnitureOrientation.arrangements(listOf(sofa), surfaces, mapOf(sofa.id to ObjectArchetype.Sofa)).getValue(sofa.id)
        assertEquals(ObjectFacing.PositiveZ, arrangement.facing)
        assertEquals(-1f, arrangement.cornerSide, 0f)
    }

    @Test fun turningAModelSwapsItsWidthAndDepth() {
        val rect = Fixtures.rect(w = 0.4f, d = 1.2f, maxY = 1f)
        assertEquals(Vec3(0.4f, 1f, 1.2f), ObjectFacing.PositiveZ.canonicalSize(rect))
        assertEquals(Vec3(1.2f, 1f, 0.4f), ObjectFacing.PositiveX.canonicalSize(rect))
    }
}

class FloorPlanTest {
    private val size = Size(300f, 200f)

    @Test fun projectionRoundTripsPoints() {
        val projection = FloorPlanProjection(listOf(Fixtures.rect(1f, -2f, 4f, 3f, yaw = 0.3f)), 0.3f, size, 10f)
        for (point in listOf(Vec2(1f, -2f), Vec2(-0.5f, 0.7f), Vec2(2.2f, -3.1f))) assertEquals(0f, projection.planPoint(projection.point(point)).distanceTo(point), 0.001f)
    }

    @Test fun rotatedWallIsDrawnHorizontalOrVertical() {
        val wall = Fixtures.rect(0f, 0f, 4f, 0.12f, yaw = 0.42f)
        val (start, end) = FloorPlanProjection(listOf(wall), 0.42f, size, 10f).centerLine(wall)
        assertTrue("$start $end", abs(start.y - end.y) < 0.01f || abs(start.x - end.x) < 0.01f)
    }

    @Test fun contentFitsInsidePadding() {
        val rect = Fixtures.rect(0f, 0f, 5f, 4f)
        val projection = FloorPlanProjection(listOf(rect), 0f, size, 12f)
        for (corner in rect.corners.map(projection::point)) assertTrue("$corner", corner.x in 11.9f..288.1f && corner.y in 11.9f..188.1f)
    }

    @Test fun convexHullDropsInteriorPoints() {
        val hull = ConvexHull.of(listOf(Offset(0f, 0f), Offset(10f, 0f), Offset(10f, 10f), Offset(0f, 10f), Offset(5f, 5f)))
        assertEquals(4, hull.size)
        assertFalse(Offset(5f, 5f) in hull)
    }
}

class ScanColorsTest {
    /** A sideways camera picture of one color, taken from [position] looking along [yaw]. */
    private fun picture(color: RGBColor, position: Vec3, yaw: Float, photo: Boolean = false): Keyframe {
        val upright = Mat4.translation(position) * Mat4.rotationY(yaw)
        // Held upright, the sensor's right points down, so its picture is turned by 90 degrees.
        val sensor = upright * Mat4.rotation(-PI.toFloat() / 2, Vec3(0f, 0f, 1f))
        val rgb = ByteArray(320 * 180 * 3) { index -> (listOf(color.r, color.g, color.b)[index % 3] * 255).toInt().toByte() }
        return Keyframe(sensor, upright, 900f, 900f, 640f, 360f, 1280, 720, 320, 180, rgb, if (photo) byteArrayOf(1) else null, 90)
    }

    private val walls = roomWalls.map { DetectedSurface(kind = RoomSurfaceKind.Wall, confidence = ScanConfidence.Medium, footprint = it) }
    private val floor = DetectedSurface(kind = RoomSurfaceKind.Floor, confidence = ScanConfidence.Medium, footprint = Fixtures.rect(0f, 0f, 5f, 4f, -0.01f, 0f))

    @Test fun colorsSurviveTheTripThroughLab() {
        for (color in listOf(RGBColor(0.2f, 0.5f, 0.7f), RGBColor(0.9f, 0.85f, 0.8f), RGBColor(0.05f, 0.04f, 0.03f), RGBColor(1f, 0f, 0f))) assertTrue(RGBColor.fromLab(color.lab).distanceTo(color) < 0.6f)
    }

    @Test fun projectionFollowsTheCamera() {
        val frame = picture(RGBColor(1f, 0f, 0f), Vec3(0f, 1.5f, 0f), 0f)
        val (center, depth) = frame.project(Vec3(0f, 1.5f, -2f))!!
        assertEquals(0f, center.distanceTo(Vec2(0.5f, 0.5f)), 0.001f)
        assertEquals(2f, depth, 0.001f)
        // The room's "up" is the sensor picture's left.
        assertTrue(frame.project(Vec3(0f, 1.8f, -2f))!!.first.x < 0.5f)
        assertNull(frame.project(Vec3(0f, 1.5f, 1f)))
    }

    /** The saved photo and its pose have to agree, or the 3D model wouldn't line up with the picture. */
    @Test fun theUprightPoseLinesUpWithThePhoto() {
        val frame = picture(RGBColor(1f, 0f, 0f), Vec3(0.4f, 1.3f, 1.1f), 0.5f)
        val pose = frame.pose(Vec2(1f, -2f))
        assertEquals(720f / 1280f, pose.aspectRatio, 0.001f)
        val half = tan(Math.toRadians(pose.verticalFovDegrees / 2.0)).toFloat()
        for (point in listOf(Vec3(0.4f, 1.3f, -1f), Vec3(0f, 0.8f, -0.5f), Vec3(-0.6f, 1.8f, -0.8f))) {
            val sensor = frame.project(point)!!.first
            // Turning the picture clockwise: its left becomes the top, its bottom the left.
            val photo = Vec2(1 - sensor.y, sensor.x)
            val local = pose.transform.rigidInverse().transformPoint(point - Vec3(1f, 0f, -2f))
            val drawn = Vec2((local.x / -local.z / (half * pose.aspectRatio) + 1) / 2, (1 - local.y / -local.z / half) / 2)
            assertEquals("$point: $photo $drawn", 0f, photo.distanceTo(drawn), 0.002f)
        }
    }

    @Test fun wallsFloorAndFurnitureTakeTheirColorFromThePictures() {
        val oak = RGBColor(0.69f, 0.53f, 0.38f)
        val blue = RGBColor(0.2f, 0.3f, 0.7f)
        val sofa = furniture(RoomObjectCategory.Sofa, Fixtures.rect(1.5f, 1.2f, 1.6f, 0.9f, maxY = 0.85f))
        // Toward -Z everything is oak, toward the sofa everything is blue.
        val pictures = listOf(-0.4f, 0f, 0.4f).map { picture(oak, Vec3(0f, 1.4f, 0.5f), it, photo = it == 0f) } + picture(blue, Vec3(1.5f, 1.4f, -0.8f), PI.toFloat())
        val result = ScanColors.analyze(listOf(sofa), walls + floor, pictures, Vec2.Zero)
        assertTrue(result.surfaces.getValue(walls[0].id).distanceTo(oak) < 4)
        val appearance = result.objects.getValue(sofa.id)
        assertTrue("$appearance", listOfNotNull(appearance.body, appearance.soft, appearance.front).let { colors -> colors.isNotEmpty() && colors.all { it.distanceTo(blue) < 4 } })
        assertNotNull(result.cover)
    }

    @Test fun aRoomWithNoPicturesStillWorks() {
        val result = ScanColors.analyze(emptyList(), walls, emptyList(), Vec2.Zero)
        assertTrue(result.surfaces.isEmpty() && result.objects.isEmpty() && result.cover == null)
    }
}
