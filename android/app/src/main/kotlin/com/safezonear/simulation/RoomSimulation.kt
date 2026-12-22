package com.safezonear.simulation

import com.safezonear.model.Mat4
import com.safezonear.model.OrientedRect2D
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.safety.SpatialIntersectionEngine
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Shakes a whole room at once. Every object follows its own rigid-block equations, but they share the
 * floor: stepped together, sample by sample, they can't pass through one another.
 *
 *   sliding    furniture that slides into other furniture stops against it and shoves it, the lighter
 *              one giving way more (an inelastic impact). What it can't shove, it slides up to and stops
 *   rocking    whatever is in the way of something rocking or toppling is shoved aside, and something
 *              it can't shove knocks it back
 *   toppling   it comes to rest on whatever it falls onto, wherever that is now
 *
 * Only walls and fixed things can stop an object overturning, so having furniture nearby never makes
 * a verdict come out safer.
 */
class RoomSimulation private constructor(
    bodies: List<QuakeBody>,
    private val blocks: Map<String, RigidBlock>,
    private val excitations: Map<String, BlockExcitation>,
    private val releases: Map<String, Double>,
    private val count: Int,
    private val dt: Double,
    private val trackInterval: Double?,
) {
    class Outcome(val responses: Map<String, BlockResponse>, val tracks: Map<String, MotionTrack>)

    private enum class ContactState {
        Upright, Tilted, Fixed,

        /** Riding on the furniture it stands on: that furniture collides for it. */
        Away
    }

    /** A rectangle on the floor with its axes worked out once, since they never change during a run. */
    private class Base(
        val center: Vec2,
        val halfWidth: Float,
        val halfDepth: Float,
        val axisX: Vec2,
        val axisZ: Vec2,
        val minY: Float,
        val maxY: Float,
    ) {
        fun overlapsInHeight(other: Base) = minY < other.maxY - 0.02f && other.minY < maxY - 0.02f

        /** Half its extent along a unit axis. */
        fun reach(axis: Vec2) = abs(axisX dot axis) * halfWidth + abs(axisZ dot axis) * halfDepth
    }

    /** How deep two bases overlap, and the direction that pushes the second out the shortest way. */
    private class Overlap(val depth: Float, val normal: Vec2)

    private inner class Member(val index: Int, val body: QuakeBody, val host: Member?, val simulation: BlockSimulation?) {
        /** Built in or anchored: it never moves, and nothing moves it. */
        val isFixed = body.placement == Placement.BuiltIn || body.isAnchored

        /** It stands on the floor, so it can collide with the rest of the floor furniture. */
        val collides = host == null && (body.placement == Placement.Floor || body.placement == Placement.Raised || body.placement == Placement.BuiltIn)
        val hostCarry: HostCarry? = host?.takeIf { it.simulation != null && !it.body.isAnchored }?.let { hostCarry(body, it.body) }
        val axisX = body.footprint.axisX
        val axisZ = body.footprint.axisZ
        val rest = body.footprint.center2

        /** Half its footprint's diagonal, and its height: nothing it does reaches farther, m. */
        val radius = sqrt(body.footprint.halfWidth * body.footprint.halfWidth + body.footprint.halfDepth * body.footprint.halfDepth)
        val height = body.footprint.verticalExtent

        val partners = mutableListOf<Member>()

        /** Furniture it could land on, with corners in its own frame where they were scanned. */
        var landing: List<Pair<Member, LandingObstacle>> = emptyList()
        val recorder = trackInterval?.takeIf { simulation != null }?.let { MotionRecorder(it, dt, count) }

        /** Once it has fallen off its support: from which sample, and where the support had carried it. */
        var detachedAt = -1
        var detachedOffset = Vec2.Zero
        var detachedCarry = NO_CARRY
        val isDetached: Boolean get() = detachedAt >= 0

        /** Where it was after the last sample. */
        private var lastX = 0.0
        private var lastY = 0.0
        private var lastTheta = 0.0
        var moving = false

        fun rememberPose() {
            val s = simulation ?: return
            lastX = s.state.x
            lastY = s.state.y
            lastTheta = s.theta
        }

        fun checkMoving() {
            val s = simulation ?: return
            moving = s.state.x != lastX || s.state.y != lastY || s.theta != lastTheta
        }

        /** How far whatever it stands on has carried it, or had, when it fell off. */
        fun carrierOffset(): Vec2 {
            if (isDetached) return detachedOffset
            val h = host ?: return Vec2.Zero
            val s = h.simulation ?: return Vec2.Zero
            return if (h.isFixed) Vec2.Zero else h.body.worldDirection(s.state.x, s.state.y)
        }

        /** How far it has moved across the floor, with whatever it stands on. */
        fun worldSlide(): Vec2 {
            val offset = carrierOffset()
            val s = simulation
            return if (s != null && !isFixed) offset + body.worldDirection(s.state.x, s.state.y) else offset
        }

        /** How far its support has carried it toward each of its walls. */
        fun carry(): DoubleArray {
            if (isDetached) return detachedCarry
            val h = host ?: return NO_CARRY
            val s = h.simulation ?: return NO_CARRY
            return if (h.isFixed) NO_CARRY else hostCarry?.carry(s.state.x, s.state.y, s.theta) ?: NO_CARRY
        }

        fun velocity(): Vec2 = simulation?.let { body.worldDirection(it.state.vx, it.state.vy) } ?: Vec2.Zero

        /** Where its base is now. */
        fun base(): Base {
            val f = body.footprint
            val drop = simulation?.drop?.toFloat() ?: 0f
            return Base(rest + worldSlide(), f.halfWidth, f.halfDepth, axisX, axisZ, f.minY - drop, f.maxY - drop)
        }

        fun state(): ContactState {
            val s = simulation
            if (s == null || isFixed) return ContactState.Fixed
            // On top of furniture it rides along. Once it falls off, it's something to run into, not
            // to shove. The same goes for something that came off the wall.
            val falling = s.mode == BlockSimulation.Mode.FallingOff || s.drop > 0
            if (host != null) return if (isDetached && (falling || s.mode == BlockSimulation.Mode.Finished)) ContactState.Tilted else ContactState.Away
            // Still on the wall, it's as fixed as the wall it hangs on.
            if (s.mode == BlockSimulation.Mode.Mounted) return ContactState.Fixed
            if (falling) return ContactState.Tilted
            return if (s.isUpright) ContactState.Upright else ContactState.Tilted
        }

        /** How far it can move in [direction] before one of its walls stops it, m. */
        fun roomToward(direction: Vec2): Float {
            val s = simulation ?: return 0f
            var room = Float.MAX_VALUE
            for (wall in s.block.contact.walls) {
                val toward = body.worldDirection(wall.nx, wall.ny) dot direction
                if (toward <= 1e-3f) continue
                val left = wall.gap - (wall.nx * s.state.x + wall.ny * s.state.y)
                room = min(room, max(left.toFloat(), 0f) / toward)
            }
            return room
        }

        /** Its box where it is now, or tilted to [tilt] instead. */
        fun box(tilt: Double? = null): OrientedBox {
            val s = simulation
            if (s == null || isFixed) return OrientedBox(body.restMatrix, body.footprint)
            val carried = body.localDirection(carrierOffset())
            val motion = body.motionMatrix((s.state.x + carried.x).toFloat(), (s.state.y + carried.y).toFloat(), (tilt ?: s.theta).toFloat(), s.drop.toFloat())
            return OrientedBox(body.restMatrix * motion, body.footprint)
        }

        fun push(offset: Vec2, velocity: Vec2) {
            val s = simulation ?: return
            val local = body.localDirection(offset)
            val v = body.localDirection(velocity)
            // Pushed into something it can't shove, it stops against it.
            s.shove(local.x, local.y, v.x, v.y, blockers(this))
        }
    }

    private val members: List<Member>
    private val pairs: List<Pair<Member, Member>>

    init {
        val built = mutableListOf<Member>()
        val byId = mutableMapOf<String, Member>()
        QuakeEngine.hostFirstOrder(bodies).forEachIndexed { index, body ->
            val host = body.hostId?.let(byId::get)
            val block = blocks[body.id]
            val excitation = excitations[body.id]
            val simulation = if (block != null && excitation != null) {
                // Anchored furniture stays put in the playback, so it carries nothing.
                val isCarried = host != null && blocks[host.body.id] != null && !host.body.isAnchored
                BlockSimulation(block, excitation, isCarried, mounted = body.placement == Placement.WallMounted)
            } else {
                null
            }
            Member(index, body, host, simulation).also { built += it; byId[body.id] = it }
        }
        members = built

        for (member in members) {
            // Built-in and anchored things are barriers, already in its contact shape.
            member.landing = members.mapNotNull { other ->
                if (other === member || other === member.host || other.host === member || other.isFixed) return@mapNotNull null
                obstacle(other.body, member.body)?.let { other to it }
            }
        }

        // Every pair that could meet: floor furniture overlapping in height, and anything that stands
        // on furniture or hangs on a wall with the floor furniture it could fall among. Not both
        // fixed, and not already intersecting where the scan put them.
        pairs = buildList {
            for (i in members.indices) for (j in i + 1 until members.size) {
                val a = members[i]
                val b = members[j]
                if (!a.collides && !b.collides || a.host != null && b.host != null) continue
                if (a.host === b || b.host === a) continue
                if (a.isFixed && b.isFixed || a.simulation == null && b.simulation == null) continue
                val baseA = a.base()
                val baseB = b.base()
                val sameHeight = baseA.overlapsInHeight(baseB)
                if (a.collides && b.collides && !sameHeight) continue
                if (sameHeight && penetration(baseA, baseB) != null) continue
                add(a to b)
                a.partners += b
                b.partners += a
            }
        }
    }

    /**
     * What an upright piece can't shove out of its way, as walls for it to slide up against this
     * step, so it stops at them instead of being pushed back out after it got in.
     */
    private fun blockers(member: Member): List<WallConstraint> {
        val s = member.simulation ?: return emptyList()
        if (member.partners.isEmpty()) return emptyList()
        // Upright on the floor, it shoves other furniture and is stopped only by what won't move.
        // Riding on furniture, or falling, it can't shove anything: all of it stops it.
        val upright = member.collides && member.state() == ContactState.Upright
        val riding = member.host != null && !member.isDetached && s.mode != BlockSimulation.Mode.Finished
        val falling = s.mode == BlockSimulation.Mode.FallingOff
        if (!upright && !riding && !falling) return emptyList()

        val position = member.rest + member.worldSlide()
        var mine: Base? = null
        var walls: MutableList<WallConstraint>? = null
        for (other in member.partners) {
            // Certainly out of reach this step: skip it before working out the exact gap.
            val reach = member.radius + other.radius + other.height + 0.5f
            if ((other.rest + other.worldSlide() - position).lengthSquared > 2 * reach * reach) continue
            val otherState = other.state()
            if (otherState == ContactState.Away) continue
            val own = mine ?: member.base().also { mine = it }
            val solid = solidBase(other, otherState, own) ?: continue
            val (normal, gap) = separation(own, solid)
            if (gap >= 0.5f) continue
            // Upright furniture it can shove counts only as far as that furniture can give.
            var give = 0f
            if (upright && otherState == ContactState.Upright) {
                give = other.roomToward(normal)
                if (give >= 0.5f) continue
            }
            val local = member.body.localDirection(normal)
            val slid = normal dot member.body.worldDirection(s.state.x, s.state.y)
            walls = (walls ?: mutableListOf()).apply { add(WallConstraint(local.x, local.y, (gap + give + slid).toDouble())) }
        }
        return walls ?: emptyList()
    }

    /**
     * The floor area a member fills at the height of [seeing]: its base, and for something leaning, as
     * far out as its face reaches at that height. Null if they don't overlap in height.
     */
    private fun solidBase(member: Member, state: ContactState, seeing: Base): Base? {
        val solid = member.base()
        if (!seeing.overlapsInHeight(solid)) return null
        val s = member.simulation
        if (state != ContactState.Tilted || s == null) return solid
        val depth = 2 * s.block.contact.pivotOffset
        val reach = ContactShape.clearance(abs(s.theta), (seeing.minY - solid.minY).toDouble(), (seeing.maxY - solid.minY).toDouble(), member.height.toDouble(), depth).toFloat()
        if (reach <= 0) return solid
        val shift = member.body.tippingAxis * ((if (s.theta >= 0) 1f else -1f) * reach / 2)
        val alongX = member.body.tipsAlongLocalX
        return Base(
            solid.center + shift,
            solid.halfWidth + if (alongX) reach / 2 else 0f,
            solid.halfDepth + if (alongX) 0f else reach / 2,
            solid.axisX, solid.axisZ, solid.minY, solid.maxY,
        )
    }

    /** Separates two pieces of furniture if they have run into each other. Returns whether anything moved. */
    private fun resolve(a: Member, b: Member): Boolean {
        val first = a.state()
        val second = b.state()
        if (first == ContactState.Away || second == ContactState.Away) return false
        // Too far apart to touch: upright, nothing reaches past its footprint; tipping, nothing
        // reaches farther than its height beyond it.
        val apart = a.rest + a.worldSlide() - b.rest - b.worldSlide()
        val reach = a.radius + b.radius + (if (first == ContactState.Tilted) a.height else 0f) + (if (second == ContactState.Tilted) b.height else 0f)
        if (apart.lengthSquared >= reach * reach) return false
        // Something that fell off its support only meets what's at its height now.
        if ((!a.collides || !b.collides) && !a.base().overlapsInHeight(b.base())) return false
        return when {
            first == ContactState.Tilted && second == ContactState.Tilted -> untangle(a, b) || untangle(b, a)
            first == ContactState.Upright && second == ContactState.Tilted -> clear(a, b)
            first == ContactState.Tilted && second == ContactState.Upright -> clear(b, a)
            first == ContactState.Upright || second == ContactState.Upright -> separate(a, b, first == ContactState.Upright, second == ContactState.Upright)
            else -> false
        }
    }

    /** Two pieces both tipping, run into each other: the first is held back as upright as it takes. */
    private fun untangle(member: Member, other: Member): Boolean {
        val s = member.simulation ?: return false
        val theta = s.theta
        val obstacle = other.box()
        if (!member.box().intersects(obstacle) || member.box(0.0).intersects(obstacle)) return false
        // The largest lean, toward the same side, that clears it.
        var clear = 0.0
        var blocked = abs(theta)
        repeat(12) {
            val mid = (clear + blocked) / 2
            if (member.box(if (theta >= 0) mid else -mid).intersects(obstacle)) blocked = mid else clear = mid
        }
        s.stopTilt(clear)
        return s.theta != theta
    }

    /**
     * Two upright pieces whose footprints overlap: pushed apart, the lighter one further, and left
     * moving together along the push (an inelastic impact).
     */
    private fun separate(a: Member, b: Member, aMoves: Boolean, bMoves: Boolean): Boolean {
        val overlap = penetration(a.base(), b.base()) ?: return false
        if (overlap.depth <= SLOP) return false
        val normal = overlap.normal
        val massA = if (aMoves) a.simulation!!.block.mass.toFloat() else 0f
        val massB = if (bMoves) b.simulation!!.block.mass.toFloat() else 0f
        val shareA = if (!aMoves) 0f else if (!bMoves) 1f else massB / (massA + massB)
        val shareB = if (!bMoves) 0f else if (!aMoves) 1f else massA / (massA + massB)

        val velocityA = if (aMoves) a.velocity() else Vec2.Zero
        val velocityB = if (bMoves) b.velocity() else Vec2.Zero
        val closing = (velocityA - velocityB) dot normal
        val common = if (aMoves && bMoves) (massA * (velocityA dot normal) + massB * (velocityB dot normal)) / (massA + massB) else 0f
        if (aMoves) a.push(-normal * (overlap.depth * shareA), if (closing > 0) velocityA + normal * (common - (velocityA dot normal)) else velocityA)
        if (bMoves) b.push(normal * (overlap.depth * shareB), if (closing > 0) velocityB + normal * (common - (velocityB dot normal)) else velocityB)

        // If one was stopped short, by a wall or something it can't shove, the other takes the rest.
        // Still wedged: whatever leans against them on the far side is pushed back up to make room.
        for (makingRoom in booleanArrayOf(false, true)) {
            for (moveB in booleanArrayOf(true, false)) {
                if (!(if (moveB) bMoves else aMoves)) continue
                val member = if (moveB) b else a
                val left = penetration(a.base(), b.base()) ?: return true
                if (left.depth <= SLOP) return true
                val along = if (moveB) left.normal else -left.normal
                if (!makingRoom || makeRoom(member, along, left.depth)) member.push(along * left.depth, member.velocity())
            }
        }
        return true
    }

    /**
     * Something leaning or lying against [member] on the side it must move toward is pushed back toward
     * upright, just enough to leave it [distance] more room.
     */
    private fun makeRoom(member: Member, direction: Vec2, distance: Float): Boolean {
        var made = false
        val here = member.base()
        for (other in member.partners) {
            if (other.state() != ContactState.Tilted) continue
            val s = other.simulation ?: continue
            if (s.mode != BlockSimulation.Mode.Rock && s.mode != BlockSimulation.Mode.Toppling) continue
            val there = other.base()
            if (((there.center - here.center) dot direction) <= 0) continue
            val gap = distanceAhead(other, there, here, if (s.theta >= 0) 1 else -1)
            if (gap.isNaN()) continue
            // Out of its reach even lying flat: it isn't what's in the way.
            val lean = ContactShape.contactTilt(max(gap - distance, 0.0), (here.minY - there.minY).toDouble(), (here.maxY - there.minY).toDouble(), other.height.toDouble())
            if (lean.isNaN()) continue
            val before = s.theta
            s.stopTilt(lean)
            if (s.theta != before) {
                other.moving = true
                made = true
            }
        }
        return made
    }

    /**
     * Something upright in the way of a piece that's rocking or has toppled: it's shoved out of the
     * space that piece sweeps. If it can't go, it stops the tipping piece instead.
     */
    private fun clear(upright: Member, tilted: Member): Boolean {
        val s = tilted.simulation ?: return false
        var moved = false
        // Off its base first.
        penetration(tilted.base(), upright.base())?.takeIf { it.depth > SLOP }?.let {
            upright.push(it.normal * it.depth, withoutComponent(upright.velocity(), it.normal))
            moved = true
        }

        val side = if (s.theta >= 0) 1 else -1
        val contact = s.block.contact
        val direction = tilted.body.tippingAxis * side.toFloat()
        val tiltedBase = tilted.base()
        var uprightBase = upright.base()
        val bottom = (uprightBase.minY - tiltedBase.minY).toDouble()
        val top = (uprightBase.maxY - tiltedBase.minY).toDouble()
        val needed = ContactShape.clearance(abs(s.theta), bottom, top, contact.height, 2 * contact.pivotOffset)
        if (needed <= 0) return moved
        val gap = distanceAhead(tilted, tiltedBase, uprightBase, side)
        if (gap.isNaN() || gap >= needed - SLOP) return moved
        upright.push(direction * (needed - gap).toFloat(), withoutComponent(upright.velocity(), direction))
        // Pinned: the tipping piece can't lean further than the gap it was left.
        uprightBase = upright.base()
        val left = distanceAhead(tilted, tiltedBase, uprightBase, side)
        if (!left.isNaN() && left < needed - SLOP) {
            val limit = ContactShape.contactTilt(left, bottom, top, contact.height)
            if (!limit.isNaN()) s.stopTilt(limit)
        }
        return true
    }

    /** [velocity] without the part of it heading against [direction]. */
    private fun withoutComponent(velocity: Vec2, direction: Vec2): Vec2 {
        val into = velocity dot direction
        return if (into < 0) velocity - direction * into else velocity
    }

    /** How far the nearest part of [other] is ahead of [member]'s pivot edge as it tips toward [side], NaN if none. */
    private fun distanceAhead(member: Member, here: Base, other: Base, side: Int): Double {
        val contact = member.simulation?.block?.contact ?: member.body.contact
        val body = member.body
        val polygon = DoubleArray(8)
        for (i in 0 until 4) {
            val sx = if (i == 1 || i == 2) other.halfWidth else -other.halfWidth
            val sz = if (i >= 2) other.halfDepth else -other.halfDepth
            val offset = other.center + other.axisX * sx + other.axisZ * sz - here.center
            polygon[i * 2] = (offset dot body.tippingAxis).toDouble()
            polygon[i * 2 + 1] = (offset dot body.crossAxis).toDouble()
        }
        return ContactShape.nearestAhead(polygon, 0.0, 0.0, side.toDouble(), contact.pivotOffset, contact.halfLength)
    }

    private fun run(): Outcome {
        for (i in 0 until count) {
            for (member in members) {
                val recorder = member.recorder ?: continue
                if (member.isDetached) {
                    val offset = member.body.localDirection(member.detachedOffset)
                    recorder.record(member.simulation!!, i, offset.x, offset.y)
                } else {
                    recorder.record(member.simulation!!, i)
                }
            }

            for (member in members) step(member, i)
            for (member in members) member.checkMoving()
            for (pass in 0 until CONTACT_PASSES) {
                var moved = false
                for ((a, b) in pairs) {
                    if ((a.moving || b.moving) && resolve(a, b)) {
                        a.moving = true
                        b.moving = true
                        moved = true
                    }
                }
                if (!moved) break
            }
            for (member in members) member.rememberPose()
            // Whatever rides on furniture that was just shoved goes with it, clear of the walls.
            for (member in members) {
                if (member.host != null && !member.isDetached) member.simulation?.takeIf { it.isCarried }?.follow(member.carry())
            }
        }

        val simulated = members.filter { it.simulation != null }
        return Outcome(
            responses = simulated.associate { it.body.id to it.simulation!!.response() },
            tracks = simulated.filter { it.recorder != null }.associate { it.body.id to it.recorder!!.finished(it.detachedAt.takeIf { at -> at >= 0 }) },
        )
    }

    private fun step(member: Member, i: Int) {
        val s = member.simulation ?: return
        if (s.isSettled(recording = true)) return
        if (s.mode == BlockSimulation.Mode.Mounted) {
            val at = releases[member.body.id] ?: return
            if (i * dt < at) return
            s.release(at)
        }
        val supportFailed = !member.isDetached && member.host?.let { !it.isFixed && it.simulation?.hasFailed == true } == true

        // Something going over or falling lands on the furniture where it is now.
        var obstacles: List<LandingObstacle>? = null
        if (s.mayLand) {
            val carried = member.carrierOffset()
            obstacles = member.landing.map { (other, scanned) ->
                val shift = member.body.localDirection(other.worldSlide() - carried)
                LandingObstacle(DoubleArray(scanned.corners.size) { scanned.corners[it] + if (it % 2 == 0) shift.x else shift.y }, scanned.bottom, scanned.top)
            }
        }
        s.step(i, member.carry(), supportFailed, obstacles, blockers(member))

        // Off the edge of its support: from now on it lies where it falls.
        if (member.host != null && !member.isDetached && s.mode == BlockSimulation.Mode.FallingOff) {
            val offset = member.carrierOffset()
            val carry = member.carry()
            member.detachedOffset = offset
            member.detachedCarry = carry
            member.detachedAt = i + 1
        }
    }

    /** An object's box in the room, for testing whether two of them intersect. */
    class OrientedBox(matrix: Mat4, footprint: OrientedRect2D) {
        private val center = matrix.translation
        private val axes = arrayOf(matrix.axisX.normalized(), matrix.axisY.normalized(), matrix.axisZ.normalized())
        private val half = floatArrayOf(footprint.halfWidth, footprint.verticalExtent / 2, footprint.halfDepth)
        private val radius = sqrt(half[0] * half[0] + half[1] * half[1] + half[2] * half[2])

        private fun reach(axis: Vec3) = abs(axes[0] dot axis) * half[0] + abs(axes[1] dot axis) * half[1] + abs(axes[2] dot axis) * half[2]

        /** Separating axis theorem over the 15 candidate axes; touching doesn't count. */
        fun intersects(other: OrientedBox): Boolean {
            val offset = other.center - center
            if (offset.length >= radius + other.radius) return false
            fun separates(axis: Vec3) = abs(offset dot axis) >= reach(axis) + other.reach(axis) - SLOP * 4
            if (axes.any(::separates) || other.axes.any(::separates)) return false
            for (a in axes) for (b in other.axes) {
                val cross = a cross b
                val length = cross.length
                if (length > 1e-4f && separates(cross / length)) return false
            }
            return true
        }
    }

    companion object {
        /** Overlap below this is touching, not passing through, m. */
        const val SLOP = 0.0005f

        /** Passes over the contacts each sample, so a push that shoves one thing into another settles. */
        private const val CONTACT_PASSES = 6

        /**
         * Shakes every object in [bodies] with one floor motion.
         *
         * @param blocks the (perturbed) block for each body that moves on its own.
         * @param excitations the floor motion resolved onto each such body's axes.
         * @param releases when each wall-hung body comes off the wall, s.
         * @param trackInterval records every body's motion for playback, if set.
         */
        fun run(
            bodies: List<QuakeBody>,
            blocks: Map<String, RigidBlock>,
            excitations: Map<String, BlockExcitation>,
            releases: Map<String, Double>,
            count: Int,
            dt: Double,
            trackInterval: Double? = null,
        ): Outcome = RoomSimulation(bodies, blocks, excitations, releases, count, dt, trackInterval).run()

        private fun hostCarry(body: QuakeBody, host: QuakeBody): HostCarry {
            val base = host.footprint.minY
            val corners = body.footprint.corners.flatMap { point ->
                val p = host.localPoint(point)
                listOf(p.x, p.y, (body.footprint.minY - base).toDouble(), p.x, p.y, (body.footprint.maxY - base).toDouble())
            }.toDoubleArray()
            return HostCarry(host.contact.pivotOffset, corners, body.contact.walls.map { host.localDirection(body.worldDirection(it.nx, it.ny)) })
        }

        /** [other]'s box as something [body] could land on, if it's within reach. */
        private fun obstacle(other: QuakeBody, body: QuakeBody): LandingObstacle? {
            if (SpatialIntersectionEngine.horizontalDistance(body.footprint, other.footprint) >= body.height.toFloat() + 2) return null
            val base = body.footprint.minY
            return LandingObstacle(
                other.footprint.corners.toLocalPairs(body.footprint.center2, body.tippingAxis, body.crossAxis),
                (other.footprint.minY - base).toDouble(), (other.footprint.maxY - base).toDouble(),
            )
        }

        /** How far apart two bases are along the axis that separates them best, and that axis from [a] to [b]. */
        private fun separation(a: Base, b: Base): Pair<Vec2, Float> {
            val offset = b.center - a.center
            var normal = a.axisX
            var best = -Float.MAX_VALUE
            for (k in 0 until 4) {
                val axis = if (k == 0) a.axisX else if (k == 1) a.axisZ else if (k == 2) b.axisX else b.axisZ
                val along = offset dot axis
                val gap = abs(along) - a.reach(axis) - b.reach(axis)
                if (gap > best) {
                    best = gap
                    normal = if (along >= 0) axis else -axis
                }
            }
            return normal to best
        }

        private fun penetration(a: Base, b: Base): Overlap? {
            val between = b.center - a.center
            var depth = Float.MAX_VALUE
            var normal = Vec2.Zero
            for (k in 0 until 4) {
                val axis = if (k == 0) a.axisX else if (k == 1) a.axisZ else if (k == 2) b.axisX else b.axisZ
                val reach = a.reach(axis) + b.reach(axis)
                val offset = between dot axis
                val forward = reach - offset
                val backward = reach + offset
                if (forward <= 0 || backward <= 0) return null
                if (min(forward, backward) < depth) {
                    depth = min(forward, backward)
                    normal = if (forward < backward) axis else -axis
                }
            }
            return Overlap(depth, normal)
        }
    }
}
