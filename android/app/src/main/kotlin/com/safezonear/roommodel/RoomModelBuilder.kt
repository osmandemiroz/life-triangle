package com.safezonear.roommodel

import com.safezonear.features.map.polygon
import com.safezonear.gl.Mesh
import com.safezonear.gl.MeshBuilder
import com.safezonear.gl.Surface
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.Mat4
import com.safezonear.model.ObjectAppearance
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.RGBColor
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.roommodel.FurniturePart.Finish
import com.safezonear.safety.RoomOutline
import com.safezonear.simulation.ObjectArchetype
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Builds the meshes for the 3D room: furniture from [FurnitureLayout] in the colors measured from the
 * camera, walls cut around their windows and doors, and the floor. Anything the camera didn't see well
 * enough falls back to a plausible color for that kind of object.
 */
object RoomModelBuilder {
    private const val WALL_THICKNESS = 0.1f
    private val defaultWall = RGBColor.hex(0xEDEAE4)
    private val defaultFloor = RGBColor.hex(0xC8B49A)
    private val trim = Surface(RGBColor.hex(0xF5F4F0), 0.5f)
    private val chrome = Surface(RGBColor.hex(0xD3D6DA), 0.12f, metallic = 1f)
    private val glass = Surface(RGBColor.hex(0xBFD9E6), 0.05f, coat = 1f, opacity = 0.3f)

    // Furniture

    /** One piece of furniture, in its own frame: origin at the measured centre, unturned. */
    fun furniture(item: DetectedRoomObject, archetype: ObjectArchetype, arrangement: FurnitureOrientation.Arrangement): Mesh {
        val size = arrangement.facing.canonicalSize(item.footprint)
        val layout = FurnitureLayout.make(archetype, item.category, item.shapeHints, size, arrangement.cornerSide, item.id.stableSeed)
        val palette = FurnitureColors.of(archetype, item.category, item.appearance)
        val roughness = baseRoughness(archetype)
        val facing = Mat4.rotationY(arrangement.facing.yaw)
        val builder = MeshBuilder()
        for (part in layout.parts) {
            val isFabric = part.finish == Finish.Soft || (part.finish == Finish.Top && archetype == ObjectArchetype.Bed)
            val surface = surface(part, palette, if (isFabric) 0.95f else roughness)
            val place = facing * Mat4.translation(part.center)
            when (val shape = part.shape) {
                is FurniturePart.Shape.Box -> builder.box(if (part.yaw == 0f) place else place * Mat4.rotationY(part.yaw), part.size, surface, shape.cornerRadius)
                // The mesh's cylinder runs along Y: a quarter turn lays it along the axis it needs.
                is FurniturePart.Shape.Cylinder -> when (shape.axis) {
                    FurniturePart.Axis.Y -> builder.cylinder(place, part.size, surface)
                    FurniturePart.Axis.Z -> builder.cylinder(place * Mat4.rotation((PI / 2).toFloat(), Vec3(1f, 0f, 0f)), Vec3(part.size.x, part.size.z, part.size.y), surface)
                    FurniturePart.Axis.X -> builder.cylinder(place * Mat4.rotation((PI / 2).toFloat(), Vec3(0f, 0f, 1f)), Vec3(part.size.y, part.size.x, part.size.z), surface)
                }
            }
        }
        return builder.build()
    }

    private fun surface(part: FurniturePart, palette: FurnitureColors, roughness: Float): Surface = when (part.finish) {
        Finish.Body -> Surface(palette.body, roughness)
        Finish.Top -> Surface(palette.top, roughness)
        Finish.Front -> Surface(palette.front, roughness)
        Finish.Accent -> Surface(palette.accent, roughness)
        Finish.Soft -> Surface(palette.soft, roughness)
        Finish.Book -> Surface(palette.books[part.book % palette.books.size], 0.75f)
        Finish.Linen -> Surface(RGBColor.hex(0xF1EEE8), 0.95f)
        Finish.Metal -> Surface(RGBColor.hex(0x8E9196), 0.35f, metallic = 0.85f)
        Finish.Chrome -> chrome
        Finish.DarkGlass -> Surface(RGBColor.hex(0x121416), 0.06f, coat = 1f)
        Finish.Screen -> Surface(RGBColor.hex(0x0A0E14), 0.06f, coat = 1f)
        Finish.Glass -> glass
        Finish.Porcelain -> Surface(RGBColor.hex(0xF4F4F2), 0.18f, coat = 0.6f)
        Finish.Rubber -> Surface(RGBColor.hex(0x1C1C1E), 0.9f)
        Finish.Soot -> Surface(RGBColor.hex(0x141210), 1f)
    }

