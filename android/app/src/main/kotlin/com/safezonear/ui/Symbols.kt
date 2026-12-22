package com.safezonear.ui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.ArrowOutward
import androidx.compose.material.icons.rounded.Bathroom
import androidx.compose.material.icons.rounded.Bathtub
import androidx.compose.material.icons.rounded.Bed
import androidx.compose.material.icons.rounded.BlurCircular
import androidx.compose.material.icons.rounded.ChairAlt
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Checkroom
import androidx.compose.material.icons.rounded.ChildCare
import androidx.compose.material.icons.rounded.Computer
import androidx.compose.material.icons.rounded.Cottage
import androidx.compose.material.icons.rounded.Crib
import androidx.compose.material.icons.rounded.CropFree
import androidx.compose.material.icons.rounded.CropPortrait
import androidx.compose.material.icons.rounded.Desk
import androidx.compose.material.icons.rounded.Domain
import androidx.compose.material.icons.rounded.DoorSliding
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.FilterFrames
import androidx.compose.material.icons.rounded.Fireplace
import androidx.compose.material.icons.rounded.FlashlightOn
import androidx.compose.material.icons.rounded.GppGood
import androidx.compose.material.icons.rounded.GppMaybe
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.rounded.HighlightAlt
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.Kitchen
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.Light
import androidx.compose.material.icons.rounded.Lightbulb
import androidx.compose.material.icons.rounded.LocalFireDepartment
import androidx.compose.material.icons.rounded.LocalLaundryService
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.MedicalServices
import androidx.compose.material.icons.rounded.MeetingRoom
import androidx.compose.material.icons.rounded.Piano
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.QuestionMark
import androidx.compose.material.icons.rounded.Report
import androidx.compose.material.icons.rounded.SportsHandball
import androidx.compose.material.icons.rounded.Stairs
import androidx.compose.material.icons.rounded.TableRestaurant
import androidx.compose.material.icons.rounded.Tv
import androidx.compose.material.icons.rounded.VerticalAlignBottom
import androidx.compose.material.icons.rounded.ViewInAr
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material.icons.rounded.Wash
import androidx.compose.material.icons.rounded.WaterDrop
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material.icons.rounded.Window
import androidx.compose.material.icons.rounded.WineBar
import androidx.compose.ui.graphics.vector.ImageVector
import com.safezonear.data.PreparednessTask
import com.safezonear.model.HazardKind
import com.safezonear.model.ManualHazardKind
import com.safezonear.model.ProtectionZoneType
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.SafetyTier
import com.safezonear.simulation.FixKind
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.ObjectArchetype
import com.safezonear.simulation.RoomUse
import com.safezonear.simulation.StructureType

/** Which icon stands for what, in one place so the same thing always looks the same. */
object Symbols {
    /** "Opens something": points up and out, and mirrors in right-to-left languages. */
    val openArrow: ImageVector = Icons.Rounded.ArrowOutward.let { icon ->
        ImageVector.Builder(icon.name, icon.defaultWidth, icon.defaultHeight, icon.viewportWidth, icon.viewportHeight, icon.tintColor, icon.tintBlendMode, autoMirror = true)
            .apply { icon.root.forEach { node -> if (node is androidx.compose.ui.graphics.vector.VectorPath) addPath(node.pathData, node.pathFillType, node.name, node.fill, node.fillAlpha, node.stroke, node.strokeAlpha, node.strokeLineWidth, node.strokeLineCap, node.strokeLineJoin, node.strokeLineMiter) } }
            .build()
    }

    val books = Icons.AutoMirrored.Rounded.MenuBook
    val cabinet = Icons.Rounded.DoorSliding
    val table = Icons.Rounded.TableRestaurant
    val glass = Icons.Rounded.WineBar
    val ceiling = Icons.Rounded.Light
    val mirror = Icons.Rounded.CropPortrait
    val picture = Icons.Rounded.FilterFrames
    val box = Icons.Rounded.ViewInAr
    val earthquake = Icons.Rounded.GraphicEq

