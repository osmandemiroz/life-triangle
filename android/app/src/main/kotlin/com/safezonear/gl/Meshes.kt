package com.safezonear.gl

import androidx.compose.ui.unit.coerceAtMost
import com.safezonear.model.Mat4
import com.safezonear.model.RGBColor
import com.safezonear.model.Vec3
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.IntBuffer
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.tan
import kotlinx.coroutines.flow.first

/** How a surface looks: its color, how it reflects, and how see-through it is. */
data class Surface(val color: RGBColor, val roughness: Float = 0.6f, val metallic: Float = 0f, val coat: Float = 0f, val opacity: Float = 1f)

/**
 * Triangles ready for the GPU: position, normal, color (alpha is opacity), and material bytes
 * (roughness, metallic, clear coat). See-through triangles come last, so they can be blended.
 */
class Mesh(val vertices: ByteBuffer, val indices: IntBuffer, val opaqueCount: Int, val glassCount: Int) {
    companion object {
        const val STRIDE = 32
    }
}

/** Builds one mesh out of many simple solids, so a whole piece of furniture is a single draw call. */
class MeshBuilder {
    private var floats = FloatArray(1024 * 6)
    private var bytes = ByteArray(1024 * 8)
    private var vertexCount = 0
    private val opaque = IndexList()
    private val glass = IndexList()

    private class IndexList {
        var values = IntArray(4096)
        var count = 0

        fun add(index: Int) {
            if (count == values.size) values = values.copyOf(count * 2)
            values[count++] = index
        }
    }

    private fun vertex(transform: Mat4, position: Vec3, normal: Vec3, surface: Surface): Int {
        if ((vertexCount + 1) * 6 > floats.size) {
            floats = floats.copyOf(floats.size * 2)
            bytes = bytes.copyOf(bytes.size * 2)
        }
        val p = transform.transformPoint(position)
        val n = transform.transformDirection(normal).normalized()
        var f = vertexCount * 6
        floats[f++] = p.x; floats[f++] = p.y; floats[f++] = p.z
        floats[f++] = n.x; floats[f++] = n.y; floats[f] = n.z
        fun byte(value: Float) = (value.coerceIn(0f, 1f) * 255 + 0.5f).toInt().toByte()
        var b = vertexCount * 8
        bytes[b++] = byte(surface.color.r); bytes[b++] = byte(surface.color.g); bytes[b++] = byte(surface.color.b); bytes[b++] = byte(surface.opacity)
        bytes[b++] = byte(surface.roughness); bytes[b++] = byte(surface.metallic); bytes[b++] = byte(surface.coat); bytes[b] = 0
        return vertexCount++
    }

    private fun triangle(surface: Surface, a: Int, b: Int, c: Int) {
        val list = if (surface.opacity < 1f) glass else opaque
        list.add(a); list.add(b); list.add(c)
    }

    private class Face(val normal: Vec3, val u: Vec3, val v: Vec3)

    /** A box centred on the transform's origin, with softly rounded edges when [radius] is above zero. */
    fun box(transform: Mat4, size: Vec3, surface: Surface, radius: Float = 0f) {
        val half = size / 2f
        val r = radius.coerceAtMost(minOf(half.x, half.y, half.z) * 0.98f)
        if (r < 0.0015f) {
            for (face in FACES) {
                val center = scaled(face.normal, half)
                val du = scaled(face.u, half)
                val dv = scaled(face.v, half)
                val a = vertex(transform, center - du - dv, face.normal, surface)
                vertex(transform, center + du - dv, face.normal, surface)
                vertex(transform, center + du + dv, face.normal, surface)
                vertex(transform, center - du + dv, face.normal, surface)
                triangle(surface, a, a + 1, a + 2)
                triangle(surface, a, a + 2, a + 3)
            }
            return
        }
        // Each face is a grid that curls over its edges: points past the flat part are pushed onto a
        // sphere around the nearest inner corner, which also gives them smooth normals.
        val inner = Vec3(half.x - r, half.y - r, half.z - r)
        val offsets = if (r < 0.014f) COARSE else FINE
        val steps = offsets.size
        for (face in FACES) {
            val innerU = abs(face.u dot inner)
            val innerV = abs(face.v dot inner)
            val innerN = abs(face.normal dot inner)
            fun along(index: Int, extent: Float) = if (index < steps) -extent - r * offsets[steps - 1 - index] else extent + r * offsets[index - steps]
            val side = steps * 2
            var first = -1
            for (row in 0 until side) for (column in 0 until side) {
                val u = along(column, innerU)
                val v = along(row, innerV)
                val anchor = face.u * u.coerceIn(-innerU, innerU) + face.v * v.coerceIn(-innerV, innerV) + face.normal * innerN
                val normal = (face.u * u + face.v * v + face.normal * (innerN + r) - anchor).normalized()
                val index = vertex(transform, anchor + normal * r, normal, surface)
                if (first < 0) first = index
            }
            for (row in 0 until side - 1) for (column in 0 until side - 1) {
                val a = first + row * side + column
                triangle(surface, a, a + 1, a + side + 1)
                triangle(surface, a, a + side + 1, a + side)
            }
        }
    }

