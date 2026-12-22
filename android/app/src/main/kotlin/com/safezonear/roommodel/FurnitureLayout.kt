package com.safezonear.roommodel

import com.safezonear.model.ObjectShapeHints
import com.safezonear.model.ObjectShapeHints.SofaKind
import com.safezonear.model.ObjectShapeHints.TableShape
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.simulation.ObjectArchetype
import com.safezonear.ui.Screen
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

// Turns an object's measured box into recognizable furniture: a table gets a top and legs, a sofa
// arms, a back, and cushions, a bookcase shelves and books. Every part stays inside the measured box,
// so the model never shows an object bigger or smaller than it was measured. Plain values only.

private const val PI_F = Math.PI.toFloat()

/** One solid piece of a furniture model. */
data class FurniturePart(
    val shape: Shape,
    /** Centre in the object's canonical frame: origin at the centre of its box, front facing +Z. */
    val center: Vec3,
    val size: Vec3,
    val finish: Finish,
    /** Which of the shelf's colors a book takes. */
    val book: Int = 0,
    /** Rotation about the vertical axis, rad (the spokes of a swivel chair's base). */
    val yaw: Float = 0f,
) {
    sealed interface Shape {
        data class Box(val cornerRadius: Float) : Shape

        /** Elliptic when the two cross-section sizes differ. */
        data class Cylinder(val axis: Axis) : Shape
    }

    enum class Axis { X, Y, Z }

    /** What a part is made of. The first six take the object's own measured colors; the rest are fixed. */
    enum class Finish { Body, Top, Front, Accent, Soft, Book, Linen, Metal, Chrome, DarkGlass, Screen, Glass, Porcelain, Rubber, Soot }

    val minCorner: Vec3 get() = center - size / 2f
    val maxCorner: Vec3 get() = center + size / 2f
}

/** Which of an object's own horizontal axes its front faces. */
enum class ObjectFacing(val yaw: Float) {
    /** The yaw turns the canonical model (front toward +Z) to face this way in the object's own frame. */
    PositiveZ(0f), NegativeZ(PI_F), PositiveX(PI_F / 2), NegativeX(-PI_F / 2);

    /** True when the model's width runs along the object's local Z axis. */
    val swapsAxes: Boolean get() = this == PositiveX || this == NegativeX

    val opposite: ObjectFacing
        get() = when (this) {
            PositiveZ -> NegativeZ
            NegativeZ -> PositiveZ
            PositiveX -> NegativeX
            NegativeX -> PositiveX
        }

    /** The facing direction on the floor plan, in world X/Z. */
    fun direction(footprint: OrientedRect2D): Vec2 = when (this) {
        PositiveZ -> footprint.axisZ
        NegativeZ -> -footprint.axisZ
        PositiveX -> footprint.axisX
        NegativeX -> -footprint.axisX
    }

    /** How far the object's face on this side is from its centre. */
    fun halfExtent(footprint: OrientedRect2D): Float = if (swapsAxes) footprint.halfWidth else footprint.halfDepth

    /** The model's width, height, and depth for a footprint, once turned to face this way. */
    fun canonicalSize(footprint: OrientedRect2D): Vec3 {
        val width = (if (swapsAxes) footprint.halfDepth else footprint.halfWidth) * 2
        val depth = (if (swapsAxes) footprint.halfWidth else footprint.halfDepth) * 2
        return Vec3(max(width, 0.02f), max(footprint.verticalExtent, 0.02f), max(depth, 0.02f))
    }
}

/** The parts of one piece of furniture. [size] is the canonical box: width (X), height (Y), depth (Z). */
class FurnitureLayout private constructor(val size: Vec3, val parts: List<FurniturePart>) {
    companion object {
        /**
         * Builds the parts for an object of this kind and measured size. [cornerSide] (-1 at the model's
         * -X end, +1 at its +X end) is where an L-shaped sofa's corner sits; [seed] keeps details like
         * book widths the same every time the room is drawn.
         */
        fun make(archetype: ObjectArchetype, category: RoomObjectCategory, hints: ObjectShapeHints?, size: Vec3, cornerSide: Float = -1f, seed: Long = 0): FurnitureLayout {
            val builder = PartBuilder(size, seed)
            when (archetype) {
                ObjectArchetype.DiningTable, ObjectArchetype.CoffeeTable, ObjectArchetype.Desk -> builder.table(archetype, hints)
                ObjectArchetype.Chair, ObjectArchetype.OfficeChair -> builder.chair(archetype == ObjectArchetype.OfficeChair, hints)
                ObjectArchetype.Sofa -> builder.sofa(hints?.sofaKind, cornerSide)
                ObjectArchetype.Bed -> builder.bed()
                ObjectArchetype.Crib -> builder.crib()
                ObjectArchetype.Bookcase -> builder.shelving(light = false, withBooks = true)
                ObjectArchetype.LightShelf -> builder.shelving(light = true, withBooks = true)
                ObjectArchetype.DisplayCabinet -> builder.displayCabinet()
                ObjectArchetype.Wardrobe -> builder.wardrobe()
                ObjectArchetype.Dresser, ObjectArchetype.Nightstand, ObjectArchetype.TvStand, ObjectArchetype.Cabinet, ObjectArchetype.WallCabinet ->
                    if (hints?.storageKind == ObjectShapeHints.StorageKind.Shelf && archetype != ObjectArchetype.WallCabinet) builder.shelving(light = false, withBooks = size.y > 0.6f)
                    else builder.cabinetry(archetype)
                ObjectArchetype.Refrigerator -> builder.refrigerator()
                ObjectArchetype.Range -> builder.range()
                ObjectArchetype.Washer -> builder.washer()
                ObjectArchetype.WaterHeater -> builder.waterHeater()
                ObjectArchetype.Piano -> builder.piano()
                ObjectArchetype.Television, ObjectArchetype.WallTelevision -> builder.television(onStand = archetype == ObjectArchetype.Television)
                ObjectArchetype.BuiltIn -> builder.builtIn(category)
                ObjectArchetype.UnknownObject -> if (category == RoomObjectCategory.Lamp) builder.lamp() else builder.plainBlock()
            }
            return FurnitureLayout(size, builder.parts)
        }
    }
}

private val CORNERS = listOf(-1f to -1f, 1f to -1f, 1f to 1f, -1f to 1f)

/** Adds parts in a floor-based frame (y from 0 at the floor, front toward +Z), clipping each to the box. */
private class PartBuilder(size: Vec3, seed: Long) {
    private val w = size.x
    private val h = size.y
    private val d = size.z
    private val random = SeededRandom(seed)
    val parts = mutableListOf<FurniturePart>()

    private fun box(x0: Float, x1: Float, y0: Float, y1: Float, z0: Float, z1: Float, finish: FurniturePart.Finish, radius: Float = 0f, book: Int = 0) =
        add(FurniturePart.Shape.Box(radius), x0, x1, y0, y1, z0, z1, finish, book)

