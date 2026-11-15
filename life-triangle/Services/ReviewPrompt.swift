//
//  ReviewPrompt.swift
//  life-triangle
//
//  When to ask for an App Store rating. Only Apple's own prompt is used (App
//  Review Guideline 5.6.1), with no "Do you like the app?" gate in front of
//  it. It comes only after someone has finished something worthwhile —
//  practiced the drill, or ticked off a fix — and never near an earthquake:
//  for three days after Earthquake Mode is opened, which may have been during
//  a real one, the app doesn't ask at all.
//

import Foundation
import StoreKit
import SwiftUI

/// Something worth feeling good about. Every moment counts toward asking; only the calm, finished
/// ones may show the prompt.
nonisolated enum ReviewMoment: String, Sendable {
    /// A room's safety map was shown for the first time.
    case roomAnalyzed
    /// The earthquake simulator finished a run for one of the user's own rooms.
    case simulationFinished
    /// A Drop, Cover, Hold On drill was finished.
    case drillCompleted
    /// A fix from the fix-it plan was marked done.
    case fixCompleted

    /// Results and simulations show hazards, which is no moment to ask; finishing the drill or a fix is.
    var mayAsk: Bool {
        switch self {
        case .drillCompleted, .fixCompleted: return true
        case .roomAnalyzed, .simulationFinished: return false
        }
    }
}

nonisolated enum ReviewPromptPolicy {
    struct State: Equatable, Sendable {
        var momentCount = 0
        var lastAskDate: Date?
        var lastAskVersion: String?
        var lastEarthquakeModeDate: Date?
    }

    /// Worthwhile moments, including the current one, before the first ask: enough to have seen
    /// what the app does, e.g. a room's safety map, a simulation, and a finished drill.
    static let momentsBeforeAsking = 3
    /// No asking for this long after Earthquake Mode was opened: it may have been a real earthquake.
    static let quietPeriodAfterEarthquakeMode: TimeInterval = 72 * 60 * 60
    /// At most one ask in this long, and one per app version. Apple also caps it at three a year.
    static let minimumIntervalBetweenAsks: TimeInterval = 120 * 24 * 60 * 60

    static func shouldAsk(after moment: ReviewMoment, state: State, now: Date, version: String) -> Bool {
        guard moment.mayAsk, state.momentCount >= momentsBeforeAsking else { return false }
        if let quake = state.lastEarthquakeModeDate, now.timeIntervalSince(quake) < quietPeriodAfterEarthquakeMode { return false }
        if state.lastAskVersion == version { return false }
        if let last = state.lastAskDate, now.timeIntervalSince(last) < minimumIntervalBetweenAsks { return false }
        return true
    }
}

/// Keeps the policy's state on this device and applies it at each moment.
@MainActor
enum ReviewPrompt {
    private enum Key {
        static let momentCount = "review.momentCount"
        static let countedIDs = "review.countedIDs"
        static let lastAskDate = "review.lastAskDate"
        static let lastAskVersion = "review.lastAskVersion"
        static let lastEarthquakeModeDate = "review.lastEarthquakeModeDate"
    }

    private static var defaults: UserDefaults { .standard }

    /// Records a moment and, if it's time, shows Apple's rating prompt a moment later.
    static func record(_ moment: ReviewMoment, using requestReview: RequestReviewAction) {
        guard countAndDecide(moment) else { return }
        Task {
            // Let the finished moment land before the system prompt slides in.
            try? await Task.sleep(for: .seconds(1.5))
            // Earthquake Mode may have opened in the meantime; never ask over it.
            guard !AppState.shared.isEarthquakeModePresented else { return }
            requestReview()
        }
    }

    /// Counts a moment toward asking without asking now — for moments in the middle of something.
    static func count(_ moment: ReviewMoment) {
        defaults.set(defaults.integer(forKey: Key.momentCount) + 1, forKey: Key.momentCount)
    }

    /// Counts a moment once per subject (a room, say), so revisiting a screen doesn't count again.
    static func countOnce(_ moment: ReviewMoment, for id: UUID) {
        let key = "\(moment.rawValue):\(id.uuidString)"
        var counted = defaults.stringArray(forKey: Key.countedIDs) ?? []
        guard !counted.contains(key) else { return }
        counted.append(key)
        defaults.set(Array(counted.suffix(100)), forKey: Key.countedIDs)
        count(moment)
    }

    /// Earthquake Mode was opened: hold off asking for a while.
    static func noteEarthquakeModeOpened(now: Date = .now) {
        defaults.set(now, forKey: Key.lastEarthquakeModeDate)
    }

    /// Counts the moment; returns true (and remembers asking) when the prompt should show now.
    private static func countAndDecide(_ moment: ReviewMoment, now: Date = .now) -> Bool {
        count(moment)
        let total = defaults.integer(forKey: Key.momentCount)

        #if DEBUG
        // Debug builds show the prompt every time it's requested, which would get in the way of UI
        // tests and screenshot runs.
        if ProcessInfo.processInfo.arguments.contains(LaunchArgument.inMemoryStore) { return false }
        #endif

        let state = ReviewPromptPolicy.State(
            momentCount: total,
            lastAskDate: defaults.object(forKey: Key.lastAskDate) as? Date,
            lastAskVersion: defaults.string(forKey: Key.lastAskVersion),
            lastEarthquakeModeDate: defaults.object(forKey: Key.lastEarthquakeModeDate) as? Date
        )
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        guard ReviewPromptPolicy.shouldAsk(after: moment, state: state, now: now, version: version) else { return false }
        defaults.set(now, forKey: Key.lastAskDate)
        defaults.set(version, forKey: Key.lastAskVersion)
        return true
    }
}

extension View {
    /// Records `moment` each time `trigger` turns true, and asks for a rating if it's time.
    func reviewMoment(_ moment: ReviewMoment, when trigger: Bool) -> some View {
        modifier(ReviewMomentModifier(moment: moment, trigger: trigger))
    }
}

private struct ReviewMomentModifier: ViewModifier {
    let moment: ReviewMoment
    let trigger: Bool
    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        content.onChange(of: trigger) { _, isOn in
            if isOn { ReviewPrompt.record(moment, using: requestReview) }
        }
    }
}

// MARK: - Store links

extension AppLinks {
    /// The app's App Store page.
    static let appStore = URL(string: "https://apps.apple.com/app/id6833083545")!
    /// Opens the App Store's "Write a Review" page directly. Fine to offer at any time, unlike the prompt.
    static let writeReview = URL(string: "https://apps.apple.com/app/id6833083545?action=write-review")!
}

/// What people share when they recommend the app.
enum AppShareMessage {
    static var general: String {
        String(localized: "I checked where to take cover in my room with SafeZone AR. Check yours before the next earthquake — it's free.")
    }

    static var drill: String {
        String(localized: "I just practiced Drop, Cover, Hold On with SafeZone AR. It takes a minute — let's all practice before the next earthquake.")
    }
}
