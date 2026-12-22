package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.model.ObjectShapeHints
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.tr
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** What an object physically is, which sets its weight, balance, and footing. */
@Serializable
enum class ObjectArchetype {
    @SerialName("bookcase") Bookcase,
    @SerialName("lightShelf") LightShelf,
    @SerialName("displayCabinet") DisplayCabinet,
    @SerialName("wardrobe") Wardrobe,
    @SerialName("dresser") Dresser,
    @SerialName("nightstand") Nightstand,
    @SerialName("tvStand") TvStand,
    @SerialName("cabinet") Cabinet,
    @SerialName("wallCabinet") WallCabinet,
    @SerialName("refrigerator") Refrigerator,
    @SerialName("range") Range,
    @SerialName("washer") Washer,
    @SerialName("waterHeater") WaterHeater,
    @SerialName("piano") Piano,
    @SerialName("television") Television,
    @SerialName("wallTelevision") WallTelevision,
    @SerialName("diningTable") DiningTable,
    @SerialName("coffeeTable") CoffeeTable,
    @SerialName("desk") Desk,
    @SerialName("chair") Chair,
    @SerialName("officeChair") OfficeChair,
    @SerialName("sofa") Sofa,
    @SerialName("bed") Bed,
    @SerialName("crib") Crib,
    @SerialName("builtIn") BuiltIn,
    @SerialName("unknownObject") UnknownObject;

    val displayName: String
        get() = when (this) {
            Bookcase -> tr(R.string.bookcase)
            LightShelf -> tr(R.string.light_shelving)
            DisplayCabinet -> tr(R.string.glass_door_cabinet)
            Wardrobe -> tr(R.string.wardrobe)
            Dresser -> tr(R.string.chest_of_drawers)
            Nightstand -> tr(R.string.nightstand)
            TvStand -> tr(R.string.tv_unit_or_sideboard)
            Cabinet -> tr(R.string.cabinet)
            WallCabinet -> tr(R.string.wall_cabinet)
            Refrigerator -> tr(R.string.refrigerator)
            Range -> tr(R.string.stove)
            Washer -> tr(R.string.washing_machine)
            WaterHeater -> tr(R.string.water_heater)
            Piano -> tr(R.string.upright_piano)
            Television -> tr(R.string.tv_on_a_stand)
            WallTelevision -> tr(R.string.wall_mounted_tv)
            DiningTable -> tr(R.string.dining_table)
            CoffeeTable -> tr(R.string.coffee_table)
            Desk -> tr(R.string.desk)
            Chair -> tr(R.string.chair)
            OfficeChair -> tr(R.string.office_chair)
            Sofa -> tr(R.string.sofa)
            Bed -> tr(R.string.bed)
            Crib -> tr(R.string.crib)
            BuiltIn -> tr(R.string.built_in_fixture)
            UnknownObject -> tr(R.string.t_object)
        }

    val traits: ArchetypeTraits get() = ArchetypeTraits.of(this)

    /** Fixed in place (sinks, toilets, baths, dishwashers, fireplaces, stairs): never simulated. */
    val isBuiltIn: Boolean get() = this == BuiltIn

    companion object {
        /** Types offered when correcting what an object is. */
        fun choices(category: RoomObjectCategory): List<ObjectArchetype> = when (category) {
            RoomObjectCategory.Storage -> listOf(Bookcase, LightShelf, DisplayCabinet, Wardrobe, Dresser, Nightstand, TvStand, Cabinet, WallCabinet, WaterHeater, Piano)
            RoomObjectCategory.Refrigerator -> listOf(Refrigerator, Cabinet)
            RoomObjectCategory.Stove, RoomObjectCategory.Oven -> listOf(Range, BuiltIn)
            RoomObjectCategory.WasherDryer -> listOf(Washer, BuiltIn)
            RoomObjectCategory.Television -> listOf(Television, WallTelevision)
            RoomObjectCategory.Table -> listOf(DiningTable, CoffeeTable, Desk)
            RoomObjectCategory.Chair -> listOf(Chair, OfficeChair)
            RoomObjectCategory.Sofa -> listOf(Sofa)
            RoomObjectCategory.Bed -> listOf(Bed, Crib)
            RoomObjectCategory.Piano -> listOf(Piano)
            RoomObjectCategory.Lamp -> listOf(UnknownObject)
            RoomObjectCategory.Other -> listOf(UnknownObject, Bookcase, Cabinet, WaterHeater, Piano, Television)
            else -> listOf(BuiltIn)
        }
    }
}

