//
//  SafeZoneWidgetsBundle.swift
//  SafeZoneWidgets
//
//  Home Screen and Lock Screen widgets. They hold no data and send nothing:
//  every button runs an App Intent that opens SafeZone AR, and the app does
//  the rest (Earthquake Mode, or writing a check-in text for Messages).
//

import SwiftUI
import WidgetKit

@main
struct SafeZoneWidgetsBundle: WidgetBundle {
    var body: some Widget {
        CheckInWidget()
        EarthquakeModeWidget()
    }
}

/// The widgets look the same all the time, so there is one entry and nothing to refresh.
struct StaticEntry: TimelineEntry {
    let date: Date
}

struct StaticProvider: TimelineProvider {
    func placeholder(in context: Context) -> StaticEntry {
        StaticEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (StaticEntry) -> Void) {
        completion(StaticEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StaticEntry>) -> Void) {
        completion(Timeline(entries: [StaticEntry(date: .now)], policy: .never))
    }
}

/// The few app colors the widgets use: the same values as `Theme.swift` in the app.
extension Color {
    /// Fills for buttons with white labels, at least 4.5:1 contrast.
    static let actionGreen = Color(red: 0.02, green: 0.50, blue: 0.33)
    static let actionRed = Color(red: 0.72, green: 0.13, blue: 0.10)
    /// `safeRed` as it looks on Earthquake Mode's dark screen.
    static let alertRed = Color(red: 0.96, green: 0.36, blue: 0.31)
}

/// Earthquake Mode's backdrop: black, with a faint red glow from the top.
struct EmergencyBackground: View {
    var body: some View {
        ZStack {
            Color.black
            RadialGradient(
                colors: [Color(red: 0.55, green: 0.06, blue: 0.06).opacity(0.55), .clear],
                center: .top,
                startRadius: 4,
                endRadius: 240
            )
        }
    }
}
