package com.safezonear.gl

import android.opengl.GLES11Ext
import android.opengl.GLES30
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import com.google.ar.core.Coordinates2d
import com.google.ar.core.Frame
import com.safezonear.features.review.rgb
import com.safezonear.features.scan.Ray
import com.safezonear.model.Mat4
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.Vec3
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/** One picture from the camera: where it was taken from, in the room's coordinates, and how to draw over it. */
class ArView(private val projection: Mat4, val cameraToRoom: Mat4, val width: Int, val height: Int) {
    val viewProjection: Mat4 = projection * cameraToRoom.rigidInverse()
    val position: Vec3 = cameraToRoom.translation

    /** The line of sight through a point on screen; through the middle by default. */
    fun ray(x: Float = width / 2f, y: Float = height / 2f): Ray {
        val m = projection.m
        val toward = Vec3((2 * x / width - 1 + m[8]) / m[0], (1 - 2 * y / height + m[9]) / m[5], -1f)
        return Ray(position, cameraToRoom.transformDirection(toward).normalized())
    }

    /** Where a point in the room appears on screen; null when it is behind the camera. */
    fun project(point: Vec3): Offset? {
        val m = viewProjection.m
        val w = m[3] * point.x + m[7] * point.y + m[11] * point.z + m[15]
        if (w < 0.05f) return null
        val p = viewProjection.transformPoint(point)
        return Offset((p.x / w + 1) / 2 * width, (1 - p.y / w) / 2 * height)
    }
}

/**
 * Lines and see-through shapes drawn over the camera picture. Positions are in room meters and line
 * widths in pixels, so marks stay readable from across the room.
 */
class ArBatch {
    private var data = FloatArray(8 * 4096)
    private var count = 0
    private var buffer: FloatBuffer = allocate(data.size)
    private var program: Program? = null
    private var array = 0
    private var vertices = 0
    private lateinit var view: ArView

