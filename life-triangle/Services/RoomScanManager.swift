//
//  RoomScanManager.swift
//  life-triangle
//
//  Thin, observable wrapper around RoomPlan's `RoomCaptureView`/`RoomCaptureSession`,
//  the alternative scanner (Settings → Scanner). Owns the live scan lifecycle
//  only — safety analysis happens later, entirely offline, in
//  `SafetyAssessmentEngine` (spec §6, §22 Screen 3).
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
final class RoomScanManager: NSObject, RoomScanEngine {

    let captureView: RoomCaptureView
    var cameraView: UIView { captureView }
    /// RoomPlan doesn't say what it recognized until the scan is processed.
    let recentFinds: [RoomObjectCategory] = []
    private(set) var scanState: RoomScanState = .idle
    private(set) var latestInstructionText: String?
    private(set) var wallCount: Int = 0
    private(set) var windowCount: Int = 0
    private(set) var objectCount: Int = 0
    private(set) var capturedRoom: CapturedRoom?
    /// Archived `ARWorldMap` for the finished scan, or nil if ARKit couldn't provide one.
    private(set) var worldMapData: Data?

    /// Keeps camera frames during the scan, so the 3D model can take the room's real colors.
    let frameRecorder = RoomFrameRecorder()
    /// Reads colors from the recorded frames once the scan is processed, while the user names the room.
    private var appearanceTask: Task<RoomAppearanceAnalyzer.Result, Never>?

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
        appearanceTask?.cancel()
        appearanceTask = nil
        scanState = .scanning
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
        let session = captureView.captureSession.arSession
        Task {
            await frameRecorder.reset()
            guard scanState == .scanning else { return }
            frameRecorder.start(session: session)
        }
    }

    /// Ends live capture. The world map is captured first, while the AR session is still running;
    /// `RoomCaptureView` then processes and presents the final `CapturedRoom` via its delegate.
    func finishSession() {
        guard scanState == .scanning else { return }
        scanState = .processing
        frameRecorder.stop()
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
        frameRecorder.stop()
        appearanceTask?.cancel()
        appearanceTask = nil
        if scanState == .scanning || scanState == .processing {
            captureView.captureSession.stop()
        }
        scanState = .idle
    }

    /// The room's measured colors, floor texture, and cover photo; waits for the analysis if it is
    /// still running. Nil if no scan has finished.
    func appearance() async -> RoomAppearanceAnalyzer.Result? {
        await appearanceTask?.value
    }

    /// The processed room as the app's surfaces and objects.
    var output: RoomScanOutput? {
        guard let capturedRoom else { return nil }
        return RoomScanOutput(surfaces: RoomPlanMapper.mapSurfaces(capturedRoom), objects: RoomPlanMapper.mapObjects(capturedRoom), suggestedRoomName: suggestedRoomName)
    }

    /// A room name from RoomPlan's own guess of what kind of room this is, if it made one.
    var suggestedRoomName: String? {
        guard let label = capturedRoom?.sections.first?.label else { return nil }
        switch label {
        case .livingRoom: return String(localized: "Living Room")
        case .bedroom: return String(localized: "Bedroom")
        case .bathroom: return String(localized: "Bathroom")
        case .kitchen: return String(localized: "Kitchen")
        case .diningRoom: return String(localized: "Dining Room")
        default: return nil
        }
    }

    private func startAppearanceAnalysis(for room: CapturedRoom) {
        let objects = RoomPlanMapper.mapObjects(room)
        let surfaces = RoomPlanMapper.mapSurfaces(room)
        let recorder = frameRecorder
        appearanceTask = Task {
            let keyframes = await recorder.keyframes()
            let result = await RoomAppearanceAnalyzer.analyze(objects: objects, surfaces: surfaces, keyframes: keyframes)
            AppLog.scan.info("Measured colors for \(result.objects.count, privacy: .public) of \(objects.count, privacy: .public) objects from \(keyframes.count, privacy: .public) frames.")
            return result
        }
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
                self.startAppearanceAnalysis(for: processedResult)
                self.scanState = .completed
            }
        }
    }
}