/**
 * What an object stands on. Static friction coefficients per floor finish, rounded from engineering
 * tables for dry contact; kinetic friction is taken as 80 % of static.
 */
enum class Footing(private val carpet: Double, private val wood: Double, private val laminate: Double, private val tile: Double, private val concrete: Double) {
    Wood(0.60, 0.35, 0.30, 0.35, 0.45),
    Rubber(0.80, 0.80, 0.65, 0.70, 0.80),
    ApplianceFeet(0.55, 0.30, 0.30, 0.35, 0.45),
    Felt(0.50, 0.22, 0.22, 0.25, 0.30),
    Upholstery(0.70, 0.45, 0.40, 0.45, 0.55),
    Castors(0.05, 0.03, 0.03, 0.03, 0.03);

    fun staticFriction(finish: FloorFinish): Double = when (finish) {
        FloorFinish.Carpet -> carpet
        FloorFinish.Wood -> wood
        FloorFinish.Laminate -> laminate
        FloorFinish.Tile -> tile
        FloorFinish.Concrete -> concrete
    }
}

/** What else can go wrong when the object moves, and its share of the consequence score. */
enum class SecondaryHazard(val severity: Double) { None(0.0), Gas(1.0), Water(0.6), Electrical(0.5) }

/** A mass estimate with its plausible range, kg. */
data class MassEstimate(val kg: Double, val low: Double, val high: Double) {
    /** Lognormal spread that makes low…high roughly ±2σ. */
    val logSigma: Double get() = if (low > 0 && high > low) (ln(high) - ln(low)) / 4 else 0.1
}

