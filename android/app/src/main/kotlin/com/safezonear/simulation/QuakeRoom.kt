package com.safezonear.simulation

import androidx.compose.runtime.getValue
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.Mat4
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec2d
import com.safezonear.model.Vec3
import com.safezonear.model.VerificationMap
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.safety.SpatialIntersectionEngine
import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.max
import kotlin.math.min

/** Everything the simulator needs about one room, so saved, demo, and test rooms share one path. */
data class QuakeRoomInput(
    val name: String,
    val objects: List<DetectedRoomObject>,
    val surfaces: List<DetectedSurface>,
    val verifications: VerificationMap = emptyMap(),
    val archetypeOverrides: Map<String, ObjectArchetype> = emptyMap(),
    val building: BuildingProfile = BuildingProfile(),
    /** Fixes the user has marked done, per object. */
    val completedFixes: Map<String, Set<FixKind>> = emptyMap(),
) {
    fun adding(fixes: Map<String, Set<FixKind>>): QuakeRoomInput =
        copy(completedFixes = (completedFixes.keys + fixes.keys).associateWith { completedFixes[it].orEmpty() + fixes[it].orEmpty() })
}

sealed interface Placement {
    /** Standing on the floor. */
    data object Floor : Placement

    /** Standing on top of another object. */
    data class OnFurniture(val hostId: String) : Placement

    /** Raised on something that wasn't captured, such as a counter. */
    data object Raised : Placement

    /** Hung on a wall. */
    data object WallMounted : Placement

    /** Fixed in place; not simulated. */
    data object BuiltIn : Placement
}

class QuakeBody(
    val id: String,
    val category: RoomObjectCategory,
    val archetype: ObjectArchetype,
    val footprint: OrientedRect2D,
    val floorY: Float,
    val placement: Placement,
    /** Whether it tips about its local X axis (its thinner horizontal dimension is X). */
    val tipsAlongLocalX: Boolean,
    /** Half the base dimension it tips across, m. */
    val halfWidth: Double,
    /** Half the other horizontal dimension, m. */
    val halfLength: Double,
    val height: Double,
    val comHeightFraction: Double,
    val mass: MassEstimate,
    val staticFriction: Double,
    val restitutionFactor: Double,
    /** How high its base sits above the floor, m. */
    val baseHeight: Double,
    val edgeDistance: Double?,
    val supportOutline: DoubleArray?,
    /** How much harder an object standing on furniture is shaken than the floor itself. */
    val supportAmplification: Double,
    /** A wall stops it before it can tip past its tipping point toward this side. */
    val blockedPositive: Boolean,
    val blockedNegative: Boolean,
    val contact: ContactShape,
    val dropHeight: Double,
    val isAnchored: Boolean,
    /** Pull-out capacity of a wall mounting, newtons. */
    val mountCapacity: Double?,
    val appliedFixes: Set<FixKind>,
) {
    val comHeight: Double get() = height * comHeightFraction
    val topHeight: Double get() = baseHeight + height
    val isSimulated: Boolean get() = placement != Placement.BuiltIn
    val hostId: String? get() = (placement as? Placement.OnFurniture)?.hostId

    /** Unit vector of the tipping axis on the ground plane. */
    val tippingAxis: Vec2 = if (tipsAlongLocalX) footprint.axisX else footprint.axisZ
    val crossAxis: Vec2 = if (tipsAlongLocalX) footprint.axisZ else footprint.axisX

    val rigidBlock: RigidBlock
        get() = RigidBlock(
            halfWidth = halfWidth,
            comHeight = comHeight,
            mass = mass.kg,
            staticFriction = staticFriction,
            restitutionFactor = restitutionFactor,
            edgeDistance = edgeDistance,
            support = supportOutline,
            dropHeight = dropHeight,
            contact = contact,
        )

    fun localDirection(v: Vec2) = Vec2d((v dot tippingAxis).toDouble(), (v dot crossAxis).toDouble())
    fun localPoint(p: Vec2) = localDirection(p - footprint.center2)
    fun worldDirection(x: Double, y: Double): Vec2 = tippingAxis * x.toFloat() + crossAxis * y.toFloat()

    /** Height-to-depth ratio, the plainest measure of how tippy something is. */
    val slenderness: Double get() = height / max(halfWidth * 2, 0.01)

    /**
     * Energy released if it fails, J. Taken from geometry, never from which simulated runs happened
     * to fail (that would make consequence fall as shaking rises).
     */
    val failureEnergy: Double
        get() = when (placement) {
            Placement.BuiltIn -> 0.0
            Placement.WallMounted -> mass.kg * Seismic.G * (baseHeight + comHeight)
            is Placement.OnFurniture, Placement.Raised -> mass.kg * Seismic.G * (baseHeight + comHeight - min(halfWidth, comHeight))
            Placement.Floor -> mass.kg * Seismic.G * max(rigidBlock.pivotRadius - halfWidth, 0.0)
        }

    /** The floor area it could land on when it falls toward [side] (±1 along its tipping axis). */
    fun strikeZone(side: Int): OrientedRect2D {
        val reach = (if (placement == Placement.Floor) height else height + baseHeight * 0.5).toFloat()
        val center = footprint.center2 + tippingAxis * ((halfWidth.toFloat() + reach / 2) * side)
        return OrientedRect2D(
            center.x, center.y,
            if (tipsAlongLocalX) reach / 2 else halfLength.toFloat(),
            if (tipsAlongLocalX) halfLength.toFloat() else reach / 2,
            footprint.yaw, floorY, floorY + 0.1f,
        )
    }

    /** Where it could land, on every side it is free to fall toward. */
    val strikeZones: List<OrientedRect2D> by lazy {
        when (placement) {
            Placement.BuiltIn -> emptyList()
            // Falls more or less straight down from the wall, spreading a little.
            Placement.WallMounted -> listOf(footprint.expanded(0.6f))
            else -> buildList {
                if (!blockedPositive) add(strikeZone(1))
                if (!blockedNegative) add(strikeZone(-1))
                if (hostId != null || placement == Placement.Raised) add(footprint.expanded((0.2 + baseHeight * 0.4).toFloat()))
            }
        }
    }

    /** How the 3D view places it at rest: centred on its box, turned to its heading. */
    val restMatrix: Mat4 by lazy { Mat4.translation(footprint.center) * Mat4.rotationY(footprint.yaw) }

    /**
     * Its motion from rest, in its own frame: slide, then rock about whichever bottom edge it is
     * pivoting on, then drop. Shared by the 3D view and the contact tests.
     */
    fun motionMatrix(slideAlong: Float, slideAcross: Float, tilt: Float, drop: Float): Mat4 {
        val halfHeight = footprint.verticalExtent / 2
        val side = if (tilt >= 0) 1f else -1f
        val translation: Vec3
        val pivot: Vec3
        val rotation: Mat4
        if (tipsAlongLocalX) {
            translation = Vec3(slideAlong, -drop, slideAcross)
            pivot = Vec3(side * footprint.halfWidth, -halfHeight, 0f)
            rotation = Mat4.rotation(-tilt, Vec3(0f, 0f, 1f))
        } else {
            translation = Vec3(slideAcross, -drop, slideAlong)
            pivot = Vec3(0f, -halfHeight, side * footprint.halfDepth)
            rotation = Mat4.rotation(tilt, Vec3(1f, 0f, 0f))
        }
        return Mat4.translation(translation + pivot) * rotation * Mat4.translation(-pivot)
    }
}