    private fun baseRoughness(archetype: ObjectArchetype) = when (archetype) {
        ObjectArchetype.Sofa, ObjectArchetype.Bed, ObjectArchetype.Crib -> 0.9f
        ObjectArchetype.Refrigerator, ObjectArchetype.Range, ObjectArchetype.Washer, ObjectArchetype.WaterHeater -> 0.32f
        ObjectArchetype.Television, ObjectArchetype.WallTelevision, ObjectArchetype.Piano -> 0.25f
        ObjectArchetype.OfficeChair -> 0.7f
        else -> 0.6f
    }

    // Walls, windows, doors

    /** The horizontal direction a wall faces into the room. */
    fun inwardNormal(wall: OrientedRect2D, walls: List<OrientedRect2D>, roomCenter: Vec2): Vec2 = RoomOutline.inward(wall, walls, roomCenter)

    /** Windows, doors, and openings that sit in this wall. */
    fun holes(wall: DetectedSurface, surfaces: List<DetectedSurface>): List<DetectedSurface> = surfaces.filter { surface ->
        if (surface.kind != RoomSurfaceKind.Window && !surface.kind.isDoor && surface.kind != RoomSurfaceKind.Opening) return@filter false
        val f = surface.footprint
        val w = wall.footprint
        val offset = f.center2 - w.center2
        abs(f.axisX dot w.axisX) > 0.9f && abs(offset dot w.axisZ) < 0.25f && abs(offset dot w.axisX) < w.halfWidth + 0.1f
    }

    private class Span(val u0: Float, val u1: Float, val y0: Float, val y1: Float)

    /**
     * A wall with holes left where its windows, doors, and openings are, plus what fills them, in room
     * coordinates. The measured line is the wall's surface, so the wall is drawn behind it, away from
     * [inward]: its face is where the room really ends, and furniture against it doesn't sink into it.
     */
    fun wall(wall: DetectedSurface, holes: List<DetectedSurface>, inward: Vec2): Mesh {
        val f = wall.footprint
        val length = f.halfWidth
        val behind = inward * (-WALL_THICKNESS / 2)
        val shift = Mat4.translation(Vec3(behind.x, 0f, behind.y))
        val surface = Surface(wall.color ?: defaultWall, 0.92f)
        val builder = MeshBuilder()

        // Each hole as a span along the wall and a height range, merged where they overlap.
        val spans = mutableListOf<Span>()
        holes.mapNotNull { hole ->
            val u = (hole.footprint.center2 - f.center2) dot f.axisX
            val u0 = max(u - hole.footprint.halfWidth, -length)
            val u1 = min(u + hole.footprint.halfWidth, length)
            if (u1 - u0 <= 0.05f) null else Span(u0, u1, max(hole.footprint.minY, f.minY), min(hole.footprint.maxY, f.maxY))
        }.sortedBy { it.u0 }.forEach { span ->
            val last = spans.lastOrNull()
            if (last != null && span.u0 < last.u1) spans[spans.lastIndex] = Span(last.u0, max(last.u1, span.u1), min(last.y0, span.y0), max(last.y1, span.y1)) else spans += span
        }

        fun piece(u0: Float, u1: Float, y0: Float, y1: Float) {
            if (u1 - u0 <= 0.01f || y1 - y0 <= 0.01f) return
            val center = f.center2 + f.axisX * ((u0 + u1) / 2)
            builder.box(shift * Mat4.translation(Vec3(center.x, (y0 + y1) / 2, center.y)) * Mat4.rotationY(f.yaw), Vec3(u1 - u0, y1 - y0, WALL_THICKNESS), surface)
        }
        var cursor = -length
        for (span in spans) {
            piece(cursor, span.u0, f.minY, f.maxY)
            piece(span.u0, span.u1, f.minY, span.y0)
            piece(span.u0, span.u1, span.y1, f.maxY)
            cursor = span.u1
        }
        piece(cursor, length, f.minY, f.maxY)

        holes.forEach { opening(builder, it, shift) }
        return builder.build()
    }

