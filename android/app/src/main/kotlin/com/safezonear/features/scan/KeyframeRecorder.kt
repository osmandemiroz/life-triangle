package com.safezonear.features.scan

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.YuvImage
import android.media.Image
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import com.google.ar.core.Frame
import com.google.ar.core.exceptions.NotYetAvailableException
import com.google.ar.core.exceptions.ResourceExhaustedException
import com.safezonear.model.CameraPose
import com.safezonear.model.Mat4
import com.safezonear.model.RGBColor
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import kotlin.math.abs
import kotlin.math.atan

/** One picture kept from the scan: small for reading colors, with some also kept large for the cover. */
class Keyframe(
    /** The camera's own pose, which its picture and lens values belong to. */
    val cameraToRoom: Mat4,
    /** The pose with the picture turned upright. */
    val uprightToRoom: Mat4,
    private val fx: Float, private val fy: Float, private val cx: Float, private val cy: Float,
    private val imageWidth: Int, private val imageHeight: Int,
    private val width: Int, private val height: Int, private val rgb: ByteArray,
    /** The upright picture as a JPEG, on some of them. */
    var photo: ByteArray?,
    /** Degrees the camera's picture is turned clockwise to stand upright. */
    private val turn: Int,
) {
    private val roomToCamera = cameraToRoom.rigidInverse()
    val position: Vec3 = cameraToRoom.translation

    /** A point in the room as a place in the picture, 0…1 each way, and its distance in front of the camera. */
    fun project(point: Vec3): Pair<Vec2, Float>? {
        val local = roomToCamera.transformPoint(point)
        val depth = -local.z
        if (depth < 0.05f) return null
        return Vec2((fx * local.x / depth + cx) / imageWidth, (cy - fy * local.y / depth) / imageHeight) to depth
    }

    /** The average color of a few pixels around a place in the picture; null outside it. */
    fun color(at: Vec2): RGBColor? {
        val x = (at.x * width).toInt()
        val y = (at.y * height).toInt()
        if (at.x < 0 || at.y < 0 || x < 1 || y < 1 || x >= width - 1 || y >= height - 1) return null
        var r = 0
        var g = 0
        var b = 0
        for (dy in -1..1) for (dx in -1..1) {
            val index = ((y + dy) * width + x + dx) * 3
            r += rgb[index].toInt() and 0xFF
            g += rgb[index + 1].toInt() and 0xFF
            b += rgb[index + 2].toInt() and 0xFF
        }
        return RGBColor(r / 2295f, g / 2295f, b / 2295f)
    }

    /** How the upright photo was taken, with the room's origin moved to [origin]. */
    fun pose(origin: Vec2): CameraPose {
        val isTurned = turn % 180 != 0
        val fov = if (isTurned) 2 * atan(imageWidth / 2f / fx) else 2 * atan(imageHeight / 2f / fy)
        val moved = Mat4.translation(Vec3(-origin.x, 0f, -origin.y)) * uprightToRoom
        return CameraPose(moved.m.toList(), Math.toDegrees(fov.toDouble()).toFloat(), if (isTurned) imageHeight.toFloat() / imageWidth else imageWidth.toFloat() / imageHeight)
    }
}

/**
 * Keeps a picture each time the phone has moved to a new viewpoint. Pictures stay in memory for the
 * length of the scan; only the finished room's cover photo is ever saved.
 */
class KeyframeRecorder {
    var count: Int by mutableIntStateOf(0)
        private set

    private val executor = Executors.newSingleThreadExecutor { Thread(it, "SafeZone keyframes").apply { priority = Thread.MIN_PRIORITY } }
    private val frames = ArrayList<Keyframe>()
    @Volatile private var isBusy = false
    private var last: Mat4? = null
    private var lastTime = 0L
    private var added = 0

    fun keyframes(): List<Keyframe> = synchronized(frames) { frames.toList() }

    fun stop() {
        executor.shutdown()
    }

    /** Called with every frame, on the drawing thread; copies the picture and leaves the work to another. */
    internal fun offer(frame: Frame, cameraToRoom: Mat4, uprightToRoom: Mat4) {
        if (isBusy || frame.timestamp - lastTime < 300_000_000L || !isNewViewpoint(cameraToRoom)) return
        val image = try {
            frame.acquireCameraImage()
        } catch (_: NotYetAvailableException) {
            return
        } catch (_: ResourceExhaustedException) {
            return
        }
        val lens = frame.camera.imageIntrinsics
        val picture = image.use(::Picture)
        last = cameraToRoom
        lastTime = frame.timestamp
        isBusy = true
        val keepsPhoto = added++ % 2 == 0
        val turn = turn(cameraToRoom, uprightToRoom)
        try {
            executor.execute {
                val (width, height, rgb) = picture.small()
                val (fx, fy) = lens.focalLength
                val (cx, cy) = lens.principalPoint
                add(Keyframe(cameraToRoom, uprightToRoom, fx, fy, cx, cy, picture.width, picture.height, width, height, rgb, if (keepsPhoto) picture.jpeg(turn) else null, turn))
                isBusy = false
            }
        } catch (_: RejectedExecutionException) {
            // The scan just ended.
        }
    }