    private fun cylinder(axis: FurniturePart.Axis, x0: Float, x1: Float, y0: Float, y1: Float, z0: Float, z1: Float, finish: FurniturePart.Finish) =
        add(FurniturePart.Shape.Cylinder(axis), x0, x1, y0, y1, z0, z1, finish, 0)

    private fun add(shape: FurniturePart.Shape, x0: Float, x1: Float, y0: Float, y1: Float, z0: Float, z1: Float, finish: FurniturePart.Finish, book: Int) {
        val lowX = max(min(x0, x1), -w / 2)
        val highX = min(max(x0, x1), w / 2)
        val lowY = max(min(y0, y1), 0f)
        val highY = min(max(y0, y1), h)
        val lowZ = max(min(z0, z1), -d / 2)
        val highZ = min(max(z0, z1), d / 2)
        if (highX - lowX <= 0.003f || highY - lowY <= 0.003f || highZ - lowZ <= 0.003f) return
        val size = Vec3(highX - lowX, highY - lowY, highZ - lowZ)
        val clipped = if (shape is FurniturePart.Shape.Box) FurniturePart.Shape.Box(min(shape.cornerRadius, minOf(size.x, size.y, size.z) * 0.45f)) else shape
        parts += FurniturePart(clipped, Vec3((lowX + highX) / 2, (lowY + highY) / 2 - h / 2, (lowZ + highZ) / 2), size, finish, book)
    }

    /** A box rotated about its own vertical axis. */
    private fun rotatedBox(x: Float, y0: Float, y1: Float, z: Float, length: Float, thickness: Float, yaw: Float, finish: FurniturePart.Finish) {
        if (y1 <= y0) return
        parts += FurniturePart(FurniturePart.Shape.Box(thickness * 0.3f), Vec3(x, (y0 + y1) / 2 - h / 2, z), Vec3(length, y1 - y0, thickness), finish, yaw = yaw)
    }

    // Tables

    fun table(archetype: ObjectArchetype, hints: ObjectShapeHints?) {
        val isCoffee = archetype == ObjectArchetype.CoffeeTable
        val topThickness = clamp(h * (if (isCoffee) 0.09f else 0.05f), 0.025f, 0.06f)
        val underTop = h - topThickness
        val legSize = clamp(min(w, d) * 0.07f, 0.035f, 0.07f)
        val inset = legSize * 0.5f

        if (hints?.tableShape == TableShape.Round) {
            cylinder(FurniturePart.Axis.Y, -w / 2, w / 2, underTop, h, -d / 2, d / 2, FurniturePart.Finish.Top)
            if (min(w, d) > 1.15f) {
                // A large round table stands on four legs set in from its rim.
                val rx = w * 0.3f
                val rz = d * 0.3f
                for ((sx, sz) in CORNERS) {
                    box(sx * rx - legSize / 2, sx * rx + legSize / 2, 0f, underTop, sz * rz - legSize / 2, sz * rz + legSize / 2, FurniturePart.Finish.Accent, radius = 0.006f)
                }
            } else {
                val column = clamp(min(w, d) * 0.12f, 0.06f, 0.14f)
                val foot = min(w, d) * 0.5f
                cylinder(FurniturePart.Axis.Y, -column / 2, column / 2, 0.04f, underTop, -column / 2, column / 2, FurniturePart.Finish.Accent)
                cylinder(FurniturePart.Axis.Y, -foot / 2, foot / 2, 0f, 0.04f, -foot / 2, foot / 2, FurniturePart.Finish.Accent)
            }
            return
        }

        if (hints?.tableShape == TableShape.LShaped) {
            val rearDepth = d * 0.45f
            val sideWidth = w * 0.4f
            box(-w / 2, w / 2, underTop, h, -d / 2, -d / 2 + rearDepth, FurniturePart.Finish.Top, radius = 0.005f)
            box(-w / 2, -w / 2 + sideWidth, underTop, h, -d / 2 + rearDepth, d / 2, FurniturePart.Finish.Top, radius = 0.005f)
            val legs = listOf(
                -w / 2 + inset to -d / 2 + inset, w / 2 - inset - legSize to -d / 2 + inset,
                w / 2 - inset - legSize to -d / 2 + rearDepth - inset - legSize,
                -w / 2 + inset to d / 2 - inset - legSize, -w / 2 + sideWidth - inset - legSize to d / 2 - inset - legSize,
            )
            for ((x, z) in legs) { box(x, x + legSize, 0f, underTop, z, z + legSize, FurniturePart.Finish.Accent) }
            return
        }

        box(-w / 2, w / 2, underTop, h, -d / 2, d / 2, FurniturePart.Finish.Top, radius = 0.006f)

        if (archetype == ObjectArchetype.Desk && w > 0.9f) {
            // Two legs on the left, a drawer pedestal on the right, a modesty panel behind.
            val pedestal = min(0.42f, w * 0.35f)
            for (z in floatArrayOf(-d / 2 + inset, d / 2 - inset - legSize)) {
                box(-w / 2 + inset, -w / 2 + inset + legSize, 0f, underTop, z, z + legSize, FurniturePart.Finish.Accent)
            }
            box(w / 2 - pedestal, w / 2 - 0.01f, 0.01f, underTop, -d / 2 + 0.02f, d / 2 - 0.025f, FurniturePart.Finish.Body)
            val drawers = 3
            val drawerHeight = (underTop - 0.04f) / drawers.toFloat()
            for (row in 0 until drawers) {
                val y0 = 0.03f + row.toFloat() * drawerHeight
                box(w / 2 - pedestal + 0.006f, w / 2 - 0.016f, y0 + 0.004f, y0 + drawerHeight - 0.004f, d / 2 - 0.025f, d / 2 - 0.01f, FurniturePart.Finish.Front, radius = 0.003f)
                box(w / 2 - pedestal / 2 - 0.05f, w / 2 - pedestal / 2 + 0.05f, y0 + drawerHeight * 0.7f - 0.007f, y0 + drawerHeight * 0.7f + 0.007f, d / 2 - 0.01f, d / 2, FurniturePart.Finish.Metal)
            }
            box(-w / 2 + inset + legSize, w / 2 - pedestal, underTop * 0.35f, underTop, -d / 2 + 0.03f, -d / 2 + 0.048f, FurniturePart.Finish.Body)
            return
        }

        for ((sx, sz) in CORNERS) {
            val x = if (sx < 0) -w / 2 + inset else w / 2 - inset - legSize
            val z = if (sz < 0) -d / 2 + inset else d / 2 - inset - legSize
            box(x, x + legSize, 0f, underTop, z, z + legSize, FurniturePart.Finish.Accent, radius = 0.004f)
        }
        if (!isCoffee && h > 0.6f) {
            // Aprons tie the legs together under the top.
            val apron = 0.07f
            val edge = inset + legSize * 0.3f
            box(-w / 2 + edge, w / 2 - edge, underTop - apron, underTop, -d / 2 + edge, -d / 2 + edge + 0.02f, FurniturePart.Finish.Accent)
            box(-w / 2 + edge, w / 2 - edge, underTop - apron, underTop, d / 2 - edge - 0.02f, d / 2 - edge, FurniturePart.Finish.Accent)
            box(-w / 2 + edge, -w / 2 + edge + 0.02f, underTop - apron, underTop, -d / 2 + edge, d / 2 - edge, FurniturePart.Finish.Accent)
            box(w / 2 - edge - 0.02f, w / 2 - edge, underTop - apron, underTop, -d / 2 + edge, d / 2 - edge, FurniturePart.Finish.Accent)
        }
        if (isCoffee && w > 0.6f && h > 0.3f) {
            val shelfY = h * 0.2f
            box(-w / 2 + inset + legSize, w / 2 - inset - legSize, shelfY, shelfY + 0.02f, -d / 2 + inset + legSize, d / 2 - inset - legSize, FurniturePart.Finish.Top)
        }
    }