/**
 * Turns a room into the bodies the simulator shakes: what each object is, how heavy, where its weight
 * sits, what it stands on, and what stops it. Dimensions come from the room and are never adjusted.
 */
object QuakeBodyBuilder {
    /** How far past a wall's ends it still counts as being in the way, m. */
    private const val WALL_END_MARGIN = 0.15f

    fun floorHeight(objects: List<DetectedRoomObject>, surfaces: List<DetectedSurface>): Float =
        surfaces.filter { it.kind == RoomSurfaceKind.Floor }.minOfOrNull { it.footprint.maxY }
            ?: (objects.map { it.footprint.minY } + surfaces.filter { it.kind == RoomSurfaceKind.Wall }.map { it.footprint.minY }).minOrNull()
            ?: 0f

    fun bodies(input: QuakeRoomInput): List<QuakeBody> {
        val floorY = floorHeight(input.objects, input.surfaces)
        val walls = input.surfaces.filter { it.kind == RoomSurfaceKind.Wall }

        // First pass: what each object is, so hosts can be judged by their own type.
        val hosts = input.objects.associate { it.id to support(it, input.objects, floorY) }
        val archetypes = input.objects.associate { item ->
            item.id to (input.archetypeOverrides[item.id] ?: ArchetypeClassifier.classify(
                item.category, item.footprint, item.footprint.minY - floorY, hosts[item.id] != null, input.building.roomUse, item.shapeHints,
            ))
        }

        fun anchored(item: DetectedRoomObject): Boolean {
            val answers = input.verifications[item.id].orEmpty()
            return answers[VerificationQuestionKind.FurnitureAnchored] == VerificationState.Confirmed ||
                answers[VerificationQuestionKind.TelevisionMounted] == VerificationState.Confirmed ||
                input.completedFixes[item.id].orEmpty().any { it in FixKind.anchoringFixes }
        }

        // Where each one stands, so furniture can account for what stands on it.
        val placements = input.objects.associate { it.id to placement(it, archetypes.getValue(it.id), hosts[it.id], floorY) }
        val standing = input.objects.groupBy { (placements[it.id] as? Placement.OnFurniture)?.hostId }

        return input.objects.map { item ->
            val archetype = archetypes.getValue(item.id)
            val traits = archetype.traits
            val footprint = item.footprint
            val baseAboveFloor = max((footprint.minY - floorY).toDouble(), 0.0)
            val host = hosts[item.id]
            val fixes = input.completedFixes[item.id].orEmpty()
            val isAnchored = anchored(item)
            val placement = placements.getValue(item.id)
            val isRaised = placement is Placement.OnFurniture || placement == Placement.Raised

            val tipsAlongX = footprint.halfWidth <= footprint.halfDepth
            val halfWidth = max(min(footprint.halfWidth, footprint.halfDepth).toDouble(), traits.minimumBaseHalfDepth)

            var comFraction = traits.comHeightFraction
            if (FixKind.HeavyItemsLow in fixes) comFraction = max(comFraction - 0.08, 0.3)

            val mass = traits.mass(footprint).let { it.copy(kg = max(it.kg, 0.5)) }

            // The footing on the floor finish, or a generic base on a furniture top.
            var friction = if (isRaised) 0.40 else traits.footing.staticFriction(input.building.floorFinish)
            if (FixKind.NonSlipPads in fixes) friction = max(friction, 0.9)
            if (FixKind.LockCastors in fixes) friction = max(friction, 0.5)
            if (FixKind.QuakePutty in fixes && mass.kg <= 5) friction = max(friction, 1.2)

            val restitution = if (isRaised) 0.85 else if (input.building.floorFinish == FloorFinish.Carpet) 0.70 else 0.92

            var edgeDistance: Double? = null
            var supportOutline: DoubleArray? = null
            var amplification = 1.0
            if (host != null) {
                // It goes over the edge in whichever direction it slides off.
                val along = if (tipsAlongX) footprint.axisX else footprint.axisZ
                val across = if (tipsAlongX) footprint.axisZ else footprint.axisX
                supportOutline = host.footprint.corners.toLocalPairs(footprint.center2, along, across)
                edgeDistance = distanceToEdge(host.footprint, footprint)
                amplification = when {
                    anchored(host) || archetypes.getValue(host.id).isBuiltIn -> 1.0
                    host.footprint.verticalExtent >= 1.2f -> 1.4
                    else -> 1.2
                }
            } else if (placement == Placement.Raised) {
                edgeDistance = 0.15
                amplification = 1.1
            }

            val carrying = standing[item.id].orEmpty()
            val carriedIds = carrying.map { it.id }.toSet()
            // Built-in and anchored things stay put; everything else can be shoved.
            val (barriers, obstacles) = input.objects
                .filter { it.id != item.id && it.id != host?.id && it.id !in carriedIds }
                .partition { archetypes.getValue(it.id).isBuiltIn || anchored(it) }
            val contact = if (placement == Placement.BuiltIn) ContactShape.Free else contactShape(item, tipsAlongX, carrying, walls, obstacles, barriers)

            // A wall, or something fixed, that it would reach before its tipping point stops it.
            val tippingAngle = atan(halfWidth / max(footprint.verticalExtent * comFraction, 1e-4))
            val canBeBlocked = placement != Placement.BuiltIn && placement != Placement.WallMounted

            QuakeBody(
                id = item.id,
                category = item.category,
                archetype = archetype,
                footprint = footprint,
                floorY = floorY,
                placement = placement,
                tipsAlongLocalX = tipsAlongX,
                halfWidth = halfWidth,
                halfLength = max(footprint.halfWidth, footprint.halfDepth).toDouble(),
                height = footprint.verticalExtent.toDouble(),
                comHeightFraction = comFraction,
                mass = mass,
                staticFriction = friction,
                restitutionFactor = restitution,
                baseHeight = if (placement == Placement.Floor) 0.0 else baseAboveFloor,
                edgeDistance = edgeDistance,
                supportOutline = supportOutline,
                supportAmplification = amplification,
                blockedPositive = canBeBlocked && contact.roomToTip(1) <= tippingAngle,
                blockedNegative = canBeBlocked && contact.roomToTip(-1) <= tippingAngle,
                contact = contact,
                dropHeight = if (placement == Placement.Floor) 0.0 else baseAboveFloor,
                isAnchored = isAnchored,
                mountCapacity = when {
                    placement != Placement.WallMounted -> null
                    archetype == ObjectArchetype.WallTelevision -> if (isAnchored || FixKind.StudMount in fixes) 2500.0 else 400.0
                    else -> 1500.0
                },
                appliedFixes = fixes,
            )
        }
    }

