package com.safezonear.simulation

import com.safezonear.R
import com.safezonear.data.adding
import com.safezonear.services.Format
import com.safezonear.tr
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable

// Runs the earthquake simulator for a room. One deterministic run is not a meaningful answer: whether
// a block overturns is famously sensitive to the exact motion. So every run is an ensemble of 20
// earthquakes at the same strength, each with its own random phases, and each object's friction,
// weight, and balance perturbed within their uncertainty. The report states how many of the 20 made
// each object fail, and the 3D view plays back the one that best matches the overall verdict.

@Serializable
data class QuakeScenario(
    val intensity: ShakingIntensity? = ShakingIntensity.Default,
    /** Used when [intensity] is null: a named earthquake at a distance. */
    val magnitude: Double = PRESET_MAGNITUDE,
    val distanceKm: Double = PRESET_DISTANCE_KM,
    /** Fixed, so a room gives the same answer every time it's tested. */
    val seed: ULong = SEED,
) {
    val groundPGAInG: Double get() = intensity?.groundPGAInG ?: IntensityScale.pgaInG(magnitude, distanceKm)

    /** Peak ground velocity the synthetic motion is tuned to, cm/s. */
    fun groundPGVInCmPerS(soil: SoilClass): Double = intensity?.groundPGVInCmPerS ?: IntensityScale.pgvInCmPerS(magnitude, distanceKm, soil)

    /** Ground-level intensity, as a continuous MMI value. */
    val groundMMI: Double get() = intensity?.mmi ?: IntensityScale.mmiFromPGAInG(groundPGAInG)
    val nearestIntensity: ShakingIntensity get() = ShakingIntensity.nearest(groundMMI)

    val title: String
        get() = if (intensity != null) tr(R.string.intensity, intensity.romanNumeral, intensity.title)
        else tr(R.string.magnitude_km_away, Format.number(magnitude, 1), Format.number(distanceKm, 0))

    companion object {
        /** Intensity presets don't name an earthquake; they borrow the length of a typical damaging one. */
        const val PRESET_MAGNITUDE = 6.8
        const val PRESET_DISTANCE_KM = 10.0
        const val SEED = 0x5AFE5EED00000001uL

        fun of(intensity: ShakingIntensity) = QuakeScenario(intensity)
        fun of(magnitude: Double, distanceKm: Double) = QuakeScenario(null, magnitude, distanceKm)
    }
}

/** How one object fared across the ensemble. */
data class EnsembleOutcome(
    val realisations: Int,
    val toppled: Int = 0,
    val fellOff: Int = 0,
    val mountFailed: Int = 0,
    val spilled: Int = 0,
    val walked: Int = 0,
    val rocked: Int = 0,
    val slid: Int = 0,
    val medianSlide: Double = 0.0,
    val medianTipRatio: Double = 0.0,
    val medianFailureTime: Double? = null,
    /** Median of the object's own peak horizontal acceleration, g. */
    val peakAccelerationG: Double = 0.0,
    /** Median peak horizontal velocity, m/s. */
    val peakVelocity: Double = 0.0,
) {
    fun fraction(count: Int): Double = if (realisations > 0) count.toDouble() / realisations else 0.0
    val probabilityTopple: Double get() = fraction(toppled)
    val probabilityFallOff: Double get() = fraction(fellOff)
    val probabilityMountFailure: Double get() = fraction(mountFailed)
    val probabilitySpill: Double get() = fraction(spilled)
    val probabilityWalk: Double get() = fraction(walked)
    val failures: Int get() = toppled + fellOff + mountFailed
}

class ObjectHazard(
    val body: QuakeBody,
    val outcome: EnsembleOutcome,
    val assessment: HazardAssessment,
    val fixes: List<FixKind>,
    /** The run the 3D view plays back. */
    val shown: BlockResponse?,
) {
    val id: String get() = body.id
    val name: String get() = body.archetype.displayName
}

data class PlaybackEvent(val objectId: String, val time: Double, val kind: Kind, val archetype: ObjectArchetype) {
    enum class Kind { Toppled, FellOff, CameOffWall }