    // Seating

    fun chair(isSwivel: Boolean, hints: ObjectShapeHints?) {
        val isStool = hints?.chairKind == ObjectShapeHints.ChairKind.Stool || hints?.chairHasBack == false || (!isSwivel && h < 0.62f)
        val seatTop = if (isStool) h else min(clamp(h * 0.5f, 0.38f, 0.52f), h - 0.12f)
        val seatThickness: Float = if (isSwivel) 0.08f else 0.05f
        val seatBottom = seatTop - seatThickness
        val hasArms = hints?.chairHasArms ?: isSwivel
        val backDepth: Float = if (isSwivel) 0.07f else 0.04f
        val seatRear = if (isStool) -d / 2 + 0.01f else -d / 2 + backDepth + 0.005f

        if (isStool && abs(w - d) < 0.12f * max(w, d)) {
            cylinder(FurniturePart.Axis.Y, -w / 2, w / 2, seatBottom, seatTop, -d / 2, d / 2, FurniturePart.Finish.Top)
        } else {
            box(-w / 2 + 0.01f, w / 2 - 0.01f, seatBottom, seatTop, seatRear, d / 2 - 0.01f, FurniturePart.Finish.Top, radius = if (isSwivel) 0.035f else 0.012f)
        }

        if (isSwivel) {
            val radius = min(w, d) / 2 - 0.03f
            cylinder(FurniturePart.Axis.Y, -0.025f, 0.025f, 0.09f, seatBottom, -0.025f, 0.025f, FurniturePart.Finish.Chrome)
            for (spoke in 0 until 5) {
                val angle = spoke.toFloat() * 2 * PI_F / 5 + PI_F / 2
                val direction = Vec2(cos(angle), sin(angle))
                rotatedBox(direction.x * radius / 2, 0.045f, 0.08f, direction.y * radius / 2, radius, 0.04f, -angle, FurniturePart.Finish.Metal)
                val wheel = direction * (radius - 0.02f)
                cylinder(FurniturePart.Axis.Y, wheel.x - 0.024f, wheel.x + 0.024f, 0f, 0.045f, wheel.y - 0.024f, wheel.y + 0.024f, FurniturePart.Finish.Rubber)
            }
            if (!isStool) {
                box(-w * 0.38f, w * 0.38f, seatTop + 0.06f, h, -d / 2 + 0.005f, -d / 2 + backDepth, FurniturePart.Finish.Body, radius = 0.04f)
                box(-0.025f, 0.025f, seatBottom, seatTop + 0.1f, -d / 2 + 0.02f, -d / 2 + backDepth + 0.04f, FurniturePart.Finish.Metal)
            }
        } else {
            val leg = 0.035f
            for ((sx, sz) in CORNERS) {
                val x = if (sx < 0) -w / 2 + 0.02f else w / 2 - 0.02f - leg
                val z = if (sz < 0) -d / 2 + 0.02f else d / 2 - 0.02f - leg
                box(x, x + leg, 0f, seatBottom, z, z + leg, FurniturePart.Finish.Accent, radius = 0.005f)
            }
            if (!isStool) {
                box(-w / 2 + 0.02f, w / 2 - 0.02f, seatBottom, h, -d / 2 + 0.01f, -d / 2 + backDepth + 0.005f, FurniturePart.Finish.Body, radius = 0.012f)
            }
        }

        if (hasArms && !isStool) {
            val armTop = min(seatTop + 0.24f, h - 0.02f)
            for (side in floatArrayOf(-1f, 1f)) {
                val x0 = if (side < 0) -w / 2 else w / 2 - 0.05f
                box(x0, x0 + 0.05f, armTop - 0.035f, armTop, -d / 2 + backDepth, d / 2 - 0.05f, FurniturePart.Finish.Accent, radius = 0.012f)
                box(x0 + 0.012f, x0 + 0.038f, seatTop, armTop - 0.03f, d / 2 - 0.12f, d / 2 - 0.08f, FurniturePart.Finish.Accent)
            }
        }
    }