    fun create() {
        program = Program(VERTEX, FRAGMENT)
        val ids = IntArray(1)
        GLES30.glGenVertexArrays(1, ids, 0)
        array = ids[0]
        GLES30.glGenBuffers(1, ids, 0)
        vertices = ids[0]
        GLES30.glBindVertexArray(array)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertices)
        for (index in 0..1) {
            GLES30.glEnableVertexAttribArray(index)
            GLES30.glVertexAttribPointer(index, 4, GLES30.GL_FLOAT, false, 32, index * 16)
        }
        GLES30.glBindVertexArray(0)
    }

    fun destroy() {
        program?.delete()
        program = null
        GLES30.glDeleteVertexArrays(1, intArrayOf(array), 0)
        GLES30.glDeleteBuffers(1, intArrayOf(vertices), 0)
    }

    fun begin(view: ArView) {
        this.view = view
        count = 0
    }

    fun end() {
        val program = program ?: return
        if (count == 0) return
        if (buffer.capacity() < data.size) buffer = allocate(data.size)
        buffer.clear()
        buffer.put(data, 0, count).flip()
        program.use()
        GLES30.glDisable(GLES30.GL_DEPTH_TEST)
        GLES30.glDisable(GLES30.GL_CULL_FACE)
        GLES30.glEnable(GLES30.GL_BLEND)
        GLES30.glBlendFuncSeparate(GLES30.GL_SRC_ALPHA, GLES30.GL_ONE_MINUS_SRC_ALPHA, GLES30.GL_ONE, GLES30.GL_ONE_MINUS_SRC_ALPHA)
        GLES30.glBindVertexArray(array)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, vertices)
        GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, count * 4, buffer, GLES30.GL_STREAM_DRAW)
        GLES30.glDrawArrays(GLES30.GL_TRIANGLES, 0, count / 8)
        GLES30.glBindVertexArray(0)
        GLES30.glDisable(GLES30.GL_BLEND)
    }

    private fun allocate(size: Int) = ByteBuffer.allocateDirect(size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer()

    private fun vertex(x: Float, y: Float, w: Float, color: Color) {
        if (count + 8 > data.size) data = data.copyOf(data.size * 2)
        data[count++] = x
        data[count++] = y
        data[count++] = 0f
        data[count++] = w
        data[count++] = color.red
        data[count++] = color.green
        data[count++] = color.blue
        data[count++] = color.alpha
    }

    private fun clip(point: Vec3): Vec3 {
        val m = view.viewProjection.m
        return Vec3(
            m[0] * point.x + m[4] * point.y + m[8] * point.z + m[12], m[1] * point.x + m[5] * point.y + m[9] * point.z + m[13],
            m[3] * point.x + m[7] * point.y + m[11] * point.z + m[15],
        )
    }

    /** A flat convex shape. */
    fun fill(points: List<Vec3>, color: Color) {
        val clipped = clipToFront(points.map(::clip))
        for (index in 1 until clipped.size - 1) for (p in arrayOf(clipped[0], clipped[index], clipped[index + 1])) vertex(p.x, p.y, p.z, color)
    }

    /** Cuts off the part of a shape that is behind the camera. */
    private fun clipToFront(points: List<Vec3>): List<Vec3> {
        if (points.all { it.z >= NEAR }) return points
        return buildList {
            points.forEachIndexed { index, a ->
                val b = points[(index + 1) % points.size]
                if (a.z >= NEAR) add(a)
                if ((a.z >= NEAR) != (b.z >= NEAR)) add(a + (b - a) * ((NEAR - a.z) / (b.z - a.z)))
            }
        }
    }

    fun line(from: Vec3, to: Vec3, color: Color, width: Float) {
        var a = clip(from)
        var b = clip(to)
        if (a.z < NEAR && b.z < NEAR) return
        if (a.z < NEAR) a += (b - a) * ((NEAR - a.z) / (b.z - a.z))
        if (b.z < NEAR) b += (a - b) * ((NEAR - b.z) / (a.z - b.z))
        val dx = (b.x / b.z - a.x / a.z) * view.width
        val dy = (b.y / b.z - a.y / a.z) * view.height
        val length = hypot(dx, dy)
        if (length < 1e-3f) return
        val nx = -dy / length * width / view.width
        val ny = dx / length * width / view.height
        // Slightly longer than the line, so corners meet.
        val ex = dx / length * width / 2 / view.width
        val ey = dy / length * width / 2 / view.height
        fun corner(p: Vec3, side: Float, end: Float) = vertex(p.x + (nx * side + ex * end) * p.z, p.y + (ny * side + ey * end) * p.z, p.z, color)
        corner(a, 1f, -1f); corner(a, -1f, -1f); corner(b, 1f, 1f)
        corner(b, 1f, 1f); corner(a, -1f, -1f); corner(b, -1f, 1f)
    }

    fun loop(points: List<Vec3>, color: Color, width: Float) = points.forEachIndexed { index, point -> line(point, points[(index + 1) % points.size], color, width) }

    /** A round mark that keeps its size on screen. */
    fun dot(center: Vec3, radius: Float, color: Color) {
        val c = clip(center)
        if (c.z < NEAR) return
        for (step in 0 until DOT_SIDES) {
            vertex(c.x, c.y, c.z, color)
            for (index in step..step + 1) {
                val angle = index * 2 * PI.toFloat() / DOT_SIDES
                vertex(c.x + cos(angle) * radius * 2 / view.width * c.z, c.y + sin(angle) * radius * 2 / view.height * c.z, c.z, color)
            }
        }
    }

    /** A ring lying on the floor. */
    fun ring(center: Vec3, radius: Float, color: Color, width: Float) = loop(
        List(36) { val angle = it * 2 * PI.toFloat() / 36; center + Vec3(cos(angle) * radius, 0f, sin(angle) * radius) }, color, width,
    )

    /** The edges of a box standing at [rect], with its sides lightly filled. */
    fun box(rect: OrientedRect2D, transform: Mat4?, color: Color, width: Float, fill: Float = 0.12f) {
        fun ring(y: Float) = rect.corners.map { Vec3(it.x, y, it.y) }.map { transform?.transformPoint(it) ?: it }
        val bottom = ring(rect.minY)
        val top = ring(rect.maxY)
        val tint = color.copy(alpha = fill)
        fill(top, tint)
        for (index in 0..3) {
            val next = (index + 1) % 4
            fill(listOf(bottom[index], bottom[next], top[next], top[index]), tint)
            line(bottom[index], top[index], color, width)
        }
        loop(bottom, color, width)
        loop(top, color, width)
    }

    private companion object {
        const val NEAR = 0.05f
        const val DOT_SIDES = 20

        const val VERTEX = """#version 300 es
layout(location = 0) in vec4 position;
layout(location = 1) in vec4 color;
out vec4 tint;
void main() { tint = color; gl_Position = position; }"""

        const val FRAGMENT = """#version 300 es
precision mediump float;
in vec4 tint;
out vec4 result;
void main() { result = tint; }"""
    }
}

