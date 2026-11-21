//
//  AppState.swift
//  life-triangle
//
//  App-wide presentation state that must be reachable from outside the view
//  hierarchy — the Home Screen quick action, the App Intents, and the
//  widgets all need to open Earthquake Mode instantly, from any screen
//  (spec §4, §21).
//

import SwiftUI

@MainActor
@Observable
final class AppState {
    /// Shared so system entry points (scene delegate, App Intents) reach the same instance the UI observes.
    static let shared = AppState()

    var isEarthquakeModePresented = false

    /// The phase Earthquake Mode shows next: when it opens, or straight away if it's already open.
    /// Earthquake Mode clears it once it has switched.
    private(set) var requestedPhase: EarthquakeModePhase?
    /// An I'm Safe or I Need Help text the After tab writes as soon as it's on screen — asked for
    /// from the widget or Siri. Cleared once the message is being written.
    private(set) var requestedCheckIn: CheckInStatus?

    /// Opens Earthquake Mode on `phase`, or switches to it if Earthquake Mode is already open. A
    /// check-in that hasn't started yet is dropped.
    func openEarthquakeMode(on phase: EarthquakeModePhase = .during) {
        requestedPhase = phase
        requestedCheckIn = nil
        isEarthquakeModePresented = true
    }

    /// Opens Earthquake Mode's After tab and writes the check-in text there. Nothing is sent from
    /// here: the user checks the text and sends it from Messages.
    func startCheckIn(_ status: CheckInStatus) {
        openEarthquakeMode(on: .after)
        requestedCheckIn = status
    }

    /// The requested phase, which is then cleared so it's acted on once.
    func takeRequestedPhase() -> EarthquakeModePhase? {
        defer { requestedPhase = nil }
        return requestedPhase
    }

    /// The requested check-in, which is then cleared so it's acted on once.
    func takeRequestedCheckIn() -> CheckInStatus? {
        defer { requestedCheckIn = nil }
        return requestedCheckIn
    }
}

/// Keys for small per-device preferences stored with `@AppStorage`.
enum StorageKey {
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
    static let lastDrillDate = "lastDrillDate"
    static let drillCount = "drillCount"
    static let hideGettingStarted = "hideGettingStarted"
}