    fun sofa(kind: SofaKind?, cornerSide: Float) {
        val feet = 0.05f
        val seatTop = min(clamp(h * 0.52f, 0.36f, 0.5f), h - 0.12f)
        val baseTop = seatTop - 0.13f
        val backDepth = clamp(d * 0.22f, 0.14f, 0.26f)
        val armWidth = if (kind == SofaKind.SingleSeat) clamp(w * 0.15f, 0.1f, 0.2f) else clamp(w * 0.08f, 0.1f, 0.22f)
        val armTop = min(h * 0.8f, seatTop + 0.22f)

        for ((sx, sz) in CORNERS) {
            val x = if (sx < 0) -w / 2 + 0.04f else w / 2 - 0.08f
            val z = if (sz < 0) -d / 2 + 0.04f else d / 2 - 0.08f
            box(x, x + 0.04f, 0f, feet, z, z + 0.04f, FurniturePart.Finish.Accent)
        }

        if (kind == SofaKind.LShapedExtension) {
            box(-w / 2, w / 2, feet, baseTop, -d / 2, d / 2, FurniturePart.Finish.Body, radius = 0.03f)
            box(-w / 2 + 0.015f, w / 2 - 0.015f, baseTop, min(seatTop, h), -d / 2 + 0.015f, d / 2 - 0.015f, FurniturePart.Finish.Soft, radius = 0.05f)
            return
        }

        box(-w / 2, w / 2, feet, baseTop, -d / 2, d / 2, FurniturePart.Finish.Body, radius = 0.03f)

        if (kind == SofaKind.LShaped) {
            val side: Float = if (cornerSide < 0) -1f else 1f
            box(-w / 2, w / 2, baseTop, h, -d / 2, -d / 2 + backDepth, FurniturePart.Finish.Body, radius = 0.04f)
            val sideBack = if (side < 0) -w / 2 else w / 2 - backDepth
            box(sideBack, sideBack + backDepth, baseTop, h, -d / 2, d / 2, FurniturePart.Finish.Body, radius = 0.04f)
            val arm = if (side < 0) w / 2 - armWidth else -w / 2
            box(arm, arm + armWidth, feet, armTop, -d / 2 + backDepth, d / 2, FurniturePart.Finish.Body, radius = 0.05f)

            val seatLeft = if (side < 0) -w / 2 + backDepth else -w / 2 + armWidth
            val seatRight = if (side < 0) w / 2 - armWidth else w / 2 - backDepth
            for ((x0, x1) in segments(seatLeft, seatRight, target = 0.7f)) {
                box(x0 + 0.006f, x1 - 0.006f, baseTop, seatTop, -d / 2 + backDepth + 0.005f, d / 2 - 0.015f, FurniturePart.Finish.Soft, radius = 0.05f)
                box(x0 + 0.006f, x1 - 0.006f, seatTop, min(h - 0.03f, armTop + 0.2f), -d / 2 + backDepth, -d / 2 + backDepth + 0.15f, FurniturePart.Finish.Soft, radius = 0.06f)
            }
            val cushionX0 = if (side < 0) -w / 2 + backDepth else w / 2 - backDepth - 0.15f
            for ((z0, z1) in segments(-d / 2 + backDepth + 0.15f, d / 2 - 0.02f, target = 0.7f)) {
                box(cushionX0, cushionX0 + 0.15f, seatTop, min(h - 0.03f, armTop + 0.2f), z0 + 0.006f, z1 - 0.006f, FurniturePart.Finish.Soft, radius = 0.06f)
            }
            return
        }

        for (x0 in floatArrayOf(-w / 2, w / 2 - armWidth)) {
            box(x0, x0 + armWidth, feet, armTop, -d / 2, d / 2, FurniturePart.Finish.Body, radius = 0.05f)
        }
        box(-w / 2 + armWidth, w / 2 - armWidth, baseTop, h, -d / 2, -d / 2 + backDepth, FurniturePart.Finish.Body, radius = 0.04f)
        val seatCount = if (kind == SofaKind.SingleSeat) 1 else max(1, ((w - 2 * armWidth) / 0.68f).roundToInt())
        for ((x0, x1) in segments(-w / 2 + armWidth, w / 2 - armWidth, count = seatCount)) {
            box(x0 + 0.006f, x1 - 0.006f, baseTop, seatTop, -d / 2 + backDepth + 0.005f, d / 2 - 0.015f, FurniturePart.Finish.Soft, radius = 0.05f)
            box(x0 + 0.006f, x1 - 0.006f, seatTop, min(h - 0.03f, armTop + 0.2f), -d / 2 + backDepth, -d / 2 + backDepth + 0.16f, FurniturePart.Finish.Soft, radius = 0.06f)
        }
    }

    // Beds

    fun bed() {
        val legHeight = 0.1f
        val hasHeadboard = h > 0.78f
        val mattressTop = if (hasHeadboard) clamp(h * 0.55f, 0.42f, 0.65f) else h
        val headboard = clamp(d * 0.03f, 0.04f, 0.08f)

        for ((sx, sz) in CORNERS) {
            val x = if (sx < 0) -w / 2 + 0.03f else w / 2 - 0.09f
            val z = if (sz < 0) -d / 2 + headboard else d / 2 - 0.09f
            box(x, x + 0.06f, 0f, legHeight, z, z + 0.06f, FurniturePart.Finish.Accent)
        }
        box(-w / 2, w / 2, legHeight, max(mattressTop - 0.2f, legHeight + 0.06f), -d / 2 + headboard, d / 2, FurniturePart.Finish.Body, radius = 0.015f)
        box(-w / 2, w / 2, legHeight * 0.5f, h, -d / 2, -d / 2 + headboard, FurniturePart.Finish.Body, radius = 0.02f)
        box(-w / 2 + 0.03f, w / 2 - 0.03f, mattressTop - 0.21f, mattressTop - 0.025f, -d / 2 + headboard + 0.01f, d / 2 - 0.02f, FurniturePart.Finish.Linen, radius = 0.05f)
        // The duvet covers the lower two-thirds and hangs a little over the sides.
        box(-w / 2 + 0.008f, w / 2 - 0.008f, mattressTop - 0.15f, mattressTop, -d / 2 + headboard + min(0.5f, d * 0.25f), d / 2 - 0.005f, FurniturePart.Finish.Top, radius = 0.05f)
        val pillowCount: Float = if (w >= 1.2f) 2f else 1f
        val gap = 0.06f
        val pillowWidth = (w - 0.16f - gap * (pillowCount - 1)) / pillowCount
        for (index in 0 until pillowCount.toInt()) {
            val x0 = -w / 2 + 0.08f + index.toFloat() * (pillowWidth + gap)
            box(x0, x0 + pillowWidth, mattressTop - 0.06f, min(mattressTop + 0.1f, h), -d / 2 + headboard + 0.05f, -d / 2 + headboard + 0.05f + min(0.38f, d * 0.2f), FurniturePart.Finish.Soft, radius = 0.06f)
        }
    }

    fun crib() {
        val post = 0.045f
        val base = min(0.3f, h * 0.35f)
        box(-w / 2 + post, w / 2 - post, base - 0.05f, base, -d / 2 + post, d / 2 - post, FurniturePart.Finish.Body)
        box(-w / 2 + post, w / 2 - post, base, base + 0.1f, -d / 2 + post, d / 2 - post, FurniturePart.Finish.Linen, radius = 0.03f)
        for ((sx, sz) in CORNERS) {
            val x = if (sx < 0) -w / 2 else w / 2 - post
            val z = if (sz < 0) -d / 2 else d / 2 - post
            box(x, x + post, 0f, h, z, z + post, FurniturePart.Finish.Body, radius = 0.008f)
        }
        box(-w / 2, w / 2, h - 0.04f, h, -d / 2, -d / 2 + 0.03f, FurniturePart.Finish.Body)
        box(-w / 2, w / 2, h - 0.04f, h, d / 2 - 0.03f, d / 2, FurniturePart.Finish.Body)
        box(-w / 2, -w / 2 + 0.03f, h - 0.04f, h, -d / 2, d / 2, FurniturePart.Finish.Body)
        box(w / 2 - 0.03f, w / 2, h - 0.04f, h, -d / 2, d / 2, FurniturePart.Finish.Body)
        val slat = 0.022f
        for (x in steps(-w / 2 + post + 0.06f, w / 2 - post - 0.03f, 0.085f)) {
            box(x, x + slat, base, h - 0.04f, -d / 2 + 0.005f, -d / 2 + 0.025f, FurniturePart.Finish.Body)
            box(x, x + slat, base, h - 0.04f, d / 2 - 0.025f, d / 2 - 0.005f, FurniturePart.Finish.Body)
        }
        for (z in steps(-d / 2 + post + 0.06f, d / 2 - post - 0.03f, 0.085f)) {
            box(-w / 2 + 0.005f, -w / 2 + 0.025f, base, h - 0.04f, z, z + slat, FurniturePart.Finish.Body)
            box(w / 2 - 0.025f, w / 2 - 0.005f, base, h - 0.04f, z, z + slat, FurniturePart.Finish.Body)
        }
    }

    // Storage

