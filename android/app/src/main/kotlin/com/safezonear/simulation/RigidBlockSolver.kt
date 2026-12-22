package com.safezonear.simulation

import com.safezonear.data.adding
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

// The verdict engine: how one freestanding object responds to a floor-motion record. This, not the
// 3D renderer, decides whether something slides, rocks, topples, or falls off its support.
//
// Model (a rectangular block of half-width b along its tipping axis, centre of mass at height h):
//
//   α = atan(b/h)            critical tilt; past it, gravity finishes the fall
//   R = √(b² + h²)           pivot corner to centre of mass
//   p = √(3g / 4R)           Housner's frequency parameter (uniform block)
//
// Initiation, with n = 1 + a_v/g the vertical modulation of weight:
//   slides when  |a_h| > μs·g·n           rocks when  |a_along| > g·n·tan α
// whichever demand ratio is larger wins (Shenton 1996).
//
// Sliding (Newmark 1965): relative acceleration = −a_ground − μk·g·n·û.
// Rocking (Housner 1963, no small-angle approximation):
//   θ̈ = −p² [ n·sin(s·α − θ) + (a_along/g)·cos(s·α − θ) ],   s = side it pivots on
// At each impact the pivot switches corners and θ̇ is scaled by r = η·(1 − 1.5·sin²α).
//
// Overturning is judged dynamically, |θ| reaching α while still moving outward, never statically:
// a short 1 g spike can't tip a bookcase whose static threshold is 0.2 g, because it has no time to
// rotate it through α.

/** One object, reduced to what the equations need. */
data class RigidBlock(
    /** Half the base dimension along the tipping axis, m. */
    val halfWidth: Double,
    /** Height of the centre of mass above the base, m. */
    val comHeight: Double,
    val mass: Double,
    val staticFriction: Double,
    val kineticFriction: Double = staticFriction * 0.8,
    /** Material factor η on Housner's restitution: softer floors absorb more of each impact. */
    val restitutionFactor: Double,
    /** How far it can slide before passing the edge of something that wasn't scanned, m. */
    val edgeDistance: Double? = null,
    /** The top of the furniture it stands on, as (along, across) pairs in its own frame. */
    val support: DoubleArray? = null,
    /** How far it falls if it goes over the edge, m. */
    val dropHeight: Double = 0.0,
    val contact: ContactShape = ContactShape.Free,
) {
    val alpha: Double get() = atan(halfWidth / max(comHeight, 1e-4))
    val pivotRadius: Double get() = sqrt(halfWidth * halfWidth + comHeight * comHeight)
    val frequencyParameter: Double get() = sqrt(3 * Seismic.G / (4 * max(pivotRadius, 1e-4)))

    /** Housner's coefficient of restitution; 0 for blocks too squat to sustain rocking. */
    val restitution: Double get() = (restitutionFactor * (1 - 1.5 * sin(alpha).pow(2))).coerceIn(0.0, 0.98)

    /** Floor acceleration at which rocking can start, g. */
    val rockingThresholdInG: Double get() = halfWidth / max(comHeight, 1e-4)

    /**
     * The smallest sudden change in floor velocity that can rotate the block through α, m/s.
     * Overturning needs both this and the acceleration threshold.
     */
    val minimumOverturningVelocity: Double
        get() = alpha.let { a -> (1 / cos(a)) * sqrt(8 * Seismic.G * pivotRadius * (1 - cos(a)) / 3) }

    /** Whether a wall, or something fixed, stops it before it can tip past α toward [side]. */
    fun isBlocked(side: Int): Boolean = contact.roomToTip(side) <= alpha
}

/** Floor motion as felt by one object, resolved onto its own axes, m/s². */
class BlockExcitation(val dt: Double, val along: DoubleArray, val across: DoubleArray, val vertical: DoubleArray) {
    val count: Int get() = along.size
}

/** What the object did, sampled for playback. */
class MotionTrack(
    /** Sliding offset in the object's own frame: (along, across) pairs, m. */
    val slide: FloatArray,
    /** Rotation about the tipping edge, rad. Positive tips toward +along. */
    val tilt: FloatArray,
    /** How far it has fallen below where it started, m. */
    val drop: FloatArray,
    /** From this sample on it has fallen off the furniture it stood on and moves on its own. */
    val detachIndex: Int? = null,
) {
    companion object {
        /** A track for something that never moves relative to the floor. */
        fun still(count: Int) = MotionTrack(FloatArray(count * 2), FloatArray(count), FloatArray(count))
    }
}

