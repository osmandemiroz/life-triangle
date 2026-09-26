//
//  ExplainabilityView.swift
//  life-triangle
//
//  Every recommendation is explainable (spec §23): what to do at this spot,
//  why it was chosen, what to keep in mind, and — for hazards — how to make
//  them safer. Always ends with the limits of what the app can know.
//

import SwiftUI

struct ExplainabilityView: View {
    enum Content {
        case protection(ProtectionZone, number: Int)
        case hazard(HazardZone)
    }

    let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch content {
                    case .protection(let zone, let number):
                        protectionContent(zone, number: number)
                    case .hazard(let hazard):
                        hazardContent(hazard)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 6) {
                        Text(String(localized: "LIMITATIONS"))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(String(localized: "The app evaluates visible room hazards. It cannot evaluate structural integrity or predict building collapse."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                .padding(20)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var title: String {
        switch content {
        case .protection: return String(localized: "Why This Location")
        case .hazard: return String(localized: "Why Avoid This Area")
        }
    }

    @ViewBuilder
    private func protectionContent(_ zone: ProtectionZone, number: Int) -> some View {
        HStack(spacing: 12) {
            ZoneNumberBadge(number: number, tint: zone.type.tier.tintColor, size: 34)
            VStack(alignment: .leading, spacing: 4) {
                Text(zone.type.shortInstruction).font(.title3.bold())
                ZoneBadge(tier: zone.type.tier)
            }
        }

        section(String(localized: "What to do here"), systemImage: "figure.fall", tint: .safeEmerald) {
            HStack(alignment: .top, spacing: 14) {
                if let action = zone.type.protectiveAction {
                    ProtectiveActionPictogram(action: action)
                        .frame(width: 88, height: 88)
                        .padding(4)
                        .background(.fill.quaternary, in: .rect(cornerRadius: 14, style: .continuous))
                        .accessibilityHidden(true)
                }
                Text(zone.type.guidance)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        if !zone.reasons.isEmpty {
            section(String(localized: "Why this spot"), systemImage: "checkmark.circle.fill", tint: .safeEmerald) {
                ForEach(zone.reasons, id: \.self) { reason in
                    Label(reason.displayText, systemImage: "checkmark")
                        .font(.subheadline)
                        .foregroundStyle(Color.safeEmerald)
                }
            }
        }

        if !zone.warnings.isEmpty {
            section(String(localized: "Keep in mind"), systemImage: "exclamationmark.triangle.fill", tint: .safeAmber) {
                ForEach(zone.warnings, id: \.self) { warning in
                    Label(warning.displayText, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(Color.safeAmber)
                }
            }
        }

        TipCallout(text: String(localized: "Only go to this spot if you can reach it in a few steps. During shaking, never cross the room — Drop, Cover, and Hold On where you are."), systemImage: "figure.stand")
    }

    @ViewBuilder
    private func hazardContent(_ hazard: HazardZone) -> some View {
        Label(hazard.kind.displayName, systemImage: hazard.kind.symbolName)
            .font(.title3.bold())
            .foregroundStyle(Color.safeRed)

        section(String(localized: "Why avoid it"), systemImage: "exclamationmark.triangle.fill", tint: .safeRed) {
            Text(hazard.kind.explanation)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Text(String(localized: "The shaded area on the map includes a safety margin around the object."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        section(String(localized: "How to make it safer"), systemImage: "wrench.and.screwdriver.fill", tint: .indigo) {
            Text(hazard.kind.mitigation)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func section<Body: View>(_ title: String, systemImage: String, tint: Color, @ViewBuilder content: () -> Body) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}
