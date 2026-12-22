package com.safezonear.services

import android.content.Context
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import com.safezonear.data.Settings
import kotlin.math.roundToInt

/** Vibration beyond ordinary taps: the drill's step changes and the simulator's rumble. */
class Haptics(context: Context) {
    private val vibrator: Vibrator? = runCatching {
        if (Build.VERSION.SDK_INT >= 31) context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        else @Suppress("DEPRECATION") (context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator)
    }.getOrNull()?.takeIf { it.hasVibrator() }

    private var isRumbling = false

    /** A single strong pulse for step changes in the drill. Not used for routine feedback. */
    fun criticalPulse() = play(VibrationEffect.createOneShot(90, 255))

    /** A short sharp tap. */
    fun tick() = play(
        if (Build.VERSION.SDK_INT >= 29) VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK) else VibrationEffect.createOneShot(18, 160),
    )

    /**
     * Rumbles for [duration] seconds, as strong as [strength] (0–1) says at each moment, with a hard
     * knock at each of [impacts]. The whole pattern is handed to the system at once, so it stays in
     * step with the picture without any work per frame.
     */
    fun rumble(duration: Double, impacts: List<Double> = emptyList(), strength: (Double) -> Float) {
        if (vibrator == null || !Settings.hapticsEnabled) return
        val steps = (duration * 1000 / STEP_MS).toInt().coerceIn(1, 1200)
        val knocks = impacts.map { (it * 1000 / STEP_MS).toInt() }.toSet()
        val amplitudes = IntArray(steps) { index ->
            if (index in knocks) 255 else (strength(index * STEP_MS / 1000.0).coerceIn(0f, 1f) * 200).roundToInt()
        }
        val effect = if (vibrator.hasAmplitudeControl()) VibrationEffect.createWaveform(LongArray(steps) { STEP_MS }, amplitudes, -1)
        // Without amplitude control, only the strong moments buzz.
        else VibrationEffect.createWaveform(LongArray(steps) { STEP_MS }, IntArray(steps) { if (amplitudes[it] > 90) VibrationEffect.DEFAULT_AMPLITUDE else 0 }, -1)
        play(effect)
        isRumbling = true
    }

    fun stop() {
        if (isRumbling) vibrator?.cancel()
        isRumbling = false
    }

    private fun play(effect: VibrationEffect) {
        if (!Settings.hapticsEnabled) return
        runCatching {
            if (Build.VERSION.SDK_INT >= 33) vibrator?.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_MEDIA)) else vibrator?.vibrate(effect)
        }
    }

    private companion object {
        const val STEP_MS = 40L
    }
}
