package com.safezonear.features.quake

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.safezonear.R
import com.safezonear.model.RGBColor
import com.safezonear.services.Haptics
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.FloorAmplification
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.PlaybackEvent
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakeReport
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.simulation.QuakeScenario
import com.safezonear.simulation.ShakingIntensity
import com.safezonear.tr
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext

/** The simulator's state: choosing an earthquake, running it, playing it back, and the results. */
@Stable
class QuakeLabModel(
    input: QuakeRoomInput,
    /** Whether the user has answered the building questions (demo rooms come pre-answered). */
    isBuildingConfirmed: Boolean,
    lastScenario: QuakeScenario?,
    val isDemo: Boolean,
    private val haptics: Haptics,
    private val bandColors: Map<HazardBand, RGBColor>,
) {
    enum class Phase { Configure, Simulating, Countdown, Playing, Results }

    enum class ScenarioMode {
        Intensity, Magnitude;

        val title: String get() = if (this == Intensity) tr(R.string.by_intensity) else tr(R.string.by_magnitude)
    }

    var input: QuakeRoomInput by mutableStateOf(input)
        private set
    var building: BuildingProfile by mutableStateOf(input.building)
    var isBuildingConfirmed: Boolean by mutableStateOf(isBuildingConfirmed)

    var mode: ScenarioMode by mutableStateOf(if (lastScenario != null && lastScenario.intensity == null) ScenarioMode.Magnitude else ScenarioMode.Intensity)
    var intensity: ShakingIntensity by mutableStateOf(lastScenario?.intensity ?: if (isDemo) ShakingIntensity.IX else ShakingIntensity.Default)
    var magnitude: Double by mutableDoubleStateOf(lastScenario?.takeIf { it.intensity == null }?.magnitude ?: 7.0)
    var distanceKm: Double by mutableDoubleStateOf(lastScenario?.takeIf { it.intensity == null }?.distanceKm ?: 15.0)

    var phase: Phase by mutableStateOf(Phase.Configure)
        private set
    var countdown: Int by mutableIntStateOf(3)
        private set
    var report: QuakeReport? by mutableStateOf(null)
        private set

    /** Playback time, s. Only the transport views read this, so per-frame updates stay local. */
    var time: Double by mutableDoubleStateOf(0.0)
        private set
    var isPaused: Boolean by mutableStateOf(false)
        private set
    var rate: Float by mutableFloatStateOf(1f)
        private set
    var recentEvents: List<PlaybackEvent> by mutableStateOf(emptyList())
        private set
    var selectedId: String? by mutableStateOf(null)
        private set

    /** Counts up each time the 3D room was posed or tinted, so the view draws it again. */
    var stageVersion: Int by mutableIntStateOf(0)
        private set
    var stage: RoomStage? by mutableStateOf(null)
        private set
    var reduceMotion = false

    /** Saves the run, for rooms that belong to the user. */
    var onReport: ((QuakeReport) -> Unit)? = null

    private var nextEvent = 0

    val scenario: QuakeScenario get() = if (mode == ScenarioMode.Intensity) QuakeScenario.of(intensity) else QuakeScenario.of(magnitude, distanceKm)
    val floorAmplification: Double get() = FloorAmplification.factor(building)
    val previewGroundPGA: Double get() = scenario.groundPGAInG
    val previewFloorPGA: Double get() = previewGroundPGA * floorAmplification
    val progress: Float get() = report?.playback?.duration?.takeIf { it > 0 }?.let { (time / it).toFloat() } ?: 0f

    /** The floor acceleration at the current playback time, g. */
    val currentAccelerationG: Float get() = report?.playback?.let { it.floorAccelerationG.getOrNull(it.position(time).first) } ?: 0f

    private val bands: Map<String, HazardBand>? get() = report?.simulated?.associate { it.id to it.assessment.band }

    /** Builds the 3D room off the main thread. */
    suspend fun buildStage() {
        val current = input
        stage = withContext(Dispatchers.Default) { RoomStage(current) }
        stageVersion++
    }

    /** Simulates, counts down, and plays the earthquake back. */
    suspend fun shake() {
        if (phase != Phase.Configure && phase != Phase.Results) return
        selectedId = null
        input = input.copy(building = building)
        phase = Phase.Simulating
        stage?.resetPose()
        tint(false)
        val started = System.nanoTime()
        store(QuakeEngine.run(input, scenario))
        // Long enough to read what's happening, even on a phone that finishes at once.
        delay(900 - (System.nanoTime() - started) / 1_000_000)
        phase = Phase.Countdown
        for (count in 3 downTo 1) {
            countdown = count
            haptics.tick()
            delay(700)
        }
        startPlayback()
    }

    /** Simulates without playing it back, straight to the results. */
    suspend fun showResults() {
        input = input.copy(building = building)
        phase = Phase.Simulating
        val result = QuakeEngine.run(input, scenario)
        store(result)
        poseAtEnd(result)
        finish()
    }

    /** Re-runs after the room changed (an object's type was corrected, a fix was done), keeping the results on screen. */
    suspend fun refresh(newInput: QuakeRoomInput) {
        input = newInput.copy(building = building)
        buildStage()
        val previous = report ?: return
        val result = QuakeEngine.run(input, previous.scenario)
        store(result)
        poseAtEnd(result)
        tint(true)
    }

    private fun store(result: QuakeReport) {
        report = result
        onReport?.invoke(result)
    }

    private fun poseAtEnd(result: QuakeReport) {
        time = result.playback.duration
        stage?.apply(result.playback, time, shake = false)
    }

    fun replay() {
        if (report == null) return
        selectedId = null
        tint(false)
        startPlayback()
    }

    fun configureAgain() {
        haptics.stop()
        selectedId = null
        stage?.resetPose()
        tint(false)
        phase = Phase.Configure
    }

    fun skipToEnd() {
        val result = report ?: return
        if (phase != Phase.Playing) return
        poseAtEnd(result)
        finish()
    }

    fun togglePause() {
        isPaused = !isPaused
        if (isPaused) haptics.stop() else rumble()
    }

    fun play(rate: Float) {
        this.rate = rate
        if (!isPaused) rumble()
    }

    fun select(id: String?) {
        selectedId = id
        tint(phase == Phase.Results)
    }

    fun stopEverything() = haptics.stop()

    private fun startPlayback() {
        time = 0.0
        nextEvent = 0
        recentEvents = emptyList()
        isPaused = false
        phase = Phase.Playing
        rumble()
    }

    /** Hands the phone the rest of the earthquake's vibration, as strong as the floor shakes at each moment. */
    private fun rumble() {
        val result = report ?: return
        val playback = result.playback
        val peak = max(result.floorPGAInG, 0.05).toFloat()
        val start = time
        val impacts = playback.events.filter { it.time >= start }.map { (it.time - start) / rate }
        haptics.rumble((playback.duration - start) / rate, impacts) { elapsed ->
            (playback.floorAccelerationG.getOrNull(playback.position(start + elapsed * rate).first) ?: 0f) / peak
        }
    }

    /** Advances playback by one rendered frame. */
    fun tick(deltaTime: Double) {
        val playback = report?.playback ?: return
        if (phase != Phase.Playing || isPaused) return
        time = min(time + deltaTime * rate, playback.duration)
        stage?.apply(playback, time, shake = !reduceMotion)
        stageVersion++
        while (nextEvent < playback.events.size && playback.events[nextEvent].time <= time) {
            recentEvents = (recentEvents + playback.events[nextEvent]).takeLast(3)
            nextEvent++
        }
        if (time >= playback.duration) finish()
    }

    private fun finish() {
        haptics.stop()
        phase = Phase.Results
        tint(true)
    }

    private fun tint(showsBands: Boolean) {
        stage?.tint(if (showsBands) bands else null, selectedId, bandColors)
        stageVersion++
    }
}