/** Draws the camera's picture behind everything. */
class CameraBackground {
    private var program: Program? = null
    var texture = 0
        private set
    private val screen = floats(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)
    private val image = floats(0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f)

    private fun floats(vararg values: Float): FloatBuffer = ByteBuffer.allocateDirect(values.size * 4).order(ByteOrder.nativeOrder()).asFloatBuffer().apply { put(values); rewind() }

    fun create() {
        program = Program(VERTEX, FRAGMENT)
        val ids = IntArray(1)
        GLES30.glGenTextures(1, ids, 0)
        texture = ids[0]
        GLES30.glBindTexture(TARGET, texture)
        for ((name, value) in listOf(
            GLES30.GL_TEXTURE_MIN_FILTER to GLES30.GL_LINEAR, GLES30.GL_TEXTURE_MAG_FILTER to GLES30.GL_LINEAR,
            GLES30.GL_TEXTURE_WRAP_S to GLES30.GL_CLAMP_TO_EDGE, GLES30.GL_TEXTURE_WRAP_T to GLES30.GL_CLAMP_TO_EDGE,
        )) GLES30.glTexParameteri(TARGET, name, value)
    }

    fun destroy() {
        program?.delete()
        program = null
        GLES30.glDeleteTextures(1, intArrayOf(texture), 0)
        texture = 0
    }

    fun draw(frame: Frame, isGeometryNew: Boolean) {
        val program = program ?: return
        if (isGeometryNew || frame.hasDisplayGeometryChanged()) {
            screen.rewind()
            image.rewind()
            frame.transformCoordinates2d(Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES, screen, Coordinates2d.TEXTURE_NORMALIZED, image)
        }
        // No picture yet right after starting.
        if (frame.timestamp == 0L) return
        program.use()
        GLES30.glDisable(GLES30.GL_DEPTH_TEST)
        GLES30.glDisable(GLES30.GL_BLEND)
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(TARGET, texture)
        program.sampler("camera", 0)
        GLES30.glBindVertexArray(0)
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, 0)
        screen.rewind()
        image.rewind()
        GLES30.glVertexAttribPointer(0, 2, GLES30.GL_FLOAT, false, 0, screen)
        GLES30.glVertexAttribPointer(1, 2, GLES30.GL_FLOAT, false, 0, image)
        GLES30.glEnableVertexAttribArray(0)
        GLES30.glEnableVertexAttribArray(1)
        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        GLES30.glDisableVertexAttribArray(0)
        GLES30.glDisableVertexAttribArray(1)
    }

    private companion object {
        const val TARGET = GLES11Ext.GL_TEXTURE_EXTERNAL_OES

        const val VERTEX = """#version 300 es
layout(location = 0) in vec2 position;
layout(location = 1) in vec2 coordinate;
out vec2 uv;
void main() { uv = coordinate; gl_Position = vec4(position, 0.0, 1.0); }"""

        const val FRAGMENT = """#version 300 es
#extension GL_OES_EGL_image_external_essl3 : require
precision mediump float;
uniform samplerExternalOES camera;
in vec2 uv;
out vec4 result;
void main() { result = vec4(texture(camera, uv).rgb, 1.0); }"""
    }
}
