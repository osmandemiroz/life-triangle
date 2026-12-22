package com.safezonear.model

import com.safezonear.R
import com.safezonear.tr
import java.util.UUID
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** A new random identifier. */
fun newId(): String = UUID.randomUUID().toString()

/** What a piece of furniture or fixture is. */
@Serializable
enum class RoomObjectCategory {
    @SerialName("storage") Storage,
    @SerialName("refrigerator") Refrigerator,
    @SerialName("stove") Stove,
    @SerialName("bed") Bed,
    @SerialName("sink") Sink,
    @SerialName("washerDryer") WasherDryer,
    @SerialName("toilet") Toilet,
    @SerialName("bathtub") Bathtub,
    @SerialName("oven") Oven,
    @SerialName("dishwasher") Dishwasher,
    @SerialName("table") Table,
    @SerialName("sofa") Sofa,
    @SerialName("chair") Chair,
    @SerialName("fireplace") Fireplace,
    @SerialName("television") Television,
    @SerialName("stairs") Stairs,

    /** A floor or table lamp. */
    @SerialName("lamp") Lamp,

    /** A pendant light, chandelier, or ceiling fan. */
    @SerialName("ceilingFixture") CeilingFixture,
    @SerialName("mirror") Mirror,

    /** A framed picture, wall clock, board, or wall-mounted air conditioner. */
    @SerialName("wallMounted") WallMounted,
    @SerialName("piano") Piano,
    @SerialName("other") Other;

    val displayName: String
        get() = when (this) {
            Storage -> tr(R.string.storage_furniture)
            Refrigerator -> tr(R.string.refrigerator)
            Stove -> tr(R.string.stove)
            Bed -> tr(R.string.bed)
            Sink -> tr(R.string.sink)
            WasherDryer -> tr(R.string.washer_dryer)
            Toilet -> tr(R.string.toilet)
            Bathtub -> tr(R.string.bathtub)
            Oven -> tr(R.string.oven)
            Dishwasher -> tr(R.string.dishwasher)
            Table -> tr(R.string.table)
            Sofa -> tr(R.string.sofa)
            Chair -> tr(R.string.chair)
            Fireplace -> tr(R.string.fireplace)
            Television -> tr(R.string.television)
            Stairs -> tr(R.string.stairs)
            Lamp -> tr(R.string.lamp)
            CeilingFixture -> tr(R.string.ceiling_light_or_fan)
            Mirror -> tr(R.string.mirror)
            WallMounted -> tr(R.string.wall_mounted_item)
            Piano -> tr(R.string.piano)
            Other -> tr(R.string.t_object)
        }

    /** Fixed to a wall or ceiling rather than standing on the floor or furniture. */
    val isWallOrCeilingMounted: Boolean get() = this == CeilingFixture || this == Mirror || this == WallMounted

    /** Objects the safety engine will ever consider as cover. */
    val isPotentialCoverSurface: Boolean get() = this == Table

    /** Objects treated as tall and tip-prone by default, until anchoring is confirmed. */
    val isPotentialTippingHazard: Boolean
        get() = this == Storage || this == Refrigerator || this == WasherDryer || this == Piano
}

@Serializable
enum class RoomSurfaceKind {
    @SerialName("wall") Wall,
    @SerialName("floor") Floor,
    @SerialName("window") Window,
    @SerialName("door") Door,
    @SerialName("openDoor") OpenDoor,
    @SerialName("opening") Opening,
    @SerialName("other") Other;

    val isDoor: Boolean get() = this == Door || this == OpenDoor

    val displayName: String
        get() = when (this) {
            Wall -> tr(R.string.wall)
            Floor -> tr(R.string.floor)
            Window -> tr(R.string.window)
            Door, OpenDoor -> tr(R.string.door)
            Opening -> tr(R.string.opening)
            Other -> tr(R.string.surface)
        }
}

/** How sure the scan is of something. Ordered low to high. */
@Serializable
enum class ScanConfidence {
    @SerialName("low") Low,
    @SerialName("medium") Medium,
    @SerialName("high") High;

    val displayName: String
        get() = when (this) {
            Low -> tr(R.string.low)
            Medium -> tr(R.string.medium)
            High -> tr(R.string.high)
        }
}

/** One object in a room: what the safety engine and the simulator consume, and what is saved. */
@Serializable
data class DetectedRoomObject(
    val id: String = newId(),
    val category: RoomObjectCategory,
    val confidence: ScanConfidence,
    val footprint: OrientedRect2D,
    val note: String = "",
    /** Shape details (round table, swivel chair…) for the 3D model and the simulator's guess. */
    val shapeHints: ObjectShapeHints? = null,
    /** Colors measured from the camera, for the 3D model only. */
    val appearance: ObjectAppearance? = null,
    val userCorrectedCategory: Boolean = false,
)

/** One wall, window, door, opening, or floor. */
@Serializable
data class DetectedSurface(
    val id: String = newId(),
    val kind: RoomSurfaceKind,
    val confidence: ScanConfidence,
    val footprint: OrientedRect2D,
    val interiorState: InteriorWallState = InteriorWallState.Unknown,
    /** The paint, door, or floor color measured from the camera, for the 3D model only. */
    val color: RGBColor? = null,
)