class ArchetypeTraits private constructor(
    /** kg/m³ of bounding box, contents included, or kg per m² of screen for [isScreen]. */
    private val density: Double,
    private val low: Double,
    private val high: Double,
    private val minimumMass: Double,
    private val maximumMass: Double,
    /** Height of the centre of mass as a fraction of the object's height. */
    val comHeightFraction: Double,
    val footing: Footing,
    /** Laceration risk from glass or ceramics, 0–1. */
    val glassSeverity: Double = 0.0,
    val secondaryHazard: SecondaryHazard = SecondaryHazard.None,
    /** Can shed its contents: open shelves, cabinets with doors. */
    val holdsContents: Boolean = false,
    /** Half-depth assumed when the measured box is thinner than its stand, m. */
    val minimumBaseHalfDepth: Double = 0.0,
    private val isScreen: Boolean = false,
) {
    /** Estimated mass from the measured box. */
    fun mass(footprint: OrientedRect2D): MassEstimate {
        val width = footprint.halfWidth * 2.0
        val depth = footprint.halfDepth * 2.0
        val height = footprint.verticalExtent.toDouble()
        fun clamp(value: Double) = value.coerceIn(minimumMass, maximumMass)
        if (isScreen) {
            // The screen's area is its two largest dimensions.
            val sorted = listOf(width, depth, height).sorted()
            val kg = clamp(density * sorted[1] * sorted[2] + 2)
            return MassEstimate(kg, clamp(kg * 0.7), clamp(kg * 1.4))
        }
        val volume = max(width * depth * height, 0.001)
        return MassEstimate(clamp(density * volume), clamp(low * volume), clamp(high * volume))
    }

    companion object {
        private val table: Map<ObjectArchetype, ArchetypeTraits> = mapOf(
            ObjectArchetype.Bookcase to ArchetypeTraits(200.0, 150.0, 280.0, 15.0, 320.0, 0.50, Footing.Wood, holdsContents = true),
            ObjectArchetype.LightShelf to ArchetypeTraits(70.0, 50.0, 95.0, 5.0, 120.0, 0.45, Footing.Wood, holdsContents = true),
            ObjectArchetype.DisplayCabinet to ArchetypeTraits(150.0, 110.0, 200.0, 20.0, 300.0, 0.52, Footing.Wood, glassSeverity = 1.0, holdsContents = true),
            ObjectArchetype.Wardrobe to ArchetypeTraits(110.0, 80.0, 160.0, 30.0, 350.0, 0.45, Footing.Wood),
            ObjectArchetype.Dresser to ArchetypeTraits(160.0, 110.0, 220.0, 15.0, 200.0, 0.38, Footing.Wood),
            ObjectArchetype.Nightstand to ArchetypeTraits(150.0, 100.0, 220.0, 4.0, 60.0, 0.42, Footing.Wood),
            ObjectArchetype.TvStand to ArchetypeTraits(140.0, 90.0, 200.0, 10.0, 150.0, 0.42, Footing.Wood),
            ObjectArchetype.Cabinet to ArchetypeTraits(150.0, 100.0, 220.0, 10.0, 250.0, 0.45, Footing.Wood, holdsContents = true),
            ObjectArchetype.WallCabinet to ArchetypeTraits(120.0, 80.0, 170.0, 8.0, 90.0, 0.50, Footing.Wood, glassSeverity = 0.6, holdsContents = true),
            ObjectArchetype.Refrigerator to ArchetypeTraits(130.0, 100.0, 180.0, 30.0, 250.0, 0.45, Footing.ApplianceFeet, secondaryHazard = SecondaryHazard.Electrical),
            ObjectArchetype.Range to ArchetypeTraits(180.0, 130.0, 240.0, 30.0, 160.0, 0.45, Footing.ApplianceFeet, secondaryHazard = SecondaryHazard.Gas),
            ObjectArchetype.Washer to ArchetypeTraits(230.0, 190.0, 290.0, 45.0, 120.0, 0.40, Footing.Rubber, secondaryHazard = SecondaryHazard.Water),
            ObjectArchetype.WaterHeater to ArchetypeTraits(500.0, 400.0, 600.0, 40.0, 350.0, 0.50, Footing.ApplianceFeet, secondaryHazard = SecondaryHazard.Gas),
            ObjectArchetype.Piano to ArchetypeTraits(240.0, 180.0, 300.0, 120.0, 350.0, 0.45, Footing.Castors),
            ObjectArchetype.Television to ArchetypeTraits(16.0, 0.0, 0.0, 3.0, 60.0, 0.45, Footing.Felt, glassSeverity = 0.5, secondaryHazard = SecondaryHazard.Electrical, minimumBaseHalfDepth = 0.10, isScreen = true),
            ObjectArchetype.WallTelevision to ArchetypeTraits(16.0, 0.0, 0.0, 3.0, 60.0, 0.50, Footing.Felt, glassSeverity = 0.5, secondaryHazard = SecondaryHazard.Electrical, isScreen = true),
            ObjectArchetype.DiningTable to ArchetypeTraits(50.0, 35.0, 80.0, 10.0, 150.0, 0.70, Footing.Wood),
            ObjectArchetype.CoffeeTable to ArchetypeTraits(90.0, 60.0, 150.0, 5.0, 80.0, 0.55, Footing.Wood),
            ObjectArchetype.Desk to ArchetypeTraits(65.0, 45.0, 100.0, 10.0, 120.0, 0.65, Footing.Wood),
            ObjectArchetype.Chair to ArchetypeTraits(30.0, 20.0, 50.0, 2.0, 25.0, 0.45, Footing.Felt),
            ObjectArchetype.OfficeChair to ArchetypeTraits(33.0, 25.0, 55.0, 8.0, 30.0, 0.35, Footing.Castors),
            ObjectArchetype.Sofa to ArchetypeTraits(50.0, 35.0, 70.0, 20.0, 200.0, 0.40, Footing.Upholstery),
            ObjectArchetype.Bed to ArchetypeTraits(55.0, 40.0, 80.0, 25.0, 250.0, 0.50, Footing.Upholstery),
            ObjectArchetype.Crib to ArchetypeTraits(35.0, 25.0, 50.0, 10.0, 40.0, 0.45, Footing.Wood),
            ObjectArchetype.BuiltIn to ArchetypeTraits(150.0, 100.0, 220.0, 5.0, 500.0, 0.45, Footing.ApplianceFeet),
            ObjectArchetype.UnknownObject to ArchetypeTraits(150.0, 80.0, 250.0, 1.0, 200.0, 0.50, Footing.Wood),
        )

        fun of(archetype: ObjectArchetype): ArchetypeTraits = table.getValue(archetype)
    }
}

