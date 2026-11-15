//
//  FlowStepHeader.swift
//  life-triangle
//
//  "Step 2 of 4" progress for the scan → review → verify → results flow, so
//  first-time users always know where they are and what comes next.
//

import SwiftUI

enum ScanFlowStep: Int, CaseIterable {
    case scan = 1
    case review
    case verify
    case results

    var title: String {
        switch self {
        case .scan: return String(localized: "Scan the room")
        case .review: return String(localized: "Check what was found")
        case .verify: return String(localized: "Answer a few questions")
        case .results: return String(localized: "Your safety map")
        }
    }
}

struct FlowStepHeader: View {
    let step: ScanFlowStep
    /// Replaces the step's usual title, e.g. for a room that was drawn rather than scanned.
    var title: String?
    var subtitle: String?

    /// Fills in up to the current step once the screen is on screen, so moving forward feels like progress.
    @State private var shownStep = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(ScanFlowStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(Color.surfaceMuted)
                        .overlay(alignment: .leading) {
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(item.rawValue == step.rawValue ? Color.brandOrange : Color.ink)
                                    .frame(width: item.rawValue <= shownStep ? proxy.size.width : 0)
                            }
                        }
                        .clipShape(.capsule)
                        .frame(height: 5)
                }
            }
            TagChip(text: String(localized: "Step \(step.rawValue) of \(ScanFlowStep.allCases.count)"), tint: .brandOrange)
            Text(title ?? step.title)
                .font(.title2.weight(.bold))
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .onAppear {
            if reduceMotion {
                shownStep = step.rawValue
            } else {
                shownStep = step.rawValue - 1
                withAnimation(.spring(response: 0.7, dampingFraction: 0.85).delay(0.15)) { shownStep = step.rawValue }
            }
        }
    }
}
