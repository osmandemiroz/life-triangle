package com.safezonear.model

import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan
import kotlinx.serialization.Serializable

// Lightweight geometry shared by the safety engine, the simulator, and the renderers. Rooms are
// treated as level (no roll or pitch), so a full 4×4 transform is reduced to an oriented footprint
// on the ground plane plus a vertical extent. Distances are metres; +Y is up.

/**
 * A point or direction on the ground plane (world X, Z). Packed into a `Long`, so the simulator can
 * use it in its inner loop without allocating.
 */
@JvmInline
value class Vec2(val packed: Long) {
    constructor(x: Float, y: Float) : this(
        (x.toRawBits().toLong() shl 32) or (y.toRawBits().toLong() and 0xFFFFFFFFL),
    )

    val x: Float get() = Float.fromBits((packed ushr 32).toInt())
    val y: Float get() = Float.fromBits(packed.toInt())

    operator fun component1() = x
    operator fun component2() = y
    operator fun plus(o: Vec2) = Vec2(x + o.x, y + o.y)
    operator fun minus(o: Vec2) = Vec2(x - o.x, y - o.y)
    operator fun times(s: Float) = Vec2(x * s, y * s)
    operator fun div(s: Float) = Vec2(x / s, y / s)
    operator fun unaryMinus() = Vec2(-x, -y)
    infix fun dot(o: Vec2): Float = x * o.x + y * o.y
    val lengthSquared: Float get() = x * x + y * y
    val length: Float get() = sqrt(lengthSquared)
    fun distanceTo(o: Vec2): Float = (this - o).length

    override fun toString() = "($x, $y)"

    companion object {
        val Zero = Vec2(0f, 0f)
    }
}

/** A double-precision ground-plane vector in an object's own (along, across) frame. */
data class Vec2d(val x: Double, val y: Double) {
    operator fun plus(o: Vec2d) = Vec2d(x + o.x, y + o.y)
    operator fun minus(o: Vec2d) = Vec2d(x - o.x, y - o.y)
    operator fun times(s: Double) = Vec2d(x * s, y * s)
    infix fun dot(o: Vec2d): Double = x * o.x + y * o.y
    val length: Double get() = sqrt(x * x + y * y)

    companion object {
        val Zero = Vec2d(0.0, 0.0)
    }
}

/** A corner in an object's own frame: along, across, and up from its base. */
data class Vec3d(val x: Double, val y: Double, val z: Double)

/** A 3D point or direction. */
@Serializable
data class Vec3(val x: Float = 0f, val y: Float = 0f, val z: Float = 0f) {
    operator fun plus(o: Vec3) = Vec3(x + o.x, y + o.y, z + o.z)
    operator fun minus(o: Vec3) = Vec3(x - o.x, y - o.y, z - o.z)
    operator fun times(s: Float) = Vec3(x * s, y * s, z * s)
    operator fun div(s: Float) = Vec3(x / s, y / s, z / s)
    operator fun unaryMinus() = Vec3(-x, -y, -z)
    infix fun dot(o: Vec3): Float = x * o.x + y * o.y + z * o.z
    infix fun cross(o: Vec3) = Vec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x)
    val length: Float get() = sqrt(x * x + y * y + z * z)
    fun normalized(): Vec3 = length.let { if (it > 1e-9f) this / it else this }
    fun distanceTo(o: Vec3): Float = (this - o).length
    fun horizontalDistanceTo(o: Vec3): Float = Vec2(x - o.x, z - o.z).length

    companion object {
        val Zero = Vec3()
        val Up = Vec3(0f, 1f, 0f)
    }
}

/** A column-major 4×4 matrix, laid out the way OpenGL and ARCore expect. */
class Mat4(val m: FloatArray) {
    constructor() : this(FloatArray(16).also { it[0] = 1f; it[5] = 1f; it[10] = 1f; it[15] = 1f })

    val translation: Vec3 get() = Vec3(m[12], m[13], m[14])
    val axisX: Vec3 get() = Vec3(m[0], m[1], m[2])
    val axisY: Vec3 get() = Vec3(m[4], m[5], m[6])
    val axisZ: Vec3 get() = Vec3(m[8], m[9], m[10])

    /** Rotation about the vertical axis, assuming a level transform. */
    val yaw: Float get() = atan2(m[8], m[10])

    operator fun times(o: Mat4): Mat4 {
        val r = FloatArray(16)
        for (c in 0 until 4) for (row in 0 until 4) {
            r[c * 4 + row] = m[row] * o.m[c * 4] + m[4 + row] * o.m[c * 4 + 1] +
                m[8 + row] * o.m[c * 4 + 2] + m[12 + row] * o.m[c * 4 + 3]
        }
        return Mat4(r)
    }