    fun shelving(light: Boolean, withBooks: Boolean) {
        val t: Float = if (light) 0.025f else 0.02f
        val plinth: Float = if (light) 0f else 0.06f
        box(-w / 2, -w / 2 + t, 0f, h, -d / 2, d / 2, FurniturePart.Finish.Body)
        box(w / 2 - t, w / 2, 0f, h, -d / 2, d / 2, FurniturePart.Finish.Body)
        box(-w / 2, w / 2, h - t, h, -d / 2, d / 2, FurniturePart.Finish.Body)
        if (light) {
            box(-w / 2 + t, w / 2 - t, 0.04f, 0.04f + t, -d / 2, d / 2, FurniturePart.Finish.Body)
        } else {
            box(-w / 2 + t, w / 2 - t, 0f, plinth + t, -d / 2, d / 2 - 0.012f, FurniturePart.Finish.Body)
            box(-w / 2 + t, w / 2 - t, plinth, h - t, -d / 2, -d / 2 + 0.012f, FurniturePart.Finish.Body)
        }
        val bottom = if (light) 0.04f + t else plinth + t
        val inner = h - t - bottom
        if (inner <= 0.12f) return
        val levels = max(1, (inner / 0.34f).roundToInt())
        val gap = inner / levels.toFloat()
        for (level in 1 until max(levels, 1)) {
            val y = bottom + level.toFloat() * gap
            box(-w / 2 + t, w / 2 - t, y - 0.01f, y + 0.01f, -d / 2 + 0.012f, d / 2, FurniturePart.Finish.Body)
        }
        if (!withBooks) return
        for (level in 0 until levels) {
            val y0 = bottom + level.toFloat() * gap + (if (level > 0) 0.01f else 0f)
            val space = gap - (if (level > 0) 0.02f else 0.01f)
            if (space <= 0.1f) continue
            // Some shelves are half empty, as real ones are.
            val fill = if (random.next() < (if (light) 0.5f else 0.25f)) 0.45f else 1f
            var x = -w / 2 + t + 0.008f + random.next(0f, 0.04f)
            val end = -w / 2 + t + (w - 2 * t) * fill - 0.02f
            var booksOnShelf = 0
            while (x < end && booksOnShelf < 40) {
                if (random.next() < 0.08f) {
                    x += random.next(0.04f, 0.1f)
                    continue
                }
                val thickness = random.next(0.018f, 0.045f)
                val bookHeight = min(space * random.next(0.62f, 0.9f), 0.36f)
                val bookDepth = min(d - 0.03f, random.next(0.15f, 0.24f))
                box(x, min(x + thickness, w / 2 - t), y0, y0 + bookHeight, d / 2 - 0.01f - bookDepth, d / 2 - 0.01f, FurniturePart.Finish.Book, book = (random.next() * 5).toInt())
                x += thickness + 0.002f
                booksOnShelf += 1
            }
        }
    }

    fun displayCabinet() {
        val t = 0.02f
        val plinth = 0.06f
        box(-w / 2, -w / 2 + t, 0f, h, -d / 2, d / 2 - 0.015f, FurniturePart.Finish.Body)
        box(w / 2 - t, w / 2, 0f, h, -d / 2, d / 2 - 0.015f, FurniturePart.Finish.Body)
        box(-w / 2, w / 2, h - t, h, -d / 2, d / 2 - 0.015f, FurniturePart.Finish.Body)
        box(-w / 2 + t, w / 2 - t, 0f, plinth + t, -d / 2, d / 2 - 0.015f, FurniturePart.Finish.Body)
        box(-w / 2 + t, w / 2 - t, plinth, h - t, -d / 2, -d / 2 + 0.012f, FurniturePart.Finish.Body)
        val inner = h - t - plinth - t
        val levels = max(1, (inner / 0.36f).roundToInt())
        for (level in 1 until max(levels, 1)) {
            val y = plinth + t + level.toFloat() * inner / levels.toFloat()
            box(-w / 2 + t, w / 2 - t, y - 0.006f, y + 0.006f, -d / 2 + 0.012f, d / 2 - 0.02f, FurniturePart.Finish.Glass)
        }
        for ((x0, x1) in segments(-w / 2 + t, w / 2 - t, count = if (w > 0.6f) 2 else 1)) {
            box(x0 + 0.003f, x1 - 0.003f, plinth + t, h - t, d / 2 - 0.015f, d / 2 - 0.008f, FurniturePart.Finish.Glass)
            box(x0 + 0.003f, x1 - 0.003f, plinth + t, plinth + t + 0.03f, d / 2 - 0.015f, d / 2 - 0.006f, FurniturePart.Finish.Front)
            box(x0 + 0.003f, x1 - 0.003f, h - t - 0.03f, h - t, d / 2 - 0.015f, d / 2 - 0.006f, FurniturePart.Finish.Front)
        }
    }

    fun wardrobe() {
        val plinth = 0.06f
        box(-w / 2, w / 2, plinth, h, -d / 2, d / 2 - 0.025f, FurniturePart.Finish.Body, radius = 0.004f)
        box(-w / 2 + 0.01f, w / 2 - 0.01f, 0f, plinth, -d / 2 + 0.02f, d / 2 - 0.045f, FurniturePart.Finish.Accent)
        val doors = if (w > 1.4f) 3 else if (w > 0.55f) 2 else 1
        segments(-w / 2, w / 2, count = doors).forEachIndexed { index, (x0, x1) ->
            box(x0 + 0.002f, x1 - 0.002f, plinth + 0.004f, h - 0.004f, d / 2 - 0.025f, d / 2 - 0.012f, FurniturePart.Finish.Front, radius = 0.004f)
            val handleX = if (index % 2 == 0) x1 - 0.045f else x0 + 0.03f
            box(handleX, handleX + 0.015f, h * 0.45f, h * 0.45f + 0.22f, d / 2 - 0.012f, d / 2, FurniturePart.Finish.Metal, radius = 0.004f)
        }
    }

