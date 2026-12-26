//
//  SafetyAnalysisView.swift
//  life-triangle
//
//  Spec §22 Screen 6 — a room's safety analysis: where to Drop, Cover, and
//  Hold On, what to stay away from, and why. Calculation happens locally and
//  immediately — no fake server delay (spec §17, §37). The 2D floor plan
//  works anywhere; the AR view is an optional extra when standing in the room.
//

import StoreKit
import SwiftData
import SwiftUI

struct SafetyAnalysisView: View {
    @Bindable var space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @Environment(AppState.self) private var appState

    @State private var filter: SafetyMapFilter = .all
    @State private var selection: ZoneSelection?
    @State private var markerSheet: MarkerSheet?
    @State private var isRenaming = false
    @State private var isConfirmingDelete = false
    @State private var showsAR = false
    @State private var didRefresh = false
    @State private var quakeLab: QuakeLabEntry?
    @State private var quakeLabRequest: QuakeLabRequest<QuakeLabEntry>?
    @State private var paywall: ProPaywallEntry?
    /// What was known about this room when the simulator opened, to tell a new test from saved results.
    @State private var testDateBeforeLab: Date?
    @State private var opensPlanAfterLab = false
    @Environment(ProStore.self) private var proStore
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        let zones = space.sortedProtectionZones
        let hazards = space.sortedHazardZones
        let isInFlow = router.isInScanFlow(space)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if isInFlow {
                    FlowStepHeader(step: .results)
                } else if space.thumbnailData != nil {
                    RoomHeroHeader(space: space)
                        .reveal(0)
                }

                VerdictCard(space: space, bestZone: zones.first)
                    .reveal(1)

                QuakeTestCard(
                    space: space,
                    needsPro: needsProForQuakeTest,
                    onSimulate: { requestQuakeLab(.configure) },
                    onSeeResults: { requestQuakeLab(.results) },
                    onOpenPlan: { router.push(.fixItPlan) }
                )
                .reveal(2)

                // Watching one room shake raises the question about the others.
                if space.quakeSummaryData != nil && !proStore.isPro {
                    Button { paywall = .general } label: { ProOfferCard() }
                        .buttonStyle(.card)
                        .accessibilityIdentifier("results.pro")
                }

                mapCard
                    .reveal(3)

                if !zones.isEmpty {
                    SectionTitle(title: String(localized: "Where to take cover"))
                    ForEach(Array(zones.enumerated()), id: \.element.id) { index, zone in
                        Button { selection = ZoneSelection(id: zone.id, kind: .protection) } label: {
                            ProtectionZoneRow(number: index + 1, zone: zone)
                        }
                        .buttonStyle(.card)
                    }
                }

                if !hazards.isEmpty {
                    SectionTitle(title: String(localized: "Stay away from"))
                    ForEach(hazards) { hazard in
                        Button { selection = ZoneSelection(id: hazard.id, kind: .hazard) } label: {
                            HazardRow(hazard: hazard)
                        }
                        .buttonStyle(.card)
                    }
                }

                markersSection
                improveSection
                arSection

                DisclaimerCard()

