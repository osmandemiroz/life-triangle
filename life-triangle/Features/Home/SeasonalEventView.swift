//
//  SeasonalEventView.swift
//  life-triangle
//
//  The screen behind an In-App Event on the App Store: when it runs, its three
//  steps, and how far along this home is. Each step opens the place in the app
//  where it's done, and ticks itself off when it's done there.
//

import SwiftData
import SwiftUI

struct SeasonalEventView: View {
    let event: SeasonalEvent

    @Environment(AppRouter.self) private var router
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]
    @Query private var checklist: [PreparednessItem]
    @AppStorage(StorageKey.lastDrillDate) private var lastDrillTimestamp: Double = 0

    var body: some View {
        // The event may start or end while this screen is open.
        // (The timeline's own date is no use here: before the start it's already the start.)
        TimelineView(.explicit([event.start, event.end])) { _ in
            let phase = event.phase(at: .now)
            let progress = SeasonalEventProgress(event: event, spaces: spaces, checklist: checklist, lastDrillTimestamp: lastDrillTimestamp)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SeasonalEventHero(event: event, phase: phase)
                        .reveal(0)

                    if progress.isComplete {
                        SeasonalEventCompleteCard()
                            .reveal(1)
                    }

                    VStack(spacing: 8) {
                        ForEach(SeasonalEventStep.allCases) { step in
                            SeasonalEventStepRow(step: step, isDone: progress.doneSteps.contains(step)) { open(step) }
                        }
                    }
                    .cardSurface(padding: 12)
                    .reveal(2)

                    if let note = note(for: phase) {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 4)
                            .reveal(3)
                    }
                }
                .screenContent()
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.screenBackground)
        .screenTitle(event.title)
    }

    private func note(for phase: SeasonalEvent.Phase) -> String? {
        switch phase {
        case .upcoming: return String(localized: "Steps count from the day the event starts. You can look around already.")
        case .running: return nil
        case .ended: return String(localized: "You can still do every step whenever you like.")
        }
    }

    private func open(_ step: SeasonalEventStep) {
        switch step {
        case .shakeTest:
            // The room's results screen holds its earthquake test.
            if let room = spaces.first { router.push(.results(room)) } else { router.startScan() }
        case .secure:
            let hasOpenFixes = spaces.contains { $0.fixItTasks.contains { !$0.isDone } }
            router.push(hasOpenFixes ? .fixItPlan : .checklist)
        case .drill:
            router.push(.practice)
        }
    }
}

extension SeasonalEvent {
    /// "Starts Jan 4", "Ends Feb 1", or that it's over.
    func dateLabel(for phase: Phase) -> String {
        switch phase {
        case .upcoming: return String(localized: "Starts \(start.formatted(.dateTime.day().month(.abbreviated)))")
        case .running: return String(localized: "Ends \(end.formatted(.dateTime.day().month(.abbreviated)))")
        case .ended: return String(localized: "This event has ended")
        }
    }
}

/// The event's App Store artwork with its dates, title, and one line about it.
private struct SeasonalEventHero: View {
    let event: SeasonalEvent
    let phase: SeasonalEvent.Phase

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Color.clear
                .aspectRatio(16 / 10, contentMode: .fit)
                .overlay { Image(.newYearEvent).resizable().scaledToFill() }
                .clipShape(.rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                TagChip(text: event.dateLabel(for: phase), tint: .brandOrangeText)
                Text(event.title)
                    .font(.title.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(event.summary)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
        .cardSurface(padding: 10)
    }
}

private struct SeasonalEventStepRow: View {
    let step: SeasonalEventStep
    let isDone: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                IconWell(symbol: isDone ? "checkmark" : step.symbolName, tint: isDone ? .safeEmerald : step.tint, size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(step.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(step.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !isDone {
                    Image(systemName: "arrow.forward")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(8)
            .contentShape(.rect)
        }
        .buttonStyle(.card)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? String(localized: "Done") : String(localized: "Not done"))
        .accessibilityIdentifier("event.step.\(step.rawValue)")
    }
}

/// All three steps are done: a short well done, and a way to pass it on.
private struct SeasonalEventCompleteCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                IconWell(symbol: "checkmark.seal.fill", tint: .safeEmerald)
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Your home starts the year safer"))
                        .font(.headline)
                    Text(String(localized: "You finished all three steps. Invite someone you care about to do the same."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            ShareLink(
                item: AppLinks.appStore,
                subject: Text(String(localized: "SafeZone AR")),
                message: Text(AppShareMessage.general)
            ) {
                Label(String(localized: "Share with Family and Friends"), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.pill(.tonal))
        }
        .cardSurface()
    }
}

extension SeasonalEventStep {
    var title: String {
        switch self {
        case .shakeTest: return String(localized: "Shake-test your own room")
        case .secure: return String(localized: "Secure one thing that could fall")
        case .drill: return String(localized: "Practice Drop, Cover, Hold On")
        }
    }

    var detail: String {
        switch self {
        case .shakeTest: return String(localized: "Add a room and watch what an earthquake would move.")
        case .secure: return String(localized: "Finish a fix from your plan, or a step in Secure Your Home.")
        case .drill: return String(localized: "Do the short drill together with everyone at home.")
        }
    }

    var symbolName: String {
        switch self {
        case .shakeTest: return "waveform.path"
        case .secure: return "wrench.and.screwdriver.fill"
        case .drill: return "figure.fall"
        }
    }

    var tint: Color {
        switch self {
        case .shakeTest: return .safeRed
        case .secure: return .safeOrange
        case .drill: return .brandOrange
        }
    }
}

/// The event on Home, until it's over.
struct SeasonalEventCard: View {
    let event: SeasonalEvent
    let progress: SeasonalEventProgress
    let phase: SeasonalEvent.Phase

    var body: some View {
        DashboardCard(
            title: event.title,
            subtitle: phase == .running
                ? String(localized: "\(progress.doneSteps.count) of \(SeasonalEventStep.allCases.count) steps done")
                : event.dateLabel(for: phase),
            symbol: progress.isComplete ? "checkmark.seal.fill" : "sun.horizon.fill",
            tint: progress.isComplete ? .safeEmerald : .brandOrange,
            progress: phase == .running ? progress.fraction : nil
        )
    }
}
