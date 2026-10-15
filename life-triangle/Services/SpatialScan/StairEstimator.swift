//
//  StairEstimator.swift
//  life-triangle
//
//  Finds flights of stairs in the planes ARKit finds with the LiDAR scanner.
//  The bundled detector can't see them (Objects365 has no stairs class), but
//  a flight has a shape nothing else in a home has: three or more shallow
//  horizontal planes (the treads), each one a regular rise above and a regular
//  going beyond the last, lined up side by side. Building codes keep a
//  flight's steps equal, so the test can be strict: shelves stack straight up,
//  and furniture tops don't climb in equal steps. A tread ARKit missed is
//  bridged when the treads on either side are two equal steps apart. Pure
//  geometry: no ARKit types, so it is unit-tested.
//

import Foundation
import simd

/// A straight flight of stairs.
nonisolated struct StairRun: Sendable, Hashable {
    /// The flight's box. Local X runs across the stairs and local +Z points down the flight, so the
    /// bottom step is at the +Z end. It reaches from the bottom riser to the back of the top tread,
    /// and from the floor the first step rises from up to the top tread.
    var footprint: OrientedRect2D
    /// Horizontal unit vector (x, z) pointing up the flight.
    var ascent: SIMD2<Float>
    var rise: Float
    var going: Float
    /// Steps in the flight, counting treads the scan missed.
    var stepCount: Int
    /// Treads ARKit actually found.
    var treadCount: Int

    /// The flight as a room object. Pass the previous `id` to keep it the same object across updates.
    func roomObject(id: UUID = UUID()) -> DetectedRoomObject {
        DetectedRoomObject(id: id, category: .stairs, confidence: treadCount >= 5 ? .high : .medium, footprint: footprint)
    }
}

