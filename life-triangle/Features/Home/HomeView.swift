//
//  HomeView.swift
//  life-triangle
//
//  Preparedness dashboard (spec §25). Earthquake Mode sits first and largest
//  — it must be reachable in one tap, without a scan (spec §4). New users get
//  a "Getting started" checklist that walks them through the core flow.
//

import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(AppRouter.self) private var router
    @Environment(AppState.self) private var appState
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]
    @Query private var checklistItems: [PreparednessItem]

    @AppStorage(StorageKey.lastDrillDate) private var lastDrillTimestamp: Double = 0
    @AppStorage(StorageKey.hideGettingStarted) private var hideGettingStarted = false
    @State private var isChoosingDemo = false
    @State private var demoRoom: DemoRoom?

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    EarthquakeButton { appState.openEarthquakeMode() }

                    if showsGettingStarted {
                        GettingStartedCard(
                            roomToVerify: spaces.first { $0.unansweredQuestionCount > 0 } ?? spaces.first,
                            hasAnsweredQuestions: hasAnsweredQuestions,
                            hasPracticed: lastDrillTimestamp > 0,
                            onDismiss: { withAnimation { hideGettingStarted = true } }
                        )
                    }

                    roomsSection
                    prepareSection
                    learnSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .background(Color.screenBackground)
            .navigationTitle(String(localized: "SafeZone AR"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "How to Use"), systemImage: "questionmark.circle") {
                        router.push(.howToUse)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "Settings"), systemImage: "gearshape") {
                        router.push(.settings)
                    }
                }
            }
            .appRouteDestinations()
        }
        .confirmationDialog(String(localized: "Try the earthquake simulator"), isPresented: $isChoosingDemo, titleVisibility: .visible) {
            ForEach(DemoRoom.allCases) { demo in
                Button(demo.title) { demoRoom = demo }
            }
        } message: {
            Text(String(localized: "Shake a demo room — no scan needed. Scan your own room to test your real furniture."))
        }
        .fullScreenCover(item: $demoRoom) { demo in
            QuakeLabView(source: .demo(demo))
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var roomsSection: some View {
        SectionTitle(title: String(localized: "My Rooms"), trailing: spaces.isEmpty ? nil : spaces.count.formatted())

        if spaces.isEmpty {
            Button { router.push(.scanSetup) } label: {
                DashboardCard(
                    title: String(localized: "Scan your first room"),
                    subtitle: String(localized: "Find where to take cover and what to avoid. Takes about 5 minutes."),
                    symbol: "viewfinder", tint: .safeEmerald
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.scanFirstRoom")
        } else {
            ForEach(spaces.prefix(3)) { space in
                Button { router.push(.results(space)) } label: {
                    RoomCard(space: space)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 12) {
                Button { router.push(.scanSetup) } label: {
                    Label(String(localized: "Scan a Room"), systemImage: "plus.viewfinder")
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("home.scanRoom")
                if spaces.count > 3 {
                    Button { router.push(.rooms) } label: {
                        Label(String(localized: "All Rooms"), systemImage: "square.stack.3d.up")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    @ViewBuilder
    private var prepareSection: some View {
        SectionTitle(title: String(localized: "Be Prepared"))

        Button { router.push(.practice) } label: {
            DashboardCard(
                title: String(localized: "Practice"),
                subtitle: practiceSubtitle,
                symbol: "figure.fall", tint: .safeAmber
            )
        }
        .buttonStyle(.plain)

        if !fixItTasks.isEmpty {
            Button { router.push(.fixItPlan) } label: {
                DashboardCard(
                    title: String(localized: "Fix-it Plan"),
                    subtitle: String(localized: "\(fixItTasks.filter(\.isDone).count) of \(fixItTasks.count) fixes done"),
                    symbol: "wrench.and.screwdriver.fill", tint: .safeOrange,
                    progress: Double(fixItTasks.filter(\.isDone).count) / Double(fixItTasks.count)
                )
            }
            .buttonStyle(.plain)
        }

        Button { router.push(.checklist) } label: {
            DashboardCard(
                title: String(localized: "Prepare Home"),
                subtitle: String(localized: "\(completedChecklistCount) of \(checklistItems.count) steps done"),
                symbol: "checklist.checked", tint: .indigo,
                progress: checklistItems.isEmpty ? nil : Double(completedChecklistCount) / Double(checklistItems.count)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var learnSection: some View {
        SectionTitle(title: String(localized: "Learn"))

        Button { isChoosingDemo = true } label: {
            DashboardCard(
                title: String(localized: "Earthquake Simulator Demo"),
                subtitle: String(localized: "Watch a demo room shake and see what falls — no scan needed"),
                symbol: "waveform.path", tint: .safeRed
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.quakeDemo")

        Button { router.push(.lifeTriangleGuide) } label: {
            DashboardCard(
                title: String(localized: "Life Triangle or Drop, Cover, Hold On?"),
                subtitle: String(localized: "What to do during shaking, and why"),
                symbol: "triangle.fill", tint: .safeBlue
            )
        }
        .buttonStyle(.plain)

        Button { router.push(.howToUse) } label: {
            DashboardCard(
                title: String(localized: "How to Use SafeZone AR"),
                subtitle: String(localized: "A step-by-step guide"),
                symbol: "book.fill", tint: .teal
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Derived state

    private var showsGettingStarted: Bool {
        !hideGettingStarted && !(hasAnsweredQuestions && lastDrillTimestamp > 0)
    }

    /// A scanned room with nothing left to answer (including rooms that had no questions).
    private var hasAnsweredQuestions: Bool {
        spaces.contains { $0.unansweredQuestionCount == 0 }
    }

    private var fixItTasks: [FixItTask] { spaces.flatMap(\.fixItTasks) }

    private var completedChecklistCount: Int {
        checklistItems.filter(\.isDone).count
    }

    private var practiceSubtitle: String {
        guard lastDrillTimestamp > 0 else { return String(localized: "Drop · Cover · Hold On drill — never practiced") }
        let date = Date(timeIntervalSinceReferenceDate: lastDrillTimestamp)
        return String(localized: "Last practiced \(date.formatted(.relative(presentation: .named)))")
    }
}

// MARK: - Earthquake button

private struct EarthquakeButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 30, weight: .bold))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Earthquake Now"))
                        .font(.title2.weight(.heavy))
                    Text(String(localized: "Tap for immediate guidance — works offline"))
                        .font(.subheadline)
                        .opacity(0.9)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .opacity(0.7)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(colors: [Color(red: 0.86, green: 0.2, blue: 0.16), Color(red: 0.66, green: 0.1, blue: 0.1)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: 22, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Opens Drop, Cover, Hold On guidance"))
        .accessibilityIdentifier("home.earthquakeButton")
        .padding(.top, 4)
    }
}

// MARK: - Getting started

private struct GettingStartedCard: View {
    let roomToVerify: ScannedSpace?
    let hasAnsweredQuestions: Bool
    let hasPracticed: Bool
    var onDismiss: () -> Void

    @Environment(AppRouter.self) private var router

    var body: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(String(localized: "Getting Started"))
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button(String(localized: "Hide"), action: onDismiss)
                        .font(.subheadline)
                }
                Text(String(localized: "Three steps to be ready. Tap a step to begin."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                step(1, String(localized: "Scan a room"), isDone: roomToVerify != nil) { router.push(.scanSetup) }
                step(2, String(localized: "Answer the safety questions"), isDone: hasAnsweredQuestions) {
                    if let roomToVerify {
                        router.push(.verify(roomToVerify))
                    } else {
                        router.push(.scanSetup)
                    }
                }
                step(3, String(localized: "Practice Drop, Cover, Hold On"), isDone: hasPracticed) { router.push(.practice) }
            }
        }
    }

    private func step(_ number: Int, _ title: String, isDone: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(isDone ? Color.safeEmerald : Color.secondary.opacity(0.15))
                        .frame(width: 28, height: 28)
                    if isDone {
                        Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                    } else {
                        Text(number, format: .number).font(.subheadline.bold()).foregroundStyle(.secondary)
                    }
                }
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .strikethrough(isDone)
                    .foregroundStyle(isDone ? .secondary : .primary)
                Spacer()
                if !isDone {
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isDone ? String(localized: "Done") : String(localized: "Not done"))
    }
}

// MARK: - Cards

struct DashboardCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    var progress: Double?

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 52, height: 52)
                .background(tint.opacity(0.15), in: .rect(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let progress {
                    ProgressView(value: progress)
                        .tint(tint)
                        .accessibilityHidden(true)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(16)
        .background(Color.cardBackground, in: .rect(cornerRadius: 20, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A saved room with a mini floor plan and its status at a glance.
struct RoomCard: View {
    let space: ScannedSpace

    var body: some View {
        HStack(spacing: 14) {
            FloorPlanView(content: FloorPlanContent(space: space), showsLabels: false)
                .frame(width: 84, height: 84)
                .background(Color.screenBackground, in: .rect(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(space.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                statusLine
                if let summary = space.quakeSummary, let band = summary.worstBand, summary.hazardCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "waveform.path")
                            .accessibilityHidden(true)
                        HazardBadge(band: band)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(String(localized: "Earthquake test: \(band.displayName)"))
                }
                Text(space.updatedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(14)
        .background(Color.cardBackground, in: .rect(cornerRadius: 20, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var statusLine: some View {
        let unanswered = space.unansweredQuestionCount
        if unanswered > 0 {
            Label(String(localized: "\(unanswered) questions to answer"), systemImage: "questionmark.circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.safeAmber)
        } else if let zone = space.bestProtectionZone {
            Label(zone.type.tier == .recommended ? String(localized: "Protection spot found") : String(localized: "Possible spot — verify it"), systemImage: zone.type.tier.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(zone.type.tier.tintColor)
        } else {
            Label(String(localized: "No protection spot found"), systemImage: "shield.slash")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }
}
