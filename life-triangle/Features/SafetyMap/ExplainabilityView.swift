//
//  ExplainabilityView.swift
//  life-triangle
//
//  Every recommendation is explainable (spec §23).
//

import SwiftUI

struct ExplainabilityView: View {
    enum Content {
        case protection(ProtectionZone)
        case hazard(HazardZone)
    }

    let content: Content

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch content {
                    case .protection(let zone):
                        ZoneBadge(tier: zone.type.tier)
                        Text(zone.type.displayName).font(.title2.bold())

                        if !zone.reasons.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(zone.reasons, id: \.self) { reason in
                                    Label(reason.displayText, systemImage: "checkmark")
                                        .foregroundStyle(Color.safeEmerald)
                                }
                            }
                        }
                        if !zone.warnings.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(zone.warnings, id: \.self) { warning in
                                    Label(warning.displayText, systemImage: "exclamationmark.triangle")
                                        .foregroundStyle(Color.safeAmber)
                                }
                            }
                        }

                    case .hazard(let hazard):
                        Label(hazard.kind.displayName, systemImage: "exclamationmark.triangle.fill")
                            .font(.title2.bold())
                            .foregroundStyle(Color.safeRed)
                        Text(hazard.kind.explanation)
                            .font(.body)
                    }

                    Divider()

                    Text(String(localized: "LIMITATIONS"))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(String(localized: "The app evaluates visible room hazards. It cannot evaluate structural integrity or predict building collapse."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(20)
            }
            .navigationTitle(String(localized: "Why This Location"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}