    fun cabinetry(archetype: ObjectArchetype) {
        val legs: Float = if ((archetype == ObjectArchetype.Nightstand || archetype == ObjectArchetype.TvStand) && h < 0.8f) 0.08f else if (archetype == ObjectArchetype.WallCabinet) 0f else 0.04f
        val topThickness: Float = if (archetype == ObjectArchetype.WallCabinet) 0.018f else 0.025f
        box(-w / 2, w / 2, h - topThickness, h, -d / 2, d / 2, FurniturePart.Finish.Top, radius = 0.004f)
        box(-w / 2 + 0.005f, w / 2 - 0.005f, legs, h - topThickness, -d / 2, d / 2 - 0.022f, FurniturePart.Finish.Body)
        if (legs > 0) {
            val leg: Float = if (legs >= 0.08f) 0.035f else 0.05f
            for ((sx, sz) in CORNERS) {
                val x = if (sx < 0) -w / 2 + 0.02f else w / 2 - 0.02f - leg
                val z = if (sz < 0) -d / 2 + 0.02f else d / 2 - 0.04f - leg
                box(x, x + leg, 0f, legs, z, z + leg, FurniturePart.Finish.Accent)
            }
        }

        val bodyBottom = legs
        val bodyTop = h - topThickness
        val rows: Int
        val columns: Int
        val drawers: Boolean
        when (archetype) {
            ObjectArchetype.Dresser -> {
                rows = ((bodyTop - bodyBottom) / 0.2f).roundToInt().coerceIn(2, 6)
                columns = if (w > 1.0f) 2 else 1
                drawers = true
            }
            ObjectArchetype.Nightstand -> {
                rows = if (bodyTop - bodyBottom > 0.42f) 2 else 1
                columns = 1
                drawers = true
            }
            ObjectArchetype.TvStand -> {
                rows = 1
                columns = (w / 0.45f).roundToInt().coerceIn(2, 5)
                drawers = h < 0.5f
            }
            else -> {
                rows = 1
                columns = if (w > 0.6f) 2 else 1
                drawers = false
            }
        }
        val rowHeight = (bodyTop - bodyBottom) / rows.toFloat()
        for (row in 0 until rows) {
            val y0 = bodyBottom + row.toFloat() * rowHeight
            val y1 = y0 + rowHeight
            segments(-w / 2 + 0.005f, w / 2 - 0.005f, count = columns).forEachIndexed { column, (x0, x1) ->
                box(x0 + 0.003f, x1 - 0.003f, y0 + 0.004f, y1 - 0.004f, d / 2 - 0.022f, d / 2 - 0.01f, FurniturePart.Finish.Front, radius = 0.003f)
                if (drawers) {
                    val centerX = (x0 + x1) / 2
                    val handleY = y0 + rowHeight * 0.62f
                    box(centerX - min(0.06f, (x1 - x0) * 0.2f), centerX + min(0.06f, (x1 - x0) * 0.2f), handleY - 0.007f, handleY + 0.007f, d / 2 - 0.01f, d / 2, FurniturePart.Finish.Metal, radius = 0.003f)
                } else {
                    val handleX = if (column % 2 == 0) x1 - 0.035f else x0 + 0.02f
                    val handleY = if (archetype == ObjectArchetype.WallCabinet) y0 + 0.04f else y1 - rowHeight * 0.25f
                    box(handleX, handleX + 0.015f, handleY - 0.05f, handleY + 0.05f, d / 2 - 0.01f, d / 2, FurniturePart.Finish.Metal, radius = 0.003f)
                }
            }
        }
    }

    // Appliances

    fun refrigerator() {
        box(-w / 2, w / 2, 0.03f, h, -d / 2, d / 2 - 0.03f, FurniturePart.Finish.Body, radius = 0.02f)
        box(-w / 2 + 0.03f, w / 2 - 0.03f, 0f, 0.03f, -d / 2 + 0.03f, d / 2 - 0.06f, FurniturePart.Finish.Rubber)
        val split = if (h > 1.4f) h * 0.38f else 0f
        if (split > 0f) {
            box(-w / 2 + 0.004f, w / 2 - 0.004f, 0.035f, split - 0.004f, d / 2 - 0.03f, d / 2 - 0.013f, FurniturePart.Finish.Front, radius = 0.015f)
            box(-w / 2 + 0.004f, w / 2 - 0.004f, split + 0.004f, h - 0.004f, d / 2 - 0.03f, d / 2 - 0.013f, FurniturePart.Finish.Front, radius = 0.015f)
            box(w / 2 - 0.08f, w / 2 - 0.055f, split + 0.08f, min(split + 0.6f, h - 0.1f), d / 2 - 0.013f, d / 2, FurniturePart.Finish.Chrome, radius = 0.008f)
            box(w / 2 - 0.08f, w / 2 - 0.055f, max(split - 0.35f, 0.1f), split - 0.06f, d / 2 - 0.013f, d / 2, FurniturePart.Finish.Chrome, radius = 0.008f)
        } else {
            box(-w / 2 + 0.004f, w / 2 - 0.004f, 0.035f, h - 0.004f, d / 2 - 0.03f, d / 2 - 0.013f, FurniturePart.Finish.Front, radius = 0.015f)
            box(w / 2 - 0.08f, w / 2 - 0.055f, h * 0.45f, h * 0.85f, d / 2 - 0.013f, d / 2, FurniturePart.Finish.Chrome, radius = 0.008f)
        }
    }

    fun range() {
        box(-w / 2, w / 2, 0f, h - 0.02f, -d / 2, d / 2 - 0.02f, FurniturePart.Finish.Body, radius = 0.01f)
        box(-w / 2 + 0.01f, w / 2 - 0.01f, h - 0.02f, h - 0.006f, -d / 2 + 0.01f, d / 2 - 0.03f, FurniturePart.Finish.DarkGlass, radius = 0.004f)
        val burner = min(w, d) * 0.26f
        for ((sx, sz) in CORNERS) {
            val cx = sx * w / 4
            val cz = sz * d / 4 - 0.01f
            cylinder(FurniturePart.Axis.Y, cx - burner / 2, cx + burner / 2, h - 0.007f, h, cz - burner / 2, cz + burner / 2, FurniturePart.Finish.Soot)
        }
        val doorTop = h * 0.74f
        box(-w / 2 + 0.015f, w / 2 - 0.015f, 0.08f, doorTop, d / 2 - 0.02f, d / 2 - 0.008f, FurniturePart.Finish.Front, radius = 0.008f)
        box(-w / 2 + 0.07f, w / 2 - 0.07f, 0.18f, doorTop - 0.12f, d / 2 - 0.008f, d / 2 - 0.003f, FurniturePart.Finish.DarkGlass, radius = 0.006f)
        box(-w / 2 + 0.07f, w / 2 - 0.07f, doorTop - 0.07f, doorTop - 0.05f, d / 2 - 0.004f, d / 2, FurniturePart.Finish.Chrome, radius = 0.006f)
        box(-w / 2 + 0.015f, w / 2 - 0.015f, doorTop + 0.02f, h - 0.03f, d / 2 - 0.02f, d / 2 - 0.008f, FurniturePart.Finish.Accent)
        val knobY = (doorTop + 0.02f + h - 0.03f) / 2
        for (index in 0 until 4) {
            val x = -w * 0.3f + index.toFloat() * w * 0.2f
            cylinder(FurniturePart.Axis.Z, x - 0.018f, x + 0.018f, knobY - 0.018f, knobY + 0.018f, d / 2 - 0.008f, d / 2, FurniturePart.Finish.Chrome)
        }
    }

    fun washer() {
        box(-w / 2, w / 2, 0.02f, h, -d / 2, d / 2 - 0.01f, FurniturePart.Finish.Body, radius = 0.02f)
        box(-w / 2 + 0.03f, w / 2 - 0.03f, 0f, 0.02f, -d / 2 + 0.03f, d / 2 - 0.05f, FurniturePart.Finish.Rubber)
        box(-w / 2 + 0.01f, w / 2 - 0.01f, h - 0.12f, h - 0.01f, d / 2 - 0.01f, d / 2 - 0.004f, FurniturePart.Finish.Accent, radius = 0.006f)
        val ring = min(w, h) * 0.62f
        val center = h * 0.42f
        cylinder(FurniturePart.Axis.Z, -ring / 2, ring / 2, center - ring / 2, center + ring / 2, d / 2 - 0.01f, d / 2 - 0.002f, FurniturePart.Finish.Chrome)
        val glass = ring * 0.74f
        cylinder(FurniturePart.Axis.Z, -glass / 2, glass / 2, center - glass / 2, center + glass / 2, d / 2 - 0.002f, d / 2, FurniturePart.Finish.DarkGlass)
    }