    fun of(category: RoomObjectCategory): ImageVector = when (category) {
        RoomObjectCategory.Storage -> Icons.Rounded.Inventory2
        RoomObjectCategory.Refrigerator -> Icons.Rounded.Kitchen
        RoomObjectCategory.Stove, RoomObjectCategory.Oven -> Icons.Rounded.LocalFireDepartment
        RoomObjectCategory.Bed -> Icons.Rounded.Bed
        RoomObjectCategory.Sink -> Icons.Rounded.Wash
        RoomObjectCategory.WasherDryer, RoomObjectCategory.Dishwasher -> Icons.Rounded.LocalLaundryService
        RoomObjectCategory.Toilet -> Icons.Rounded.Bathroom
        RoomObjectCategory.Bathtub -> Icons.Rounded.Bathtub
        RoomObjectCategory.Table -> table
        RoomObjectCategory.Sofa -> Icons.Rounded.Weekend
        RoomObjectCategory.Chair -> Icons.Rounded.ChairAlt
        RoomObjectCategory.Fireplace -> Icons.Rounded.Fireplace
        RoomObjectCategory.Television -> Icons.Rounded.Tv
        RoomObjectCategory.Stairs -> Icons.Rounded.Stairs
        RoomObjectCategory.Lamp -> Icons.Rounded.Lightbulb
        RoomObjectCategory.CeilingFixture -> ceiling
        RoomObjectCategory.Mirror -> mirror
        RoomObjectCategory.WallMounted -> picture
        RoomObjectCategory.Piano -> Icons.Rounded.Piano
        RoomObjectCategory.Other -> box
    }

    fun of(kind: HazardKind): ImageVector = when (kind) {
        HazardKind.Window -> Icons.Rounded.Window
        HazardKind.TallFurnitureTipping -> cabinet
        HazardKind.StorageShelving -> books
        HazardKind.Television -> Icons.Rounded.Tv
        HazardKind.StoveOvenFireplace -> Icons.Rounded.LocalFireDepartment
        HazardKind.Stairs -> Icons.Rounded.Stairs
        HazardKind.ManualGlass -> glass
        HazardKind.ManualMirror -> mirror
        HazardKind.ManualHangingObject -> ceiling
        HazardKind.ManualHeavyDecor -> picture
        HazardKind.ManualOther -> Icons.Rounded.Warning
    }

    fun of(kind: ManualHazardKind): ImageVector = when (kind) {
        ManualHazardKind.Mirror -> mirror
        ManualHazardKind.TallShelf -> books
        ManualHazardKind.HangingObject -> ceiling
        ManualHazardKind.GlassFurniture -> glass
        ManualHazardKind.HeavyWallDecoration -> picture
        ManualHazardKind.Other -> Icons.Rounded.Warning
    }

    fun of(type: ProtectionZoneType): ImageVector = when (type) {
        ProtectionZoneType.VerifiedSturdyTable, ProtectionZoneType.ProbableTableNeedsVerification -> table
        ProtectionZoneType.ManualProtectionPoint -> Icons.Rounded.Place
        ProtectionZoneType.LowHazardInteriorArea -> Icons.Rounded.CropFree
    }

    fun of(tier: SafetyTier): ImageVector = when (tier) {
        SafetyTier.Recommended -> Icons.Rounded.GppGood
        SafetyTier.Potential -> Icons.Rounded.GppMaybe
        SafetyTier.NeedsReview -> Icons.AutoMirrored.Rounded.Help
        SafetyTier.Avoid -> Icons.Rounded.Warning
    }

    fun of(band: HazardBand): ImageVector = when (band) {
        HazardBand.Low -> Icons.Rounded.CheckCircle
        HazardBand.Moderate -> Icons.Rounded.Error
        HazardBand.High -> Icons.Rounded.Warning
        HazardBand.Severe -> Icons.Rounded.Report
    }

    fun of(structure: StructureType): ImageVector = when (structure) {
        StructureType.ReinforcedConcrete -> Icons.Rounded.Apartment
        StructureType.Masonry -> Icons.Rounded.Layers
        StructureType.WoodFrame -> Icons.Rounded.Cottage
        StructureType.SteelFrame -> Icons.Rounded.Domain
        else -> Icons.Rounded.QuestionMark
    }