    val message: String
        get() {
            val seconds = Format.number(time, 1)
            return when (kind) {
                Kind.Toppled -> tr(R.string.toppled_s, archetype.displayName, seconds)
                Kind.FellOff -> tr(R.string.fell_s, archetype.displayName, seconds)
                Kind.CameOffWall -> tr(R.string.came_off_the_wall_s, archetype.displayName, seconds)
            }
        }
}

/** What the 3D view plays back: one of the ensemble's earthquakes, sampled for rendering. */
class QuakePlayback(
    val interval: Double,
    val duration: Double,
    /** Floor displacement for shaking the whole room: x, z pairs, m. */
    val roomOffset: FloatArray,
    /** Floor acceleration, g. */
    val floorAccelerationG: FloatArray,
    val tracks: Map<String, MotionTrack>,
    val events: List<PlaybackEvent>,
) {
    val sampleCount: Int get() = floorAccelerationG.size

    /** Fractional sample index for a playback time. */
    fun position(time: Double): Pair<Int, Float> {
        val raw = max(time, 0.0) / interval
        val index = min(raw.toInt(), max(sampleCount - 2, 0))
        return index to (raw - index).coerceIn(0.0, 1.0).toFloat()
    }
}

class QuakeReport(
    val roomName: String,
    val scenario: QuakeScenario,
    val building: BuildingProfile,
    val groundPGAInG: Double,
    val floorPGAInG: Double,
    /** m/s. */
    val floorPGV: Double,
    val floorAmplification: Double,
    /** Every object, worst first. */
    val hazards: List<ObjectHazard>,
    val playback: QuakePlayback,
    /** The ensemble's floor motions, kept so the room can be re-run with a fix applied. */
    val floorMotions: List<GroundMotion>,
    val input: QuakeRoomInput,
) {
    val realisations: Int get() = QuakeEngine.REALISATIONS
    val simulated: List<ObjectHazard> = hazards.filter { it.body.isSimulated }
    val listedHazards: List<ObjectHazard> = simulated.filter { it.assessment.band.isHazard }
    val safeObjects: List<ObjectHazard> = hazards.filter { !it.assessment.band.isHazard }
    val worstBand: HazardBand? get() = simulated.maxOfOrNull { it.assessment.band }
    val hazardCount: Int get() = listedHazards.size

    fun count(band: HazardBand): Int = simulated.count { it.assessment.band == band }
    fun hazard(id: String): ObjectHazard? = hazards.firstOrNull { it.id == id }

    fun summary(): QuakeSummary = QuakeSummary(
        scenario, System.currentTimeMillis(), worstBand, hazardCount,
        listedHazards.map { QuakeSummary.Entry(it.id, it.body.archetype, it.assessment.band, it.assessment.score, it.assessment.verdict) },
    )
}

/** The last run's headline, saved with the room so lists can show it without re-simulating. */
@Serializable
data class QuakeSummary(
    val scenario: QuakeScenario,
    val runAt: Long,
    val worstBand: HazardBand? = null,
    val hazardCount: Int,
    val entries: List<Entry> = emptyList(),
) {
    @Serializable
    data class Entry(val objectId: String, val archetype: ObjectArchetype, val band: HazardBand, val score: Int, val verdict: HazardVerdict)
}

object QuakeEngine {
    const val REALISATIONS = 20
    private const val PLAYBACK_INTERVAL = 1.0 / 60.0

    /** Runs the whole room off the main thread, one earthquake per core. */
    suspend fun run(input: QuakeRoomInput, scenario: QuakeScenario): QuakeReport = withContext(Dispatchers.Default) {
        val building = input.building.normalized()
        val floorMotions = floorMotions(scenario, building)
        val bodies = QuakeBodyBuilder.bodies(input)
        val context = HazardContext(bodies, input.surfaces, building)
        val run = runEnsemble(bodies, floorMotions, scenario.seed)

        val assessments = bodies.associate { it.id to HazardScorer.assess(it, run.outcomes.getValue(it.id), context) }
        val shown = representativeRealisation(bodies, run, assessments)
        val playback = makePlayback(bodies, run.runs[shown], floorMotions[shown])

        val hazards = bodies.map { body ->
            val assessment = assessments.getValue(body.id)
            ObjectHazard(body, run.outcomes.getValue(body.id), assessment, FixCatalog.fixes(body, assessment), run.runs[shown].responses[body.id])
        }.sortedWith(compareByDescending<ObjectHazard> { it.assessment.score }.thenByDescending { it.body.isSimulated }.thenByDescending { it.body.mass.kg })

        QuakeReport(
            roomName = input.name,
            scenario = scenario,
            building = building,
            groundPGAInG = scenario.groundPGAInG,
            floorPGAInG = floorMotions[0].peakHorizontalInG,
            floorPGV = floorMotions[0].peakHorizontalVelocity,
            floorAmplification = FloorAmplification.factor(building),
            hazards = hazards,
            playback = playback,
            floorMotions = floorMotions,
            input = input,
        )
    }

