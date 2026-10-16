//
//  ScanCapture.swift
//  life-triangle
//
//  A recording of what a scan measured — the fused mesh voxels with their
//  detector votes, the planes, and where the phone was — so object finding
//  can be replayed and tuned offline against a real room. Debug builds only,
//  opt-in (Settings → Developer), saved in the app's Documents folder and
//  shared from Settings like any file. No camera images are kept.
//

import Foundation
import OSLog

nonisolated struct ScanCapture: Codable, Sendable {
    var version = 1
    var date = Date()
    var voxelKeys: [VoxelKey]
    var voxels: [MeshVoxel]
    var voteKeys: [VoxelKey]
    var votes: [VoxelVotes]
    var planes: [PlaneSnapshot]
    var viewpoints: [SIMD3<Float>]
    var surfaces: [DetectedSurface]
    var objects: [DetectedRoomObject]

    init(map: MeshMap, planes: [PlaneSnapshot], viewpoints: [SIMD3<Float>], output: RoomScanOutput) {
        voxelKeys = Array(map.voxels.keys)
        voxels = voxelKeys.map { map.voxels[$0]! }
        voteKeys = Array(map.votes.keys)
        votes = voteKeys.map { map.votes[$0]! }
        self.planes = planes
        self.viewpoints = viewpoints
        surfaces = output.surfaces
        objects = output.objects
    }

    var map: MeshMap {
        MeshMap(
            voxels: Dictionary(uniqueKeysWithValues: zip(voxelKeys, voxels)),
            votes: Dictionary(uniqueKeysWithValues: zip(voteKeys, votes))
        )
    }

    /// Runs the room-shell estimate and object finding again on the recorded data.
    func replay() -> (layout: RoomLayout, measurements: [SceneMeasurement]) {
        let layout = RoomLayoutEstimator.estimate(planes: planes, viewpoints: viewpoints)
        let inside = viewpoints.isEmpty ? nil : viewpoints.reduce(.zero, +) / Float(viewpoints.count)
        return (layout, SceneMeasurer.measure(map, layout: layout, inside: inside))
    }

    // MARK: Files

    static let enabledKey = "saveScanCaptures"

    static var directory: URL {
        URL.documentsDirectory.appending(path: "ScanCaptures", directoryHint: .isDirectory)
    }

    /// The most recent recording, if any.
    static var latestFile: URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return files.filter { $0.pathExtension == "json" }.max { $0.lastPathComponent < $1.lastPathComponent }
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            let name = "Scan-\(date.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false).dateTimeSeparator(.standard))).json"
                .replacingOccurrences(of: ":", with: "-")
            try JSONEncoder().encode(self).write(to: Self.directory.appending(path: name))
            AppLog.scan.info("Saved scan capture \(name, privacy: .public): \(voxels.count, privacy: .public) voxels.")
        } catch {
            AppLog.scan.error("Couldn't save the scan capture: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func load(from url: URL) throws -> ScanCapture {
        try JSONDecoder().decode(ScanCapture.self, from: Data(contentsOf: url))
    }
}
