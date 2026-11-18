//
//  CompatibilityChecker.swift
//  life-triangle
//
//  Determines whether this device supports Full Spatial Scan Mode. Never
//  fakes automatic high-confidence detection on unsupported hardware
//  (spec §7).
//

import ARKit
import AVFoundation
import RoomPlan

enum CameraPermissionState: Sendable {
    case notDetermined
    case authorized
    case denied
}

struct DeviceCapabilitySummary: Sendable {
    var isRoomPlanSupported: Bool
    var isLidarAvailable: Bool
    var cameraPermission: CameraPermissionState

    /// The hardware can scan a room; camera permission may still need to be granted.
    var isHardwareCapable: Bool {
        isRoomPlanSupported && isLidarAvailable
    }

    var isFullSpatialScanAvailable: Bool {
        isHardwareCapable && cameraPermission != .denied
    }
}

enum CompatibilityChecker {

    @MainActor
    static func currentSummary() -> DeviceCapabilitySummary {
        DeviceCapabilitySummary(
            isRoomPlanSupported: RoomCaptureSession.isSupported,
            isLidarAvailable: ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification),
            cameraPermission: cameraPermissionState()
        )
    }

    /// Whether this device has the LiDAR scanner and RoomPlan support a room scan needs. Devices
    /// without it (most non-Pro iPhones) draw rooms by hand instead.
    static let canScanRooms: Bool = {
        #if DEBUG
        // `-drawRooms` tries the drawing flow on a LiDAR device.
        if ProcessInfo.processInfo.arguments.contains(LaunchArgument.drawRooms) { return false }
        // `-assumeLiDAR` shows the scanning flow's copy in the Simulator, for preview videos.
        if ProcessInfo.processInfo.arguments.contains(LaunchArgument.assumeLiDAR) { return true }
        #endif
        return RoomCaptureSession.isSupported && ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification)
    }()

    /// Whether this device can run the AR world tracking that the AR Safety Map and manual marker
    /// placement rely on. False in the Simulator.
    static var isWorldTrackingSupported: Bool {
        ARWorldTrackingConfiguration.isSupported
    }

    static func cameraPermissionState() -> CameraPermissionState {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .authorized
        case .notDetermined: return .notDetermined
        default: return .denied
        }
    }

    @discardableResult
    static func requestCameraAccess() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }
}

/// How this device adds a room — a LiDAR scan, or a drawing — for the buttons that start one.
enum AddRoomStyle {
    @MainActor static var title: String {
        CompatibilityChecker.canScanRooms ? String(localized: "Scan a Room") : String(localized: "Draw a Room")
    }

    @MainActor static var symbol: String {
        CompatibilityChecker.canScanRooms ? "camera.viewfinder" : "pencil.and.ruler"
    }
}
