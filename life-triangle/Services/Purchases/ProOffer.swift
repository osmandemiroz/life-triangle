//
//  ProOffer.swift
//  life-triangle
//
//  When SafeZone Pro introduces itself without being asked. Twice at most,
//  ever: once right after onboarding, and once after someone has watched one
//  of their own rooms shake and closed the results. Everywhere else the Pro
//  screen only opens when it's tapped. It always closes with one tap, never
//  comes back for the same moment, and stays away after Earthquake Mode was
//  opened, which may have been during a real earthquake.
//

import Foundation

/// A moment at which the Pro screen may open on its own.
nonisolated enum ProOfferMoment: String, CaseIterable, Sendable {
    /// Onboarding was just finished.
    case welcome
    /// One of the user's own rooms was tested in the simulator, and its results were closed.
    case roomTested
}

nonisolated enum ProOfferPolicy {
    struct State: Equatable, Sendable {
        var isPro = false
        /// Prices have loaded. Without them the screen has nothing to offer.
        var hasPlans = true
        var shownMoments: Set<ProOfferMoment> = []
        /// The last time the Pro screen was on screen, for whatever reason.
        var lastProScreenDate: Date?
        var lastEarthquakeModeDate: Date?
    }

    /// Someone who has just seen the Pro screen isn't shown it again this soon.
    static let minimumIntervalBetweenOffers: TimeInterval = 10 * 60

    static func shouldOffer(at moment: ProOfferMoment, state: State, now: Date) -> Bool {
        guard !state.isPro, state.hasPlans, !state.shownMoments.contains(moment) else { return false }
        if let quake = state.lastEarthquakeModeDate,
           now.timeIntervalSince(quake) < ReviewPromptPolicy.quietPeriodAfterEarthquakeMode { return false }
        if let last = state.lastProScreenDate,
           now.timeIntervalSince(last) < minimumIntervalBetweenOffers { return false }
        return true
    }
}

/// Keeps the policy's state on this device and applies it at each moment.
@MainActor
enum ProOffer {
    private enum Key {
        static let shownMoments = "proOffer.shownMoments"
        static let lastProScreenDate = "proOffer.lastProScreenDate"
    }

    private static var defaults: UserDefaults { .standard }

    /// The last time the Pro screen was on screen. The rating prompt keeps its distance from it.
    static var lastProScreenDate: Date? { defaults.object(forKey: Key.lastProScreenDate) as? Date }

    /// Returns true, and remembers it, when the Pro screen should open for `moment` now.
    static func claim(_ moment: ProOfferMoment, store: ProStore, now: Date = .now) -> Bool {
        #if DEBUG
        // UI tests and screenshot runs only see offers when they ask for the preview plans.
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains(LaunchArgument.inMemoryStore), !arguments.contains(LaunchArgument.proPreviewPlans) { return false }
        #endif

        let shown = Set((defaults.stringArray(forKey: Key.shownMoments) ?? []).compactMap(ProOfferMoment.init(rawValue:)))
        let state = ProOfferPolicy.State(
            isPro: store.isPro,
            hasPlans: !store.plans.isEmpty,
            shownMoments: shown,
            lastProScreenDate: lastProScreenDate,
            lastEarthquakeModeDate: ReviewPrompt.lastEarthquakeModeDate
        )
        guard ProOfferPolicy.shouldOffer(at: moment, state: state, now: now) else { return false }
        defaults.set(shown.union([moment]).map(\.rawValue).sorted(), forKey: Key.shownMoments)
        return true
    }

    /// The Pro screen was opened or closed.
    static func noteProScreen(now: Date = .now) {
        defaults.set(now, forKey: Key.lastProScreenDate)
    }
}