    fun of(use: RoomUse): ImageVector = when (use) {
        RoomUse.Bedroom -> Icons.Rounded.Bed
        RoomUse.ChildRoom -> Icons.Rounded.ChildCare
        RoomUse.LivingRoom -> Icons.Rounded.Weekend
        RoomUse.Kitchen -> Icons.Rounded.Kitchen
        RoomUse.Office -> Icons.Rounded.Computer
        else -> Icons.Rounded.HighlightAlt
    }

    fun of(fix: FixKind): ImageVector = when (fix) {
        FixKind.HeavyItemsLow -> Icons.Rounded.VerticalAlignBottom
        FixKind.CabinetLatches, FixKind.LockCastors -> Icons.Rounded.Lock
        FixKind.GlassFilm -> Icons.Rounded.Layers
        FixKind.TvStraps -> Icons.Rounded.Tv
        FixKind.QuakePutty -> Icons.Rounded.BlurCircular
        FixKind.NonSlipPads -> Icons.Rounded.GridView
        FixKind.MoveAwayFromBed -> Icons.Rounded.Bed
        FixKind.ClearTheExit -> Icons.Rounded.MeetingRoom
        else -> Icons.Rounded.Handyman
    }

    fun of(archetype: ObjectArchetype): ImageVector = when (archetype) {
        ObjectArchetype.Bookcase, ObjectArchetype.LightShelf -> books
        ObjectArchetype.DisplayCabinet, ObjectArchetype.TvStand, ObjectArchetype.Cabinet, ObjectArchetype.WallCabinet -> cabinet
        ObjectArchetype.Wardrobe -> Icons.Rounded.Checkroom
        ObjectArchetype.Dresser, ObjectArchetype.Nightstand -> Icons.Rounded.Inventory2
        ObjectArchetype.Refrigerator -> Icons.Rounded.Kitchen
        ObjectArchetype.Range -> Icons.Rounded.LocalFireDepartment
        ObjectArchetype.Washer -> Icons.Rounded.LocalLaundryService
        ObjectArchetype.WaterHeater -> Icons.Rounded.WaterDrop
        ObjectArchetype.Piano -> Icons.Rounded.Piano
        ObjectArchetype.Television, ObjectArchetype.WallTelevision -> Icons.Rounded.Tv
        ObjectArchetype.DiningTable, ObjectArchetype.CoffeeTable -> table
        ObjectArchetype.Desk -> Icons.Rounded.Desk
        ObjectArchetype.Chair, ObjectArchetype.OfficeChair -> Icons.Rounded.ChairAlt
        ObjectArchetype.Sofa -> Icons.Rounded.Weekend
        ObjectArchetype.Bed -> Icons.Rounded.Bed
        ObjectArchetype.Crib -> Icons.Rounded.Crib
        ObjectArchetype.BuiltIn -> Icons.Rounded.Lock
        ObjectArchetype.UnknownObject -> box
    }

    fun of(icon: PreparednessTask.Icon): ImageVector = when (icon) {
        PreparednessTask.Icon.Cabinet -> cabinet
        PreparednessTask.Icon.Books -> books
        PreparednessTask.Icon.Television -> Icons.Rounded.Tv
        PreparednessTask.Icon.HeavyLow -> Icons.Rounded.VerticalAlignBottom
        PreparednessTask.Icon.Bed -> Icons.Rounded.Bed
        PreparednessTask.Icon.Exit -> Icons.Rounded.MeetingRoom
        PreparednessTask.Icon.Table -> table
        PreparednessTask.Icon.Flashlight -> Icons.Rounded.FlashlightOn
        PreparednessTask.Icon.Kit -> Icons.Rounded.MedicalServices
        PreparednessTask.Icon.Family -> Icons.Rounded.Groups
        PreparednessTask.Icon.Tools -> Icons.Rounded.Handyman
        PreparednessTask.Icon.Drill -> Icons.Rounded.SportsHandball
    }
}
