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

    var isFullSpatialScanAvailable: Bool {
        isRoomPlanSupported && isLidarAvailable && cameraPermission != .denied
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
