//
//  RoomSimulation.swift
//  life-triangle
//
//  Shakes a whole room at once. Every object still follows its own rigid-block
//  equations, but they share the floor: stepped together, sample by sample,
//  they can't pass through one another.
//
//    sliding    furniture that slides into other furniture stops against it and
//               shoves it — the lighter one gives way more (an inelastic impact).
//               What it can't shove — built-in and anchored things, and whatever
//               is leaning or lying where it fell — it slides up to and stops, as
//               at a wall
//    rocking    whatever is in the way of something rocking or toppling is shoved
//               out of its way, and something it can't shove — pinned against a
//               wall — knocks it back
//    toppling   it comes to rest on whatever it falls onto, wherever that is now —
//               and so does something knocked off the furniture it stood on, which
//               lands on what's beneath it and from then on lies where it fell
//               instead of riding along
//
//  Only walls and fixed things can stop an object overturning. A nightstand
//  doesn't save anyone from a wardrobe, so having furniture nearby never makes
//  a verdict come out safer.
//

import Foundation
import simd

nonisolated enum RoomSimulation {
    struct Outcome: Sendable {
        var responses: [UUID: BlockResponse] = [:]
        var tracks: [UUID: MotionTrack] = [:]
    }

    /// Overlap below this is touching, not passing through, m.
    static let slop: Float = 0.0005
    /// Passes over the contacts each sample, so a push that shoves one thing into another settles.
    static let contactPasses = 6

    /// One object in the room, as the contacts see it.
    private struct Member {
        let body: QuakeBody
        /// Index into the simulations, for objects that move on their own.
        let simulation: Int?
        /// The member it stands on.
        let host: Int?
        let carry: HostCarry?
        /// It stands on the floor (or on something the scan missed), so it can collide with the
        /// rest of the floor furniture.
        let collides: Bool
        /// Built in or anchored: it never moves, and nothing moves it.
        let isFixed: Bool
        /// Its box, top and bottom, m.
        let bottom: Float
        let top: Float
        /// Half its footprint's diagonal, and its height: nothing it does reaches farther, m.
        let radius: Float
        let height: Float
        /// Furniture it could land on, with corners in its own frame where they were scanned.
        let landing: [(member: Int, obstacle: LandingObstacle)]
    }

    /// Shakes every object in `bodies` with one floor motion.
    ///
    /// - Parameters:
    ///   - blocks: the (perturbed) block for each body that moves on its own.
    ///   - excitations: the floor motion resolved onto each such body's axes.
    ///   - releases: when each wall-hung body comes off the wall, s.
    ///   - trackInterval: records every body's motion for playback, if set.
    static func run(_ bodies: [QuakeBody], blocks: [UUID: RigidBlock], excitations: [UUID: BlockExcitation], releases: [UUID: Double] = [:], count: Int, dt: Double, trackInterval: Double? = nil) -> Outcome {
        let order = QuakeEngine.hostFirstOrder(bodies)
        let indexByID = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element.id, $0.offset) })

        var simulations: [BlockSimulation] = []
        var simulationIndex: [Int?] = []
        for body in order {
            if let block = blocks[body.id], let excitation = excitations[body.id] {
                // Anchored furniture stays put in the playback, so it carries nothing.
                let isCarried = body.hostID.flatMap { indexByID[$0] }.map { blocks[order[$0].id] != nil && !order[$0].isAnchored } ?? false
                simulationIndex.append(simulations.count)
                simulations.append(BlockSimulation(block, excitation: excitation, isCarried: isCarried, mounted: body.placement == .wallMounted))
            } else {
                simulationIndex.append(nil)
            }
        }

        let members: [Member] = order.enumerated().map { index, body in
            let host = body.hostID.flatMap { indexByID[$0] }
            let carry = host.flatMap { hostIndex -> HostCarry? in
                simulationIndex[hostIndex] == nil || order[hostIndex].isAnchored ? nil : hostCarry(for: body, on: order[hostIndex])
            }
            let isFixed = body.placement == .builtIn || body.isAnchored
            let children = Set(order.indices.filter { order[$0].hostID == body.id })
            let landing: [(member: Int, obstacle: LandingObstacle)] = order.indices.compactMap { other in
                // Built-in and anchored things are barriers, already in its contact shape.
                guard other != index, other != host, !children.contains(other), order[other].placement != .builtIn, !order[other].isAnchored else { return nil }
                return obstacle(order[other], seenFrom: body).map { (member: other, obstacle: $0) }
            }
            return Member(
                body: body,
                simulation: simulationIndex[index],
                host: host,
                carry: carry,
                collides: host == nil && (body.placement == .floor || body.placement == .raised || body.placement == .builtIn),
                isFixed: isFixed,
                bottom: body.footprint.minY,
                top: body.footprint.maxY,
                radius: (body.footprint.halfWidth * body.footprint.halfWidth + body.footprint.halfDepth * body.footprint.halfDepth).squareRoot(),
                height: body.footprint.verticalExtent,
                landing: landing
            )
        }

        // Every pair that could meet: floor furniture overlapping in height, and anything that
        // stands on furniture or hangs on a wall with the floor furniture it could fall among —
        // not both fixed, and not already intersecting where the scan put them (a TV hanging above
        // a washer isn't: they only overlap on the floor plan).
        var pairs: [(Int, Int)] = []
        for a in members.indices {
            for b in members.indices where b > a {
                let first = members[a], second = members[b]
                guard first.collides || second.collides, first.host == nil || second.host == nil else { continue }
                guard first.host != b, second.host != a else { continue }
                guard !(first.isFixed && second.isFixed), first.simulation != nil || second.simulation != nil else { continue }
                let sameHeight = first.bottom < second.top - 0.02 && second.bottom < first.top - 0.02
                if first.collides && second.collides && !sameHeight { continue }
                if sameHeight, penetration(first.body.footprint, second.body.footprint) != nil { continue }
                pairs.append((a, b))
            }
        }

        var partners = Array(repeating: [Int](), count: members.count)
        for (a, b) in pairs {
            partners[a].append(b)
            partners[b].append(a)
        }

        var recorders = trackInterval.map { interval in Array(repeating: MotionRecorder(interval: interval, dt: dt), count: simulations.count) }
        /// Things that have fallen off their support: from which record sample, where the support
        /// had carried them by then, and how close to their walls that left them.
        var detached: [Int: (sample: Int, offset: SIMD2<Float>, carry: [Double])] = [:]
        /// Where each member was after the last sample: furniture that hasn't moved can't have run
        /// into anything that hasn't either.
        var lastPose = Array(repeating: SIMD3<Double>.zero, count: members.count)
        var moving = Array(repeating: false, count: members.count)
        /// The furniture around each member, where it is now — kept, and updated in place.
        var current = members.map { $0.landing.map(\.obstacle) }

        /// Where a member's base is now. Fixed things are where they were scanned.
        func footprint(_ member: Int) -> OrientedRect2D {
            var footprint = members[member].body.footprint
            let offset = worldSlide(member)
            footprint.centerX += offset.x
            footprint.centerZ += offset.y
            if let s = members[member].simulation {
                footprint.minY -= Float(simulations[s].drop)
                footprint.maxY -= Float(simulations[s].drop)
            }
            return footprint
        }

        /// How far whatever a member stands on has carried it — or had, when it fell off.
        func carrierOffset(_ member: Int) -> SIMD2<Float> {
            if let fall = detached[member] { return fall.offset }
            guard let host = members[member].host, let s = members[host].simulation, !members[host].isFixed else { return .zero }
            return members[host].body.worldDirection(simulations[s].slide)
        }

        /// How far a member has moved across the floor, with whatever it stands on.
        func worldSlide(_ member: Int) -> SIMD2<Float> {
            var offset = carrierOffset(member)
            if let s = members[member].simulation, !members[member].isFixed { offset += members[member].body.worldDirection(simulations[s].slide) }
            return offset
        }

        /// How far its support has carried a member toward each of its walls.
        func carry(_ member: Int) -> [Double] {
            if let fall = detached[member] { return fall.carry }
            guard let host = members[member].host, !members[host].isFixed, let s = members[host].simulation else { return [] }
            return members[member].carry?.carry(slide: simulations[s].slide, tilt: simulations[s].theta) ?? []
        }

        // MARK: Contacts

        /// What an upright piece can't shove out of its way — fixed furniture, and pieces leaning
        /// or lying where they fell — as walls for it to slide up against this step, so it stops at
        /// them instead of being pushed back out after it got in.
        func blockers(for member: Int) -> [WallConstraint] {
            guard let s = members[member].simulation else { return [] }
            // Upright on the floor, it shoves other furniture and is stopped only by what won't
            // move. Riding on furniture, or falling, it can't shove anything: all of it stops it.
            let upright = members[member].collides && state(member) == .upright
            let riding = members[member].host != nil && detached[member] == nil && simulations[s].mode != .finished
            let falling = simulations[s].mode == .fallingOff
            guard upright || riding || falling else { return [] }
            let mine = footprint(member)
            let body = members[member].body
            let own = body.worldDirection(simulations[s].slide)
            var walls: [WallConstraint] = []
            for other in partners[member] {
                let otherState = state(other)
                guard otherState != .away, let obstacle = solidFootprint(other, seenBy: mine) else { continue }
                let (normal, gap) = separation(mine, obstacle)
                // Out of reach this step, however fast it slides.
                guard gap < 0.5 else { continue }
                // Upright furniture it can shove counts only as far as that furniture can give —
                // pinned against a wall, it stops it like the wall would.
                var give: Float = 0
                if upright && otherState == .upright {
                    give = room(of: other, toward: normal)
                    guard give < 0.5 else { continue }
                }
                walls.append(WallConstraint(normal: body.localDirection(normal), gap: Double(gap + give + simd_dot(normal, own))))
            }
            return walls
        }

        /// How far a member can move in `direction` before one of its walls stops it, m.
        func room(of member: Int, toward direction: SIMD2<Float>) -> Float {
            guard let s = members[member].simulation else { return 0 }
            let body = members[member].body
            let contact = simulations[s].block.contact
            var room = Float.greatestFiniteMagnitude
            for wall in contact.walls {
                let toward = simd_dot(body.worldDirection(wall.normal), direction)
                guard toward > 1e-3 else { continue }
                let left = wall.gap - simd_dot(wall.normal, simulations[s].slide)
                room = min(room, max(Float(left), 0) / toward)
            }
            return room
        }

        /// The floor area a member fills at the height of `seeing`: its base, and for something
        /// leaning, as far out as its face reaches at that height. Nil if they don't overlap in height.
        func solidFootprint(_ member: Int, seenBy seeing: OrientedRect2D) -> OrientedRect2D? {
            var solid = footprint(member)
            guard seeing.minY < solid.maxY - 0.02, solid.minY < seeing.maxY - 0.02 else { return nil }
            guard state(member) == .tilted, let s = members[member].simulation else { return solid }
            let body = members[member].body
            let tilt = abs(simulations[s].theta)
            let depth = 2 * simulations[s].block.contact.pivotOffset
            let reach = Float(ContactShape.clearance(tilt: tilt, bottom: Double(seeing.minY - solid.minY), top: Double(seeing.maxY - solid.minY), height: Double(body.height), depth: depth))
            guard reach > 0 else { return solid }
            let shift = body.tippingAxis * (simulations[s].theta >= 0 ? 1 : -1) * (reach / 2)
            if body.tipsAlongLocalX { solid.halfWidth += reach / 2 } else { solid.halfDepth += reach / 2 }
            solid.centerX += shift.x
            solid.centerZ += shift.y
            return solid
        }

        /// Separates two pieces of floor furniture if they have run into each other. Returns
        /// whether anything moved.
        func resolve(_ a: Int, _ b: Int) -> Bool {
            let first = state(a), second = state(b)
            guard first != .away, second != .away else { return false }
            // Something that fell off its support only meets what's at its height now.
            if !members[a].collides || !members[b].collides {
                let one = footprint(a), other = footprint(b)
                guard one.minY < other.maxY - 0.02, other.minY < one.maxY - 0.02 else { return false }
            }
            // Too far apart to touch: upright, nothing reaches past its footprint; tipping, nothing
            // reaches farther than its height beyond it.
            let apart = SIMD2(members[a].body.footprint.centerX, members[a].body.footprint.centerZ) + worldSlide(a)
                - SIMD2(members[b].body.footprint.centerX, members[b].body.footprint.centerZ) - worldSlide(b)
            let reach = members[a].radius + members[b].radius + (first == .tilted ? members[a].height : 0) + (second == .tilted ? members[b].height : 0)
            guard simd_length_squared(apart) < reach * reach else { return false }
            switch (first, second) {
            case (.upright, .upright), (.upright, .fixed), (.fixed, .upright):
                return separate(a, b, aMoves: first == .upright, bMoves: second == .upright)
            case (.upright, .tilted):
                return clear(a, of: b)
            case (.tilted, .upright):
                return clear(b, of: a)
            case (.tilted, .tilted):
                return untangle(a, from: b) || untangle(b, from: a)
            default:
                return false
            }
        }

        /// The member's box where it is now, or tilted to `tilt` instead.
        func box(_ member: Int, tilt: Double? = nil) -> OrientedBox {
            let body = members[member].body
            guard let s = members[member].simulation, !members[member].isFixed else { return OrientedBox(body, matrix: body.restMatrix) }
            let slide = simulations[s].slide + body.localDirection(carrierOffset(member))
            let motion = body.motionMatrix(slide: SIMD2(Float(slide.x), Float(slide.y)), tilt: Float(tilt ?? simulations[s].theta), drop: Float(simulations[s].drop))
            return OrientedBox(body, matrix: body.restMatrix * motion)
        }

        /// Two pieces both tipping, run into each other: the first is held back, as far upright
        /// as it takes for them to clear. Returns whether it moved.
        func untangle(_ member: Int, from other: Int) -> Bool {
            guard let s = members[member].simulation else { return false }
            let theta = simulations[s].theta
            let obstacle = box(other)
            guard box(member).intersects(obstacle), !box(member, tilt: 0).intersects(obstacle) else { return false }
            // The largest lean, toward the same side, that clears it.
            var clear = 0.0, blocked = abs(theta)
            for _ in 0..<12 {
                let mid = (clear + blocked) / 2
                if box(member, tilt: theta >= 0 ? mid : -mid).intersects(obstacle) { blocked = mid } else { clear = mid }
            }
            let before = simulations[s].theta
            simulations[s].stopTilt(at: clear)
            return simulations[s].theta != before
        }

        func state(_ member: Int) -> ContactState {
            guard let s = members[member].simulation, !members[member].isFixed else { return .fixed }
            // On top of furniture it rides along. Once it falls off — and while it falls — it's in
            // the way: something to run into, not to shove. The same goes for something that
            // came off the wall.
            let falling = simulations[s].mode == .fallingOff || simulations[s].drop > 0
            if members[member].host != nil {
                return detached[member] != nil && (falling || simulations[s].mode == .finished) ? .tilted : .away
            }
            // Still on the wall, it's as fixed as the wall it hangs on.
            if simulations[s].mode == .mounted { return .fixed }
            if falling { return .tilted }
            return simulations[s].isUpright ? .upright : .tilted
        }

        /// Two upright pieces whose footprints overlap: pushed apart, the lighter one further, and
        /// left moving together along the push (an inelastic impact).
        func separate(_ a: Int, _ b: Int, aMoves: Bool, bMoves: Bool) -> Bool {
            guard let (depth, normal) = penetration(footprint(a), footprint(b)), depth > slop else { return false }
            let massA = aMoves ? members[a].simulation.map { simulations[$0].block.mass } ?? 0 : 0
            let massB = bMoves ? members[b].simulation.map { simulations[$0].block.mass } ?? 0 : 0
            let shareA: Float = !aMoves ? 0 : (!bMoves ? 1 : Float(massB / (massA + massB)))
            let shareB: Float = !bMoves ? 0 : (!aMoves ? 1 : Float(massA / (massA + massB)))

            let velocityA = aMoves ? world(a, simulations[members[a].simulation!].velocity) : .zero
            let velocityB = bMoves ? world(b, simulations[members[b].simulation!].velocity) : .zero
            let closing = simd_dot(velocityA - velocityB, normal)
            let common = aMoves && bMoves ? (Float(massA) * simd_dot(velocityA, normal) + Float(massB) * simd_dot(velocityB, normal)) / Float(massA + massB) : 0
            if aMoves {
                let newVelocity = closing > 0 ? velocityA + (common - simd_dot(velocityA, normal)) * normal : velocityA
                push(a, by: -normal * depth * shareA, velocity: newVelocity)
            }
            if bMoves {
                let newVelocity = closing > 0 ? velocityB + (common - simd_dot(velocityB, normal)) * normal : velocityB
                push(b, by: normal * depth * shareB, velocity: newVelocity)
            }
            // If one was stopped short — by a wall, or something it can't shove — the other takes
            // the rest.
            for (member, moves, sign) in [(b, bMoves, Float(1)), (a, aMoves, Float(-1))] where moves {
                guard let (left, along) = penetration(footprint(a), footprint(b)), left > slop else { break }
                guard let s = members[member].simulation else { continue }
                push(member, by: along * left * sign, velocity: world(member, simulations[s].velocity))
            }
            // Still wedged: whatever leans against them on the far side is pushed back up to make room.
            for (member, moves, sign) in [(b, bMoves, Float(1)), (a, aMoves, Float(-1))] where moves {
                guard let (left, along) = penetration(footprint(a), footprint(b)), left > slop else { break }
                guard let s = members[member].simulation else { continue }
                if makeRoom(for: member, toward: along * sign, by: left) {
                    push(member, by: along * left * sign, velocity: world(member, simulations[s].velocity))
                }
            }
            return true
        }

        /// Something leaning or lying against `member` on the side it must move toward is pushed
        /// back toward upright, just enough to leave it `distance` more room. Returns whether it did.
        func makeRoom(for member: Int, toward direction: SIMD2<Float>, by distance: Float) -> Bool {
            var made = false
            let here = footprint(member)
            for other in partners[member] where state(other) == .tilted {
                guard let t = members[other].simulation, simulations[t].mode == .rock || simulations[t].mode == .toppling else { continue }
                let there = footprint(other)
                guard simd_dot(SIMD2(there.centerX - here.centerX, there.centerZ - here.centerZ), direction) > 0 else { continue }
                let side: Float = simulations[t].theta >= 0 ? 1 : -1
                guard let gap = distanceAhead(of: other, to: member, side: side) else { continue }
                let bottom = Double(here.minY - there.minY), top = Double(here.maxY - there.minY)
                // Out of its reach even lying flat: it isn't what's in the way.
                guard let lean = ContactShape.contactTilt(distance: max(gap - Double(distance), 0), bottom: bottom, top: top, height: Double(members[other].height)) else { continue }
                let before = simulations[t].theta
                simulations[t].stopTilt(at: lean)
                if simulations[t].theta != before {
                    moving[other] = true
                    made = true
                }
            }
            return made
        }

        /// Something upright in the way of a piece that's rocking or has toppled: it's shoved out
        /// of the space that piece sweeps. If it can't go — pinned against a wall — it stops the
        /// tipping piece instead.
        func clear(_ upright: Int, of tilted: Int) -> Bool {
            guard let t = members[tilted].simulation else { return false }
            var moved = false
            // Off its base first.
            if let (depth, normal) = penetration(footprint(tilted), footprint(upright)), depth > slop {
                let velocity = world(upright, simulations[members[upright].simulation!].velocity)
                let into = simd_dot(velocity, normal)
                push(upright, by: normal * depth, velocity: into < 0 ? velocity - into * normal : velocity)
                moved = true
            }

            let simulation = simulations[t]
            let side: Float = simulation.theta >= 0 ? 1 : -1
            let tilt = abs(simulation.theta)
            let contact = simulation.block.contact
            let body = members[tilted].body
            let direction = body.tippingAxis * side
            let base = footprint(tilted).minY
            let bottom = Double(footprint(upright).minY - base)
            let top = Double(footprint(upright).maxY - base)
            let needed = ContactShape.clearance(tilt: tilt, bottom: bottom, top: top, height: contact.height, depth: 2 * contact.pivotOffset)
            guard needed > 0 else { return moved }
            guard let gap = distanceAhead(of: tilted, to: upright, side: side) else { return moved }
            if gap < needed - Double(slop) {
                let velocity = world(upright, simulations[members[upright].simulation!].velocity)
                let into = simd_dot(velocity, direction)
                push(upright, by: direction * Float(needed - gap), velocity: into < 0 ? velocity - into * direction : velocity)
                moved = true
                // Pinned: the tipping piece can't lean further than the gap it was left.
                if let left = distanceAhead(of: tilted, to: upright, side: side), left < needed - Double(slop),
                   let limit = ContactShape.contactTilt(distance: left, bottom: bottom, top: top, height: contact.height) {
                    simulations[t].stopTilt(at: limit)
                }
            }
            return moved
        }

        /// How far the nearest part of `other` is ahead of `member`'s pivot edge, within the strip
        /// `member` sweeps as it tips toward `side`, m — nil if it's not in that strip.
        func distanceAhead(of member: Int, to other: Int, side: Float) -> Double? {
            let body = members[member].body
            let contact = members[member].simulation.map { simulations[$0].block.contact } ?? body.contact
            let here = footprint(member)
            let center = SIMD2(here.centerX, here.centerZ)
            let polygon = footprint(other).corners.map { point -> SIMD2<Double> in
                let offset = point - center
                return SIMD2(Double(simd_dot(offset, body.tippingAxis)), Double(simd_dot(offset, body.crossAxis)))
            }
            return ContactShape.nearestAhead(polygon, offset: .zero, side: Double(side), pivot: contact.pivotOffset, halfLength: contact.halfLength)
        }

        func world(_ member: Int, _ local: SIMD2<Double>) -> SIMD2<Float> {
            members[member].body.worldDirection(local)
        }

        func push(_ member: Int, by offset: SIMD2<Float>, velocity: SIMD2<Float>) {
            guard let s = members[member].simulation else { return }
            let body = members[member].body
            // Pushed into something it can't shove, it stops against it.
            simulations[s].shove(by: body.localDirection(offset), velocity: body.localDirection(velocity), blockers: blockers(for: member))
        }

        for i in 0..<count {
            if recorders != nil {
                for index in members.indices {
                    guard let s = members[index].simulation else { continue }
                    let offset = detached[index].map { members[index].body.localDirection($0.offset) } ?? .zero
                    recorders![s].record(simulations[s], at: i, offset: offset)
                }
            }

            for index in members.indices {
                guard let s = members[index].simulation, !simulations[s].isSettled(recording: true) else { continue }
                if simulations[s].mode == .mounted, let at = releases[members[index].body.id], Double(i) * dt >= at {
                    simulations[s].release(at: at)
                }
                var supportFailed = false
                if detached[index] == nil, let host = members[index].host, !members[host].isFixed, let hostSimulation = members[host].simulation {
                    supportFailed = simulations[hostSimulation].hasFailed
                }
                // Something going over or falling lands on the furniture where it is now.
                var obstacles: [LandingObstacle]?
                if simulations[s].mayLand {
                    let body = members[index].body
                    let carried = carrierOffset(index)
                    for (k, entry) in members[index].landing.enumerated() {
                        let shift = body.localDirection(worldSlide(entry.member) - carried)
                        for c in entry.obstacle.corners.indices { current[index][k].corners[c] = entry.obstacle.corners[c] + shift }
                    }
                    obstacles = current[index]
                }
                simulations[s].step(i, carry: carry(index), supportFailed: supportFailed, obstacles: obstacles, blockers: blockers(for: index))
                // Off the edge of its support: from now on it lies where it falls.
                if members[index].host != nil, detached[index] == nil, simulations[s].mode == .fallingOff {
                    detached[index] = (i + 1, carrierOffset(index), carry(index))
                }
            }

            for index in members.indices {
                guard let s = members[index].simulation else { continue }
                let pose = SIMD3(simulations[s].slide.x, simulations[s].slide.y, simulations[s].theta)
                moving[index] = pose != lastPose[index]
            }
            for _ in 0..<contactPasses {
                var moved = false
                for (a, b) in pairs where (moving[a] || moving[b]) && resolve(a, b) {
                    moving[a] = true
                    moving[b] = true
                    moved = true
                }
                if !moved { break }
            }
            for index in members.indices {
                guard let s = members[index].simulation else { continue }
                lastPose[index] = SIMD3(simulations[s].slide.x, simulations[s].slide.y, simulations[s].theta)
            }
            // Whatever rides on furniture that was just shoved goes with it, clear of the walls.
            for index in members.indices where members[index].host != nil && detached[index] == nil {
                if let s = members[index].simulation { simulations[s].follow(carry: carry(index)) }
            }
        }

        var outcome = Outcome()
        for index in members.indices {
            guard let s = members[index].simulation else { continue }
            let track = recorders.map { $0[s].finished(count: count, detachedAt: detached[index]?.sample) }
            outcome.responses[members[index].body.id] = simulations[s].response(track: track)
            if let track { outcome.tracks[members[index].body.id] = track }
        }
        return outcome
    }

    private enum ContactState {
        case upright
        case tilted
        case fixed
        /// Riding on the furniture it stands on: that furniture collides for it.
        case away
    }

    // MARK: Geometry

    /// An object's box in the room, for testing whether two of them intersect.
    struct OrientedBox {
        var center: SIMD3<Float>
        var x: SIMD3<Float>
        var y: SIMD3<Float>
        var z: SIMD3<Float>
        var half: SIMD3<Float>

        init(_ body: QuakeBody, matrix: simd_float4x4) {
            center = SIMD3(matrix.columns.3.x, matrix.columns.3.y, matrix.columns.3.z)
            x = simd_normalize(SIMD3(matrix.columns.0.x, matrix.columns.0.y, matrix.columns.0.z))
            y = simd_normalize(SIMD3(matrix.columns.1.x, matrix.columns.1.y, matrix.columns.1.z))
            z = simd_normalize(SIMD3(matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z))
            let f = body.footprint
            half = SIMD3(f.halfWidth, f.verticalExtent / 2, f.halfDepth)
        }

        /// Half the box's diagonal: nothing farther than this from its centre is inside it.
        var radius: Float { simd_length(half) }

        private func reach(along axis: SIMD3<Float>) -> Float {
            abs(simd_dot(x, axis)) * half.x + abs(simd_dot(y, axis)) * half.y + abs(simd_dot(z, axis)) * half.z
        }

        /// Separating axis theorem over the 15 candidate axes; touching (within `slop`) doesn't count.
        func intersects(_ other: OrientedBox) -> Bool {
            let offset = other.center - center
            guard simd_length(offset) < radius + other.radius else { return false }
            func separates(_ axis: SIMD3<Float>) -> Bool {
                abs(simd_dot(offset, axis)) >= reach(along: axis) + other.reach(along: axis) - RoomSimulation.slop * 4
            }
            for axis in [x, y, z, other.x, other.y, other.z] where separates(axis) { return false }
            for a in [x, y, z] {
                for b in [other.x, other.y, other.z] {
                    let cross = simd_cross(a, b)
                    let length = simd_length(cross)
                    if length > 1e-4, separates(cross / length) { return false }
                }
            }
            return true
        }
    }

    /// How the furniture `body` stands on carries it toward each of its walls.
    static func hostCarry(for body: QuakeBody, on host: QuakeBody) -> HostCarry {
        let base = host.footprint.minY
        let corners = body.footprint.corners.flatMap { point -> [SIMD3<Double>] in
            let p = host.localPoint(point)
            return [SIMD3(p.x, p.y, Double(body.footprint.minY - base)), SIMD3(p.x, p.y, Double(body.footprint.maxY - base))]
        }
        let normals = body.contact.walls.map { host.localDirection(body.worldDirection($0.normal)) }
        return HostCarry(hostPivot: host.contact.pivotOffset, corners: corners, normals: normals)
    }

    /// `other`'s box as something `body` could land on, if it's within reach.
    private static func obstacle(_ other: QuakeBody, seenFrom body: QuakeBody) -> LandingObstacle? {
        let base = body.footprint.minY
        guard SpatialIntersectionEngine.horizontalDistance(body.footprint, other.footprint) < Float(body.height) + 2 else { return nil }
        return LandingObstacle(corners: other.footprint.corners.map(body.localPoint), bottom: Double(other.footprint.minY - base), top: Double(other.footprint.maxY - base))
    }

    /// How far apart two footprints are, along the axis that separates them best, and that axis
    /// pointing from `a` toward `b` — negative when they overlap (by at least that much).
    static func separation(_ a: OrientedRect2D, _ b: OrientedRect2D) -> (normal: SIMD2<Float>, gap: Float) {
        let axesA = a.axes, axesB = b.axes
        let offset = SIMD2(b.centerX - a.centerX, b.centerZ - a.centerZ)
        var best = (normal: axesA.x, gap: -Float.greatestFiniteMagnitude)
        for axis in [axesA.x, axesA.z, axesB.x, axesB.z] {
            let reach = abs(simd_dot(axesA.x, axis)) * a.halfWidth + abs(simd_dot(axesA.z, axis)) * a.halfDepth
                + abs(simd_dot(axesB.x, axis)) * b.halfWidth + abs(simd_dot(axesB.z, axis)) * b.halfDepth
            let along = simd_dot(offset, axis)
            let gap = abs(along) - reach
            if gap > best.gap { best = (along >= 0 ? axis : -axis, gap) }
        }
        return best
    }

    /// How deep two footprints overlap, and the direction that pushes `b` out of `a` the shortest
    /// way (separating axis theorem) — nil if they don't overlap.
    static func penetration(_ a: OrientedRect2D, _ b: OrientedRect2D) -> (depth: Float, normal: SIMD2<Float>)? {
        let axesA = a.axes, axesB = b.axes
        let centerA = SIMD2(a.centerX, a.centerZ), centerB = SIMD2(b.centerX, b.centerZ)
        /// A footprint's extent along an axis: its centre's projection, plus or minus this.
        func reach(_ axes: (x: SIMD2<Float>, z: SIMD2<Float>), _ rect: OrientedRect2D, _ axis: SIMD2<Float>) -> Float {
            abs(simd_dot(axes.x, axis)) * rect.halfWidth + abs(simd_dot(axes.z, axis)) * rect.halfDepth
        }
        var best: (depth: Float, normal: SIMD2<Float>)?
        for axis in [axesA.x, axesA.z, axesB.x, axesB.z] {
            let reachA = reach(axesA, a, axis), reachB = reach(axesB, b, axis)
            let offset = simd_dot(centerB - centerA, axis)
            let forward = reachA + reachB - offset, backward = reachA + reachB + offset
            guard forward > 0, backward > 0 else { return nil }
            let candidate = forward < backward ? (forward, axis) : (backward, -axis)
            if best == nil || candidate.0 < best!.depth { best = candidate }
        }
        return best
    }
}
