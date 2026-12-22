package com.safezonear.model

import kotlin.math.cbrt
import kotlin.math.pow
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// What a room looks like: the colors measured from the camera, and shape hints. The 3D model uses
// them so it resembles the real room. None of it feeds the safety analysis.

/** A color in sRGB, components 0…1. */
@Serializable
data class RGBColor(val r: Float, val g: Float, val b: Float) {
    constructor(hex: Int) : this(((hex shr 16) and 0xFF) / 255f, ((hex shr 8) and 0xFF) / 255f, (hex and 0xFF) / 255f)

    val vec: Vec3 get() = Vec3(r, g, b)

    /** Perceived brightness, 0…1. */
    val luminance: Float get() = 0.2126f * r + 0.7152f * g + 0.0722f * b

    val saturation: Float
        get() {
            val high = maxOf(r, g, b)
            return if (high <= 0f) 0f else (high - minOf(r, g, b)) / high
        }

    fun mixed(other: RGBColor, amount: Float): RGBColor {
        val t = amount.coerceIn(0f, 1f)
        return of(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t)
    }

    /** Below 1 darkens, above 1 lightens toward white. */
    fun shaded(factor: Float): RGBColor =
        if (factor <= 1f) of(r * factor, g * factor, b * factor) else mixed(White, factor - 1f)

    /** CIE Lab (D65), for perceptual distances when grouping camera samples. */
    val lab: Vec3
        get() {
            fun linear(c: Float) = if (c <= 0.04045f) c / 12.92f else ((c + 0.055f) / 1.055f).pow(2.4f)
            val lr = linear(r)
            val lg = linear(g)
            val lb = linear(b)
            val x = (0.4124f * lr + 0.3576f * lg + 0.1805f * lb) / 0.95047f
            val y = 0.2126f * lr + 0.7152f * lg + 0.0722f * lb
            val z = (0.0193f * lr + 0.1192f * lg + 0.9505f * lb) / 1.08883f
            fun f(t: Float) = if (t > 0.008856f) cbrt(t) else 7.787f * t + 16f / 116f
            val fx = f(x)
            val fy = f(y)
            val fz = f(z)
            return Vec3(116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
        }

    /** CIE76 color difference; about 2.3 is just noticeable. */
    fun distanceTo(other: RGBColor): Float = lab.distanceTo(other.lab)

    companion object {
        val White = RGBColor(1f, 1f, 1f)

        fun hex(value: Int) = RGBColor((value shr 16 and 0xFF) / 255f, (value shr 8 and 0xFF) / 255f, (value and 0xFF) / 255f)

        fun of(r: Float, g: Float, b: Float) = RGBColor(r.coerceIn(0f, 1f), g.coerceIn(0f, 1f), b.coerceIn(0f, 1f))

        fun fromLab(lab: Vec3): RGBColor {
            val fy = (lab.x + 16) / 116
            val fx = fy + lab.y / 500
            val fz = fy - lab.z / 200
            fun inverse(t: Float) = if (t * t * t > 0.008856f) t * t * t else (t - 16f / 116f) / 7.787f
            val x = inverse(fx) * 0.95047f
            val y = inverse(fy)
            val z = inverse(fz) * 1.08883f
            fun encode(value: Float): Float {
                val c = value.coerceIn(0f, 1f)
                return if (c <= 0.0031308f) 12.92f * c else 1.055f * c.pow(1 / 2.4f) - 0.055f
            }
            return of(
                encode(3.2406f * x - 1.5372f * y - 0.4986f * z),
                encode(-0.9689f * x + 1.8758f * y + 0.0415f * z),
                encode(0.0557f * x - 0.2040f * y + 1.0570f * z),
            )
        }
    }
}

/** What is known about an object's shape beyond its box. */
@Serializable
data class ObjectShapeHints(
    val tableShape: TableShape? = null,
    val tableKind: TableKind? = null,
    val chairKind: ChairKind? = null,
    val chairHasArms: Boolean? = null,
    val chairHasBack: Boolean? = null,
    val chairHasStarBase: Boolean? = null,
    val sofaKind: SofaKind? = null,
    val storageKind: StorageKind? = null,
) {
    @Serializable
    enum class TableShape { @SerialName("rectangular") Rectangular, @SerialName("round") Round, @SerialName("lShaped") LShaped }

    @Serializable
    enum class TableKind { @SerialName("dining") Dining, @SerialName("coffee") Coffee, @SerialName("desk") Desk }

    @Serializable
    enum class ChairKind { @SerialName("dining") Dining, @SerialName("stool") Stool, @SerialName("swivel") Swivel }

    @Serializable
    enum class SofaKind {
        @SerialName("rectangular") Rectangular,
        @SerialName("lShaped") LShaped,
        @SerialName("lShapedExtension") LShapedExtension,
        @SerialName("singleSeat") SingleSeat,
    }

    @Serializable
    enum class StorageKind { @SerialName("cabinet") Cabinet, @SerialName("shelf") Shelf }
}

/** One object's colors. Each is null when too little of that part was seen to measure it. */
@Serializable
data class ObjectAppearance(
    /** The main body: sides, frame, carcass. */
    val body: RGBColor? = null,
    /** The top surface: a table top, a duvet, a counter. */
    val top: RGBColor? = null,
    /** Door and drawer fronts. */
    val front: RGBColor? = null,
    /** Small parts: legs, plinths, trim. */
    val accent: RGBColor? = null,
    /** Upholstery and bedding. */
    val soft: RGBColor? = null,
    /** Further distinct colors seen on the front, such as book spines, most common first. */
    val palette: List<RGBColor> = emptyList(),
    /** How many camera samples it came from; 0 for authored colors. */
    val sampleCount: Int = 0,
) {
    val hasColors: Boolean
        get() = body != null || top != null || front != null || accent != null || soft != null || palette.isNotEmpty()
}

/** Where a photo was taken from: the camera's pose in the room and its lens. */
@Serializable
data class CameraPose(
    /** Camera to room, column-major. The camera looks along its -Z axis with +Y up in the photo. */
    val matrix: List<Float>,
    /** The photo's vertical field of view, degrees. */
    val verticalFovDegrees: Float,
    /** Width over height. */
    val aspectRatio: Float,
) {
    val transform: Mat4 get() = Mat4(matrix.toFloatArray())
}