    /** A window or a closed door that isn't part of any measured wall. */
    fun freestanding(surface: DetectedSurface): Mesh? = if (surface.kind != RoomSurfaceKind.Window && surface.kind != RoomSurfaceKind.Door) null else MeshBuilder().also { opening(it, surface, Mat4()) }.build()

    private fun opening(builder: MeshBuilder, surface: DetectedSurface, shift: Mat4) {
        val f = surface.footprint
        val place = shift * Mat4.translation(f.center) * Mat4.rotationY(f.yaw)
        fun box(width: Float, height: Float, depth: Float, x: Float, y: Float, z: Float, finish: Surface, radius: Float = 0f) = builder.box(place * Mat4.translation(Vec3(x, y, z)), Vec3(width, height, depth), finish, radius)
        when (surface.kind) {
            RoomSurfaceKind.Window -> {
                val width = max(f.halfWidth * 2, 0.1f)
                val height = max(f.verticalExtent, 0.1f)
                val bar = 0.05f
                box(width, height, 0.015f, 0f, 0f, 0f, glass)
                box(width, bar, 0.12f, 0f, height / 2 - bar / 2, 0f, trim)
                box(width, bar, 0.12f, 0f, -height / 2 + bar / 2, 0f, trim)
                box(bar, height, 0.12f, -width / 2 + bar / 2, 0f, 0f, trim)
                box(bar, height, 0.12f, width / 2 - bar / 2, 0f, 0f, trim)
                box(bar * 0.6f, height, 0.06f, 0f, 0f, 0f, trim)
            }
            RoomSurfaceKind.Door -> {
                val width = max(f.halfWidth * 2, 0.3f)
                val height = max(f.verticalExtent, 0.5f)
                box(width - 0.02f, height - 0.01f, 0.045f, 0f, 0f, 0f, Surface(surface.color ?: defaultWall, 0.55f), 0.004f)
                box(width + 0.1f, 0.05f, 0.13f, 0f, height / 2 - 0.025f, 0f, trim)
                box(0.05f, height, 0.13f, -width / 2 + 0.025f, 0f, 0f, trim)
                box(0.05f, height, 0.13f, width / 2 - 0.025f, 0f, 0f, trim)
                for (side in floatArrayOf(-1f, 1f)) box(0.12f, 0.02f, 0.02f, width / 2 - 0.14f, -height / 2 + 1f, side * 0.035f, chrome, 0.008f)
            }
            else -> Unit
        }
    }

    // Floor

    /** The floor and the slab under it, so the room reads as a model, in room coordinates. */
    fun floor(footprint: OrientedRect2D, color: RGBColor?): Mesh {
        val width = max(footprint.halfWidth * 2, 0.5f)
        val depth = max(footprint.halfDepth * 2, 0.5f)
        val base = color ?: defaultFloor
        val place = Mat4.translation(Vec3(footprint.centerX, footprint.maxY, footprint.centerZ)) * Mat4.rotationY(footprint.yaw)
        return MeshBuilder().apply {
            box(place * Mat4.translation(Vec3(0f, -0.004f, 0f)), Vec3(width, 0.008f, depth), Surface(base, 0.7f))
            box(place * Mat4.translation(Vec3(0f, -0.066f, 0f)), Vec3(width + 0.1f, 0.12f, depth + 0.1f), Surface(base.shaded(0.62f), 0.9f), 0.02f)
        }.build()
    }

    /** A flat patch just above the floor, for the glow under a hazard. */
    fun glow(footprint: OrientedRect2D): Mesh {
        val x = footprint.halfWidth + 0.08f
        val z = footprint.halfDepth + 0.08f
        val r = min(0.08f, min(x, z) * 0.5f)
        val corners = listOf(Vec2(x - r, z - r) to 0, Vec2(-x + r, z - r) to 1, Vec2(-x + r, -z + r) to 2, Vec2(x - r, -z + r) to 3)
        // Counter-clockwise seen from above means turning from +X toward -Z, so walk the outline backwards.
        val outline = corners.flatMap { (center, quarter) ->
            (0..5).map { step ->
                val angle = (quarter + step / 5f) * (PI / 2).toFloat()
                Vec3(center.x + r * kotlin.math.cos(angle), 0f, center.y + r * kotlin.math.sin(angle))
            }
        }.reversed()
        return MeshBuilder().apply { polygon(Mat4(), outline, Surface(RGBColor.White, 1f)) }.build()
    }
}

