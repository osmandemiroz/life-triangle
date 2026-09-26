//
//  EarthquakeModeIntent.swift
//  life-triangle
//
//  Opens Earthquake Mode from Siri, Spotlight, the Shortcuts app, or the
//  Action button — without first finding and tapping through the app.
//

import AppIntents

nonisolated struct OpenEarthquakeModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Earthquake Mode"
    static let description = IntentDescription("Shows Drop, Cover, Hold On guidance immediately. Works offline.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppState.shared.openEarthquakeMode()
        return .result()
    }
}

nonisolated struct SafeZoneShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenEarthquakeModeIntent(),
            phrases: [
                "Open Earthquake Mode in \(.applicationName)",
                "Earthquake in \(.applicationName)",
            ],
            shortTitle: "Earthquake Mode",
            systemImageName: "exclamationmark.triangle.fill"
        )
    }
}
