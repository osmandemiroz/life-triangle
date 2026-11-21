//
//  EarthquakeModeWidget.swift
//  SafeZoneWidgets
//
//  Earthquake Mode from the Lock Screen: one tap (and unlocking) opens Drop,
//  Cover, Hold On guidance, the same as the app's quick action and Siri.
//

import AppIntents
import SwiftUI
import WidgetKit

struct EarthquakeModeWidget: Widget {
    static let kind = "EarthquakeModeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: StaticProvider()) { _ in
            EarthquakeModeWidgetView()
        }
        .configurationDisplayName("Earthquake Mode")
        .description("Shows Drop, Cover, Hold On guidance immediately. Works offline.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

struct EarthquakeModeWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Button(intent: OpenEarthquakeModeIntent()) {
            if family == .accessoryRectangular {
                rectangular
            } else {
                circular
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Open Earthquake Mode"))
        .containerBackground(for: .widget) {}
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 24, weight: .semibold))
                .widgetAccentable()
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text("Earthquake Mode")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
            }
            .font(.headline)
            .widgetAccentable()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Text("Drop · Cover · Hold On")
                .font(.caption)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Circular", as: .accessoryCircular) {
    EarthquakeModeWidget()
} timeline: {
    StaticEntry(date: .now)
}

#Preview("Rectangular", as: .accessoryRectangular) {
    EarthquakeModeWidget()
} timeline: {
    StaticEntry(date: .now)
}
