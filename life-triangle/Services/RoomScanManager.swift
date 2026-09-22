//
//  RoomScanManager.swift
//  life-triangle
//
//  Thin, observable wrapper around RoomPlan's `RoomCaptureView`/`RoomCaptureSession`.
//  Owns the live scan lifecycle only — safety analysis happens later, entirely
//  offline, in `SafetyAssessmentEngine` (spec §6, §22 Screen 3).
//

import Foundation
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
    private(set) var objectCount: Int = 0
    private(set) var capturedRoom: CapturedRoom?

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
        capturedRoom = nil
        wallCount = 0
        objectCount = 0
        scanState = .scanning
        let configuration = RoomCaptureSession.Configuration()
        captureView.captureSession.run(configuration: configuration)
    }

    /// Ends live capture. `RoomCaptureView` finishes processing and reports the final
    /// `CapturedRoom` via its delegate — no separate export step is required.
    func finishSession() {
        scanState = .processing
        captureView.captureSession.stop()
    }

    func cancelSession() {
        captureView.captureSession.stop()
        scanState = .idle
    }

    private static func text(for instruction: RoomCaptureSession.Instruction) -> String {
        switch instruction {
        case .moveCloseToWall: return String(localized: "Move closer to the wall")
        case .moveAwayFromWall: return String(localized: "Move slightly away from the wall")
        case .slowDown: return String(localized: "Move more slowly")
        case .turnOnLight: return String(localized: "Keep the room well lit")
        case .normal: return String(localized: "Move slowly and capture all walls")
        case .lowTexture: return String(localized: "Point at a more detailed surface")
        @unknown default: return String(localized: "Keep scanning")
        }
    }
}

extension RoomScanManager: RoomCaptureSessionDelegate {
    nonisolated func captureSession(_ session: RoomCaptureSession, didUpdate room: CapturedRoom) {
        Task { @MainActor in
            self.wallCount = room.walls.count
            self.objectCount = room.objects.count
        }
    }

    nonisolated func captureSession(_ session: RoomCaptureSession, didProvide instruction: RoomCaptureSession.Instruction) {
        Task { @MainActor in
            self.latestInstructionText = Self.text(for: instruction)
        }
    }

    nonisolated func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: (any Error)?) {
        guard let error else { return }
        Task { @MainActor in
            self.scanState = .failed(error.localizedDescription)
        }
    }
}

extension RoomScanManager: RoomCaptureViewDelegate {
    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: (any Error)?) -> Bool {
        error == nil
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: (any Error)?) {
        Task { @MainActor in
            if let error {
                self.scanState = .failed(error.localizedDescription)
            } else {
                self.capturedRoom = processedResult
                self.scanState = .completed
            }
        }
    }
}
