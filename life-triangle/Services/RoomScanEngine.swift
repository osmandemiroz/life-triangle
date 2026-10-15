//
//  RoomScanEngine.swift
//  life-triangle
//
//  The scan screen's view of a room scanner. Two implementations:
//  `SpatialScanEngine` (the default: the app's own bundled detector on top
//  of ARKit's LiDAR depth and planes) and `RoomScanManager` (Apple's
//  RoomPlan), selectable in Settings. Both produce the same plain surfaces
//  and objects, so everything after the scan is the same.
//

import Foundation
import UIKit

/// Which scanner builds the room model.
enum ScanEngineKind: String, CaseIterable, Identifiable, Sendable {
    /// The bundled on-device detector, ARKit depth, and plane geometry.
    case safeZone
    /// Apple's RoomPlan.
    case roomPlan

    var id: String { rawValue }

    static let storageKey = "scanEngine"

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
