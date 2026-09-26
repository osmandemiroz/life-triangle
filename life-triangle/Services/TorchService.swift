//
//  TorchService.swift
//  life-triangle
//
//  Flashlight control for Earthquake Mode — power often fails during strong
//  shaking. Uses the torch only; no camera access or permission is needed.
//

import AVFoundation
import OSLog

enum TorchService {
    static var isAvailable: Bool {
        AVCaptureDevice.default(for: .video)?.hasTorch ?? false
    }

    static func setOn(_ isOn: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = isOn ? .on : .off
            device.unlockForConfiguration()
        } catch {
            AppLog.ar.error("Could not toggle the flashlight: \(error.localizedDescription, privacy: .public)")
        }
    }
}
