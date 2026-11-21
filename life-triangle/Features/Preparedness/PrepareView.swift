//
//  PrepareView.swift
//  life-triangle
//
//  The Prepare tab: the drill, the home checklist, each room's fix-it plan,
//  the emergency plan (who to tell, where to meet), and the ways to reach
//  Earthquake Mode in a hurry.
//

import SwiftData
import SwiftUI

struct PrepareView: View {
    @Environment(AppRouter.self) private var router
    @Environment(EmergencyPlan.self) private var emergencyPlan
    @Query private var checklistItems: [PreparednessItem]
    @Query private var spaces: [ScannedSpace]
    @AppStorage(StorageKey.lastDrillDate) private var lastDrillTimestamp: Double = 0
    @AppStorage(StorageKey.drillCount) private var drillCount = 0

    var body: some View {
        let fixes = spaces.flatMap(\.fixItTasks)
        let doneFixes = fixes.filter(\.isDone).count
        let doneSteps = checklistItems.filter(\.isDone).count

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button { router.zoom(to: .practice) } label: {
                    DrillHeroCard(lastDrill: lastDrillTimestamp > 0 ? Date(timeIntervalSinceReferenceDate: lastDrillTimestamp) : nil, drillCount: drillCount)
                }
                .buttonStyle(.card)
                .zoomSource(for: .practice)
                .reveal(0)

                HStack(spacing: 12) {
                    ProgressTile(
                        title: String(localized: "Prepare Home"),
                        value: checklistItems.isEmpty ? 0 : Double(doneSteps) / Double(checklistItems.count),
                        detail: String(localized: "\(doneSteps) of \(checklistItems.count) steps"),
                        symbol: "checklist.checked", tint: .indigo
                    ) { router.zoom(to: .checklist) }
                    .zoomSource(for: .checklist)

                    ProgressTile(
                        title: String(localized: "Fix-it Plan"),
                        value: fixes.isEmpty ? 0 : Double(doneFixes) / Double(fixes.count),
                        detail: fixes.isEmpty ? String(localized: "Run an earthquake test first") : String(localized: "\(doneFixes) of \(fixes.count) fixes"),
                        symbol: "wrench.and.screwdriver.fill", tint: .safeOrange
                    ) { router.zoom(to: .fixItPlan) }
                    .zoomSource(for: .fixItPlan)
                }
                .reveal(1)

                Button { router.zoom(to: .emergencyPlan) } label: {
                    DashboardCard(
                        title: String(localized: "Emergency Plan"),
                        subtitle: emergencyPlan.summary,
                        symbol: "person.2.fill", tint: .safeEmerald
                    )
                }
                .buttonStyle(.card)
                .zoomSource(for: .emergencyPlan)
                .accessibilityIdentifier("prepare.emergencyPlan")
                .reveal(2)

                SectionTitle(title: String(localized: "When the ground shakes"))
                    .reveal(2)

                VStack(alignment: .leading, spacing: 14) {
                    IconBulletRow(systemImage: "hand.tap.fill", title: String(localized: "The red Earthquake button is always on the home screen."), detail: String(localized: "You can also press and hold the app icon and choose Earthquake Mode."), tint: .safeRed)
                    IconBulletRow(systemImage: "mic.fill", title: String(localized: "Ask Siri"), detail: String(localized: "Say “Open Earthquake Mode in SafeZone AR” — or set it on the Action button."), tint: .brandOrange)
                    IconBulletRow(systemImage: "wifi.slash", title: String(localized: "Works offline"), detail: String(localized: "Earthquake guidance never needs an internet connection."), tint: .safeBlue)
                }
                .cardSurface()
                .reveal(3)
            }
            .screenContent(bottomClearance: Metrics.dockClearance)
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Prepare"), subtitle: String(localized: "Practice and secure your home"))
    }
}

/// The drill, front and centre, with Drop · Cover · Hold On drawn out.
private struct DrillHeroCard: View {
    let lastDrill: Date?
    let drillCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                TagChip(text: String(localized: "Practice"), tint: .brandOrange)
                Spacer()
                OpenArrow()
            }
            Text(String(localized: "Drop · Cover · Hold On"))
                .font(.title2.weight(.bold))
            HStack(spacing: 8) {
                ForEach([ProtectiveAction.drop, .cover, .holdOn], id: \.self) { action in
                    ProtectiveActionPictogram(action: action)
                        .frame(height: 64)
                        .frame(maxWidth: .infinity)
                        .padding(8)
                        .background(Color.surfaceMuted, in: .rect(cornerRadius: 16, style: .continuous))
                }
            }
            .accessibilityHidden(true)
            Text(lastDrill.map { String(localized: "Last practiced \($0.formatted(.relative(presentation: .named)))") } ?? String(localized: "A 60-second run-through builds the reflex. You haven't practiced yet."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface(padding: 20)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Starts a timed drill"))
    }
}

/// A half-width tile with a progress ring.
private struct ProgressTile: View {
    let title: String
    let value: Double
    let detail: String
    let symbol: String
    let tint: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    Circle().stroke(Color.surfaceMuted, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: max(value, 0.001))
                        .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: symbol)
                        .font(.headline)
                        .foregroundStyle(tint)
                }
                .frame(width: 58, height: 58)
                .animation(.lively, value: value)
                .accessibilityHidden(true)
                Spacer(minLength: 8)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
            .cardSurface(padding: 16)
            .contentShape(.rect)
        }
        .buttonStyle(.card)
        .accessibilityElement(children: .combine)
    }
}
