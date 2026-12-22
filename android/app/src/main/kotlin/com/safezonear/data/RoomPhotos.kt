package com.safezonear.data

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import java.io.File
import kotlin.math.max

/** Cover photos taken during a scan, as JPEG files in the app's private storage. */
class RoomPhotos(private val directory: File) {
    private val cache = object : LruCache<String, Bitmap>(12 * 1024 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.byteCount
    }

    fun file(spaceId: String) = File(directory, "$spaceId.jpg")

    /** Saves the photo, no larger than 1,600 px on its longest side. */
    fun save(spaceId: String, photo: Bitmap) {
        directory.mkdirs()
        val scale = 1600f / max(photo.width, photo.height)
        val sized = if (scale < 1) Bitmap.createScaledBitmap(photo, (photo.width * scale).toInt(), (photo.height * scale).toInt(), true) else photo
        file(spaceId).outputStream().use { sized.compress(Bitmap.CompressFormat.JPEG, 82, it) }
    }

    /** The photo decoded near [maxPixels] on its longest side, or null if there is none. Slow the first time. */
    fun load(spaceId: String, maxPixels: Int): Bitmap? {
        val key = "$spaceId@$maxPixels"
        cache.get(key)?.let { return it }
        val file = file(spaceId)
        if (!file.exists()) return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        val options = BitmapFactory.Options().apply {
            inSampleSize = 1
            while (max(bounds.outWidth, bounds.outHeight) / (inSampleSize * 2) >= maxPixels) inSampleSize *= 2
        }
        return BitmapFactory.decodeFile(file.path, options)?.also { cache.put(key, it) }
    }

    fun delete(spaceId: String) {
        file(spaceId).delete()
        cache.evictAll()
    }

    fun deleteAll() {
        directory.listFiles()?.forEach { it.delete() }
        cache.evictAll()
    }
}
