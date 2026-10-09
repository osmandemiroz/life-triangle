//
//  QuakeTestCard.swift
//  life-triangle
//
//  The earthquake test on a room's results screen: an invitation to shake
//  the room, or — after a run — its worst hazards at a glance and the room's
//  fix-it plan.
//

import SwiftUI

struct QuakeTestCard: View {
    let space: ScannedSpace
    var onSimulate: () -> Void
    var onSeeResults: () -> Void
    var onOpenPlan: () -> Void

    var body: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(String(localized: "Earthquake Test"), systemImage: "waveform.path")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let summary = space.quakeSummary, let band = summary.worstBand, summary.hazardCount > 0 {
                        HazardBadge(band: band)
                    }
                }

                if let summary = space.quakeSummary {
                    resultContent(summary)
                } else {
                    Text(String(localized: "Watch a simulated earthquake shake this room's furniture. You'll see what slides, topples, or falls — and get a ranked list of what to secure first, with the fix for each."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(action: onSimulate) {
                        Label(String(localized: "Simulate an Earthquake"), systemImage: "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.actionRed)
                    .controlSize(.large)
                    .accessibilityIdentifier("results.simulateEarthquake")
                }

                if !space.fixItTasks.isEmpty {
                    let done = space.fixItTasks.filter(\.isDone).count
                    Button(action: onOpenPlan) {
                        HStack {
                            Label(String(localized: "Fix-it plan"), systemImage: "wrench.and.screwdriver.fill")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(String(localized: "\(done) of \(space.fixItTasks.count) done"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(12)
                        .background(Color.screenBackground, in: .rect(cornerRadius: 14, style: .continuous))
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func resultContent(_ summary: QuakeSummary) -> some View {
        Text(summary.hazardCount == 0
             ? String(localized: "At \(summary.scenario.title), nothing in this room falls.")
             : String(localized: "At \(summary.scenario.title): \(summary.hazardCount) hazards."))
            .font(.subheadline.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)

        ForEach(summary.entries.prefix(3), id: \.objectID) { entry in
            HStack(spacing: 10) {
                Image(systemName: entry.archetype.symbolName)
                    .foregroundStyle(entry.band.tintColor)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(entry.archetype.displayName)
                        .font(.subheadline.weight(.medium))
                    Text(entry.verdict.headline)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HazardBadge(band: entry.band, score: entry.score)
            }
            .accessibilityElement(children: .combine)
        }

        HStack(spacing: 10) {
            Button(action: onSeeResults) {
                Label(String(localized: "See Results"), systemImage: "list.number")
                    .frame(maxWidth: .infinity)
            }
            .accessibilityIdentifier("results.seeQuakeResults")
            Button(action: onSimulate) {
                Label(String(localized: "Shake Again"), systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}
