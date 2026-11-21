//
//  EarthquakeModeIntent.swift
//  life-triangle
//
//  Opens Earthquake Mode from Siri, Spotlight, the Shortcuts app, the Action
//  button, or a widget — without first finding and tapping through the app.
//
//  The intents are also compiled into the SafeZoneWidgets extension, so its
//  buttons can run them. Each one opens the app, and the app does the work:
//  a widget can't present Messages, and SafeZone AR has no server to send
//  anything through. Nothing here sends a message.
//

import AppIntents

nonisolated struct OpenEarthquakeModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Earthquake Mode"
    static let description = IntentDescription("Shows Drop, Cover, Hold On guidance immediately. Works offline.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        AppState.shared.openEarthquakeMode()
        #endif
        return .result()
    }
}

/// Opens Earthquake Mode's After tab with an "I'm safe." text written for the emergency contacts.
nonisolated struct CheckInSafeIntent: AppIntent {
    static let title: LocalizedStringResource = "I'm Safe"
    static let description = IntentDescription("Opens Earthquake Mode with an I'm Safe text for your emergency contacts, ready for you to check and send in Messages.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        AppState.shared.startCheckIn(.safe)
        #endif
        return .result()
    }
}

/// Opens Earthquake Mode's After tab with an "I need help." text written for the emergency contacts.
nonisolated struct CheckInNeedHelpIntent: AppIntent {
    static let title: LocalizedStringResource = "I Need Help"
    static let description = IntentDescription("Opens Earthquake Mode with an I Need Help text for your emergency contacts, ready for you to check and send in Messages.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        AppState.shared.startCheckIn(.needHelp)
        #endif
        return .result()
    }
}

#if !WIDGET_EXTENSION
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
        AppShortcut(
            intent: CheckInSafeIntent(),
            phrases: [
                "I'm safe in \(.applicationName)",
                "Tell my contacts I'm safe with \(.applicationName)",
            ],
            shortTitle: "I'm Safe",
            systemImageName: "checkmark.shield.fill"
        )
        AppShortcut(
            intent: CheckInNeedHelpIntent(),
            phrases: [
                "I need help in \(.applicationName)",
                "Tell my contacts I need help with \(.applicationName)",
            ],
            shortTitle: "I Need Help",
            systemImageName: "exclamationmark.triangle.fill"
        )
    }
}
#endif