    /** The object this one stands on, if any: its top at this one's base, under this one's centre. */
    fun support(item: DetectedRoomObject, objects: List<DetectedRoomObject>, floorY: Float): DetectedRoomObject? {
        if (item.footprint.minY - floorY <= 0.05f) return null
        return objects
            .filter {
                it.id != item.id && abs(it.footprint.maxY - item.footprint.minY) < 0.15f &&
                    it.footprint.maxY < item.footprint.maxY && it.footprint.containsPoint(item.footprint.centerX, item.footprint.centerZ)
            }
            .minByOrNull { abs(it.footprint.maxY - item.footprint.minY) }
    }

    /** How far an object's centre is from the nearest edge of the surface it stands on, m. */
    fun distanceToEdge(support: OrientedRect2D, item: OrientedRect2D): Double {
        val d = item.center2 - support.center2
        return max(min(support.halfWidth - abs(d dot support.axisX), support.halfDepth - abs(d dot support.axisZ)), 0.01f).toDouble()
    }

    private fun placement(item: DetectedRoomObject, archetype: ObjectArchetype, host: DetectedRoomObject?, floorY: Float): Placement = when {
        archetype.isBuiltIn -> Placement.BuiltIn
        archetype == ObjectArchetype.WallTelevision || archetype == ObjectArchetype.WallCabinet -> Placement.WallMounted
        host != null -> Placement.OnFurniture(host.id)
        item.footprint.minY - floorY > 0.15f -> Placement.Raised
        else -> Placement.Floor
    }

