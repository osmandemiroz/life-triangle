package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.ObjectAppearance
import com.safezonear.model.ObjectShapeHints
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RGBColor
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.tr

/** Ready-made rooms, so anyone can try the earthquake simulator before adding their own. */
enum class DemoRoom {
    Bedroom, LivingRoom;

    val title: String get() = if (this == Bedroom) tr(R.string.demo_bedroom) else tr(R.string.demo_living_room)

    val subtitle: String
        get() = if (this == Bedroom) tr(R.string.a_tall_bookcase_beside_the_bed_a_tv_on_a_chest_o) else tr(R.string.mostly_low_wide_furniture_and_one_tv)

    val input: QuakeRoomInput get() = if (this == Bedroom) bedroom() else livingRoom()

    companion object {
        /** 3.6 m × 3.4 m, on the third floor of a six-storey concrete building. */
        private fun bedroom() = QuakeRoomInput(
            name = Bedroom.title,
            surfaces = box(3.6f, 3.4f, wall = 0xE9E4DA, floor = 0xB89874) + listOf(
                surface(20, RoomSurfaceKind.Window, rect(0.3f, -1.7f, 1.2f, 0.12f, 0.9f, 2.1f)),
                surface(21, RoomSurfaceKind.Door, rect(0.9f, 1.7f, 0.9f, 0.12f, 0f, 2.1f), 0xF3F1EC),
            ),
            objects = listOf(
                item(1, RoomObjectCategory.Bed, rect(0.3f, -0.65f, 1.6f, 2.05f, 0f, 0.55f), ObjectAppearance(body = hex(0x9C7A5B), top = hex(0x8FA394), soft = hex(0xF2EFE9))),
                item(
                    2, RoomObjectCategory.Storage, rect(-1.64f, -0.6f, 0.3f, 0.8f, 0f, 1.95f),
                    ObjectAppearance(body = hex(0xF2F0EB), palette = listOf(0x2E4A62, 0xB5523B, 0xD9B26F, 0x51684F, 0x2B2B2B).map(::hex)),
                    ObjectShapeHints(storageKind = ObjectShapeHints.StorageKind.Shelf),
                ),
                item(3, RoomObjectCategory.Storage, rect(1.45f, -1.45f, 0.45f, 0.4f, 0f, 0.55f), ObjectAppearance(body = hex(0xB08A62))),
                item(4, RoomObjectCategory.Storage, rect(1.54f, 0.85f, 0.5f, 1.0f, 0f, 0.85f), ObjectAppearance(body = hex(0xF0EEE9), top = hex(0xB08A62), front = hex(0xF4F2EE))),
                item(5, RoomObjectCategory.Television, rect(1.6f, 0.85f, 0.22f, 1.0f, 0.85f, 1.45f)),
                item(6, RoomObjectCategory.Storage, rect(-0.9f, 1.39f, 1.0f, 0.6f, 0f, 2.0f), ObjectAppearance(body = hex(0xD9D4CB), front = hex(0xE3DED5))),
            ),
            building = BuildingProfile(3, 6, StructureType.ReinforcedConcrete, FloorFinish.Laminate, SoilClass.Stiff, RoomUse.Bedroom),
        )

        /** 5 m × 4 m, on the ground floor of a two-storey house. */
        private fun livingRoom() = QuakeRoomInput(
            name = LivingRoom.title,
            surfaces = box(5f, 4f, wall = 0xECE8E0, floor = 0xA9805A) + listOf(
                surface(40, RoomSurfaceKind.Window, rect(-1f, -2f, 1.6f, 0.12f, 0.8f, 2.2f)),
                surface(41, RoomSurfaceKind.OpenDoor, rect(2.5f, 1.2f, 0.9f, 0.12f, 0f, 2.1f, HALF_PI)),
            ),
            objects = listOf(
                item(
                    30, RoomObjectCategory.Sofa, rect(-0.8f, 1.45f, 2.2f, 0.95f, 0f, 0.85f),
                    ObjectAppearance(body = hex(0x5F6B73), accent = hex(0x3B2E25), soft = hex(0x6D7A83)), ObjectShapeHints(sofaKind = ObjectShapeHints.SofaKind.Rectangular),
                ),
                item(
                    31, RoomObjectCategory.Table, rect(-0.8f, 0.35f, 1.1f, 0.6f, 0f, 0.42f),
                    ObjectAppearance(top = hex(0x6B4A33), accent = hex(0x4E3524)), ObjectShapeHints(tableKind = ObjectShapeHints.TableKind.Coffee),
                ),
                item(32, RoomObjectCategory.Storage, rect(-0.8f, -1.75f, 1.8f, 0.45f, 0f, 0.5f), ObjectAppearance(body = hex(0xF1EFEA), top = hex(0xC49A6C), front = hex(0xF5F3EF))),
                item(33, RoomObjectCategory.Television, rect(-0.8f, -1.8f, 1.25f, 0.25f, 0.5f, 1.25f)),
                item(
                    34, RoomObjectCategory.Table, rect(1.5f, -0.6f, 1.4f, 0.85f, 0f, 0.75f), ObjectAppearance(top = hex(0xC8A27A), accent = hex(0x2B2B2B)),
                    ObjectShapeHints(tableShape = ObjectShapeHints.TableShape.Rectangular, tableKind = ObjectShapeHints.TableKind.Dining),
                ),
                item(
                    35, RoomObjectCategory.Chair, rect(1.5f, 0.15f, 0.45f, 0.5f, 0f, 0.9f), ObjectAppearance(body = hex(0xD8CDBE), top = hex(0xD8CDBE), accent = hex(0x2B2B2B)),
                    ObjectShapeHints(chairKind = ObjectShapeHints.ChairKind.Dining, chairHasArms = false, chairHasBack = true),
                ),
                item(36, RoomObjectCategory.Storage, rect(2.3f, -1.4f, 0.4f, 1.0f, 0f, 0.9f), ObjectAppearance(body = hex(0x7A8B7E), top = hex(0xC49A6C), front = hex(0x82948A))),
            ),
            building = BuildingProfile(0, 2, StructureType.Masonry, FloorFinish.Wood, SoilClass.Stiff, RoomUse.LivingRoom),
        )

        private const val HALF_PI = (Math.PI / 2).toFloat()

        private fun box(width: Float, depth: Float, wall: Int, floor: Int) = listOf(
            surface(90, RoomSurfaceKind.Floor, rect(0f, 0f, width, depth, -0.01f, 0f), floor),
            surface(91, RoomSurfaceKind.Wall, rect(0f, -depth / 2, width, 0.12f, 0f, 2.6f), wall),
            surface(92, RoomSurfaceKind.Wall, rect(0f, depth / 2, width, 0.12f, 0f, 2.6f), wall),
            surface(93, RoomSurfaceKind.Wall, rect(-width / 2, 0f, depth, 0.12f, 0f, 2.6f, HALF_PI), wall),
            surface(94, RoomSurfaceKind.Wall, rect(width / 2, 0f, depth, 0.12f, 0f, 2.6f, HALF_PI), wall),
        )

        private fun surface(number: Int, kind: RoomSurfaceKind, footprint: OrientedRect2D, color: Int? = null) =
            DetectedSurface(id(number), kind, ScanConfidence.High, footprint, color = color?.let(::hex))

        private fun item(number: Int, category: RoomObjectCategory, footprint: OrientedRect2D, appearance: ObjectAppearance? = null, hints: ObjectShapeHints? = null) =
            DetectedRoomObject(id(number), category, ScanConfidence.High, footprint, shapeHints = hints, appearance = appearance)

        private fun rect(x: Float, z: Float, w: Float, d: Float, minY: Float, maxY: Float, yaw: Float = 0f) = OrientedRect2D(x, z, w / 2, d / 2, yaw, minY, maxY)
        private fun hex(value: Int) = RGBColor.hex(value)

        /** Stable identifiers, so a demo room gives the same result every time it's opened. */
        fun id(number: Int): String = "DE300000-0000-0000-0000-%012d".format(java.util.Locale.ROOT, number)
    }
}
