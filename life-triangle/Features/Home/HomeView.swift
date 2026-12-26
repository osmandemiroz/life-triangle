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
import UIKit

struct HomeView: View {
    @Environment(AppRouter.self) private var router
    @Environment(AppState.self) private var appState
    @Environment(EmergencyPlan.self) private var emergencyPlan
    @Environment(ProStore.self) private var proStore
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]
    @Query private var checklistItems: [PreparednessItem]

    @AppStorage(StorageKey.lastDrillDate) private var lastDrillTimestamp: Double = 0
    @AppStorage(StorageKey.hideGettingStarted) private var hideGettingStarted = false
    @AppStorage(StorageKey.drillCount) private var drillCount = 0
    @State private var isShowingPro = false
    @State private var isChoosingDemo = false
    @State private var pendingDemo: DemoRoom?
    @State private var demoRoom: DemoRoom?
    @Namespace private var sheetNamespace

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                EarthquakeHeroCard { appState.openEarthquakeMode() }
                    .reveal(0)

                if showsGettingStarted {
                    GettingStartedCard(
                        roomToVerify: spaces.first { $0.unansweredQuestionCount > 0 } ?? spaces.first,
                        hasAnsweredQuestions: hasAnsweredQuestions,
                        hasPracticed: lastDrillTimestamp > 0,
                        onDismiss: { withAnimation(.lively) { hideGettingStarted = true } }
                    )
                    .transition(.blurReplace.combined(with: ScaleTransition(0.96)))
                    .reveal(1)
                }

                eventSection

                HStack(spacing: 12) {
                    Button { router.startScan() } label: {
                        if CompatibilityChecker.canScanRooms {
                            ActionTile(
                                title: String(localized: "Scan Room"),
                                subtitle: String(localized: "Walk around with your camera"),
                                symbol: "camera.viewfinder", tint: .brandOrange
                            )
                        } else {
                            ActionTile(
                                title: String(localized: "Draw Room"),
                                subtitle: String(localized: "No LiDAR needed — about 2 minutes"),
                                symbol: "pencil.and.ruler", tint: .brandOrange
                            )
                        }
                    }
                    .buttonStyle(.card)
                    .accessibilityIdentifier("home.scanFirstRoom")

                    Button { isChoosingDemo = true } label: {
                        ActionTile(
                            title: String(localized: "Shake Test"),
                            subtitle: String(localized: "Watch a demo room shake"),
                            symbol: "waveform.path", tint: .safeRed
                        )
                    }
                    .buttonStyle(.card)
                    .matchedTransitionSource(id: "demoPicker", in: sheetNamespace)
                    .accessibilityIdentifier("home.quakeDemo")
                }
                .reveal(2)

                roomsSection
                prepareSection
                learnSection
            }
            .screenContent(bottomClearance: Metrics.dockClearance)
            .animation(.lively, value: showsGettingStarted)
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "SafeZone AR"), subtitle: String(localized: "Be ready before it shakes"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(String(localized: "How to Use"), systemImage: "questionmark") {
                    router.push(.howToUse)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(String(localized: "Settings"), systemImage: "gearshape") {
                    router.push(.settings)
                }
            }
        }
        .sheet(isPresented: $isChoosingDemo, onDismiss: {
            demoRoom = pendingDemo
            pendingDemo = nil
        }) {
            DemoPickerSheet { demo in
                pendingDemo = demo
                isChoosingDemo = false
            }
            .navigationTransition(.zoom(sourceID: "demoPicker", in: sheetNamespace))
        }
        .fullScreenCover(item: $demoRoom) { demo in
            QuakeLabView(source: .demo(demo), onAddRoom: router.startScan)
        }
        .sheet(isPresented: $isShowingPro) {
            ProPaywallView()
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var eventSection: some View {
        let now = Date.now
        if let event = SeasonalEvent.current(at: now) {
            Button { router.zoom(to: .seasonalEvent(event)) } label: {
                SeasonalEventCard(
                    event: event,
                    progress: SeasonalEventProgress(event: event, spaces: spaces, checklist: checklistItems, lastDrillTimestamp: lastDrillTimestamp),
                    phase: event.phase(at: now)
                )
            }
            .buttonStyle(.card)
            .zoomSource(for: .seasonalEvent(event))
            .accessibilityIdentifier("home.event")
            .reveal(1)
        }
    }

    @ViewBuilder
    private var roomsSection: some View {
        if !spaces.isEmpty {
            SectionTitle(title: String(localized: "My Rooms"), actionTitle: String(localized: "See all")) {
                router.selectedTab = .rooms
            }
            .reveal(3)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(spaces.prefix(6)) { space in
                        Button { router.zoom(to: .results(space)) } label: {
                            RoomTile(space: space)
                        }
                        .buttonStyle(.card)
                        .zoomSource(for: .results(space))
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity ? 1 : 0.94)
                                .opacity(phase.isIdentity ? 1 : 0.75)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Metrics.screenPadding)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Metrics.screenPadding)
            .reveal(4)

            if offersPro {
                Button { isShowingPro = true } label: { ProOfferCard() }
                    .buttonStyle(.card)
                    .accessibilityIdentifier("home.pro")
                    .reveal(4)
            }
        }
    }

    @ViewBuilder
    private var prepareSection: some View {
        SectionTitle(title: String(localized: "Be Prepared"))
            .reveal(5)

        Button { router.zoom(to: .practice) } label: {
            DashboardCard(
                title: String(localized: "Practice"),
                subtitle: practiceSubtitle,
                symbol: "figure.fall", tint: .brandOrange
            )
        }
        .buttonStyle(.card)
        .zoomSource(for: .practice)
        .reveal(6)

        if !fixItTasks.isEmpty {
            Button { router.zoom(to: .fixItPlan) } label: {
                DashboardCard(
                    title: String(localized: "Fix-it Plan"),
                    subtitle: String(localized: "\(fixItTasks.filter(\.isDone).count) of \(fixItTasks.count) fixes done"),
                    symbol: "wrench.and.screwdriver.fill", tint: .safeOrange,
                    progress: Double(fixItTasks.filter(\.isDone).count) / Double(fixItTasks.count)
                )
            }
            .buttonStyle(.card)
            .zoomSource(for: .fixItPlan)
        }

        Button { router.zoom(to: .checklist) } label: {
            DashboardCard(
                title: String(localized: "Prepare Home"),
                subtitle: String(localized: "\(completedChecklistCount) of \(checklistItems.count) steps done"),
                symbol: "checklist.checked", tint: .indigo,
                progress: checklistItems.isEmpty ? nil : Double(completedChecklistCount) / Double(checklistItems.count)
            )
        }
        .buttonStyle(.card)
        .zoomSource(for: .checklist)
        .reveal(7)

        Button { router.zoom(to: .emergencyPlan) } label: {
            DashboardCard(
                title: String(localized: "Emergency Plan"),
                subtitle: emergencyPlan.summary,
                symbol: "person.2.fill", tint: .safeEmerald
            )
        }
        .buttonStyle(.card)
        .zoomSource(for: .emergencyPlan)
    }

    @ViewBuilder
    private var learnSection: some View {
        SectionTitle(title: String(localized: "Learn"))

        Button { router.zoom(to: .lifeTriangleGuide) } label: {
            DashboardCard(
                title: String(localized: "Life Triangle or Drop, Cover, Hold On?"),
                subtitle: String(localized: "What to do during shaking, and why"),
                symbol: "triangle.fill", tint: .safeBlue
            )
        }
        .buttonStyle(.card)
        .zoomSource(for: .lifeTriangleGuide)

        Button { router.zoom(to: .howToUse) } label: {
            DashboardCard(
                title: String(localized: "How to Use SafeZone AR"),
                subtitle: String(localized: "A step-by-step guide"),
                symbol: "book.fill", tint: .teal
            )
        }
        .buttonStyle(.card)
        .zoomSource(for: .howToUse)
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

    /// True once a room has been tested, or another saved room needs SafeZone Pro for its earthquake
    /// test — when Pro has something concrete to offer.
    private var offersPro: Bool {
        guard !proStore.isPro else { return false }
        if spaces.contains(where: { $0.quakeSummaryData != nil }) { return true }
        let freeRoomID = ProRoomSlots.freeRoomID
        let earnedRoomID = ProRoomSlots.earnedRoomID
        let doneFixCount = fixItTasks.count(where: \.isDone)
        return spaces.contains { space in
            ProAccessPolicy.access(
                roomID: space.id,
                isPro: false,
                freeRoomID: freeRoomID,
                earnedRoomID: earnedRoomID,
                drillCount: drillCount,
                doneFixCount: doneFixCount
            ) == .needsPro
        }
    }

    private var completedChecklistCount: Int {
        checklistItems.filter(\.isDone).count
    }

    private var practiceSubtitle: String {
        guard lastDrillTimestamp > 0 else { return String(localized: "Drop · Cover · Hold On drill — never practiced") }
        let date = Date(timeIntervalSinceReferenceDate: lastDrillTimestamp)
        return String(localized: "Last practiced \(date.formatted(.relative(presentation: .named)))")
    }
}

