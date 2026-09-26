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
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(ScanFlowStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Color.safeEmerald : Color.secondary.opacity(0.25))
                        .frame(height: 5)
                }
            }
            Text(String(localized: "Step \(step.rawValue) of \(ScanFlowStep.allCases.count)"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.safeEmerald)
                .textCase(.uppercase)
            Text(step.title)
                .font(.title2.bold())
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