    /**
     * The same room at the same shaking with extra fixes applied: the honest "after this fix". The
     * whole room is shaken again, since a fixed object can change what it bumps into.
     */
    suspend fun assessment(objectId: String, report: QuakeReport, fixes: Set<FixKind>): HazardAssessment? = withContext(Dispatchers.Default) {
        val input = report.input.adding(mapOf(objectId to fixes))
        val bodies = QuakeBodyBuilder.bodies(input)
        val body = bodies.firstOrNull { it.id == objectId } ?: return@withContext null
        val run = runEnsemble(bodies, report.floorMotions, report.scenario.seed)
        HazardScorer.assess(body, run.outcomes.getValue(objectId), HazardContext(bodies, input.surfaces, report.building))
    }

    /** The worst band in the room once every listed fix is done. */
    suspend fun worstBand(input: QuakeRoomInput, scenario: QuakeScenario, adding: Map<String, Set<FixKind>>): HazardBand? =
        run(input.adding(adding), scenario).worstBand

    private suspend fun floorMotions(scenario: QuakeScenario, building: BuildingProfile): List<GroundMotion> = coroutineScope {
        (0 until REALISATIONS).map { index ->
            async {
                val ground = AccelerogramSynthesizer.synthesize(
                    pgaInG = scenario.groundPGAInG,
                    pgvInCmPerS = scenario.groundPGVInCmPerS(building.soil),
                    magnitude = scenario.magnitude,
                    distanceKm = scenario.distanceKm,
                    soil = building.soil,
                    seed = SeedMixer.realisationSeed(scenario.seed, index),
                )
                AccelerogramSynthesizer.floorMotion(ground, building)
            }
        }.awaitAll()
    }

    /** One earthquake: what each object did, and the exact blocks it shook so playback can replay it. */
    private class SingleRun(val responses: Map<String, BlockResponse>, val blocks: Map<String, RigidBlock>, val releases: Map<String, Double>)

    private class EnsembleRun(val runs: List<SingleRun>, val outcomes: Map<String, EnsembleOutcome>)

    private suspend fun runEnsemble(bodies: List<QuakeBody>, floorMotions: List<GroundMotion>, seed: ULong): EnsembleRun = coroutineScope {
        val order = hostFirstOrder(bodies)
        val runs = floorMotions.mapIndexed { index, motion -> async { runOne(bodies, order, motion, index, seed) } }.awaitAll()
        EnsembleRun(runs, bodies.associate { it.id to aggregate(it, runs, floorMotions) })
    }

    /** Every earthquake shakes the whole room at once, so the furniture runs into the walls and itself. */
    private fun runOne(bodies: List<QuakeBody>, order: List<QuakeBody>, motion: GroundMotion, index: Int, seed: ULong): SingleRun {
        val blocks = HashMap<String, RigidBlock>()
        val excitations = HashMap<String, BlockExcitation>()
        val mounts = HashMap<String, BlockResponse>()
        val releases = HashMap<String, Double>()
        for (body in order) {
            if (!body.isSimulated) continue
            val rng = SeededGenerator(SeedMixer.realisationSeed(seed xor SeedMixer.fingerprint(body.id), index))
            // Realisation 0 is unperturbed; the rest sample the uncertainty in friction, mass, and balance.
            if (body.placement == Placement.WallMounted) {
                val mount = mountResponse(body, motion, rng, index > 0)
                mounts[body.id] = mount
                // It hangs in the room with everything else, so where it falls it meets what's there.
                blocks[body.id] = body.rigidBlock
                if (mount.failed) mount.failureTime?.let { releases[body.id] = it }
            } else {
                blocks[body.id] = perturbedBlock(body, rng, index > 0)
            }
            excitations[body.id] = excitation(body, motion)
        }
        val room = RoomSimulation.run(bodies, blocks, excitations, releases, motion.sampleCount, motion.dt)
        val responses = HashMap<String, BlockResponse>()
        for (body in order) {
            if (!body.isSimulated) continue
            var response = mounts[body.id] ?: room.responses[body.id] ?: continue
            // Whatever stands on a falling host falls with it.
            val host = body.hostId?.let(responses::get)
            if (host != null && host.failed && !response.failed) {
                response = response.copy(outcome = BlockOutcome.FellOff, failureTime = response.failureTime ?: host.failureTime ?: 0.0)
            }
            responses[body.id] = response
        }
        return SingleRun(responses, blocks, releases)
    }

