//
//  PracticeView.swift
//  life-triangle
//
//  Drop · Cover · Hold On training drill (spec §3, §24, §25). A timed,
//  guided run-through like official earthquake drills, with restrained
//  haptic and VoiceOver cues at each step (spec §30).
//

import SwiftUI
import UIKit

struct PracticeView: View {
    private enum DrillStep: Int, CaseIterable {
        case drop, cover, holdOn

        var title: String {
            switch self {
            case .drop: return String(localized: "DROP")
            case .cover: return String(localized: "COVER")
            case .holdOn: return String(localized: "HOLD ON")
            }
        }

        var action: ProtectiveAction {
            switch self {
            case .drop: return .drop
            case .cover: return .cover
            case .holdOn: return .holdOn
            }
        }

        var detail: String {
            switch self {
            case .drop: return String(localized: "Drop to your hands and knees before shaking knocks you down.")
            case .cover: return String(localized: "Cover your head and neck. Get under sturdy cover if it is within reach.")
            case .holdOn: return String(localized: "Hold on to your shelter, or your head and neck, until shaking stops.")
            }
        }

        func duration(holdSeconds: Int) -> Int {
            switch self {
            case .drop: return 3
            case .cover: return 4
            case .holdOn: return holdSeconds
            }
        }
    }

    private enum Length: Int, CaseIterable, Identifiable {
        case quick = 20
        case full = 60
        var id: Int { rawValue }

        var title: String {
            switch self {
            case .quick: return String(localized: "Quick (20 s)")
            case .full: return String(localized: "Full (60 s)")
            }
        }
    }

    private enum Stage: Equatable {
        case intro
        case running(DrillStep, remaining: Int, total: Int)
        case finished
    }

    @State private var stage: Stage = .intro
    @State private var length: Length = .full
    /// Changing this starts (or, when nil, cancels) the drill task.
    @State private var runID: UUID?

    @AppStorage(StorageKey.lastDrillDate) private var lastDrillTimestamp: Double = 0
    @AppStorage(StorageKey.drillCount) private var drillCount = 0

    var body: some View {
        VStack(spacing: 24) {
            switch stage {
            case .intro:
                intro.transition(.blurReplace)
            case .running(let step, let remaining, let total):
                running(step, remaining: remaining, total: total).transition(.blurReplace)
            case .finished:
                finished.transition(.blurReplace)
            }
        }
        .animation(.lively, value: stageKind)
        .padding(24)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Practice"), subtitle: String(localized: "Drop · Cover · Hold On"))
        .task(id: runID) {
            guard runID != nil else { return }
            await runDrill()
        }
        .reviewMoment(.drillCompleted, when: stage == .finished)
        .onDisappear {
            runID = nil
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    /// Which stage is showing, ignoring the countdown, so only stage changes animate the swap.
    private var stageKind: Int {
        switch stage {
        case .intro: return 0
        case .running: return 1
        case .finished: return 2
        }
    }

    // MARK: Stages

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 8) {
                    ForEach(DrillStep.allCases, id: \.self) { step in
                        ProtectiveActionTile(action: step.action, caption: step.title, background: .cardBackground)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                Text(String(localized: "Practice Drop, Cover, Hold On"))
                    .font(.title.bold())
                Text(String(localized: "Practicing makes the moves automatic, so you react quickly in a real earthquake instead of freezing or running."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                ChipPicker(options: Length.allCases, selection: $length, style: .segmented) { $0.title }
                    .accessibilityLabel(String(localized: "Drill length"))

                Button {
                    runID = UUID()
                } label: {
                    Label(String(localized: "Start Drill"), systemImage: "play.fill")
                }
                .buttonStyle(.pill(.brand))

                if lastDrillTimestamp > 0 {
                    Text(String(localized: "Drills completed: \(drillCount). Last one \(Date(timeIntervalSinceReferenceDate: lastDrillTimestamp).formatted(.relative(presentation: .named)))."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }

                SafetyCard(title: String(localized: "How it works"), systemImage: "info.circle") {
                    VStack(alignment: .leading, spacing: 12) {
                        IconBulletRow(systemImage: "iphone.radiowaves.left.and.right", title: String(localized: "Follow the prompts on screen"), detail: String(localized: "Your iPhone vibrates at each step."))
                        IconBulletRow(systemImage: "figure.fall", title: String(localized: "Really do it"), detail: String(localized: "Get down on the floor and under a table if one is close — that's how the habit forms."))
                        IconBulletRow(systemImage: "person.3.fill", title: String(localized: "Practice together"), detail: String(localized: "Include everyone at home, in different rooms."))
                    }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func running(_ step: DrillStep, remaining: Int, total: Int) -> some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.cardBackground)
                Circle()
                    .stroke(Color.surfaceMuted, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: CGFloat(remaining) / CGFloat(max(total, 1)))
                    .stroke(Color.brandOrange, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: remaining)
                VStack(spacing: 2) {
                    ProtectiveActionPictogram(action: step.action)
                        .frame(width: 130, height: 130)
                        .id(step)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    Text(remaining, format: .number)
                        .font(.title2.bold().monospacedDigit())
                        .contentTransition(.numericText(countsDown: true))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 230, height: 230)
            .animation(.snappy, value: step)
            .accessibilityHidden(true)

            Text(step.title)
                .font(.system(size: 44, weight: .heavy, design: .rounded))
                .accessibilityAddTraits(.isHeader)

            Text(step.detail)
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                ForEach(DrillStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Color.brandOrange : Color.primary.opacity(0.15))
                        .frame(width: item == step ? 28 : 8, height: 8)
                }
            }
            .animation(.liquid, value: step)
            .accessibilityHidden(true)

            Spacer()

            Button(String(localized: "Stop Drill"), role: .cancel) {
                runID = nil
                stage = .intro
            }
            .buttonStyle(.pill(.secondary))
        }
    }

    private var finished: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 80))
                .foregroundStyle(Color.safeEmerald)
                .symbolEffect(.bounce, value: stage)
                .accessibilityHidden(true)
            Text(String(localized: "Drill complete!"))
                .font(.largeTitle.bold())
            Text(String(localized: "Well done. Next time, try it in a different room — or with the lights off, since earthquakes can happen at night."))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            // Earthquakes find whole households; the drill works best when everyone knows it.
            ShareLink(
                item: AppLinks.appStore,
                subject: Text(String(localized: "Practice Drop, Cover, Hold On")),
                message: Text(AppShareMessage.drill)
            ) {
                Label(String(localized: "Invite Your Family to Practice"), systemImage: "person.2.fill")
            }
            .buttonStyle(.pill(.tonal))
            Button {
                runID = UUID()
            } label: {
                Label(String(localized: "Practice Again"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(.pill(.secondary))
            Button {
                stage = .intro
            } label: {
                Text(String(localized: "Done"))
            }
            .buttonStyle(.pill(.primary))
        }
    }

    // MARK: Drill

    private func runDrill() async {
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = false }

        for step in DrillStep.allCases {
            let total = step.duration(holdSeconds: length.rawValue)
            HapticsService.shared.playCriticalPulse()
            AccessibilityNotification.Announcement(step.title).post()
            for remaining in stride(from: total, to: 0, by: -1) {
                stage = .running(step, remaining: remaining, total: total)
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
            }
        }

        HapticsService.shared.playCriticalPulse()
        lastDrillTimestamp = Date.now.timeIntervalSinceReferenceDate
        drillCount += 1
        stage = .finished
        runID = nil
    }
}