    fun transformPoint(p: Vec3) = Vec3(
        m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12],
        m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13],
        m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14],
    )

    fun transformDirection(p: Vec3) = Vec3(
        m[0] * p.x + m[4] * p.y + m[8] * p.z,
        m[1] * p.x + m[5] * p.y + m[9] * p.z,
        m[2] * p.x + m[6] * p.y + m[10] * p.z,
    )

    /** The inverse of a rigid transform (rotation and translation only). */
    fun rigidInverse(): Mat4 {
        val r = FloatArray(16)
        for (c in 0 until 3) for (row in 0 until 3) r[c * 4 + row] = m[row * 4 + c]
        val t = translation
        r[12] = -(r[0] * t.x + r[4] * t.y + r[8] * t.z)
        r[13] = -(r[1] * t.x + r[5] * t.y + r[9] * t.z)
        r[14] = -(r[2] * t.x + r[6] * t.y + r[10] * t.z)
        r[15] = 1f
        return Mat4(r)
    }

    companion object {
        fun translation(v: Vec3) = Mat4().also { it.m[12] = v.x; it.m[13] = v.y; it.m[14] = v.z }

        fun scale(v: Vec3) = Mat4().also { it.m[0] = v.x; it.m[5] = v.y; it.m[10] = v.z }

        /** Rotation by [angle] radians about a unit [axis]. */
        fun rotation(angle: Float, axis: Vec3): Mat4 {
            val c = cos(angle)
            val s = sin(angle)
            val t = 1 - c
            val (x, y, z) = axis
            return Mat4(
                floatArrayOf(
                    t * x * x + c, t * x * y + s * z, t * x * z - s * y, 0f,
                    t * x * y - s * z, t * y * y + c, t * y * z + s * x, 0f,
                    t * x * z + s * y, t * y * z - s * x, t * z * z + c, 0f,
                    0f, 0f, 0f, 1f,
                ),
            )
        }

        fun rotationY(angle: Float) = rotation(angle, Vec3.Up)

        fun perspective(verticalFovDegrees: Float, aspect: Float, near: Float, far: Float): Mat4 {
            val f = 1f / kotlin.math.tan(Math.toRadians(verticalFovDegrees.toDouble() / 2)).toFloat()
            val r = FloatArray(16)
            r[0] = f / aspect
            r[5] = f
            r[10] = (far + near) / (near - far)
            r[11] = -1f
            r[14] = 2 * far * near / (near - far)
            return Mat4(r)
        }

        fun orthographic(halfWidth: Float, halfHeight: Float, near: Float, far: Float): Mat4 {
            val r = FloatArray(16)
            r[0] = 1f / halfWidth
            r[5] = 1f / halfHeight
            r[10] = -2f / (far - near)
            r[14] = -(far + near) / (far - near)
            r[15] = 1f
            return Mat4(r)
        }

        /** World-to-camera matrix for a camera at [eye] looking at [target]. */
        fun lookAt(eye: Vec3, target: Vec3, up: Vec3 = Vec3.Up): Mat4 {
            val z = (eye - target).normalized()
            val x = (up cross z).let { if (it.length < 1e-5f) Vec3(1f, 0f, 0f) else it.normalized() }
            val y = z cross x
            return Mat4(
                floatArrayOf(
                    x.x, y.x, z.x, 0f,
                    x.y, y.y, z.y, 0f,
                    x.z, y.z, z.z, 0f,
                    -(x dot eye), -(y dot eye), -(z dot eye), 1f,
                ),
            )
        }
    }
}

/** Full bounding dimensions: width = local X, height = local Y, depth = local Z. */
@Serializable
data class Dimensions3D(val width: Float, val height: Float, val depth: Float)

/**
 * A rectangle on the ground plane, rotated by [yaw], plus a vertical extent. This is the single
 * geometric currency the safety engine reasons about.
 */
@Serializable
data class OrientedRect2D(
    val centerX: Float,
    val centerZ: Float,
    /** Half-extent along the rectangle's local X axis. */
    val halfWidth: Float,
    /** Half-extent along the rectangle's local Z axis. */
    val halfDepth: Float,
    /** Radians. */
    val yaw: Float,
    val minY: Float,
    val maxY: Float,
) {
    val center2: Vec2 get() = Vec2(centerX, centerZ)
    val center: Vec3 get() = Vec3(centerX, (minY + maxY) / 2, centerZ)
    val verticalExtent: Float get() = maxY - minY
    val footprintAreaSquareMeters: Float get() = (halfWidth * 2) * (halfDepth * 2)

    /** The local X axis as a unit vector on the ground plane. */
    val axisX: Vec2 get() = Vec2(cos(yaw), -sin(yaw))

    /** The local Z axis as a unit vector on the ground plane. */
    val axisZ: Vec2 get() = Vec2(sin(yaw), cos(yaw))

    val corners: List<Vec2>
        get() {
            val c = center2
            val wx = axisX * halfWidth
            val wz = axisZ * halfDepth
            return listOf(c - wx - wz, c + wx - wz, c + wx + wz, c - wx + wz)
        }

    /** Expanded outward by [margin] on every side, vertically too. */
    fun expanded(margin: Float) = copy(
        halfWidth = max(0f, halfWidth + margin),
        halfDepth = max(0f, halfDepth + margin),
        minY = minY - margin,
        maxY = maxY + margin,
    )

    /** Inset by [margin] on the ground plane, never inverting. */
    fun inset(margin: Float) = copy(
        halfWidth = max(0.01f, halfWidth - margin),
        halfDepth = max(0.01f, halfDepth - margin),
    )

    fun verticalOverlaps(other: OrientedRect2D) = minY <= other.maxY && maxY >= other.minY

    fun containsPoint(x: Float, z: Float): Boolean {
        val d = Vec2(x - centerX, z - centerZ)
        return abs(d dot axisX) <= halfWidth && abs(d dot axisZ) <= halfDepth
    }

    companion object {
        /** Clamps negative extents, as every footprint built from raw measurements should. */
        fun of(centerX: Float, centerZ: Float, halfWidth: Float, halfDepth: Float, yaw: Float, minY: Float, maxY: Float) =
            OrientedRect2D(centerX, centerZ, max(0f, halfWidth), max(0f, halfDepth), yaw, minY, max(minY, maxY))

        fun of(center: Vec3, dimensions: Dimensions3D, yaw: Float) = of(
            center.x, center.z, dimensions.width / 2, dimensions.depth / 2, yaw,
            center.y - dimensions.height / 2, center.y + dimensions.height / 2,
        )
    }
}
