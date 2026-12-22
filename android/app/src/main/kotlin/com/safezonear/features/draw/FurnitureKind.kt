package com.safezonear.features.draw

import com.safezonear.R
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Chair
import androidx.compose.material.icons.rounded.ChairAlt
import androidx.compose.material.icons.rounded.Checkroom
import androidx.compose.material.icons.rounded.Coffee
import androidx.compose.material.icons.rounded.Desk
import androidx.compose.material.icons.rounded.DoorSliding
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.KingBed
import androidx.compose.material.icons.rounded.Kitchen
import androidx.compose.material.icons.rounded.Lightbulb
import androidx.compose.material.icons.rounded.LocalLaundryService
import androidx.compose.material.icons.rounded.MeetingRoom
import androidx.compose.material.icons.rounded.Monitor
import androidx.compose.material.icons.rounded.Piano
import androidx.compose.material.icons.rounded.SingleBed
import androidx.compose.material.icons.rounded.TableBar
import androidx.compose.material.icons.rounded.Tv
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material.icons.rounded.Window
import androidx.compose.ui.graphics.vector.ImageVector
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.ObjectAppearance
import com.safezonear.model.ObjectShapeHints
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.ScanConfidence
import com.safezonear.tr
import com.safezonear.ui.Symbols
import kotlin.math.max
import kotlin.math.min

/** Furniture that can be put on a drawn plan or marked while scanning, with typical sizes in meters. */
enum class FurnitureKind(val placement: Placement, val category: RoomObjectCategory, val width: Float, val depth: Float, val height: Float) {
    Bed(Placement.AgainstWall, RoomObjectCategory.Bed, 1.6f, 2.0f, 0.55f),
    SingleBed(Placement.AgainstWall, RoomObjectCategory.Bed, 0.9f, 2.0f, 0.5f),
    Wardrobe(Placement.AgainstWall, RoomObjectCategory.Storage, 1.2f, 0.6f, 2.0f),
    Bookcase(Placement.AgainstWall, RoomObjectCategory.Storage, 0.8f, 0.3f, 1.9f),
    Dresser(Placement.AgainstWall, RoomObjectCategory.Storage, 0.9f, 0.45f, 0.85f),
    Nightstand(Placement.AgainstWall, RoomObjectCategory.Storage, 0.45f, 0.4f, 0.55f),
    Desk(Placement.AgainstWall, RoomObjectCategory.Table, 1.2f, 0.6f, 0.75f),
    DiningTable(Placement.Floor, RoomObjectCategory.Table, 1.4f, 0.85f, 0.75f),
    CoffeeTable(Placement.Floor, RoomObjectCategory.Table, 1.0f, 0.55f, 0.42f),
    Sofa(Placement.AgainstWall, RoomObjectCategory.Sofa, 2.0f, 0.9f, 0.85f),
    Armchair(Placement.Floor, RoomObjectCategory.Sofa, 0.85f, 0.85f, 0.85f),
    Chair(Placement.Floor, RoomObjectCategory.Chair, 0.45f, 0.5f, 0.9f),
    TvOnStand(Placement.AgainstWall, RoomObjectCategory.Storage, 1.4f, 0.4f, 0.5f),
    WallTv(Placement.Wall, RoomObjectCategory.Television, 1.1f, 0.08f, 0.65f),
    Refrigerator(Placement.AgainstWall, RoomObjectCategory.Refrigerator, 0.7f, 0.7f, 1.85f),
    Washer(Placement.AgainstWall, RoomObjectCategory.WasherDryer, 0.6f, 0.6f, 0.85f),
    Piano(Placement.AgainstWall, RoomObjectCategory.Piano, 1.5f, 0.6f, 1.25f),
    Mirror(Placement.Wall, RoomObjectCategory.Mirror, 0.6f, 0.04f, 0.9f),
    WallDecor(Placement.Wall, RoomObjectCategory.WallMounted, 0.8f, 0.05f, 0.6f),
    FloorLamp(Placement.Floor, RoomObjectCategory.Lamp, 0.35f, 0.35f, 1.6f),
    CeilingLight(Placement.Ceiling, RoomObjectCategory.CeilingFixture, 0.6f, 0.6f, 0.4f);

    enum class Placement {
        AgainstWall, Floor, Wall, Ceiling;

        val isOnFloor: Boolean get() = this == AgainstWall || this == Floor
    }

    val shapeHints: ObjectShapeHints?
        get() = when (this) {
            Wardrobe, Dresser, Nightstand, TvOnStand -> ObjectShapeHints(storageKind = ObjectShapeHints.StorageKind.Cabinet)
            Bookcase -> ObjectShapeHints(storageKind = ObjectShapeHints.StorageKind.Shelf)
            Desk -> ObjectShapeHints(tableShape = ObjectShapeHints.TableShape.Rectangular, tableKind = ObjectShapeHints.TableKind.Desk)
            DiningTable -> ObjectShapeHints(tableShape = ObjectShapeHints.TableShape.Rectangular, tableKind = ObjectShapeHints.TableKind.Dining)
            CoffeeTable -> ObjectShapeHints(tableKind = ObjectShapeHints.TableKind.Coffee)
            Sofa -> ObjectShapeHints(sofaKind = ObjectShapeHints.SofaKind.Rectangular)
            Armchair -> ObjectShapeHints(sofaKind = ObjectShapeHints.SofaKind.SingleSeat)
            Chair -> ObjectShapeHints(chairKind = ObjectShapeHints.ChairKind.Dining, chairHasBack = true)
            else -> null
        }