    /** The object's block, with its friction, mass, and balance drawn from their uncertainty. */
    private fun perturbedBlock(body: QuakeBody, rng: SeededGenerator, perturb: Boolean): RigidBlock {
        val block = body.rigidBlock
        if (!perturb) return block
        // Drawn in a fixed order, so both platforms give the same verdict for the same room.
        val friction = rng.lognormal(block.staticFriction, 0.22)
        val mass = rng.lognormal(block.mass, body.mass.logSigma)
        val comHeight = max(block.comHeight * (1 + 0.05 * rng.gaussian()), 0.02)
        val halfWidth = max(block.halfWidth * (1 + 0.03 * rng.gaussian()), 0.01)
        val restitution = (block.restitutionFactor + (rng.unit() - 0.5) * 0.1).coerceIn(0.3, 1.0)
        return block.copy(
            staticFriction = friction, kineticFriction = friction * 0.8, mass = mass,
            comHeight = comHeight, halfWidth = halfWidth, restitutionFactor = restitution,
        )
    }

    private fun aggregate(body: QuakeBody, runs: List<SingleRun>, floorMotions: List<GroundMotion>): EnsembleOutcome {
        if (!body.isSimulated) return EnsembleOutcome(floorMotions.size)
        val responses = runs.mapNotNull { it.responses[body.id] }
        val isMounted = body.placement == Placement.WallMounted
        fun count(outcome: BlockOutcome) = if (isMounted) 0 else responses.count { it.outcome == outcome }
        val failureTimes = responses.mapNotNull { it.failureTime }
        return EnsembleOutcome(
            realisations = floorMotions.size,
            toppled = count(BlockOutcome.Toppled),
            fellOff = count(BlockOutcome.FellOff),
            mountFailed = if (isMounted) responses.count { it.failed } else 0,
            // For something mounted, a positive path means its doors opened.
            spilled = if (isMounted) responses.count { it.slidePath > 0 } else 0,
            walked = if (isMounted) 0 else responses.count { it.slideDistance >= RigidBlockSolver.WALKING_DISTANCE },
            rocked = count(BlockOutcome.Rocked),
            slid = count(BlockOutcome.Slid),
            medianSlide = if (isMounted) 0.0 else responses.map { it.slideDistance }.median(),
            medianTipRatio = if (isMounted) 0.0 else responses.map { it.peakTipRatio }.median(),
            medianFailureTime = failureTimes.takeIf { it.isNotEmpty() }?.median(),
            peakAccelerationG = floorMotions.map { it.peakHorizontalInG * body.supportAmplification }.median(),
            peakVelocity = floorMotions.map { it.peakHorizontalVelocity * body.supportAmplification }.median(),
        )
    }

    /** The floor motion resolved onto an object's own axes, amplified by what it stands on. */
    private fun excitation(body: QuakeBody, motion: GroundMotion) = BlockExcitation(
        motion.dt,
        motion.component(body.tippingAxis, body.supportAmplification),
        motion.component(body.crossAxis, body.supportAmplification),
        motion.up,
    )

