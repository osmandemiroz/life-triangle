//
//  RoomScanEngine.swift
//  life-triangle
//
//  The scan screen's view of a room scanner. Two implementations:
//  `RoomScanManager` (Apple's RoomPlan, the scanner the app uses) and
//  `SpatialScanEngine` (the experimental scanner built on the bundled
//  detector, ARKit's LiDAR mesh, depth, and planes), which Debug builds can
//  switch to in Settings → Developer. Both produce the same plain surfaces
//  and objects, so everything after the scan is the same.
//

import Foundation
import UIKit

/// Which scanner builds the room model.
enum ScanEngineKind: String, CaseIterable, Identifiable, Sendable {
    /// Experimental: the bundled on-device detector on ARKit's LiDAR mesh, depth, and planes.
    case safeZone
    /// Apple's RoomPlan.
    case roomPlan

    var id: String { rawValue }

    /// The Debug-only developer choice. A new key, so a choice saved by earlier test builds (when
    /// the experimental scanner was the default) doesn't carry over.
    static let storageKey = "developerScanEngine"

    /// The scanner to use: RoomPlan, unless a Debug build's developer settings chose otherwise.
    static var selected: ScanEngineKind {
        #if DEBUG
        UserDefaults.standard.string(forKey: storageKey).flatMap(ScanEngineKind.init(rawValue:)) ?? .roomPlan
        #else
        .roomPlan
        #endif
    }

    var displayName: String {
        switch self {
        case .safeZone: return String(localized: "SafeZone Detector")
        case .roomPlan: return String(localized: "Apple RoomPlan")
        }
    }

    var summary: String {
        switch self {
        case .safeZone: return String(localized: "Also finds lamps, mirrors, pictures, ceiling lights and fans, pianos, and stairs. It can't recognize fireplaces, so Apple RoomPlan is recommended for rooms with one.")
        case .roomPlan: return String(localized: "Apple's room scanner. Finds furniture, appliances, stairs, and fireplaces. Recommended for rooms with a fireplace.")
        }
    }

    @MainActor
    func makeEngine() -> any RoomScanEngine {
        switch self {
        case .safeZone: return SpatialScanEngine()
        case .roomPlan: return RoomScanManager()
        }
    }
}

/// What a finished scan produced.
nonisolated struct RoomScanOutput: Sendable {
    var surfaces: [DetectedSurface]
    var objects: [DetectedRoomObject]
    /// A room name guessed from what was found, if any.
    var suggestedRoomName: String?

    var wallCount: Int {
        surfaces.filter { if case .wall = $0.kind { return true } else { return false } }.count
    }

    /// A room name from the kind of room the objects suggest.
    static func suggestedName(for categories: [RoomObjectCategory]) -> String? {
        switch BuildingProfile.suggestedRoomUse(for: categories) {
        case .bedroom: return String(localized: "Bedroom")
        case .kitchen: return String(localized: "Kitchen")
        case .livingRoom: return String(localized: "Living Room")
        default: return nil
        }
    }
}

@MainActor
protocol RoomScanEngine: AnyObject, Observable {
    var scanState: RoomScanState { get }
    var latestInstructionText: String? { get }
    var wallCount: Int { get }
    var windowCount: Int { get }
    var objectCount: Int { get }
    /// Categories recognized so far, most recent first (empty for scanners that don't report them live).
    var recentFinds: [RoomObjectCategory] { get }
    /// The result, once `scanState` is `.completed`.
    var output: RoomScanOutput? { get }
    /// Archived `ARWorldMap` for the finished scan, or nil if ARKit couldn't provide one.
    var worldMapData: Data? { get }
    /// Keeps camera frames during the scan, so the 3D model can take the room's real colors.
    var frameRecorder: RoomFrameRecorder { get }
    /// The live camera view with the scanner's overlays.
    var cameraView: UIView { get }

    func startSession()
    func finishSession()
    func cancelSession()
    /// The room's measured colors, floor texture, and cover photo; waits for the analysis if it is
    /// still running. Nil if no scan has finished.
    func appearance() async -> RoomAppearanceAnalyzer.Result?
}