    private fun add(frame: Keyframe) {
        synchronized(frames) {
            frames += frame
            val photos = frames.filter { it.photo != null }
            if (photos.size > MAXIMUM_PHOTOS) photos.forEachIndexed { index, kept -> if (index % 2 == 1) kept.photo = null }
            if (frames.size > MAXIMUM_FRAMES) {
                val thinned = frames.filterIndexed { index, kept -> index % 2 == 0 || kept.photo != null }
                frames.clear()
                frames += thinned
            }
            count = frames.size
        }
    }

    private fun isNewViewpoint(pose: Mat4): Boolean {
        val previous = last ?: return true
        val turned = (pose.axisZ dot previous.axisZ).coerceIn(-1f, 1f)
        return pose.translation.distanceTo(previous.translation) > 0.2f || turned < 0.978f
    }

    /** The camera sits sideways in most phones: compares its "right" with the screen's. */
    private fun turn(camera: Mat4, upright: Mat4): Int {
        val right = camera.rigidInverse().transformDirection(upright.axisX)
        return if (abs(right.x) > abs(right.y)) { if (right.x > 0) 0 else 180 } else if (right.y > 0) 90 else 270
    }

    /** A copy of the camera's picture, which itself has to be given back at once. */
    private class Picture(image: Image) {
        val width = image.width
        val height = image.height
        /** Brightness for every pixel, then V and U together for every 2×2 pixels: the NV21 layout. */
        private val data = ByteArray(width * height * 3 / 2)

        init {
            val (luma, u, v) = image.planes
            for (row in 0 until height) {
                luma.buffer.position(row * luma.rowStride)
                luma.buffer.get(data, row * width, width)
            }
            var index = width * height
            for (row in 0 until height / 2) for (column in 0 until width / 2) {
                data[index++] = v.buffer.get(row * v.rowStride + column * v.pixelStride)
                data[index++] = u.buffer.get(row * u.rowStride + column * u.pixelStride)
            }
        }

        fun small(): Triple<Int, Int, ByteArray> {
            val outWidth = 320
            val outHeight = outWidth * height / width
            val out = ByteArray(outWidth * outHeight * 3)
            var index = 0
            for (oy in 0 until outHeight) for (ox in 0 until outWidth) {
                // The middle of four quarters of the block, to smooth out noise.
                var luma = 0
                for (tap in 0..3) {
                    val x = ((ox + if (tap % 2 == 0) 0.25f else 0.75f) * width / outWidth).toInt()
                    val y = ((oy + if (tap < 2) 0.25f else 0.75f) * height / outHeight).toInt()
                    luma += data[y * width + x].toInt() and 0xFF
                }
                val chroma = width * height + (((oy + 0.5f) * height / outHeight).toInt() / 2) * width + (((ox + 0.5f) * width / outWidth).toInt() / 2) * 2
                val y = luma / 4f
                val v = (data[chroma].toInt() and 0xFF) - 128
                val u = (data[chroma + 1].toInt() and 0xFF) - 128
                out[index++] = (y + 1.402f * v).toInt().coerceIn(0, 255).toByte()
                out[index++] = (y - 0.344f * u - 0.714f * v).toInt().coerceIn(0, 255).toByte()
                out[index++] = (y + 1.772f * u).toInt().coerceIn(0, 255).toByte()
            }
            return Triple(outWidth, outHeight, out)
        }

        fun jpeg(turn: Int): ByteArray {
            val stream = ByteArrayOutputStream()
            YuvImage(data, ImageFormat.NV21, width, height, null).compressToJpeg(android.graphics.Rect(0, 0, width, height), 85, stream)
            if (turn == 0) return stream.toByteArray()
            val flat = BitmapFactory.decodeByteArray(stream.toByteArray(), 0, stream.size())
            val upright = Bitmap.createBitmap(flat, 0, 0, flat.width, flat.height, Matrix().apply { postRotate(turn.toFloat()) }, true)
            return ByteArrayOutputStream().also { upright.compress(Bitmap.CompressFormat.JPEG, 88, it) }.toByteArray()
        }
    }

    private companion object {
        const val MAXIMUM_FRAMES = 48
        const val MAXIMUM_PHOTOS = 14
    }
}
