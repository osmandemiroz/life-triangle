//
//  PracticeView.swift
//  life-triangle
//
//  Drop · Cover · Hold On training drill (spec §3, §24, §25). Calm,
//  three-step illustration with restrained haptic feedback (spec §30).
//

import SwiftUI

struct PracticeView: View {
    private struct Step {
        let title: String
        let symbol: String
        let detail: String
    }

    private let steps: [Step] = [
        Step(
            title: String(localized: "DROP"), symbol: "figure.fall",
            detail: String(localized: "Drop to your hands and knees before shaking knocks you down.")
        ),
        Step(
            title: String(localized: "COVER"), symbol: "shield.lefthalf.filled",
            detail: String(localized: "Cover your head and neck. Get under sturdy cover if it is within reach.")
        ),
        Step(
            title: String(localized: "HOLD ON"), symbol: "hand.raised.fill",
            detail: String(localized: "Hold on to your shelter, or your head and neck, until shaking stops.")
        ),
    ]

    @State private var currentStep = 0
    @State private var isRunning = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.safeEmerald.opacity(0.15))
                    .frame(width: 220, height: 220)
                Image(systemName: steps[currentStep].symbol)
                    .font(.system(size: 84))
                    .foregroundStyle(Color.safeEmerald)
                    .symbolEffect(.bounce, value: currentStep)
            }

            Text(steps[currentStep].title)
                .font(.system(size: 40, weight: .bold, design: .rounded))

            Text(steps[currentStep].detail)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 32)

            HStack(spacing: 8) {
                ForEach(steps.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == currentStep ? Color.safeEmerald : Color.gray.opacity(0.3))
                        .frame(width: index == currentStep ? 28 : 8, height: 8)
                }
            }

            Spacer()

            Button(isRunning ? String(localized: "Stop Drill") : String(localized: "Start Drill")) {
                isRunning.toggle()
                if isRunning { runDrill() }
            }
            .buttonStyle(.borderedProminent)
            .tint(.safeEmerald)
            .controlSize(.large)
        }
        .padding(24)
        .navigationTitle(String(localized: "Practice"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func runDrill() {
        currentStep = 0
        HapticsService.shared.playCriticalPulse()
        Task {
            while isRunning, currentStep < steps.count - 1 {
                try? await Task.sleep(for: .seconds(2.5))
                guard isRunning else { return }
                currentStep += 1
                HapticsService.shared.playCriticalPulse()
            }
            try? await Task.sleep(for: .seconds(2.5))
            isRunning = false
        }
    }
}