                if isInFlow {
                    Button {
                        if zones.first?.type.tier == .recommended {
                            ReviewPrompt.record(.protectionSpotFound, using: requestReview)
                        }
                        router.popToRoot()
                    } label: {
                        Text(String(localized: "Done"))
                    }
                    .buttonStyle(.pill(.primary))
                    .accessibilityIdentifier("results.done")
                }
            }
            .screenContent()
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(space.name, subtitle: String(localized: "Safety map"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu(String(localized: "More"), systemImage: "ellipsis") {
                    Button(String(localized: "Rename Room"), systemImage: "pencil") { isRenaming = true }
                    Button(String(localized: "Review Scanned Objects"), systemImage: "list.bullet") { router.push(.review(space)) }
                    if space.isDrawnByHand {
                        Button(String(localized: "Draw Again"), systemImage: "pencil.and.ruler") { router.push(.drawRoom) }
                    } else {
                        Button(String(localized: "Scan Again"), systemImage: "arrow.clockwise") { router.push(.scanSetup) }
                    }
                    Divider()
                    Button(String(localized: "Delete Room"), systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                }
            }
        }
        .task {
            ReviewPrompt.countOnce(.roomAnalyzed, for: space.id)
            // Rooms saved by an earlier version are re-analyzed with the current rules once per visit.
            guard !didRefresh else { return }
            didRefresh = true
            RoomPersistenceService.recomputeSafety(for: space, context: modelContext, touchesUpdatedAt: false)
        }
        .sheet(item: $selection) { selection in
            if let content = explanation(for: selection) {
                ExplainabilityView(content: content)
            }
        }
        .sheet(item: $markerSheet) { sheet in
            switch sheet {
            case .hazard: AddManualHazardView(space: space, mode: .hazard)
            case .safeSpot: AddManualHazardView(space: space, mode: .protectionPoint)
            }
        }
        .sheet(isPresented: $isRenaming) {
            RenameRoomSheet(space: space)
        }
        .fullScreenCover(isPresented: $showsAR) {
            SafetyMapView(space: space)
        }
        .sheet(item: $paywall) { ProPaywallView(entry: $0) }
        .quakeLabAccess($quakeLabRequest) { entry in
            testDateBeforeLab = space.quakeSummary?.runAt
            opensPlanAfterLab = false
            quakeLab = entry
        }
        .fullScreenCover(item: $quakeLab, onDismiss: offerProAfterTest) { entry in
            QuakeLabView(source: .room(space), startsWithResults: entry == .results, onOpenPlan: {
                opensPlanAfterLab = true
                router.push(.fixItPlan)
            })
        }
        .confirmationDialog(String(localized: "Delete this room?"), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(String(localized: "Delete Room"), role: .destructive) {
                // Leave this screen first: it reads the room while animating out, and a deleted
                // SwiftData model must not be read.
                router.popToRoot()
                let space = space
                Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    RoomPersistenceService.deleteScannedSpace(space, context: modelContext)
                }
            }
        } message: {
            Text(String(localized: "“\(space.name)” and its safety map will be removed from this iPhone."))
        }
    }

    // MARK: Map

    private var mapCard: some View {
        SafetyCard {
            VStack(alignment: .leading, spacing: 12) {
                ChipPicker(options: SafetyMapFilter.allCases, selection: $filter, style: .segmented) { $0.title }
                    .accessibilityLabel(String(localized: "Show"))

                FloorPlanView(content: FloorPlanContent(space: space), filter: filter, selection: $selection)
                    .frame(height: 320)
                    .background(Color.surfaceMuted, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                    .animation(.lively, value: filter)

                FloorPlanLegend()
                Text(String(localized: "Tap a colored area for details."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Manual markers

    @ViewBuilder
    private var markersSection: some View {
        if !space.manualHazards.isEmpty || !space.manualProtectionPoints.isEmpty {
            SectionTitle(title: String(localized: "Your markers"))
            SafetyCard {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(space.manualProtectionPoints.sorted { $0.createdAt < $1.createdAt }) { point in
                        markerRow(
                            title: String(localized: "Safe spot you marked"),
                            detail: point.note, symbol: "mappin.and.ellipse", tint: .safeEmerald
                        ) {
                            RoomPersistenceService.removeManualProtectionPoint(point, from: space, context: modelContext)
                        }
                    }
                    ForEach(space.manualHazards.sorted { $0.createdAt < $1.createdAt }) { hazard in
                        markerRow(
                            title: hazard.kind.displayName,
                            detail: hazard.note, symbol: hazard.kind.symbolName, tint: .safeRed
                        ) {
                            RoomPersistenceService.removeManualHazard(hazard, from: space, context: modelContext)
                        }
                    }
                }
            }
        }
    }

    private func markerRow(title: String, detail: String, symbol: String, tint: Color, onRemove: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(String(localized: "Remove"), systemImage: "trash", role: .destructive, action: onRemove)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
        }
    }

    // MARK: Improve

    @ViewBuilder
    private var improveSection: some View {
        SectionTitle(title: String(localized: "Improve this map"))
        let unanswered = space.unansweredQuestionCount
        VStack(spacing: 12) {
            Button { router.showVerify(for: space) } label: {
                DashboardCard(
                    title: unanswered > 0 ? String(localized: "Answer \(unanswered) questions") : String(localized: "Review your answers"),
                    subtitle: String(localized: "Confirm tables, anchored furniture, and interior walls"),
                    symbol: "checklist", tint: unanswered > 0 ? .safeAmber : .safeEmerald
                )
            }
            .buttonStyle(.card)

            // On the floor plan when this room has no AR map.
            do {
                Button { markerSheet = .safeSpot } label: {
                    DashboardCard(
                        title: String(localized: "Mark a Safe Spot Yourself"),
                        subtitle: String(localized: "A place you know is clear of hazards"),
                        symbol: "mappin.and.ellipse", tint: .safeEmerald
                    )
                }
                .buttonStyle(.card)
                Button { markerSheet = .hazard } label: {
                    DashboardCard(
                        title: String(localized: "Add a Missing Hazard"),
                        subtitle: String(localized: "Mirrors, glass furniture, hanging lamps, heavy frames"),
                        symbol: "exclamationmark.triangle.fill", tint: .safeRed
                    )
                }
                .buttonStyle(.card)
            }

            Button { router.push(.checklist) } label: {
                DashboardCard(
                    title: String(localized: "Make the room safer"),
                    subtitle: String(localized: "Anchoring furniture removes hazards from this map"),
                    symbol: "wrench.and.screwdriver.fill", tint: .indigo
                )
            }
            .buttonStyle(.card)
        }
    }

    // MARK: AR

    @ViewBuilder
    private var arSection: some View {
        // A drawn room has no AR map to line up with, and that's expected.
        if CompatibilityChecker.isWorldTrackingSupported && !space.isDrawnByHand {
            if space.hasARAlignment {
                Button { showsAR = true } label: {
                    Label(String(localized: "See It in Your Room (AR)"), systemImage: "arkit")
                }
                .buttonStyle(.pill(.secondary))
                Text(String(localized: "Stand in this room and look around — the spots appear on your real floor."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                TipCallout(text: String(localized: "The AR view isn't available for this room because it was scanned with an earlier version of the app. Scan it again to see the spots on your real floor."), systemImage: "arkit")
            }
        }
    }

    // MARK: Helpers

    private func explanation(for selection: ZoneSelection) -> ExplainabilityView.Content? {
        switch selection.kind {
        case .protection:
            let zones = space.sortedProtectionZones
            guard let index = zones.firstIndex(where: { $0.id == selection.id }) else { return nil }
            return .protection(zones[index], number: index + 1)
        case .hazard:
            guard let hazard = space.hazardZones.first(where: { $0.id == selection.id }) else { return nil }
            return .hazard(hazard)
        }
    }

    private enum MarkerSheet: String, Identifiable {
        case hazard, safeSpot
        var id: String { rawValue }
    }

    private enum QuakeLabEntry: String, Identifiable {
        case configure, results
        var id: String { rawValue }
    }

    private func requestQuakeLab(_ entry: QuakeLabEntry) {
        quakeLabRequest = QuakeLabRequest(roomID: space.id, roomName: space.name, payload: entry)
    }

    /// Someone who just tested this room and closed the results, rather than going on to its fix-it
    /// plan, is shown once what SafeZone Pro does for the rest of the home.
    private func offerProAfterTest() {
        guard !opensPlanAfterLab, !appState.isEarthquakeModePresented,
              let runAt = space.quakeSummary?.runAt, runAt != testDateBeforeLab,
              ProOffer.claim(.roomTested, store: proStore) else { return }
        paywall = .testedRoom
    }

    /// True when this room's earthquake test would show SafeZone Pro rather than open, so the card
    /// can say so before it's tapped.
    private var needsProForQuakeTest: Bool {
        ProAccessPolicy.access(
            roomID: space.id,
            isPro: proStore.isPro,
            freeRoomID: ProRoomSlots.freeRoomID,
            earnedRoomID: ProRoomSlots.earnedRoomID,
            drillCount: UserDefaults.standard.integer(forKey: StorageKey.drillCount),
            doneFixCount: RoomPersistenceService.doneFixCount(context: modelContext)
        ) == .needsPro
    }
}

// MARK: - Verdict

/// The one-glance answer to "where do I go?", written for someone who will only read one card.
private struct VerdictCard: View {
    let space: ScannedSpace
    let bestZone: ProtectionZone?
    @Environment(AppRouter.self) private var router

    var body: some View {
        let unanswered = space.unansweredQuestionCount
        let tint: Color = bestZone?.type.tier == .recommended ? .safeEmerald : .safeAmber

        VStack(alignment: .leading, spacing: 14) {
            if let bestZone, bestZone.type.tier == .recommended {
                status(String(localized: "You have a protection spot"), symbol: "checkmark.shield.fill", tint: .safeEmerald)
                headline(number: 1, zone: bestZone)
                guidance(for: bestZone.type)
            } else if let bestZone, unanswered > 0 {
                status(String(localized: "Almost there"), symbol: "exclamationmark.shield.fill", tint: .safeAmber)
                headline(number: 1, zone: bestZone)
                Text(String(localized: "Answer the remaining questions to confirm whether this spot is sturdy enough."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                answerButton(unanswered)
            } else if let bestZone {
                status(String(localized: "Best available spot"), symbol: "exclamationmark.shield.fill", tint: .safeAmber)
                headline(number: 1, zone: bestZone)
                guidance(for: bestZone.type)
            } else {
                status(String(localized: "No protection spot found"), symbol: "shield.slash", tint: .safeAmber)
                Text(String(localized: "No recommended protection location could be identified from this scan."))
                    .font(.headline)
                PictogramRow(action: .coverByInteriorWall, detail: String(localized: "In this room, Drop, Cover, and Hold On wherever you are: get down, protect your head and neck with your arms, and stay away from windows and tall furniture."))
                if unanswered > 0 {
                    answerButton(unanswered)
                } else {
                    TipCallout(text: String(localized: "Tip: confirming an interior wall on the Verify screen can reveal a lower-hazard area."), systemImage: "lightbulb.fill")
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .top) {
                Color.cardBackground
                LinearGradient(colors: [tint.opacity(0.16), tint.opacity(0)], startPoint: .top, endPoint: .center)
            }
        }
        .clipShape(.rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).strokeBorder(Color.hairline, lineWidth: 0.5))
        .accessibilityElement(children: .contain)
    }

    private func status(_ text: String, symbol: String, tint: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(tint.opacity(0.14), in: .capsule)
            .accessibilityAddTraits(.isHeader)
    }

    /// What to do at the spot, beside a picture of the posture when it has one.
    @ViewBuilder
    private func guidance(for type: ProtectionZoneType) -> some View {
        if let action = type.protectiveAction {
            PictogramRow(action: action, detail: type.guidance)
        } else {
            Text(type.guidance)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func headline(number: Int, zone: ProtectionZone) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZoneNumberBadge(number: number, tint: zone.type.tier.tintColor, size: 34)
            Text(zone.type.shortInstruction)
                .font(.title2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func answerButton(_ count: Int) -> some View {
        Button {
            router.showVerify(for: space)
        } label: {
            Text(String(localized: "Answer \(count) questions"))
        }
        .buttonStyle(.pill(.primary))
    }
}

/// The room's photo from its scan, with its name and coverage.
private struct RoomHeroHeader: View {
    let space: ScannedSpace

    var body: some View {
        RoomThumbnail(space: space, cornerRadius: Metrics.cardRadius)
            .frame(height: 210)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 6) {
                    TagChip(text: space.sourceLabel, tint: .white)
                    Text(space.name)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [.black.opacity(0), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Metrics.cardRadius, bottomTrailingRadius: Metrics.cardRadius, style: .continuous))
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Rows

private struct ProtectionZoneRow: View {
    let number: Int
    let zone: ProtectionZone

    var body: some View {
        HStack(spacing: 12) {
            ZoneNumberBadge(number: number, tint: zone.type.tier.tintColor, size: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(zone.type.shortInstruction)
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Image(systemName: zone.type.tier.symbolName)
                    Text(zone.type.displayName)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(zone.type.tier.tintColor)
                if !zone.warnings.isEmpty {
                    Label(String(localized: "\(zone.warnings.count) things to keep in mind"), systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "info.circle")
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .cardSurface(radius: 22, padding: 14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "Spot \(number): \(zone.type.shortInstruction), \(zone.type.displayName)"))
        .accessibilityHint(String(localized: "Shows why this spot was chosen"))
    }
}

private struct HazardRow: View {
    let hazard: HazardZone

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: hazard.kind.symbolName)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.safeRed, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(hazard.kind.displayName)
                    .font(.subheadline.weight(.semibold))
                Text(hazard.kind.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "info.circle")
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .cardSurface(radius: 22, padding: 14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityHint(String(localized: "Shows how to make this safer"))
    }
}