    /**
     * The object's shape, with whatever stands on it, and the walls and furniture around it, all in
     * its own frame. A wall's footprint is centred on the measured surface, so that surface, not the
     * footprint's nominal thickness, is what the object must stay in front of.
     */
    private fun contactShape(
        item: DetectedRoomObject,
        tipsAlongLocalX: Boolean,
        carrying: List<DetectedRoomObject>,
        walls: List<DetectedSurface>,
        obstacles: List<DetectedRoomObject>,
        barriers: List<DetectedRoomObject>,
    ): ContactShape {
        val footprint = item.footprint
        val along = if (tipsAlongLocalX) footprint.axisX else footprint.axisZ
        val across = if (tipsAlongLocalX) footprint.axisZ else footprint.axisX
        val center = footprint.center2
        val base = footprint.minY

        val boxes = (listOf(item) + carrying).map { it.footprint }
        val corners = boxes.flatMap { box ->
            box.corners.flatMap { point ->
                val x = ((point - center) dot along).toDouble()
                val y = ((point - center) dot across).toDouble()
                listOf(x, y, max((box.minY - base).toDouble(), 0.0), x, y, (box.maxY - base).toDouble())
            }
        }.toDoubleArray()
        val outline = boxes.flatMap { it.corners }
        val top = boxes.maxOf { it.maxY }

        val constraints = walls.mapNotNull { wall ->
            val w = wall.footprint
            if (w.maxY <= base + 0.05f || w.minY >= top) return@mapNotNull null
            // Only a wall that runs past the object can stop it.
            val spans = outline.map { (it - w.center2) dot w.axisX }
            if (spans.max() < -w.halfWidth - WALL_END_MARGIN || spans.min() > w.halfWidth + WALL_END_MARGIN) return@mapNotNull null
            val offset = (center - w.center2) dot w.axisZ
            val toward = if (offset >= 0) -w.axisZ else w.axisZ
            val reach = outline.maxOf { (it - center) dot toward }
            WallConstraint((toward dot along).toDouble(), (toward dot across).toDouble(), max(abs(offset) - reach, 0f).toDouble())
        }

        // Furniture close enough to land on if it topples.
        val height = footprint.verticalExtent
        fun landing(others: List<DetectedRoomObject>) = others
            .filter { SpatialIntersectionEngine.horizontalDistance(footprint, it.footprint) < height + 0.1f }
            .map { LandingObstacle(it.footprint.corners.toLocalPairs(center, along, across), (it.footprint.minY - base).toDouble(), (it.footprint.maxY - base).toDouble()) }

        return ContactShape(
            pivotOffset = (if (tipsAlongLocalX) footprint.halfWidth else footprint.halfDepth).toDouble(),
            halfLength = (if (tipsAlongLocalX) footprint.halfDepth else footprint.halfWidth).toDouble(),
            height = height.toDouble(),
            corners = corners,
            walls = constraints.toTypedArray(),
            obstacles = landing(obstacles),
            barriers = landing(barriers),
        )
    }
}

/** Ground-plane points as (along, across) pairs from [center]. */
internal fun List<Vec2>.toLocalPairs(center: Vec2, along: Vec2, across: Vec2): DoubleArray {
    val pairs = DoubleArray(size * 2)
    forEachIndexed { i, point ->
        val offset = point - center
        pairs[i * 2] = (offset dot along).toDouble()
        pairs[i * 2 + 1] = (offset dot across).toDouble()
    }
    return pairs
}