enum class BlockOutcome { Stayed, Slid, Rocked, Toppled, FellOff }

data class BlockResponse(
    val outcome: BlockOutcome,
    /** Net horizontal displacement relative to the floor, m. */
    val slideDistance: Double,
    /** Total distance slid, m. */
    val slidePath: Double,
    /** Largest tilt as a fraction of α. Near 1 means it nearly went over. */
    val peakTipRatio: Double,
    val failureTime: Double?,
    /** The side it toppled toward (±1 along the tipping axis), 0 if it didn't. */
    val tipSide: Int,
    val impacts: Int = 0,
    /** When it first slid or rocked, s. */
    val firstMotionTime: Double? = null,
    val firstRockTime: Double? = null,
) {
    val failed: Boolean get() = outcome == BlockOutcome.Toppled || outcome == BlockOutcome.FellOff
}

object RigidBlockSolver {
    /** Rocking is stiff near impact, so it is integrated at 4× the record rate (800 Hz). */
    const val ROCKING_SUBSTEPS = 4

    /** Net slide beyond which an object counts as having "walked" across the floor, m. */
    const val WALKING_DISTANCE = 0.25

    /** One object on its own, for the whole record. */
    fun solve(block: RigidBlock, excitation: BlockExcitation, trackInterval: Double? = null): Pair<BlockResponse, MotionTrack?> {
        val simulation = BlockSimulation(block, excitation)
        val recorder = trackInterval?.let { MotionRecorder(it, excitation.dt, excitation.count) }
        for (i in 0 until excitation.count) {
            recorder?.record(simulation, i)
            if (simulation.isSettled(recorder != null)) break
            simulation.step(i)
        }
        return simulation.response() to recorder?.finished()
    }
}

/** Samples a simulation's pose for playback. */
class MotionRecorder(interval: Double, dt: Double, count: Int) {
    private val stride = max((interval / dt).roundToInt(), 1)
    private val expected = (count - 1) / stride + 1
    private val slide = FloatArray(expected * 2)
    private val tilt = FloatArray(expected)
    private val drop = FloatArray(expected)
    private var recorded = 0

    /** [offsetX], [offsetY]: where a support had carried it, for something that has fallen off. */
    fun record(simulation: BlockSimulation, index: Int, offsetX: Double = 0.0, offsetY: Double = 0.0) {
        if (index % stride != 0 || recorded >= expected) return
        slide[recorded * 2] = (simulation.state.x + offsetX).toFloat()
        slide[recorded * 2 + 1] = (simulation.state.y + offsetY).toFloat()
        tilt[recorded] = simulation.theta.toFloat()
        drop[recorded] = simulation.drop.toFloat()
        recorded++
    }

    /** The track, holding the final pose for the rest of the record. */
    fun finished(detachedAt: Int? = null): MotionTrack {
        val last = recorded - 1
        if (last >= 0) {
            for (i in recorded until expected) {
                slide[i * 2] = slide[last * 2]
                slide[i * 2 + 1] = slide[last * 2 + 1]
                tilt[i] = tilt[last]
                drop[i] = drop[last]
            }
        }
        return MotionTrack(slide, tilt, drop, detachedAt?.let { (it + stride - 1) / stride })
    }
}

