package com.safezonear

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.InteriorWallState
import com.safezonear.model.ObjectShapeHints
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.FloorFinish
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.simulation.RoomUse
import com.safezonear.simulation.SoilClass
import com.safezonear.simulation.StructureType

const val HALF_PI = (Math.PI / 2).toFloat()

object Fixtures {
    fun rect(x: Float = 0f, z: Float = 0f, w: Float = 1f, d: Float = 1f, minY: Float = 0f, maxY: Float = 0.75f, yaw: Float = 0f) =
        OrientedRect2D(x, z, w / 2, d / 2, yaw, minY, maxY)

    fun table(x: Float = 0f, z: Float = 0f, w: Float = 1.2f, d: Float = 0.8f, confidence: ScanConfidence = ScanConfidence.High) =
        DetectedRoomObject(category = RoomObjectCategory.Table, confidence = confidence, footprint = rect(x, z, w, d))

    fun window(x: Float, z: Float, w: Float = 1.2f, yaw: Float = 0f) =
        DetectedSurface(kind = RoomSurfaceKind.Window, confidence = ScanConfidence.High, footprint = rect(x, z, w, 0.1f, 0.9f, 2.1f, yaw))

    fun cabinet(x: Float, z: Float, w: Float = 0.9f, d: Float = 0.5f, height: Float = 1.9f) =
        DetectedRoomObject(category = RoomObjectCategory.Storage, confidence = ScanConfidence.High, footprint = rect(x, z, w, d, 0f, height))

    fun television(x: Float, z: Float) =
        DetectedRoomObject(category = RoomObjectCategory.Television, confidence = ScanConfidence.High, footprint = rect(x, z, 1.1f, 0.1f, 1f, 1.6f))

    fun stairs(x: Float, z: Float) =
        DetectedRoomObject(category = RoomObjectCategory.Stairs, confidence = ScanConfidence.High, footprint = rect(x, z, 1f, 3f, 0f, 2.5f))

    fun interiorWall(x: Float, z: Float, length: Float = 4f, yaw: Float = 0f) = DetectedSurface(
        kind = RoomSurfaceKind.Wall, confidence = ScanConfidence.High,
        footprint = rect(x, z, length, 0.12f, 0f, 2.4f, yaw), interiorState = InteriorWallState.ConfirmedInterior,
    )

    private fun id(number: Int) = "C0E7AC70-0000-0000-0000-%012d".format(number)

    private fun box(first: Int, half: Float) = listOf(
        surface(first, RoomSurfaceKind.Floor, rect(0f, 0f, half * 2, half * 2, -0.01f, 0f)),
        surface(first + 1, RoomSurfaceKind.Wall, rect(0f, -half, half * 2, 0.12f, 0f, 2.6f)),
        surface(first + 2, RoomSurfaceKind.Wall, rect(0f, half, half * 2, 0.12f, 0f, 2.6f)),
        surface(first + 3, RoomSurfaceKind.Wall, rect(-half, 0f, half * 2, 0.12f, 0f, 2.6f, HALF_PI)),
        surface(first + 4, RoomSurfaceKind.Wall, rect(half, 0f, half * 2, 0.12f, 0f, 2.6f, HALF_PI)),
    )

    private fun surface(number: Int, kind: RoomSurfaceKind, footprint: OrientedRect2D) = DetectedSurface(id(number), kind, ScanConfidence.High, footprint)
    private fun item(number: Int, category: RoomObjectCategory, footprint: OrientedRect2D, hints: ObjectShapeHints? = null) =
        DetectedRoomObject(id(number), category, ScanConfidence.High, footprint, shapeHints = hints)

    /** A small room on a high floor with everything pushed up against the walls. */
    val crowdedRoom = QuakeRoomInput(
        name = "Crowded room",
        surfaces = box(90, 1.5f),
        objects = listOf(
            // 22 cm from the north wall, tipping toward it.
            item(1, RoomObjectCategory.Storage, rect(-0.2f, -1.5f + 0.22f + 0.15f, 0.9f, 0.3f, 0f, 2f), ObjectShapeHints(storageKind = ObjectShapeHints.StorageKind.Shelf)),
            // Turned 25° in the north-west corner, 7 cm from the west wall at its nearest corner.
            item(2, RoomObjectCategory.Storage, rect(-1.12f, -0.75f, 0.3f, 0.8f, 0f, 1.9f, 0.44f), ObjectShapeHints(storageKind = ObjectShapeHints.StorageKind.Shelf)),
            // Flush to the east wall, with a TV on it 9 cm from the wall.
            item(3, RoomObjectCategory.Storage, rect(1.5f - 0.01f - 0.25f, 0.6f, 0.5f, 1f, 0f, 0.85f)),
            item(4, RoomObjectCategory.Television, rect(1.5f - 0.09f - 0.11f, 0.6f, 0.22f, 1f, 0.85f, 1.45f)),
            // On castors, 4 cm from the south wall.
            item(5, RoomObjectCategory.Chair, rect(-0.45f, 1.5f - 0.04f - 0.3f, 0.6f, 0.6f, 0f, 1.1f), ObjectShapeHints(chairKind = ObjectShapeHints.ChairKind.Swivel)),
            // Rubber feet, 3 cm from the south wall and 5 cm from the west.
            item(6, RoomObjectCategory.WasherDryer, rect(-1.5f + 0.05f + 0.3f, 1.5f - 0.03f - 0.3f, 0.6f, 0.6f, 0f, 0.85f)),
            // Hung on the west wall partly above the washer, and a cabinet on the north wall.
            item(7, RoomObjectCategory.Television, rect(-1.5f + 0.035f, 0.55f, 0.06f, 1.1f, 1f, 1.65f)),
            item(8, RoomObjectCategory.Storage, rect(0.75f, -1.5f + 0.18f, 0.8f, 0.35f, 1.5f, 2.2f)),
            // A tall wardrobe 45 cm off the south wall, tipping toward it.
            item(9, RoomObjectCategory.Storage, rect(0.45f, 1.5f - 0.45f - 0.3f, 1f, 0.6f, 0f, 2.1f)),
        ),
        building = BuildingProfile(9, 10, StructureType.ReinforcedConcrete, FloorFinish.Laminate, SoilClass.Soft, RoomUse.Bedroom),
    )

    /** Three office chairs on castors 10 cm apart in a row, with a sofa just behind them. */
    val slidingRoom = QuakeRoomInput(
        name = "Sliding room",
        surfaces = box(190, 1.8f),
        objects = listOf(-0.7f, 0f, 0.7f).mapIndexed { index, x ->
            item(101 + index, RoomObjectCategory.Chair, rect(x, 0f, 0.6f, 0.6f, 0f, 1.1f), ObjectShapeHints(chairKind = ObjectShapeHints.ChairKind.Swivel))
        } + item(110, RoomObjectCategory.Sofa, rect(0f, 0.9f, 2f, 0.9f, 0f, 0.85f), ObjectShapeHints(sofaKind = ObjectShapeHints.SofaKind.Rectangular)),
        building = BuildingProfile(9, 10, StructureType.ReinforcedConcrete, FloorFinish.Laminate, SoilClass.Soft, RoomUse.Office),
    )
}
