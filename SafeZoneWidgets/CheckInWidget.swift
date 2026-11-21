//
//  CheckInWidget.swift
//  SafeZoneWidgets
//
//  "I'm Safe" and "I Need Help" on the Home Screen. A tap opens Earthquake
//  Mode's After tab with that text written for the emergency contacts; the
//  user checks it and sends it from Messages. The widget itself sends
//  nothing — SafeZone AR has no server.
//

import AppIntents
import SwiftUI
import WidgetKit

struct CheckInWidget: Widget {
    static let kind = "CheckInWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: StaticProvider()) { _ in
            CheckInWidgetView()
        }
        .configurationDisplayName("Earthquake Check-In")
        .description("Opens SafeZone AR to write an I'm Safe or I Need Help text to your emergency contacts. You check it and send it in Messages.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CheckInWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if family == .systemMedium {
                medium
            } else {
                small
            }
        }
        .containerBackground(for: .widget) {
            EmergencyBackground()
        }
    }

    private var small: some View {
        VStack(spacing: 6) {
            CheckInButton(intent: CheckInSafeIntent(), status: .safe, isStacked: false)
            CheckInButton(intent: CheckInNeedHelpIntent(), status: .needHelp, isStacked: false)
        }
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Let your people know")
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                CheckInButton(intent: CheckInSafeIntent(), status: .safe, isStacked: true)
                CheckInButton(intent: CheckInNeedHelpIntent(), status: .needHelp, isStacked: true)
            }
            Text("You check the text and send it in Messages.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

/// The two check-ins, styled like the I'm Safe and I Need Help buttons in Earthquake Mode.
private enum CheckInKind {
    case safe, needHelp

    var title: LocalizedStringResource {
        switch self {
        case .safe: return "I'm Safe"
        case .needHelp: return "I Need Help"
        }
    }

    var symbol: String {
        switch self {
        case .safe: return "checkmark.shield.fill"
        case .needHelp: return "exclamationmark.triangle.fill"
        }
    }

    var fill: Color {
        switch self {
        case .safe: return .actionGreen
        case .needHelp: return .actionRed
        }
    }
}

private struct CheckInButton<Intent: AppIntent>: View {
    let intent: Intent
    let status: CheckInKind
    /// Icon over the title (medium) or beside it (small).
    let isStacked: Bool

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        Button(intent: intent) {
            label
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isStacked ? .center : .leading)
                .background(background, in: ContainerRelativeShape())
                .contentShape(ContainerRelativeShape())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Writes a text message for you to check and send"))
    }

    @ViewBuilder
    private var label: some View {
        if isStacked {
            VStack(spacing: 6) {
                icon.font(.system(size: 26, weight: .bold))
                title.multilineTextAlignment(.center)
            }
        } else {
            HStack(spacing: 8) {
                icon.font(.system(size: 20, weight: .bold))
                title.multilineTextAlignment(.leading)
            }
        }
    }

    private var icon: some View {
        Image(systemName: status.symbol)
            .widgetAccentable()
            .accessibilityHidden(true)
    }

    private var title: some View {
        Text(status.title)
            .font(.headline)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
    }

    /// Full-color widgets get the safety colors; tinted and clear Home Screens and StandBy at night
    /// draw everything in one tint, so the fill becomes a light wash the white title can sit on.
    private var background: AnyShapeStyle {
        renderingMode == .fullColor ? AnyShapeStyle(status.fill) : AnyShapeStyle(.white.opacity(0.18))
    }
}

#Preview("Small", as: .systemSmall) {
    CheckInWidget()
} timeline: {
    StaticEntry(date: .now)
}

#Preview("Medium", as: .systemMedium) {
    CheckInWidget()
} timeline: {
    StaticEntry(date: .now)
}
