//
//  QuakeHaptics.swift
//  life-triangle
//
//  A continuous rumble that follows the simulated floor acceleration, plus a
//  sharp tap whenever something falls. Respects the Haptic Feedback setting
//  and does nothing on devices without a haptic engine.
//

import CoreHaptics
import Foundation

@MainActor
final class QuakeHaptics {
    private var engine: CHHapticEngine?
    private var rumble: CHHapticAdvancedPatternPlayer?
    private var lastUpdate: Double = -1

    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: HapticsService.enabledKey) as? Bool ?? true
    }

    init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = false
    }

    /// Starts a rumble that `update(intensity:at:)` modulates. Continuous haptic events last at
    /// most 30 s, which covers every simulated record.
    func start(duration: Double) {
        guard isEnabled, let engine else { return }
        stop()
        do {
            try engine.start()
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.25),
                ],
                relativeTime: 0,
                duration: min(duration, 30)
            )
            let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
            rumble = player
            lastUpdate = -1
        } catch {
            rumble = nil
        }
    }

    /// Sets the rumble strength, 0–1. Throttled to 20 updates a second.
    func update(intensity: Float, at time: Double) {
        guard let rumble, time - lastUpdate >= 0.05 || time < lastUpdate else { return }
        lastUpdate = time
        let parameter = CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: min(max(intensity, 0), 1), relativeTime: 0)
        try? rumble.sendParameters([parameter], atTime: CHHapticTimeImmediate)
    }

    func pause() {
        try? rumble?.pause(atTime: CHHapticTimeImmediate)
    }

    func resume() {
        try? rumble?.resume(atTime: CHHapticTimeImmediate)
    }

    /// A single sharp tap, for an object falling.
    func impact() {
        guard isEnabled, let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9),
            ],
            relativeTime: 0
        )
        try? engine.start()
        try? engine.makePlayer(with: CHHapticPattern(events: [event], parameters: [])).start(atTime: CHHapticTimeImmediate)
    }

    func stop() {
        try? rumble?.stop(atTime: CHHapticTimeImmediate)
        rumble = nil
    }
}