    fun waterHeater() {
        val diameter = min(w, d) * 0.96f
        cylinder(FurniturePart.Axis.Y, -diameter / 2, diameter / 2, 0.04f, h - 0.04f, -diameter / 2, diameter / 2, FurniturePart.Finish.Body)
        cylinder(FurniturePart.Axis.Y, -diameter * 0.45f, diameter * 0.45f, h - 0.04f, h, -diameter * 0.45f, diameter * 0.45f, FurniturePart.Finish.Metal)
        for (x in floatArrayOf(-diameter * 0.2f, diameter * 0.2f)) {
            cylinder(FurniturePart.Axis.Y, x - 0.015f, x + 0.015f, 0f, 0.04f, -0.015f, 0.015f, FurniturePart.Finish.Metal)
        }
    }

    fun piano() {
        val cabinetDepth = d * 0.45f
        val keyBed: Float = min(0.72f, h - 0.05f)
        box(-w / 2, w / 2, 0f, h, -d / 2, -d / 2 + cabinetDepth, FurniturePart.Finish.Body, radius = 0.01f)
        box(-w / 2 + 0.05f, w / 2 - 0.05f, keyBed - 0.1f, keyBed, -d / 2 + cabinetDepth, d / 2 - 0.01f, FurniturePart.Finish.Body)
        box(-w / 2 + 0.06f, w / 2 - 0.06f, keyBed, keyBed + 0.02f, d / 2 - 0.17f, d / 2 - 0.02f, FurniturePart.Finish.Porcelain)
        box(-w / 2 + 0.06f, w / 2 - 0.06f, keyBed + 0.02f, keyBed + 0.035f, d / 2 - 0.17f, d / 2 - 0.1f, FurniturePart.Finish.Soot)
        for (x in floatArrayOf(-w / 2, w / 2 - 0.05f)) {
            box(x, x + 0.05f, 0f, keyBed + 0.06f, -d / 2 + cabinetDepth, d / 2, FurniturePart.Finish.Body)
        }
    }

    fun television(onStand: Boolean) {
        val panelThickness = min(0.05f, d)
        val screenHeight = min(h, w * 0.6f)
        val hasStand = onStand && h > screenHeight + 0.06f
        val z0 = if (onStand) -panelThickness / 2 else -d / 2
        box(-w / 2, w / 2, h - screenHeight, h, z0, z0 + panelThickness - 0.003f, FurniturePart.Finish.Body, radius = 0.008f)
        box(-w / 2 + 0.012f, w / 2 - 0.012f, h - screenHeight + 0.012f, h - 0.012f, z0 + panelThickness - 0.003f, z0 + panelThickness, FurniturePart.Finish.Screen)
        if (hasStand) {
            box(-0.03f, 0.03f, 0.02f, h - screenHeight + 0.05f, -0.02f, 0.02f, FurniturePart.Finish.Metal)
            box(-w * 0.2f, w * 0.2f, 0f, 0.02f, -min(d / 2, 0.12f), min(d / 2, 0.12f), FurniturePart.Finish.Metal, radius = 0.006f)
        }
    }