object ArchetypeClassifier {
    /**
     * The most likely archetype for an object, from its category and shape. [baseAboveFloor] is how
     * high its bottom sits, and [hasSupportBelow] whether another object is directly under it.
     */
    fun classify(
        category: RoomObjectCategory,
        footprint: OrientedRect2D,
        baseAboveFloor: Float,
        hasSupportBelow: Boolean,
        roomUse: RoomUse,
        hints: ObjectShapeHints? = null,
    ): ObjectArchetype {
        val height = footprint.verticalExtent
        val thin = min(footprint.halfWidth, footprint.halfDepth) * 2
        val area = footprint.footprintAreaSquareMeters
        return when (category) {
            RoomObjectCategory.Storage -> when {
                baseAboveFloor > 0.4f && !hasSupportBelow -> ObjectArchetype.WallCabinet
                height >= 1.4f && hints?.storageKind == ObjectShapeHints.StorageKind.Shelf -> ObjectArchetype.Bookcase
                height >= 1.4f -> if (thin <= 0.45f) ObjectArchetype.Bookcase else ObjectArchetype.Wardrobe
                height >= 0.75f -> if (thin < 0.38f) ObjectArchetype.Bookcase else if (thin <= 0.65f) ObjectArchetype.Dresser else ObjectArchetype.Cabinet
                else -> if (area < 0.3f) ObjectArchetype.Nightstand else ObjectArchetype.TvStand
            }
            RoomObjectCategory.Refrigerator -> ObjectArchetype.Refrigerator
            RoomObjectCategory.Stove -> ObjectArchetype.Range
            RoomObjectCategory.Oven -> if (baseAboveFloor > 0.3f) ObjectArchetype.BuiltIn else ObjectArchetype.Range
            RoomObjectCategory.WasherDryer -> ObjectArchetype.Washer
            RoomObjectCategory.Television -> if (baseAboveFloor > 0.5f && !hasSupportBelow) ObjectArchetype.WallTelevision else ObjectArchetype.Television
            RoomObjectCategory.Table -> when {
                hints?.tableKind == ObjectShapeHints.TableKind.Coffee -> ObjectArchetype.CoffeeTable
                hints?.tableKind == ObjectShapeHints.TableKind.Desk -> ObjectArchetype.Desk
                height < 0.55f -> ObjectArchetype.CoffeeTable
                else -> ObjectArchetype.DiningTable
            }
            RoomObjectCategory.Chair ->
                if (hints?.chairKind == ObjectShapeHints.ChairKind.Swivel || hints?.chairHasStarBase == true) ObjectArchetype.OfficeChair else ObjectArchetype.Chair
            RoomObjectCategory.Sofa -> ObjectArchetype.Sofa
            RoomObjectCategory.Bed -> if (roomUse == RoomUse.ChildRoom && area < 1f) ObjectArchetype.Crib else ObjectArchetype.Bed
            RoomObjectCategory.Piano -> ObjectArchetype.Piano
            RoomObjectCategory.Lamp, RoomObjectCategory.Other -> ObjectArchetype.UnknownObject
            // Wall and ceiling fixtures don't slide or rock on the floor; their hazard is falling,
            // which the safety map covers.
            else -> ObjectArchetype.BuiltIn
        }
    }
}