/** The color for every finish of one object: measured where the camera saw it, otherwise a plausible default. */
data class FurnitureColors(val body: RGBColor, val top: RGBColor = body, val front: RGBColor = body, val accent: RGBColor = body.shaded(0.72f), val soft: RGBColor = body, val books: List<RGBColor> = defaultBooks) {
    companion object {
        private val defaultBooks = listOf(0x8C3B32, 0x2F4F6F, 0xC9A66B, 0x3F6B4E, 0xE6E0D4).map(RGBColor::hex)

        fun of(archetype: ObjectArchetype, category: RoomObjectCategory, appearance: ObjectAppearance?): FurnitureColors {
            val fallback = defaults(archetype, category)
            if (appearance == null || !appearance.hasColors) return fallback
            val hasBedding = archetype == ObjectArchetype.Bed || archetype == ObjectArchetype.Crib
            val base = appearance.body ?: appearance.front ?: appearance.soft ?: appearance.top ?: fallback.body
            return FurnitureColors(
                body = base,
                top = appearance.top ?: if (hasBedding) fallback.top else base,
                front = appearance.front ?: base,
                accent = appearance.accent ?: (appearance.top ?: base).shaded(0.78f),
                soft = appearance.soft ?: if (hasBedding) fallback.soft else base,
                books = appearance.palette.ifEmpty { fallback.books },
            )
        }

        private fun defaults(archetype: ObjectArchetype, category: RoomObjectCategory): FurnitureColors {
            fun c(hex: Int) = RGBColor.hex(hex)
            val oak = c(0xB08A62)
            return when (archetype) {
                ObjectArchetype.Sofa -> FurnitureColors(c(0x8E9196), accent = c(0x4A3A2E), soft = c(0x9EA1A6))
                ObjectArchetype.OfficeChair -> FurnitureColors(c(0x2A2C30), top = c(0x33363B), accent = c(0x3A3C40))
                ObjectArchetype.Bed -> FurnitureColors(c(0xA58468), top = c(0xE4DED4), accent = c(0x6E5643), soft = c(0xF4F1EC))
                ObjectArchetype.Crib -> FurnitureColors(c(0xF1EEE8), top = c(0xE4DED4), soft = c(0xF4F1EC))
                ObjectArchetype.Refrigerator, ObjectArchetype.Range, ObjectArchetype.Washer, ObjectArchetype.WaterHeater -> FurnitureColors(c(0xE6E7E9), front = c(0xEEEFF1), accent = c(0x4A4D52))
                ObjectArchetype.Television, ObjectArchetype.WallTelevision -> FurnitureColors(c(0x141518))
                ObjectArchetype.Piano -> FurnitureColors(c(0x17130F))
                ObjectArchetype.DisplayCabinet -> FurnitureColors(c(0x8F6E50))
                ObjectArchetype.UnknownObject -> FurnitureColors(c(0x9EA3A8))
                ObjectArchetype.BuiltIn -> when (category) {
                    RoomObjectCategory.Toilet, RoomObjectCategory.Bathtub -> FurnitureColors(c(0xF4F4F2), accent = c(0xEDEDEA))
                    RoomObjectCategory.Sink -> FurnitureColors(c(0xEDEBE6), top = c(0xD8D4CC))
                    RoomObjectCategory.Fireplace -> FurnitureColors(c(0xC9C1B5), top = c(0x9C8B78))
                    RoomObjectCategory.Dishwasher, RoomObjectCategory.Stove, RoomObjectCategory.Oven, RoomObjectCategory.WasherDryer -> FurnitureColors(c(0xE6E7E9), accent = c(0x4A4D52))
                    RoomObjectCategory.Stairs -> FurnitureColors(oak)
                    else -> FurnitureColors(c(0xC4C6C9))
                }
                else -> FurnitureColors(oak, front = c(0xB9946C))
            }
        }
    }
}
