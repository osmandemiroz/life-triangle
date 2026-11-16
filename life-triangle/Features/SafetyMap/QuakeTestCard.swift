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
    /// True when testing this room needs SafeZone Pro.
    var needsPro = false
    var onSimulate: () -> Void
    var onSeeResults: () -> Void
    var onOpenPlan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.path")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.actionRed, in: .circle)
                        .accessibilityHidden(true)
                    Text(String(localized: "Earthquake Test"))
                        .font(.headline)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                if needsPro {
                    TagChip(text: String(localized: "Pro"), tint: .actionOrange)
                        .accessibilityLabel(String(localized: "Needs SafeZone Pro"))
                }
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
                SeismographLine(color: Color.safeRed.opacity(0.7), lineWidth: 1.8)
                    .frame(height: 36)
                Button(action: onSimulate) {
                    Label(String(localized: "Simulate an Earthquake"), systemImage: "play.fill")
                }
                .buttonStyle(.pill(.danger))
                .accessibilityIdentifier("results.simulateEarthquake")
            }

            if !space.fixItTasks.isEmpty {
                let done = space.fixItTasks.filter(\.isDone).count
                Button(action: onOpenPlan) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label(String(localized: "Fix-it plan"), systemImage: "wrench.and.screwdriver.fill")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(String(localized: "\(done) of \(space.fixItTasks.count) done"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Image(systemName: "arrow.forward")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        ThinProgressBar(value: Double(done) / Double(space.fixItTasks.count))
                    }
                    .padding(12)
                    .background(Color.surfaceMuted, in: .rect(cornerRadius: 16, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(.card)
            }
        }
        .cardSurface()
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
            }
            .buttonStyle(.pill(.primary))
            .accessibilityIdentifier("results.seeQuakeResults")
            Button(action: onSimulate) {
                Label(String(localized: "Shake Again"), systemImage: "play.fill")
            }
            .buttonStyle(.pill(.tonal))
        }
    }
}
