package com.safezonear.services

import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** The phone's flashlight. */
class Torch(context: Context) {
    private val cameras = context.getSystemService(CameraManager::class.java)
    private val id: String? = if (!context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_FLASH)) null else runCatching {
        cameras.cameraIdList.filter { cameras.getCameraCharacteristics(it).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true }
            .let { flashes -> flashes.firstOrNull { cameras.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK } ?: flashes.firstOrNull() }
    }.getOrNull()

    val isAvailable: Boolean get() = id != null

    fun set(on: Boolean) {
        val id = id ?: return
        // Another app may be using the camera; the light simply stays off then.
        runCatching { cameras.setTorchMode(id, on) }.onFailure { AppLog.emergency("Could not switch the flashlight", it) }
    }
}

/** Ways to be found when trapped: a steady light, a flashing SOS, and three loud blasts on repeat. */
class EmergencySignals(private val torch: Torch) {
    enum class Light { Off, Steady, Sos }

    var light: Light by mutableStateOf(Light.Off)
        private set
    var isSoundOn: Boolean by mutableStateOf(false)
        private set

    val isTorchAvailable: Boolean get() = torch.isAvailable

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private var flashing: Job? = null
    private var track: AudioTrack? = null

    fun toggleLight(mode: Light) = show(if (light == mode) Light.Off else mode)

    private fun show(mode: Light) {
        val previous = flashing
        flashing = null
        previous?.cancel()
        light = mode
        if (mode != Light.Sos) {
            torch.set(mode == Light.Steady)
            return
        }
        flashing = scope.launch {
            previous?.join()
            while (isActive) {
                for ((on, units) in MorseSos.pattern) {
                    torch.set(on)
                    delay(MorseSos.UNIT_MS * units)
                }
            }
        }
    }

    fun toggleSound() = if (isSoundOn) stopSound() else startSound()

    private fun startSound() {
        try {
            val samples = SignalTone.samples()
            val format = AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(SignalTone.SAMPLE_RATE).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build()
            // An alarm sounds even when the ringer is silenced.
            val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            val player = AudioTrack.Builder().setAudioAttributes(attributes).setAudioFormat(format).setTransferMode(AudioTrack.MODE_STATIC).setBufferSizeInBytes(samples.size * 2).build()
            player.write(samples, 0, samples.size)
            player.setLoopPoints(0, samples.size, -1)
            player.play()
            track = player
            isSoundOn = true
        } catch (error: Exception) {
            AppLog.emergency("Could not start the signal sound", error)
            stopSound()
        }
    }

    private fun stopSound() {
        track?.let { player -> runCatching { player.pause(); player.flush() }; player.release() }
        track = null
        isSoundOn = false
    }

    /** Everything off, when Earthquake Mode closes. */
    fun stopAll() {
        if (light != Light.Off) show(Light.Off)
        if (isSoundOn) stopSound()
    }
}

/** SOS in Morse code: a dot is one unit, a dash three, and gaps are one, three, and seven. */
object MorseSos {
    const val UNIT_MS = 250L

    /** (light on, length in units), in order. */
    val pattern: List<Pair<Boolean, Int>> = letter(1, 3) + letter(3, 3) + letter(1, 7)

    private fun letter(mark: Int, gapAfter: Int) = (0 until 3).flatMap { listOf(true to mark, false to if (it == 2) gapAfter else 1) }
}

/** Three blasts near 3 kHz, where hearing is most sensitive, then a pause to listen. */
object SignalTone {
    const val SAMPLE_RATE = 44_100
    const val BLAST = 0.5
    const val GAP = 0.25
    const val PAUSE = 1.5

    fun samples(): ShortArray {
        val fade = 0.01
        var phase = 0.0
        return ShortArray(((3 * BLAST + 2 * GAP + PAUSE) * SAMPLE_RATE).toInt()) { frame ->
            val t = frame.toDouble() / SAMPLE_RATE
            val blast = (t / (BLAST + GAP)).toInt()
            val into = t - blast * (BLAST + GAP)
            if (blast >= 3 || into >= BLAST) 0
            else {
                phase += 2 * PI * (3000 + 250 * sin(2 * PI * 9 * t)) / SAMPLE_RATE
                // Short ramps at each edge, so blasts start and stop without clicks.
                val envelope = min(1.0, min(into / fade, (BLAST - into) / fade))
                (0.95 * envelope * sin(phase) * Short.MAX_VALUE).toInt().toShort()
            }
        }
    }
}
