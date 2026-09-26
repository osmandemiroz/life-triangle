//
//  AppState.swift
//  life-triangle
//
//  App-wide presentation state that must be reachable from outside the view
//  hierarchy — the Home Screen quick action and the Earthquake Mode App
//  Intent both need to open Earthquake Mode instantly, from any screen
//  (spec §4, §21).
//

import SwiftUI

@MainActor
@Observable
final class AppState {
    /// Shared so system entry points (scene delegate, App Intents) reach the same instance the UI observes.
    static let shared = AppState()

    var isEarthquakeModePresented = false

    func openEarthquakeMode() {
        isEarthquakeModePresented = true
    }
}

/// Keys for small per-device preferences stored with `@AppStorage`.
enum StorageKey {
    static let hasCompletedOnboarding = "hasCompletedOnboarding"
    static let lastDrillDate = "lastDrillDate"
    static let drillCount = "drillCount"
    static let hideGettingStarted = "hideGettingStarted"
}
