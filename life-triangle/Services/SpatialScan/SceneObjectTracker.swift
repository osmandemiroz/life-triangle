//
//  SceneObjectTracker.swift
//  life-triangle
//
//  Keeps the objects found in the mesh stable while the scan goes on. Each
//  time the mesh is re-segmented (about once a second), the new boxes are
//  matched to the objects already known; a match refines the known box
//  smoothly instead of jumping, and a new object is only shown once it has
//  been found in consecutive updates and named in enough camera frames —
//  so nothing pops up from a single glance, and boxes settle onto the
//  object's real edges as more of it is seen.
//

import Foundation
import simd

nonisolated struct SceneTrack: Identifiable, Sendable {
    let id: UUID
    var category: RoomObjectCategory
    var classID: Int
    var box: OrientedRect2D
    /// Consecutive updates it was found in, and updates missed since last found.
    var hits: Int
    var misses: Int
    var labeledFrames: Int
    var labelShare: Float
    var isConfirmed: Bool
}

/// One object measured in the current update.
nonisolated struct SceneMeasurement: Sendable {
    var category: RoomObjectCategory
    var classID: Int
    var box: OrientedRect2D
    var labeledFrames: Int
    var labelShare: Float
}

nonisolated struct SceneObjectTracker: Sendable {
    /// Updates an object must be found in before it's shown…
    static let confirmationHits = 2
    /// …and camera frames its voxels must have been named in.
    static let confirmationFrames = 3
    /// Votes are weighted by how central the object is in its boxes, so this is well below 1 even
    /// for an object seen squarely every time.
    static let confirmationShare: Float = 0.2
    /// How much of a new measurement replaces the known box per update (the rest is kept).
    static let smoothing: Float = 0.6
    /// Updates a shown object survives without being found (segmentation can briefly merge or split it).
    static let confirmedMisses = 6

    private(set) var tracks: [SceneTrack] = []

    var confirmed: [SceneTrack] { tracks.filter(\.isConfirmed) }

    /// Matches this update's measurements to the known objects and refines them. With `final`, boxes
    /// take the measurement as is and anything named well enough is kept even if new.
    mutating func update(_ measurements: [SceneMeasurement], final: Bool = false) {
        var unmatched = Array(tracks.indices)
        var matchedTracks = Set<Int>()
        // Best overlaps first, so each measurement claims the object it covers most.
        var pairs: [(track: Int, measurement: Int, overlap: Float)] = []
        for (m, measurement) in measurements.enumerated() {
            for t in tracks.indices where Self.compatible(tracks[t].category, measurement.category) {
                let overlap = BoxFitter.overlapRatio(tracks[t].box, measurement.box)
                if overlap > 0.25 { pairs.append((t, m, overlap)) }
            }
        }
        pairs.sort { $0.overlap > $1.overlap }
        var claimed = Set<Int>()
        for pair in pairs where !matchedTracks.contains(pair.track) && !claimed.contains(pair.measurement) {
            matchedTracks.insert(pair.track)
            claimed.insert(pair.measurement)
            refine(&tracks[pair.track], with: measurements[pair.measurement], final: final)
        }
        unmatched.removeAll { matchedTracks.contains($0) }
        for index in unmatched {
            tracks[index].hits = 0
            tracks[index].misses += 1
        }
        tracks.removeAll { track in
            track.isConfirmed ? (track.misses > Self.confirmedMisses && !final) : track.misses >= 2
        }
        for (m, measurement) in measurements.enumerated() where !claimed.contains(m) {
            var track = SceneTrack(
                id: UUID(), category: measurement.category, classID: measurement.classID, box: measurement.box,
                hits: 1, misses: 0, labeledFrames: measurement.labeledFrames, labelShare: measurement.labelShare, isConfirmed: false
            )
            if final { track.hits = Self.confirmationHits }
            track.isConfirmed = Self.meetsConfirmation(track)
            tracks.append(track)
        }
    }

    private func refine(_ track: inout SceneTrack, with measurement: SceneMeasurement, final: Bool) {
        track.hits += 1
        track.misses = 0
        track.labeledFrames = max(track.labeledFrames, measurement.labeledFrames)
        track.labelShare = measurement.labelShare
        if measurement.category != track.category {
            // A different reading of the same thing (chair vs sofa) wins only when well supported.
            if measurement.labelShare > track.labelShare + 0.1 || !track.isConfirmed {
                track.category = measurement.category
                track.classID = measurement.classID
            }
        } else {
            track.classID = measurement.classID
        }
        track.box = final ? measurement.box : Self.blend(track.box, measurement.box, amount: Self.smoothing)
        if !track.isConfirmed { track.isConfirmed = Self.meetsConfirmation(track) }
    }

    static func meetsConfirmation(_ track: SceneTrack) -> Bool {
        track.hits >= confirmationHits && track.labeledFrames >= confirmationFrames && track.labelShare >= confirmationShare
    }

    static func compatible(_ a: RoomObjectCategory, _ b: RoomObjectCategory) -> Bool {
        a == b || ObjectTracker.confusable.contains([a, b])
    }

    /// Moves a box part of the way toward a new measurement. A box turned by more than a few
    /// degrees is replaced, since blending orientations of a rectangle isn't meaningful.
    static func blend(_ old: OrientedRect2D, _ new: OrientedRect2D, amount t: Float) -> OrientedRect2D {
        // A rectangle turned a quarter turn is the same rectangle with its sides swapped.
        var target = new
        let quarter = Float.pi / 2
        let turns = ((old.yaw - new.yaw) / quarter).rounded()
        if turns != 0 {
            target.yaw = new.yaw + turns * quarter
            if Int(turns) % 2 != 0 { swap(&target.halfWidth, &target.halfDepth) }
        }
        guard abs(atan2(sin(target.yaw - old.yaw), cos(target.yaw - old.yaw))) < 6 * .pi / 180 else { return new }
        func mix(_ a: Float, _ b: Float) -> Float { a + (b - a) * t }
        return OrientedRect2D(
            centerX: mix(old.centerX, target.centerX), centerZ: mix(old.centerZ, target.centerZ),
            halfWidth: mix(old.halfWidth, target.halfWidth), halfDepth: mix(old.halfDepth, target.halfDepth),
            yaw: mix(old.yaw, target.yaw), minY: mix(old.minY, target.minY), maxY: mix(old.maxY, target.maxY)
        )
    }
}