    fun builtIn(category: RoomObjectCategory) {
        when (category) {
            RoomObjectCategory.Sink -> {
                box(-w / 2, w / 2, 0.06f, h - 0.04f, -d / 2, d / 2 - 0.022f, FurniturePart.Finish.Body)
                box(-w / 2 + 0.02f, w / 2 - 0.02f, 0f, 0.06f, -d / 2 + 0.02f, d / 2 - 0.06f, FurniturePart.Finish.Accent)
                box(-w / 2, w / 2, h - 0.04f, h, -d / 2, d / 2, FurniturePart.Finish.Top, radius = 0.004f)
                box(-w * 0.32f, w * 0.32f, h - 0.004f, h, -d * 0.22f, d * 0.3f, FurniturePart.Finish.Metal, radius = 0.02f)
                for ((x0, x1) in segments(-w / 2, w / 2, count = if (w > 0.6f) 2 else 1)) {
                    box(x0 + 0.004f, x1 - 0.004f, 0.065f, h - 0.045f, d / 2 - 0.022f, d / 2 - 0.008f, FurniturePart.Finish.Front, radius = 0.003f)
                }
            }
            RoomObjectCategory.Toilet -> {
                val tankHeight = min(0.38f, h * 0.45f)
                val bowlTop = max(h - tankHeight - 0.02f, min(0.38f, h * 0.6f))
                box(-w * 0.45f, w * 0.45f, bowlTop - 0.02f, h, -d / 2, -d / 2 + min(0.2f, d * 0.3f), FurniturePart.Finish.Body, radius = 0.025f)
                box(-w * 0.18f, w * 0.18f, 0f, bowlTop * 0.7f, -d / 2 + 0.12f, d * 0.12f, FurniturePart.Finish.Body, radius = 0.05f)
                cylinder(FurniturePart.Axis.Y, -w * 0.42f, w * 0.42f, bowlTop - 0.2f, bowlTop - 0.02f, -d / 2 + 0.16f, d / 2 - 0.01f, FurniturePart.Finish.Body)
                cylinder(FurniturePart.Axis.Y, -w * 0.44f, w * 0.44f, bowlTop - 0.02f, bowlTop + 0.01f, -d / 2 + 0.16f, d / 2, FurniturePart.Finish.Accent)
            }
            RoomObjectCategory.Bathtub -> {
                val wall = 0.07f
                box(-w / 2, w / 2, 0f, h, -d / 2, -d / 2 + wall, FurniturePart.Finish.Body, radius = 0.02f)
                box(-w / 2, w / 2, 0f, h, d / 2 - wall, d / 2, FurniturePart.Finish.Body, radius = 0.02f)
                box(-w / 2, -w / 2 + wall, 0f, h, -d / 2, d / 2, FurniturePart.Finish.Body, radius = 0.02f)
                box(w / 2 - wall, w / 2, 0f, h, -d / 2, d / 2, FurniturePart.Finish.Body, radius = 0.02f)
                box(-w / 2 + wall, w / 2 - wall, 0f, 0.12f, -d / 2 + wall, d / 2 - wall, FurniturePart.Finish.Body)
            }
            RoomObjectCategory.Dishwasher -> {
                box(-w / 2, w / 2, 0.06f, h, -d / 2, d / 2 - 0.02f, FurniturePart.Finish.Body)
                box(-w / 2 + 0.02f, w / 2 - 0.02f, 0f, 0.06f, -d / 2 + 0.02f, d / 2 - 0.06f, FurniturePart.Finish.Accent)
                box(-w / 2 + 0.004f, w / 2 - 0.004f, 0.065f, h - 0.1f, d / 2 - 0.02f, d / 2 - 0.008f, FurniturePart.Finish.Front, radius = 0.006f)
                box(-w / 2 + 0.004f, w / 2 - 0.004f, h - 0.095f, h - 0.005f, d / 2 - 0.02f, d / 2 - 0.008f, FurniturePart.Finish.Accent, radius = 0.004f)
                box(-w * 0.35f, w * 0.35f, h - 0.13f, h - 0.11f, d / 2 - 0.008f, d / 2, FurniturePart.Finish.Chrome, radius = 0.006f)
            }
            RoomObjectCategory.Fireplace -> {
                box(-w / 2, w / 2, 0f, h - 0.06f, -d / 2, d / 2 - 0.02f, FurniturePart.Finish.Body, radius = 0.005f)
                box(-w / 2, w / 2, h - 0.06f, h, -d / 2, d / 2, FurniturePart.Finish.Top, radius = 0.005f)
                box(-w * 0.3f, w * 0.3f, 0.08f, max(min(h * 0.6f, h - 0.15f), 0.2f), d / 2 - 0.02f, d / 2 - 0.005f, FurniturePart.Finish.Soot)
                box(-w / 2 + 0.02f, w / 2 - 0.02f, 0f, 0.06f, d / 2 - 0.02f, d / 2, FurniturePart.Finish.Accent)
            }
            RoomObjectCategory.Stairs -> {
                val steps = max(2, (h / 0.18f).roundToInt())
                val run = d / steps.toFloat()
                val rise = h / steps.toFloat()
                for (step in 0 until steps) {
                    box(-w / 2, w / 2, 0f, (step + 1) * rise, d / 2 - (step + 1) * run, d / 2 - step.toFloat() * run, FurniturePart.Finish.Body)
                }
            }
            RoomObjectCategory.Stove, RoomObjectCategory.Oven -> {
                box(-w / 2, w / 2, 0f, h, -d / 2, d / 2 - 0.02f, FurniturePart.Finish.Body, radius = 0.008f)
                box(-w / 2 + 0.02f, w / 2 - 0.02f, 0.04f, h - 0.04f, d / 2 - 0.02f, d / 2 - 0.008f, FurniturePart.Finish.Front, radius = 0.006f)
                box(-w / 2 + 0.07f, w / 2 - 0.07f, 0.1f, h - 0.16f, d / 2 - 0.008f, d / 2 - 0.003f, FurniturePart.Finish.DarkGlass)
                box(-w / 2 + 0.07f, w / 2 - 0.07f, h - 0.12f, h - 0.1f, d / 2 - 0.004f, d / 2, FurniturePart.Finish.Chrome)
            }
            RoomObjectCategory.WasherDryer -> {
                washer()
            }
            RoomObjectCategory.Mirror -> {
                val frame = min(0.04f, min(w, h) * 0.08f)
                box(-w / 2, w / 2, 0f, h, -d / 2, d / 2 - 0.004f, FurniturePart.Finish.Body, radius = 0.004f)
                box(-w / 2 + frame, w / 2 - frame, frame, h - frame, d / 2 - 0.004f, d / 2, FurniturePart.Finish.Glass)
            }
            RoomObjectCategory.WallMounted -> {
                val frame = min(0.035f, min(w, h) * 0.08f)
                box(-w / 2, w / 2, 0f, h, -d / 2, d / 2 - 0.003f, FurniturePart.Finish.Body, radius = 0.003f)
                box(-w / 2 + frame, w / 2 - frame, frame, h - frame, d / 2 - 0.003f, d / 2, FurniturePart.Finish.Front)
            }
            RoomObjectCategory.CeilingFixture -> {
                // A canopy at the ceiling, a drop rod, and a shade or fan body at the bottom of the box.
                val shadeHeight = min(h * 0.45f, 0.35f)
                val canopy = min(w, d) * 0.25f
                box(-canopy / 2, canopy / 2, h - 0.03f, h, -canopy / 2, canopy / 2, FurniturePart.Finish.Metal, radius = 0.01f)
                box(-0.008f, 0.008f, shadeHeight, h - 0.03f, -0.008f, 0.008f, FurniturePart.Finish.Metal)
                cylinder(FurniturePart.Axis.Y, -w / 2, w / 2, 0f, shadeHeight, -d / 2, d / 2, FurniturePart.Finish.Body)
            }
            else -> {
                plainBlock()
            }
        }
    }

    // A floor lamp (tall: weighted base, pole, shade) or a table lamp (short: base and shade).
    fun lamp() {
        val shadeHeight = min(h * (if (h > 0.9f) 0.25f else 0.45f), 0.4f)
        val shadeWidth = min(w, d)
        val baseWidth = shadeWidth * (if (h > 0.9f) 0.7f else 0.55f)
        val baseHeight = min(0.04f, h * 0.1f)
        cylinder(FurniturePart.Axis.Y, -baseWidth / 2, baseWidth / 2, 0f, baseHeight, -baseWidth / 2, baseWidth / 2, FurniturePart.Finish.Accent)
        box(-0.012f, 0.012f, baseHeight, h - shadeHeight * 0.6f, -0.012f, 0.012f, FurniturePart.Finish.Metal)
        cylinder(FurniturePart.Axis.Y, -shadeWidth / 2, shadeWidth / 2, h - shadeHeight, h, -shadeWidth / 2, shadeWidth / 2, FurniturePart.Finish.Linen)
    }

    fun plainBlock() {
        box(-w / 2, w / 2, 0f, h, -d / 2, d / 2, FurniturePart.Finish.Body, radius = min(0.03f, minOf(w, h, d) * 0.2f))
    }

    /** Splits a span into equal segments. */
    private fun segments(start: Float, end: Float, count: Int): List<Pair<Float, Float>> {
        if (end <= start || count <= 0) return emptyList()
        val step = (end - start) / count
        return List(count) { start + it * step to start + (it + 1) * step }
    }

    /** Splits a span into segments close to [target] long. */
    private fun segments(start: Float, end: Float, target: Float) = segments(start, end, count = max(1, ((end - start) / target).roundToInt()))

    private fun steps(from: Float, until: Float, by: Float) = generateSequence(from) { it + by }.takeWhile { it < until }

    private fun clamp(value: Float, low: Float, high: Float) = min(max(value, low), high)
}

/** A small deterministic generator, so a room's books look the same every time it's drawn. */
internal class SeededRandom(seed: Long) {
    private var state = seed.toULong() + 0x9E3779B97F4A7C15uL

    fun next(): Float {
        state = state * 6364136223846793005uL + 1442695040888963407uL
        return (state shr 40).toFloat() / (1 shl 24)
    }

    fun next(low: Float, high: Float): Float = low + (high - low) * next()
}

/** A stable 64-bit seed from an identifier. */
internal val String.stableSeed: Long get() = fold(1125899906842597L) { hash, char -> 31 * hash + char.code }