    /** A cylinder along the transform's Y axis; elliptic when the cross-section sizes differ. */
    fun cylinder(transform: Mat4, size: Vec3, surface: Surface, sides: Int = 28) {
        val half = size / 2f
        var ring = -1
        for (i in 0..sides) {
            val angle = (2 * PI * i / sides).toFloat()
            val x = cos(angle)
            val z = sin(angle)
            val normal = Vec3(x / half.x, 0f, z / half.z).normalized()
            val bottom = vertex(transform, Vec3(x * half.x, -half.y, z * half.z), normal, surface)
            vertex(transform, Vec3(x * half.x, half.y, z * half.z), normal, surface)
            if (ring < 0) ring = bottom
        }
        for (i in 0 until sides) {
            val a = ring + i * 2
            triangle(surface, a, a + 1, a + 3)
            triangle(surface, a, a + 3, a + 2)
        }
        for (end in intArrayOf(-1, 1)) {
            val normal = Vec3(0f, end.toFloat(), 0f)
            val center = vertex(transform, Vec3(0f, half.y * end, 0f), normal, surface)
            for (i in 0..sides) {
                val angle = (2 * PI * i / sides).toFloat()
                vertex(transform, Vec3(cos(angle) * half.x, half.y * end, sin(angle) * half.z), normal, surface)
            }
            for (i in 1..sides) if (end > 0) triangle(surface, center, center + i + 1, center + i) else triangle(surface, center, center + i, center + i + 1)
        }
    }

    /** A flat polygon on the transform's XZ plane, facing up. Points run counter-clockwise seen from above. */
    fun polygon(transform: Mat4, points: List<Vec3>, surface: Surface) {
        if (points.size < 3) return
        val first = points.map { vertex(transform, it, Vec3.Up, surface) }.first()
        for (i in 1 until points.size - 1) triangle(surface, first, first + i, first + i + 1)
    }

    fun build(): Mesh {
        val vertices = ByteBuffer.allocateDirect(vertexCount * Mesh.STRIDE).order(ByteOrder.nativeOrder())
        for (i in 0 until vertexCount) {
            for (k in 0 until 6) vertices.putFloat(floats[i * 6 + k])
            vertices.put(bytes, i * 8, 8)
        }
        vertices.rewind()
        val indices = ByteBuffer.allocateDirect((opaque.count + glass.count) * 4).order(ByteOrder.nativeOrder()).asIntBuffer()
        indices.put(opaque.values, 0, opaque.count).put(glass.values, 0, glass.count).rewind()
        return Mesh(vertices, indices, opaque.count, glass.count)
    }

    private companion object {
        val FACES = listOf(
            Face(Vec3(1f, 0f, 0f), Vec3(0f, 0f, -1f), Vec3(0f, 1f, 0f)),
            Face(Vec3(-1f, 0f, 0f), Vec3(0f, 0f, 1f), Vec3(0f, 1f, 0f)),
            Face(Vec3(0f, 1f, 0f), Vec3(1f, 0f, 0f), Vec3(0f, 0f, -1f)),
            Face(Vec3(0f, -1f, 0f), Vec3(1f, 0f, 0f), Vec3(0f, 0f, 1f)),
            Face(Vec3(0f, 0f, 1f), Vec3(1f, 0f, 0f), Vec3(0f, 1f, 0f)),
            Face(Vec3(0f, 0f, -1f), Vec3(-1f, 0f, 0f), Vec3(0f, 1f, 0f)),
        )

        /** Where the grid lines of a rounded edge fall, in radii past the flat part. */
        val COARSE = floatArrayOf(0f, 1f)
        val FINE = floatArrayOf(0f, tan(PI / 12).toFloat(), tan(PI / 6).toFloat(), 1f)

        fun scaled(axis: Vec3, by: Vec3) = Vec3(axis.x * by.x, axis.y * by.y, axis.z * by.z)
        fun abs(value: Float) = kotlin.math.abs(value)
    }
}