    /**
     * Wall-hung objects don't rock; they fail when the inertial force exceeds what the fixings hold.
     * Cabinet doors with ordinary catches fly open at roughly 0.25–0.4 g.
     */
    private fun mountResponse(body: QuakeBody, motion: GroundMotion, rng: SeededGenerator, perturb: Boolean): BlockResponse {
        val nominal = body.mountCapacity ?: 1500.0
        val capacity = if (perturb) rng.lognormal(nominal, 0.3) else nominal
        val mass = if (perturb) rng.lognormal(body.mass.kg, body.mass.logSigma) else body.mass.kg
        val spillThreshold = (if (perturb) 0.25 + 0.15 * rng.unit() else 0.32) * Seismic.G
        var failureTime: Double? = null
        var spillTime: Double? = null
        for (i in 0 until motion.sampleCount) {
            val acceleration = sqrt(motion.east[i] * motion.east[i] + motion.north[i] * motion.north[i])
            if (spillTime == null && acceleration > spillThreshold) spillTime = i * motion.dt
            if (mass * acceleration > capacity) {
                failureTime = i * motion.dt
                break
            }
        }
        return BlockResponse(
            outcome = if (failureTime == null) BlockOutcome.Stayed else BlockOutcome.FellOff,
            slideDistance = 0.0,
            // Reused as a flag: a positive path means the doors opened.
            slidePath = if (spillTime == null) 0.0 else 1.0,
            peakTipRatio = 0.0,
            failureTime = failureTime,
            tipSide = 0,
            firstMotionTime = spillTime,
        )
    }

    /** Supports first, then whatever stands on them, then whatever stands on those. */
    internal fun hostFirstOrder(bodies: List<QuakeBody>): List<QuakeBody> {
        val byId = bodies.associateBy { it.id }
        fun depth(body: QuakeBody): Int {
            var depth = 0
            var current = body
            while (depth < bodies.size) {
                current = current.hostId?.let(byId::get) ?: break
                depth++
            }
            return depth
        }
        return bodies.sortedBy(::depth)
    }

    /**
     * The realisation whose outcomes best match the majority, weighted toward the objects that matter
     * most, so the 3D playback tells the same story as the report.
     */
    private fun representativeRealisation(bodies: List<QuakeBody>, run: EnsembleRun, assessments: Map<String, HazardAssessment>): Int {
        val simulated = bodies.filter { it.isSimulated }
        val majority = simulated.associate { body -> body.id to (run.runs.count { it.responses[body.id]?.failed == true } * 2 >= REALISATIONS) }
        return run.runs.indices.maxBy { index ->
            simulated.sumOf { body ->
                val failed = run.runs[index].responses[body.id]?.failed == true
                if (failed == majority[body.id]) assessments.getValue(body.id).score + 1 else 0
            }
        }
    }

    private fun makePlayback(bodies: List<QuakeBody>, run: SingleRun, floor: GroundMotion): QuakePlayback {
        // A whole number of record samples per playback sample, so the 3D view runs in real time and
        // its events line up with what it shows.
        val interval = max((PLAYBACK_INTERVAL / floor.dt).roundToInt(), 1) * floor.dt
        val acceleration = floor.accelerationTrackInG(interval)

        // Replays exactly the run the report counted, recording it this time.
        val excitations = bodies.filter { it.id in run.blocks }.associate { it.id to excitation(it, floor) }
        val recorded = RoomSimulation.run(bodies, run.blocks, excitations, run.releases, floor.sampleCount, floor.dt, interval)

        val tracks = HashMap<String, MotionTrack>()
        val events = mutableListOf<PlaybackEvent>()
        for (body in bodies) {
            val shown = run.responses[body.id]
            if (!body.isSimulated || shown == null || (body.isAnchored && body.placement != Placement.WallMounted)) {
                tracks[body.id] = MotionTrack.still(acceleration.size)
                continue
            }
            tracks[body.id] = recorded.tracks[body.id] ?: MotionTrack.still(acceleration.size)
            val time = shown.failureTime
            if (shown.failed && time != null) {
                val kind = when {
                    body.placement == Placement.WallMounted -> PlaybackEvent.Kind.CameOffWall
                    shown.outcome == BlockOutcome.Toppled -> PlaybackEvent.Kind.Toppled
                    else -> PlaybackEvent.Kind.FellOff
                }
                events += PlaybackEvent(body.id, time, kind, body.archetype)
            }
        }
        return QuakePlayback(interval, floor.duration, floor.displacementTrack(interval), acceleration, tracks, events.sortedBy { it.time })
    }
}
