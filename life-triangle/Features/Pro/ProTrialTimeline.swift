//
//  ProTrialTimeline.swift
//  life-triangle
//
//  What happens after "Start Free Trial", on real dates: every room opens
//  today, a reminder two days before the end for anyone who wants one, and
//  the day and amount of the first payment.
//

import SwiftUI
import UIKit

struct ProTrialTimeline: View {
    let schedule: ProTrialSchedule
    /// What the first payment will be, e.g. "$29.99/year".
    let billedPrice: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(String(localized: "How your free trial works"))
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 0) {
                TimelineStep(symbol: "lock.open.fill", isFirst: true) {
                    stepText(
                        String(localized: "Today"),
                        String(localized: "Every room opens in the simulator. You pay nothing today.")
                    )
                }
                if let reminder = schedule.reminder {
                    TimelineStep(symbol: "bell.fill") {
                        VStack(alignment: .leading, spacing: 8) {
                            stepText(
                                reminder.formatted(.dateTime.day().month(.wide)),
                                String(localized: "Want a reminder before it ends? Your iPhone can notify you.")
                            )
                            TrialReminderButton()
                        }
                    }
                }
                TimelineStep(symbol: "creditcard.fill", isLast: true) {
                    stepText(
                        schedule.end.formatted(.dateTime.day().month(.wide)),
                        String(localized: "Your first payment, \(billedPrice). Cancel at least a day earlier and you pay nothing.")
                    )
                }
            }
        }
        .cardSurface(radius: 22, padding: 16)
    }

    private func stepText(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

/// One step: its symbol on a line that runs through all of them.
private struct TimelineStep<Content: View>: View {
    let symbol: String
    var isFirst = false
    var isLast = false
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(isFirst ? Color.onInk : Color.ink)
                .frame(width: 30, height: 30)
                .background(isFirst ? Color.ink : Color.surfaceMuted, in: .circle)
                .accessibilityHidden(true)
            content
                .padding(.top, 5)
                .padding(.bottom, isLast ? 0 : 18)
            Spacer(minLength: 0)
        }
        .background(alignment: .topLeading) {
            if !isLast {
                Rectangle()
                    .fill(Color.surfaceMuted)
                    .frame(width: 3)
                    .padding(.top, 30)
                    .padding(.leading, 13.5)
            }
        }
    }
}

/// Turns the end-of-trial reminder on or off. It only affects the notification, never the trial.
struct TrialReminderButton: View {
    @State private var reminder = TrialReminder.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        Group {
            switch reminder.status {
            case .off:
                Button { Task { await reminder.turnOn() } } label: {
                    Label(String(localized: "Remind Me"), systemImage: "bell")
                }
                .buttonStyle(.pill(.tonal, compact: true))
                .accessibilityIdentifier("pro.reminder.turnOn")
            case .on:
                Button { Task { await reminder.turnOff() } } label: {
                    Label(String(localized: "Reminder on"), systemImage: "checkmark")
                        .foregroundStyle(Color.safeEmerald)
                }
                .buttonStyle(.pill(.tonal, compact: true))
                .accessibilityHint(String(localized: "Turns the reminder off"))
                .accessibilityIdentifier("pro.reminder.turnOff")
            case .denied:
                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "Notifications are off for SafeZone AR."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button(String(localized: "Open Settings")) {
                        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
                        openURL(url)
                    }
                    .buttonStyle(.pill(.tonal, compact: true))
                }
            }
        }
        .task { await reminder.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await reminder.refresh() }
        }
    }
}

#Preview {
    ProTrialTimeline(
        schedule: ProTrialSchedule(start: .now, end: .now.addingTimeInterval(7 * 24 * 60 * 60)),
        billedPrice: "$29.99/year"
    )
    .padding()
    .background(Color.screenBackground)
}
