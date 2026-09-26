//
//  HapticsService.swift
//  life-triangle
//
//  Strong haptics for critical moments only — never overused (spec §30).
//  Falls back silently on devices/simulators without a haptic engine, and
//  respects the user's Haptic Feedback setting.
//

import CoreHaptics
import UIKit

@MainActor
final class HapticsService {
    static let shared = HapticsService()

    /// UserDefaults key shared with the Settings toggle (`@AppStorage`).
    static let enabledKey = "hapticsEnabled"

    private var engine: CHHapticEngine?

    private init() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = true
        try? engine?.start()
    }

    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    /// A single strong pulse — used for step changes in the Drop/Cover/Hold On drill and for
    /// critical warnings. Not used for routine UI feedback.
    func playCriticalPulse() {
        guard isEnabled else { return }
        guard let engine else {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            return
        }
        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0)
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.8)
        let event = CHHapticEvent(eventType: .hapticTransient, parameters: [intensity, sharpness], relativeTime: 0)

        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try engine.start()
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }
}