/** One object's motion, advanced a record sample at a time. */
class BlockSimulation(
    val block: RigidBlock,
    private val excitation: BlockExcitation,
    isCarried: Boolean = false,
    mounted: Boolean = false,
) {
    enum class Mode {
        /** Hanging on a wall until its fixings give. */
        Mounted, Rest, Slide, Rock, Toppling, FallingOff, Finished
    }

    /** It stands on furniture that moves it toward its walls. */
    val isCarried = isCarried && block.contact.hasWalls

    private val g = Seismic.G
    private val alpha = block.alpha
    private val tanAlpha = tan(block.alpha)
    private val p2 = block.frequencyParameter.pow(2)
    private val restitution = block.restitution
    private val h = excitation.dt / RigidBlockSolver.ROCKING_SUBSTEPS
    private val scratch = DoubleArray(2)

    var mode = if (mounted) Mode.Mounted else Mode.Rest
        private set

    /** Slide and velocity, in its own frame. */
    val state = SlideState()
    var theta = 0.0
        private set
    var drop = 0.0
        private set
    var failureTime: Double? = null
        private set

    private var omega = 0.0
    private var pivot = 0
    private var dropVelocity = 0.0

    /** How far it can tip each way before reaching a wall or something fixed. */
    private var roomPositive = PI / 2
    private var roomNegative = PI / 2

    /** Where a topple ends: against a wall, on furniture, or flat on the floor. */
    private var toppleStart = 0.0
    private var landing = PI / 2
    private var toppleEnd = PI / 2
    private var fallSide = 1

    private var outcome = BlockOutcome.Stayed
    private var peakTip = 0.0
    private var path = 0.0
    private var impacts = 0
    private var tipSide = 0
    private var hasRocked = false
    private var hasSlid = false
    private var now = 0.0
    private var firstMotion: Double? = null
    private var firstRock: Double? = null

    val hasFailed: Boolean get() = outcome == BlockOutcome.Toppled || outcome == BlockOutcome.FellOff

    /** Standing upright on its base: the only state in which it shoves and is shoved. */
    val isUpright: Boolean get() = theta == 0.0 && drop == 0.0 && (mode == Mode.Rest || mode == Mode.Slide)

    /** It may go over, or is already going over or falling, this step: where it lands matters. */
    val mayLand: Boolean
        get() = when (mode) {
            Mode.Toppling, Mode.FallingOff -> true
            Mode.Rock -> abs(theta) >= 0.5 * alpha
            else -> false
        }

    /** Its centre has slid past the edge of what it stands on. */
    private val isOffItsSupport: Boolean
        get() {
            block.support?.let { return !ContactShape.contains(it, state.x, state.y) }
            block.edgeDistance?.let { return sqrt(state.x * state.x + state.y * state.y) > it }
            return false
        }

    /** Its fixings gave: it comes off the wall at [t], falling away from it. */
    fun release(t: Double) {
        if (mode != Mode.Mounted) return
        mode = Mode.FallingOff
        failureTime = t
        fallSide = if (roomToTip(1, NO_CARRY) >= roomToTip(-1, NO_CARRY)) 1 else -1
        pivot = fallSide
    }

    /** Nothing it does from here on changes the result, or, when recording, what's shown. */
    fun isSettled(recording: Boolean): Boolean {
        if (mode == Mode.Finished) return !(isCarried && recording)
        return (mode == Mode.Toppling || mode == Mode.FallingOff) && !recording
    }

    /** Housner's rocking equation about the current pivot. */
    private fun rockingAcceleration(angle: Double, along: Double, vertical: Double): Double {
        val lean = pivot * alpha - angle
        return -p2 * (max(1 + vertical / g, 0.05) * sin(lean) + along / g * cos(lean))
    }

    private fun room(side: Int): Double = if (side > 0) roomPositive else roomNegative

    private fun roomToTip(side: Int, carry: DoubleArray): Double = block.contact.roomToTip(side, state.x, state.y, carry)

    private fun measureTiltRoom(carry: DoubleArray) {
        if (!block.contact.hasWalls && block.contact.barriers.isEmpty()) return
        roomPositive = roomToTip(1, carry)
        roomNegative = roomToTip(-1, carry)
    }

    private fun canRock(side: Int, carry: DoubleArray) = roomToTip(side, carry) > ContactShape.MINIMUM_ROCKING_ROOM

    /** Where it would land toppling toward [side]: on the furniture around it, or something fixed. */
    private fun landingTilt(side: Int, obstacles: List<LandingObstacle>?): Double {
        val contact = block.contact
        return min(
            contact.landingTilt(side, state.x, state.y, obstacles ?: contact.obstacles),
            contact.landingTilt(side, state.x, state.y, contact.barriers),
        )
    }

    private fun startRocking(side: Int, carry: DoubleArray) {
        mode = Mode.Rock
        firstRock = firstRock ?: now
        firstMotion = firstMotion ?: now
        pivot = side
        theta = 0.0
        omega = 0.0
        state.vx = 0.0
        state.vy = 0.0
        measureTiltRoom(carry)
    }

    /**
     * Advances one record sample.
     *
     * @param carry how far its support will have carried it toward each wall by the end of this step.
     * @param supportFailed its support has gone over; from now on it rides along, fixed in place.
     * @param obstacles where the furniture around it is now, when that furniture moves.
     * @param blockers furniture it can't shove out of its way, as walls it slides against this step.
     */
    fun step(
        i: Int,
        carry: DoubleArray = NO_CARRY,
        supportFailed: Boolean = false,
        obstacles: List<LandingObstacle>? = null,
        blockers: List<WallConstraint> = emptyList(),
    ) {
        now = i * excitation.dt
        if (supportFailed && mode != Mode.Finished) {
            mode = Mode.Finished
            state.vx = 0.0
            state.vy = 0.0
            omega = 0.0
        }
        when (mode) {
            Mode.Mounted, Mode.Finished -> Unit
            Mode.Rest -> stepRest(i, carry, blockers)
            Mode.Slide -> stepSlide(i, carry, blockers)
            Mode.Rock -> stepRock(i, carry, obstacles)
            Mode.Toppling -> stepToppling(carry, obstacles)
            Mode.FallingOff -> stepFallingOff(i, carry, obstacles, blockers)
        }
        // Its support may have carried it into a wall: the wall pushes it back across the support's
        // top, and straightens it if it was leaning that way.
        follow(carry)
    }

    private fun stepRest(i: Int, carry: DoubleArray, blockers: List<WallConstraint>) {
        val along = excitation.along[i]
        val across = excitation.across[i]
        val normal = max(1 + excitation.vertical[i] / g, 0.05)
        val slideCapacity = max(block.staticFriction * g * normal, 1e-9)
        // The block tips away from the direction the floor accelerates.
        val rockSide = if (along > 0) -1 else 1
        val rockDemand = abs(along) / max(tanAlpha * g * normal, 1e-9)
        var slideDemand = sqrt(along * along + across * across) / slideCapacity
        // A wall it's pressed against takes the part of the push that's into the wall.
        if (slideDemand > 1) {
            val sliding = block.contact.adding(blockers)
            if (sliding.hasWalls) {
                sliding.unresisted(-along, -across, state.x, state.y, carry, scratch)
                slideDemand = sqrt(scratch[0] * scratch[0] + scratch[1] * scratch[1]) / slideCapacity
            }
        }
        if (rockDemand > 1 && rockDemand >= slideDemand && canRock(rockSide, carry)) {
            startRocking(rockSide, carry)
        } else if (slideDemand > 1) {
            mode = Mode.Slide
            firstMotion = firstMotion ?: now
        }
    }

    private fun stepSlide(i: Int, carry: DoubleArray, blockers: List<WallConstraint>) {
        hasSlid = true
        val dt = excitation.dt
        val along = excitation.along[i]
        val across = excitation.across[i]
        val normal = max(1 + excitation.vertical[i] / g, 0.05)
        val sliding = block.contact.adding(blockers)
        val kineticCapacity = block.kineticFriction * g * normal
        val vx = state.vx
        val vy = state.vy
        val speed = sqrt(vx * vx + vy * vy)
        var nextX: Double
        var nextY: Double
        if (speed < 1e-6) {
            sliding.unresisted(-along, -across, state.x, state.y, carry, scratch)
            val push = sqrt(scratch[0] * scratch[0] + scratch[1] * scratch[1])
            if (push <= block.staticFriction * g * normal) {
                state.vx = 0.0
                state.vy = 0.0
                mode = Mode.Rest
                return
            }
            val scale = max(push - kineticCapacity, 0.0) * dt / push
            nextX = scratch[0] * scale
            nextY = scratch[1] * scale
        } else {
            nextX = vx + (-along - kineticCapacity * vx / speed) * dt
            nextY = vy + (-across - kineticCapacity * vy / speed) * dt
            // Friction can stop the slide but never reverse it.
            if (nextX * vx + nextY * vy <= 0) {
                nextX = 0.0
                nextY = 0.0
            }
        }
        val beforeX = state.x
        val beforeY = state.y
        state.x += 0.5 * (vx + nextX) * dt
        state.y += 0.5 * (vy + nextY) * dt
        state.vx = nextX
        state.vy = nextY
        // A wall stops it dead in the direction it hit; it can keep sliding along it. Walls have the
        // last word over furniture in the way.
        sliding.confine(state, carry)
        if (blockers.isNotEmpty()) block.contact.confine(state, carry)
        path += sqrt((state.x - beforeX).pow(2) + (state.y - beforeY).pow(2))

        if (isOffItsSupport) {
            mode = Mode.FallingOff
            outcome = BlockOutcome.FellOff
            failureTime = i * dt
            fallSide = if (state.x >= 0) 1 else -1
            pivot = fallSide
            return
        }
        // While sliding, friction can only tip the block if it exceeds the restoring moment.
        val rockSide = if (along > 0) -1 else 1
        if (block.kineticFriction >= tanAlpha && abs(along) > tanAlpha * g * normal && canRock(rockSide, carry)) {
            startRocking(rockSide, carry)
        }
    }

    private fun stepRock(i: Int, carry: DoubleArray, obstacles: List<LandingObstacle>?) {
        hasRocked = true
        // The walls only move relative to it when its support does.
        if (isCarried) measureTiltRoom(carry)
        val along = excitation.along[i]
        val vertical = excitation.vertical[i]
        val alongStep = (if (i + 1 < excitation.count) excitation.along[i + 1] else along) - along
        val verticalStep = (if (i + 1 < excitation.count) excitation.vertical[i + 1] else vertical) - vertical
        for (step in 0 until RigidBlockSolver.ROCKING_SUBSTEPS) {
            val f0 = step.toDouble() / RigidBlockSolver.ROCKING_SUBSTEPS
            val f1 = (step + 1).toDouble() / RigidBlockSolver.ROCKING_SUBSTEPS
            val fm = (f0 + f1) / 2
            val am = along + alongStep * fm
            val vm = vertical + verticalStep * fm

            val k1t = omega
            val k1w = rockingAcceleration(theta, along + alongStep * f0, vertical + verticalStep * f0)
            val k2t = omega + 0.5 * h * k1w
            val k2w = rockingAcceleration(theta + 0.5 * h * k1t, am, vm)
            val k3t = omega + 0.5 * h * k2w
            val k3w = rockingAcceleration(theta + 0.5 * h * k2t, am, vm)
            val k4t = omega + h * k3w
            val k4w = rockingAcceleration(theta + h * k3t, along + alongStep * f1, vertical + verticalStep * f1)
            val previousTheta = theta
            theta += h / 6 * (k1t + 2 * k2t + 2 * k3t + k4t)
            omega += h / 6 * (k1w + 2 * k2w + 2 * k3w + k4w)

            val s = pivot.toDouble()
            if (s * theta < 0) {
                // Back through upright. If it had really lifted, that's an impact on the other
                // corner; if it never got going, it simply settles.
                theta = 0.0
                if (s * previousTheta <= 1e-9) {
                    omega = 0.0
                    mode = Mode.Rest
                    return
                }
                impacts++
                omega *= restitution
                pivot = -pivot
                if (abs(omega) < 1e-3 || room(pivot) <= ContactShape.MINIMUM_ROCKING_ROOM) {
                    omega = 0.0
                    mode = Mode.Rest
                    return
                }
            } else if (s * theta >= alpha && s * omega > 0 && room(pivot) > alpha) {
                mode = Mode.Toppling
                outcome = BlockOutcome.Toppled
                tipSide = pivot
                failureTime = i * excitation.dt + (step + 1) * h
                toppleStart = s * theta
                landing = landingTilt(pivot, obstacles)
                toppleEnd = max(min(room(pivot), landing), toppleStart)
                peakTip = max(peakTip, abs(theta) / alpha)
                return
            } else if (s * theta > room(pivot)) {
                // It hit a wall before its tipping point: the wall knocks it back.
                theta = s * room(pivot)
                if (s * omega > 0) omega *= -ContactShape.WALL_RESTITUTION
            }
            peakTip = max(peakTip, abs(theta) / alpha)
        }
    }

    /**
     * Gravity finishes the fall: Housner's equation with the floor motion removed, until it lies on
     * its face, leans on a wall, or lands on the furniture in the way, which may itself be moving.
     */
    private fun stepToppling(carry: DoubleArray, obstacles: List<LandingObstacle>?) {
        if (isCarried || obstacles != null) {
            if (obstacles != null) landing = landingTilt(pivot, obstacles)
            val wallRoom = if (isCarried) roomToTip(pivot, carry) else room(pivot)
            toppleEnd = max(min(wallRoom, landing), toppleStart)
        }
        val s = pivot.toDouble()
        for (step in 0 until RigidBlockSolver.ROCKING_SUBSTEPS) {
            omega += -p2 * sin(s * alpha - theta) * h
            theta += omega * h
            if (s * theta >= toppleEnd) {
                theta = s * toppleEnd
                omega = 0.0
                if (!isCarried && obstacles == null) mode = Mode.Finished
                return
            }
            // Past its tipping point gravity only takes it further over.
            if (s * theta < toppleStart) {
                theta = s * toppleStart
                omega = max(s * omega, 0.0) * s
            }
        }
    }

    /** Over the edge: keeps its horizontal speed, drops, and turns over as it lands. */
    private fun stepFallingOff(i: Int, carry: DoubleArray, obstacles: List<LandingObstacle>?, blockers: List<WallConstraint>) {
        val dt = excitation.dt
        val contact = block.contact
        val fallTime = sqrt(2 * max(block.dropHeight, 0.05) / g)
        state.x += state.vx * dt
        state.y += state.vy * dt
        contact.adding(blockers).confine(state, carry)
        if (blockers.isNotEmpty()) contact.confine(state, carry)
        // It lands on whatever is beneath it: the floor, or furniture lower down.
        val around = obstacles ?: contact.obstacles
        var landsAt = max(block.dropHeight, 0.0)
        for (obstacle in around) {
            if (obstacle.top < 0.02 && -obstacle.top < landsAt &&
                ContactShape.overlaps(contact.pivotOffset, contact.halfLength, state.x, state.y, obstacle.corners)
            ) {
                landsAt = max(-obstacle.top, 0.0)
            }
        }
        dropVelocity += g * dt
        drop = min(drop + dropVelocity * dt, landsAt)
        val progress = min(drop / max(landsAt, 0.05), 1.0)
        val wallRoom = if (contact.hasWalls) contact.tiltLimit(fallSide, state.x, state.y, carry) else PI / 2
        // It turns over onto whatever is beside where it lands.
        val landingRoom = max(contact.landingTilt(fallSide, state.x, state.y, around.map { it.lowered(drop) }), 0.0)
        theta = fallSide * minOf(progress * PI / 2, wallRoom, landingRoom)
        if (drop >= landsAt || i * dt - (failureTime ?: 0.0) > fallTime * 1.5) mode = Mode.Finished
    }

    /**
     * Something ran into it: it moves by an offset (in its own frame) and carries on at a new
     * velocity, never through a wall or into something it can't shove.
     */
    fun shove(dx: Double, dy: Double, vx: Double, vy: Double, blockers: List<WallConstraint>) {
        state.x += dx
        state.y += dy
        state.vx = vx
        state.vy = vy
        if (mode == Mode.Rest && sqrt(vx * vx + vy * vy) > 1e-6) {
            mode = Mode.Slide
            hasSlid = true
        }
        block.contact.adding(blockers).confine(state)
        // Walls have the last word.
        block.contact.confine(state)
    }

    /**
     * Something it can't push aside stops it tipping past [limit]. Rocking, it bounces off; once
     * over, it leans on it, held up but never pushed back past the point where it went over.
     */
    fun stopTilt(limit: Double) {
        val s = if (theta >= 0) 1.0 else -1.0
        if (abs(theta) <= limit) return
        when (mode) {
            Mode.Rock -> {
                theta = s * max(limit, 0.0)
                if (s * omega > 0) omega *= -ContactShape.WALL_RESTITUTION
            }
            Mode.Toppling -> if (limit < toppleStart) {
                // Caught short of its tipping point by something that won't give way: its weight
                // swings it back, so it didn't go over after all.
                mode = Mode.Rock
                outcome = BlockOutcome.Stayed
                failureTime = null
                tipSide = 0
                theta = s * max(limit, 0.0)
                omega = 0.0
                roomPositive = PI / 2
                roomNegative = PI / 2
                measureTiltRoom(NO_CARRY)
            } else {
                theta = s * limit
                omega = 0.0
            }
            else -> Unit
        }
    }

    /** Keeps it clear of its walls wherever its support has carried it. */
    fun follow(carry: DoubleArray) {
        if (!isCarried) return
        block.contact.confine(state, carry)
        if (theta != 0.0) {
            val side = if (theta > 0) 1 else -1
            val limit = block.contact.tiltLimit(side, state.x, state.y, carry)
            if (abs(theta) > limit) {
                theta = side * limit
                if (side * omega > 0) omega = 0.0
            }
        }
    }

    fun response(): BlockResponse {
        val distance = sqrt(state.x * state.x + state.y * state.y)
        var result = outcome
        if (result == BlockOutcome.Stayed) {
            if (hasRocked && peakTip > 0.02) result = BlockOutcome.Rocked
            else if (hasSlid && distance > 0.005) result = BlockOutcome.Slid
        }
        return BlockResponse(
            outcome = result,
            slideDistance = distance,
            slidePath = path,
            peakTipRatio = if (result == BlockOutcome.Toppled) min(peakTip, 1.0) else peakTip,
            failureTime = failureTime,
            tipSide = tipSide,
            impacts = impacts,
            firstMotionTime = firstMotion,
            firstRockTime = firstRock,
        )
    }
}