// MARK: - Earthquake hero

/// The one-tap way into Earthquake Mode: big, red, and alive with a seismograph trace.
private struct EarthquakeHeroCard: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .symbolEffect(.breathe, options: .repeat(.continuous))
                        .frame(width: 48, height: 48)
                        .background(.white.opacity(0.18), in: .circle)
                        .accessibilityHidden(true)
                    Spacer()
                    Text(String(localized: "Works offline"))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.18), in: .capsule)
                }
                Spacer(minLength: 18)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(localized: "Earthquake Now"))
                            .font(.title.weight(.bold))
                        Text(String(localized: "Drop, Cover, Hold On guidance in one tap"))
                            .font(.subheadline)
                            .opacity(0.88)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "arrow.up.right")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Color(red: 0.70, green: 0.12, blue: 0.10))
                        .frame(width: 44, height: 44)
                        .background(.white, in: .circle)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 196, alignment: .leading)
            .background {
                ZStack(alignment: .center) {
                    LinearGradient(colors: [Color(red: 0.88, green: 0.24, blue: 0.16), Color(red: 0.62, green: 0.08, blue: 0.09)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    SeismographLine(color: .white.opacity(0.22), lineWidth: 2.5)
                        .frame(height: 70)
                        .offset(y: -6)
                }
            }
            .clipShape(.rect(cornerRadius: 30, style: .continuous))
        }
        .buttonStyle(.card)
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

    private var doneCount: Int { [roomToVerify != nil, hasAnsweredQuestions, hasPracticed].filter { $0 }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle().stroke(Color.surfaceMuted, lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: CGFloat(doneCount) / 3)
                        .stroke(Color.brandOrange, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(verbatim: "\(doneCount)/3")
                        .font(.caption.weight(.bold).monospacedDigit())
                }
                .frame(width: 44, height: 44)
                .animation(.lively, value: doneCount)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Getting Started"))
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(String(localized: "Three steps to be ready. Tap a step to begin."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button(String(localized: "Hide"), action: onDismiss)
                    .buttonStyle(.pill(.tonal, compact: true))
            }

            VStack(spacing: 8) {
                step(1, CompatibilityChecker.canScanRooms ? String(localized: "Scan a room") : String(localized: "Draw a room"), isDone: roomToVerify != nil) { router.startScan() }
                step(2, String(localized: "Answer the safety questions"), isDone: hasAnsweredQuestions) {
                    if let roomToVerify {
                        router.push(.verify(roomToVerify))
                    } else {
                        router.startScan()
                    }
                }
                step(3, String(localized: "Practice Drop, Cover, Hold On"), isDone: hasPracticed) { router.push(.practice) }
            }
        }
        .cardSurface()
    }

    private func step(_ number: Int, _ title: String, isDone: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(isDone ? Color.ink : Color.cardBackground)
                        .overlay(Circle().strokeBorder(isDone ? Color.clear : Color.hairline, lineWidth: 1))
                        .frame(width: 30, height: 30)
                    if isDone {
                        Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Color.onInk)
                            .transition(.scale.combined(with: .opacity))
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
                    Image(systemName: "arrow.forward").font(.caption.weight(.bold)).foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.surfaceMuted.opacity(isDone ? 0.5 : 1), in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(isDone ? String(localized: "Done") : String(localized: "Not done"))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Demo picker

/// Choose a demo room for the earthquake simulator; grows out of the Shake Test tile.
struct DemoPickerSheet: View {
    var onPick: (DemoRoom) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Try the earthquake simulator"))
                    .font(.title3.weight(.bold))
                Text(CompatibilityChecker.canScanRooms
                    ? String(localized: "Shake a demo room — no scan needed. Scan your own room to test your real furniture.")
                    : String(localized: "Shake a demo room — no scan needed. Draw your own room to test your real furniture."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                ForEach(DemoRoom.allCases) { demo in
                    Button { onPick(demo) } label: {
                        ActionTile(title: demo.title, subtitle: demo.subtitle, symbol: demo.symbolName, tint: .brandOrange)
                    }
                    .buttonStyle(.card)
                }
            }
        }
        .padding(20)
        .presentationDetents([.height(340), .medium])
        .presentationDragIndicator(.visible)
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
        HStack(spacing: 14) {
            IconWell(symbol: symbol, tint: tint)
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
                    ThinProgressBar(value: progress, tint: .ink)
                        .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
            OpenArrow()
        }
        .cardSurface(padding: 14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// SafeZone Pro for the rest of the home, with the free trial if this person can start one.
struct ProOfferCard: View {
    @Environment(ProStore.self) private var proStore

    var body: some View {
        DashboardCard(
            title: String(localized: "Test your other rooms"),
            subtitle: proStore.featuredTrialDuration.map { String(localized: "Try SafeZone Pro free for \($0).") }
                ?? String(localized: "SafeZone Pro brings the earthquake simulator to every room."),
            symbol: "waveform.path", tint: .brandOrange
        )
    }
}

/// A saved room in a carousel: its photo (or floor plan) above its name and status.
struct RoomTile: View {
    let space: ScannedSpace

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoomThumbnail(space: space, cornerRadius: 20)
                .frame(width: 216, height: 150)
                .overlay(alignment: .topLeading) {
                    TagChip(text: space.sourceLabel)
                        .background(.regularMaterial, in: .capsule)
                        .padding(10)
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(space.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                RoomStatusLine(space: space)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 4)
        }
        .padding(8)
        .frame(width: 232, alignment: .leading)
        .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A saved room in a list: thumbnail, tag, name, status, and how many questions are answered.
struct RoomCard: View {
    let space: ScannedSpace

    var body: some View {
        HStack(spacing: 14) {
            RoomThumbnail(space: space, cornerRadius: 18)
                .frame(width: 104, height: 104)
            VStack(alignment: .leading, spacing: 6) {
                TagChip(text: space.sourceLabel)
                Text(space.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                RoomStatusLine(space: space)
                if space.totalQuestionCount > 0 {
                    let answered = space.totalQuestionCount - space.unansweredQuestionCount
                    ThinProgressBar(value: Double(answered) / Double(space.totalQuestionCount))
                    Text(String(localized: "\(answered) of \(space.totalQuestionCount) answered"))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                } else {
                    Text(space.updatedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .cardSurface(padding: 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// What a room needs next, or what it has.
struct RoomStatusLine: View {
    let space: ScannedSpace

    var body: some View {
        let unanswered = space.unansweredQuestionCount
        Group {
            if unanswered > 0 {
                Label(String(localized: "\(unanswered) questions to answer"), systemImage: "questionmark.circle.fill")
                    .foregroundStyle(Color.safeAmber)
            } else if let zone = space.bestProtectionZone {
                Label(zone.type.tier == .recommended ? String(localized: "Protection spot found") : String(localized: "Possible spot — verify it"), systemImage: zone.type.tier.symbolName)
                    .foregroundStyle(zone.type.tier.tintColor)
            } else {
                Label(String(localized: "No protection spot found"), systemImage: "shield.slash")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption.weight(.semibold))
        .lineLimit(1)
    }
}

/// The room's photo from the scan, or — for rooms without one — its floor plan.
struct RoomThumbnail: View {
    let space: ScannedSpace
    var cornerRadius: CGFloat = 18

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            Color.surfaceMuted
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                FloorPlanView(content: FloorPlanContent(space: space), showsLabels: false)
                    .padding(10)
            }
        }
        .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
        .task(id: space.thumbnailData?.count) {
            guard let data = space.thumbnailData else { return }
            let decoded = await Task.detached(priority: .userInitiated) { RoomPhoto.image(from: data, maxPixelSize: 600) }.value
            withAnimation(.smooth) { image = decoded }
        }
    }
}
