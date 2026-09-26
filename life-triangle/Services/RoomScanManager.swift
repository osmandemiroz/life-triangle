//
//  RoomScanManager.swift
//  life-triangle
//
//  Thin, observable wrapper around RoomPlan's `RoomCaptureView`/`RoomCaptureSession`.
//  Owns the live scan lifecycle only — safety analysis happens later, entirely
//  offline, in `SafetyAssessmentEngine` (spec §6, §22 Screen 3).
//
//  When a scan finishes, the manager also captures the scan's `ARWorldMap`.
//  RoomPlan reports geometry in that AR session's world coordinates, so the
//  map is what later lets the AR Safety Map and manual marker placement line
//  overlays up with the real room (spec §28).
//

import ARKit
import Foundation
import OSLog
import RoomPlan
import UIKit

enum RoomScanState: Equatable, Sendable {
    case idle
    case scanning
    case processing
    case completed
    case failed(String)
}

@MainActor
@Observable
final class RoomScanManager: NSObject {

    let captureView: RoomCaptureView
    private(set) var scanState: RoomScanState = .idle
    private(set) var latestInstructionText: String?
    private(set) var wallCount: Int = 0
    private(set) var windowCount: Int = 0
    private(set) var objectCount: Int = 0
    private(set) var capturedRoom: CapturedRoom?
    /// Archived `ARWorldMap` for the finished scan, or nil if ARKit couldn't provide one.
    private(set) var worldMapData: Data?

    /// Set when the user abandons a scan, so a late RoomPlan result can't resurrect it.
    private var isCancelled = false

    override init() {
        captureView = RoomCaptureView(frame: .zero)
        super.init()
        captureView.captureSession.delegate = self
        captureView.delegate = self
    }

    // `RoomCaptureViewDelegate` requires `NSCoding` conformance from its adopter. This type is
    // never archived/restored via `NSCoder`; these are inert stubs to satisfy that requirement.
    required init?(coder: NSCoder) { nil }
    func encode(with coder: NSCoder) {}

    func startSession() {
        guard RoomCaptureSession.isSupported else {
            scanState = .failed(String(localized: "This device does not support RoomPlan scanning."))
            return
        }
        isCancelled = false
        capturedRoom = nil
        worldMapData = nil
        wallCount = 0
        windowCount = 0
        objectCount = 0
        latestInstructionText = nil
        scanState = .scanning
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    /// Ends live capture. The world map is captured first, while the AR session is still running;
    /// `RoomCaptureView` then processes and presents the final `CapturedRoom` via its delegate.
    func finishSession() {
        guard scanState == .scanning else { return }
        scanState = .processing
        Task {
            worldMapData = await captureWorldMap()
            if worldMapData == nil {
                AppLog.scan.notice("No world map was available at the end of the scan; AR overlays will be unavailable for this room.")
            }
            guard !isCancelled else { return }
            captureView.captureSession.stop()
        }
    }

    func cancelSession() {
        isCancelled = true
        if scanState == .scanning || scanState == .processing {
            captureView.captureSession.stop()
        }
        scanState = .idle
    }

    private func captureWorldMap() async -> Data? {
        let session = captureView.captureSession.arSession
        return await withCheckedContinuation { (continuation: CheckedContinuation<Data?, Never>) in
            session.getCurrentWorldMap { @Sendable worldMap, _ in
                continuation.resume(returning: worldMap.flatMap { WorldRelocalizationManager.archive(worldMap: $0) })
            }
        }
    }

    private static func text(for instruction: RoomCaptureSession.Instruction) -> String {
        switch instruction {
        case .moveCloseToWall: return String(localized: "Move closer to the wall")
        case .moveAwayFromWall: return String(localized: "Move slightly away from the wall")
        case .slowDown: return String(localized: "Move more slowly")
        case .turnOnLight: return String(localized: "Turn on more lights")
        case .normal: return String(localized: "Move slowly and capture all walls")
        case .lowTexture: return String(localized: "Point at a more detailed surface")
        @unknown default: return String(localized: "Keep scanning")
        }
    }
}

extension RoomScanManager: RoomCaptureSessionDelegate {
    nonisolated func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
        let walls = room.walls.count
        let windows = room.windows.count
        let objects = room.objects.count
        Task { @MainActor in
            self.wallCount = walls
            self.windowCount = windows
            self.objectCount = objects
        }
    }

    nonisolated func captureSession(_ session: RoomCaptureSession, didProvide instruction: RoomCaptureSession.Instruction) {
        Task { @MainActor in
            self.latestInstructionText = Self.text(for: instruction)
        }
    }

    nonisolated func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: (any Error)?) {
        guard let error else { return }
        let message = error.localizedDescription
        Task { @MainActor in
            guard !self.isCancelled else { return }
            AppLog.scan.error("Room capture ended with an error: \(message, privacy: .public)")
            self.scanState = .failed(message)
        }
    }
}

extension RoomScanManager: RoomCaptureViewDelegate {
    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: (any Error)?) -> Bool {
        error == nil
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: (any Error)?) {
        let message = error?.localizedDescription
        Task { @MainActor in
            guard !self.isCancelled else { return }
            if let message {
                self.scanState = .failed(message)
            } else {
                self.capturedRoom = processedResult
                self.scanState = .completed
            }
        }
    }
}