    /** How far above the floor its lower edge sits. */
    fun elevation(ceiling: Float, height: Float): Float = when (this) {
        WallTv -> 1.0f
        Mirror -> 0.9f
        WallDecor -> 1.3f
        CeilingLight -> max(ceiling - height - 0.05f, 0f)
        else -> 0f
    }

    val hasAdjustableDepth: Boolean get() = placement != Placement.Wall

    /** Tall floor-standing pieces are the main tipping hazards. */
    val isTall: Boolean get() = height >= 1.2f && placement.isOnFloor

    /** The rooms's objects this piece stands for: a TV on a stand is two, the TV standing on the stand. */
    fun objects(id: String, footprint: OrientedRect2D, confidence: ScanConfidence = ScanConfidence.Medium, appearance: ObjectAppearance? = null): List<DetectedRoomObject> {
        val main = DetectedRoomObject(id = id, category = category, confidence = confidence, footprint = footprint, shapeHints = shapeHints, appearance = appearance)
        if (this != TvOnStand) return listOf(main)
        val stand = footprint.halfWidth * 2
        val screen = min(max(stand * 0.8f, 0.6f), stand)
        return listOf(
            main,
            DetectedRoomObject(
                category = RoomObjectCategory.Television, confidence = confidence,
                footprint = footprint.copy(halfWidth = screen / 2, halfDepth = min(0.1f, footprint.halfDepth), minY = footprint.maxY, maxY = footprint.maxY + screen * 0.58f),
            ),
        )
    }

    val displayName: String
        get() = when (this) {
            Bed -> tr(R.string.double_bed)
            SingleBed -> tr(R.string.single_bed)
            Wardrobe -> tr(R.string.wardrobe)
            Bookcase -> tr(R.string.bookcase)
            Dresser -> tr(R.string.dresser)
            Nightstand -> tr(R.string.nightstand)
            Desk -> tr(R.string.desk)
            DiningTable -> tr(R.string.dining_table_2)
            CoffeeTable -> tr(R.string.coffee_table_2)
            Sofa -> tr(R.string.sofa)
            Armchair -> tr(R.string.armchair)
            Chair -> tr(R.string.chair)
            TvOnStand -> tr(R.string.tv_on_a_stand_2)
            WallTv -> tr(R.string.wall_mounted_tv_2)
            Refrigerator -> tr(R.string.refrigerator)
            Washer -> tr(R.string.washer_dryer)
            Piano -> tr(R.string.piano)
            Mirror -> tr(R.string.mirror)
            WallDecor -> tr(R.string.picture_or_wall_shelf)
            FloorLamp -> tr(R.string.floor_lamp)
            CeilingLight -> tr(R.string.ceiling_light_or_fan)
        }

    val icon: ImageVector
        get() = when (this) {
            Bed -> Icons.Rounded.KingBed
            SingleBed -> Icons.Rounded.SingleBed
            Wardrobe -> Icons.Rounded.Checkroom
            Bookcase -> Symbols.books
            Dresser -> Icons.Rounded.Inventory2
            Nightstand -> Icons.Rounded.TableBar
            Desk -> Icons.Rounded.Desk
            DiningTable -> Symbols.table
            CoffeeTable -> Icons.Rounded.Coffee
            Sofa -> Icons.Rounded.Weekend
            Armchair -> Icons.Rounded.Chair
            Chair -> Icons.Rounded.ChairAlt
            TvOnStand -> Icons.Rounded.Tv
            WallTv -> Icons.Rounded.Monitor
            Refrigerator -> Icons.Rounded.Kitchen
            Washer -> Icons.Rounded.LocalLaundryService
            Piano -> Icons.Rounded.Piano
            Mirror -> Symbols.mirror
            WallDecor -> Symbols.picture
            FloorLamp -> Icons.Rounded.Lightbulb
            CeilingLight -> Symbols.ceiling
        }
}

/** Windows and doors, with the heights they usually have. */
enum class OpeningKind(val defaultWidth: Float, val bottom: Float, val top: Float) {
    Window(1.2f, 0.9f, 2.1f),
    /** A balcony or patio door: glass, so a hazard like a window. */
    GlassDoor(0.9f, 0f, 2.2f),
    Door(0.9f, 0f, 2.1f);

    val isGlass: Boolean get() = this != Door
    val surface: RoomSurfaceKind get() = if (isGlass) RoomSurfaceKind.Window else RoomSurfaceKind.Door

    val displayName: String
        get() = when (this) {
            Window -> tr(R.string.window)
            GlassDoor -> tr(R.string.glass_door)
            Door -> tr(R.string.door)
        }

    val detail: String
        get() = when (this) {
            Window -> tr(R.string.any_window_of_any_size)
            GlassDoor -> tr(R.string.a_balcony_or_patio_door_with_glass)
            Door -> tr(R.string.a_solid_door)
        }

    val icon: ImageVector
        get() = when (this) {
            Window -> Icons.Rounded.Window
            GlassDoor -> Icons.Rounded.DoorSliding
            Door -> Icons.Rounded.MeetingRoom
        }
}