nonisolated enum StairEstimator {
    /// Height of one step. Codes allow about 15–20 cm; the range leaves room for measurement noise.
    static let riseRange: ClosedRange<Float> = 0.13...0.23
    /// Horizontal depth of one step (the going), usually 25–30 cm.
    static let goingRange: ClosedRange<Float> = 0.2...0.4
    /// Two rises plus a going: the comfortable-stride rule (about 63 cm) stairs are built to.
    static let strideRange: ClosedRange<Float> = 0.52...0.74
    /// How far one step may differ from the rest of its flight.
    static let riseTolerance: Float = 0.035
    static let goingTolerance: Float = 0.08
    /// A tread is shallow; deeper planes are floors, landings, or furniture tops.
    static let maximumTreadDepth: Float = 0.5
    /// The narrowest piece of tread that counts. A partly seen tread is narrower than its stairs.
    static let minimumTreadWidth: Float = 0.25
    /// Consecutive treads overlap side to side by at least this share of the narrower one.
    static let minimumSideOverlap: Float = 0.5
    static let minimumTreads = 3
    static let minimumFlightWidth: Float = 0.5
    /// Treads that can be missing between two found ones.
    static let maximumGap = 1
    /// Treads that can be missing between the floor and the nearest found one.
    static let maximumMissingEndSteps = 2

    /// A flight found from its treads, before it is fitted to the floor.
    struct Flight: Sendable {
        /// Indices into the planes of the treads it was found from.
        var treadIndices: [Int]
        var treadCount: Int
        var ascent: SIMD2<Float>
        /// Horizontal unit vector (x, z) across the stairs.
        var across: SIMD2<Float>
        /// The flight's extent on `across`.
        var side: ClosedRange<Float>
        /// The lowest found tread's height and center on `ascent`, as fitted.
        var firstHeight: Float
        var firstAlong: Float
        var rise: Float
        var going: Float
        /// Steps from the lowest found tread to the highest.
        var span: Int
        /// How far the treads stray from even steps, in tolerances.
        var residual: Float
    }

    /// The flights of stairs in the planes, fitted to the floor.
    static func estimate(planes: [PlaneSnapshot], floorY: Float, dominantYaw: Float?) -> [StairRun] {
        flights(in: planes, dominantYaw: dominantYaw).map { run(from: $0, floorY: floorY) }
    }

    // MARK: Treads

    struct Tread {
        var index: Int
        var height: Float
        var points: [SIMD2<Float>]
        /// The plane's short axis, when it's clearly longer one way than the other.
        var runAxis: SIMD2<Float>?
    }

    /// Horizontal planes small and shallow enough to be a tread, or part of one.
    static func treadCandidates(in planes: [PlaneSnapshot]) -> [Tread] {
        planes.enumerated().compactMap { index, plane in
            guard !plane.isVertical, plane.kind != .ceiling, plane.boundary.count >= 3 else { return nil }
            let points = plane.boundary.map(\.xz)
            // Local X follows the plane's longest spread.
            let (axisX, axisZ) = BoxFitter.axes(yaw: BoxFitter.principalYaw(plane.boundary))
            let long = length(of: range(points, on: axisX)), short = length(of: range(points, on: axisZ))
            guard min(long, short) <= maximumTreadDepth, max(long, short) >= minimumTreadWidth else { return nil }
            let height = plane.boundary.map(\.y).reduce(0, +) / Float(plane.boundary.count)
            let runAxis = max(long, short) >= 1.5 * min(long, short) ? (long >= short ? axisZ : axisX) : nil
            return Tread(index: index, height: height, points: points, runAxis: runAxis)
        }
    }

    /// Directions a flight might climb in: the room's main axes, and across each elongated tread.
    static func ascentDirections(treads: [Tread], dominantYaw: Float?) -> [SIMD2<Float>] {
        var axes: [SIMD2<Float>] = []
        if let dominantYaw {
            let (axisX, axisZ) = BoxFitter.axes(yaw: dominantYaw)
            axes += [axisX, axisZ]
        }
        axes += treads.compactMap(\.runAxis)
        var directions: [SIMD2<Float>] = []
        for direction in axes.flatMap({ [$0, -$0] }) where !directions.contains(where: { simd_dot($0, direction) > cos(4 * Float.pi / 180) }) {
            directions.append(direction)
        }
        return directions
    }

    // MARK: Flights

    /// Every flight in the planes, before fitting to the floor. When flights found along different
    /// directions share treads, the one with more treads (then the more even one) wins.
    static func flights(in planes: [PlaneSnapshot], dominantYaw: Float?) -> [Flight] {
        let treads = treadCandidates(in: planes)
        guard treads.count >= minimumTreads else { return [] }
        let candidates = ascentDirections(treads: treads, dominantYaw: dominantYaw).flatMap { flights(along: $0, treads: treads) }
        var kept: [Flight] = []
        var used = Set<Int>()
        let ranked = candidates.sorted { a, b in
            a.treadCount != b.treadCount ? a.treadCount > b.treadCount : a.residual < b.residual
        }
        for flight in ranked where used.isDisjoint(with: flight.treadIndices) {
            kept.append(flight)
            used.formUnion(flight.treadIndices)
        }
        return kept
    }

    /// A tread placed on one ascent direction: its height, its center along the ascent, and its
    /// extent across. Planes that are pieces of the same tread are combined.
    struct Step {
        var indices: [Int]
        var height: Float
        var along: Float
        var side: ClosedRange<Float>
    }

    /// The flights climbing in one direction: chains of treads, each a step above and beyond the last.
    static func flights(along ascent: SIMD2<Float>, treads: [Tread]) -> [Flight] {
        let across = SIMD2(-ascent.y, ascent.x)
        let steps = combined(treads.compactMap { tread -> Step? in
            let along = range(tread.points, on: ascent)
            guard length(of: along) <= maximumTreadDepth else { return nil }
            return Step(indices: [tread.index], height: tread.height, along: (along.lowerBound + along.upperBound) / 2, side: range(tread.points, on: across))
        })
        var used = Set<Int>()
        var result: [Flight] = []
        for start in steps.indices where !used.contains(start) {
            var chain = [(step: start, number: 0)]
            while let next = nextStep(after: chain, in: steps, excluding: used) {
                chain.append(next)
            }
            guard chain.count >= minimumTreads,
                  let flight = fit(chain.map { (steps[$0.step], $0.number) }, ascent: ascent, across: across) else { continue }
            used.formUnion(chain.map(\.step))
            result.append(flight)
        }
        return result
    }

    /// Joins planes at the same height and position along the ascent: ARKit sometimes reports one
    /// tread as two pieces. Sorted by height.
    static func combined(_ steps: [Step]) -> [Step] {
        var result: [Step] = []
        for step in steps.sorted(by: { $0.height < $1.height }) {
            if let index = result.firstIndex(where: { abs($0.height - step.height) < 0.03 && abs($0.along - step.along) < 0.1 }) {
                let other = result[index]
                let count = Float(other.indices.count)
                result[index] = Step(
                    indices: other.indices + step.indices,
                    height: (other.height * count + step.height) / (count + 1),
                    along: (other.along * count + step.along) / (count + 1),
                    side: min(other.side.lowerBound, step.side.lowerBound)...max(other.side.upperBound, step.side.upperBound)
                )
            } else {
                result.append(step)
            }
        }
        return result
    }

    /// The tread that best continues the chain upward, with its step number, or nil.
    static func nextStep(after chain: [(step: Int, number: Int)], in steps: [Step], excluding used: Set<Int>) -> (step: Int, number: Int)? {
        guard let first = chain.first, let last = chain.last else { return nil }
        let lowest = steps[first.step], top = steps[last.step]
        // The flight's step so far, once there is one to measure.
        let reference: (rise: Float, going: Float)? = last.number > 0
            ? ((top.height - lowest.height) / Float(last.number), (top.along - lowest.along) / Float(last.number))
            : nil
        let inChain = Set(chain.map(\.step))
        var best: (step: Int, number: Int, error: Float)?
        for (index, candidate) in steps.enumerated() where !used.contains(index) && !inChain.contains(index) && candidate.height > top.height {
            let climb = candidate.height - top.height, advance = candidate.along - top.along
            guard advance > 0, sidesOverlap(candidate.side, top.side) else { continue }
            for gap in 0...maximumGap {
                let count = Float(gap + 1)
                let rise = climb / count, going = advance / count
                guard riseRange.contains(rise), goingRange.contains(going) else { continue }
                var error = Float(gap)
                if let reference {
                    guard abs(rise - reference.rise) <= riseTolerance, abs(going - reference.going) <= goingTolerance else { continue }
                    error += abs(rise - reference.rise) / riseTolerance + abs(going - reference.going) / goingTolerance
                }
                if error < best?.error ?? .infinity { best = (index, last.number + gap + 1, error) }
            }
        }
        return best.map { ($0.step, $0.number) }
    }

    static func sidesOverlap(_ a: ClosedRange<Float>, _ b: ClosedRange<Float>) -> Bool {
        let overlap = min(a.upperBound, b.upperBound) - max(a.lowerBound, b.lowerBound)
        return overlap >= minimumSideOverlap * min(length(of: a), length(of: b))
    }

    /// Fits even steps through the chain's treads, or nil if they aren't even enough to be stairs.
    static func fit(_ chain: [(step: Step, number: Int)], ascent: SIMD2<Float>, across: SIMD2<Float>) -> Flight? {
        let numbers = chain.map { Float($0.number) }
        guard let heights = line(numbers, chain.map(\.step.height)),
              let positions = line(numbers, chain.map(\.step.along)),
              riseRange.contains(heights.slope), goingRange.contains(positions.slope),
              strideRange.contains(2 * heights.slope + positions.slope),
              heights.residual <= riseTolerance, positions.residual <= goingTolerance,
              let lowest = chain.map(\.step.side.lowerBound).min(), let highest = chain.map(\.step.side.upperBound).max(),
              highest - lowest >= minimumFlightWidth else { return nil }
        return Flight(
            treadIndices: chain.flatMap(\.step.indices), treadCount: chain.count,
            ascent: ascent, across: across, side: lowest...highest,
            firstHeight: heights.intercept, firstAlong: positions.intercept,
            rise: heights.slope, going: positions.slope, span: chain.last?.number ?? 0,
            residual: heights.residual / riseTolerance + positions.residual / goingTolerance
        )
    }

    // MARK: Fitting to the floor

    /// The flight as stairs in the room. When the floor is a whole number of steps below the lowest
    /// found tread (or above the highest, for stairs going down from this floor), the treads the
    /// scan missed in between are added.
    static func run(from flight: Flight, floorY: Float) -> StairRun {
        var first = 0, last = flight.span
        let topHeight = flight.firstHeight + Float(flight.span) * flight.rise
        if let below = wholeSteps(flight.firstHeight - floorY, rise: flight.rise), below - 1 <= maximumMissingEndSteps {
            first = 1 - below
        } else if let above = wholeSteps(floorY - topHeight, rise: flight.rise), above - 1 <= maximumMissingEndSteps {
            last += above - 1
        }
        var minY = flight.firstHeight + Float(first - 1) * flight.rise
        if abs(minY - floorY) <= riseTolerance { minY = floorY }
        let maxY = flight.firstHeight + Float(last) * flight.rise
        let bottom = flight.firstAlong + (Float(first) - 0.5) * flight.going
        let top = flight.firstAlong + (Float(last) + 0.5) * flight.going
        let center = flight.ascent * ((bottom + top) / 2) + flight.across * ((flight.side.lowerBound + flight.side.upperBound) / 2)
        return StairRun(
            footprint: OrientedRect2D(
                centerX: center.x, centerZ: center.y,
                halfWidth: length(of: flight.side) / 2, halfDepth: (top - bottom) / 2,
                // Local +Z = (sin yaw, cos yaw) points down the flight.
                yaw: atan2(-flight.ascent.x, -flight.ascent.y), minY: minY, maxY: maxY
            ),
            ascent: flight.ascent, rise: flight.rise, going: flight.going,
            stepCount: last - first + 1, treadCount: flight.treadCount
        )
    }

    /// How many steps of `rise` make `height`, if it's close to a whole number of at least one.
    static func wholeSteps(_ height: Float, rise: Float) -> Int? {
        let steps = (height / rise).rounded()
        guard steps >= 1, abs(height - steps * rise) <= riseTolerance else { return nil }
        return Int(steps)
    }

    // MARK: Helpers

    /// Least-squares line y = intercept + slope · x, and the largest residual.
    static func line(_ x: [Float], _ y: [Float]) -> (intercept: Float, slope: Float, residual: Float)? {
        guard x.count == y.count, x.count >= 2 else { return nil }
        let n = Float(x.count)
        let meanX = x.reduce(0, +) / n, meanY = y.reduce(0, +) / n
        var sxx: Float = 0, sxy: Float = 0
        for (xi, yi) in zip(x, y) {
            sxx += (xi - meanX) * (xi - meanX)
            sxy += (xi - meanX) * (yi - meanY)
        }
        guard sxx > 0 else { return nil }
        let slope = sxy / sxx
        let intercept = meanY - slope * meanX
        let residual = zip(x, y).map { abs($1 - (intercept + slope * $0)) }.max() ?? 0
        return (intercept, slope, residual)
    }

    static func range(_ points: [SIMD2<Float>], on axis: SIMD2<Float>) -> ClosedRange<Float> {
        let values = points.map { simd_dot($0, axis) }
        return (values.min() ?? 0)...(values.max() ?? 0)
    }

    static func length(of range: ClosedRange<Float>) -> Float { range.upperBound - range.lowerBound }
}
