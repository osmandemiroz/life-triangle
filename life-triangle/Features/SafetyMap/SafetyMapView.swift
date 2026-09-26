//
//  SafetyMapView.swift
//  life-triangle
//
//  Spec §22 Screen 7 — the AR Safety Map, presented full screen. Overlays
//  only ever appear once the session has aligned with the room's saved scan;
//  until then the user sees what's happening and what to do (spec §28).
//

import SwiftData
import SwiftUI

struct SafetyMapView: View {
    @Bindable var space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var sessionManager = ARSessionManager()
    @State private var filter: SafetyMapFilter = .all
    @State private var selection: ZoneSelection?
    @State private var explanation: ZoneSelection?
    @State private var showsAlignmentTip = false
    @State private var isClosing = false

    var body: some View {
        let zones = space.sortedProtectionZones

        ZStack {
            Color.black.ignoresSafeArea()

            SafetyARView(
                sessionManager: sessionManager,
                savedWorldMapData: space.worldMapData,
                protectionZones: zones.map(\.asResult),
                hazardZones: space.sortedHazardZones.map(\.asResult),
                filter: filter,
                selection: $selection
            )
            .ignoresSafeArea()

            VStack(spacing: 12) {
                topBar
                statusBanner
                Spacer()
                if let selection {
                    selectedZoneCard(selection, zones: zones)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                filterBar
            }
            .padding()
            .animation(.snappy, value: selection)
        }
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .task(id: sessionManager.relocalizationState) {
            showsAlignmentTip = false
            guard sessionManager.relocalizationState == .relocalizing else { return }
            try? await Task.sleep(for: .seconds(15))
            showsAlignmentTip = true
        }
        .sheet(item: $explanation) { selection in
            if let content = explanationContent(for: selection, zones: zones) {
                ExplainabilityView(content: content)
            }
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: .circle)
            }
            .accessibilityLabel(String(localized: "Close"))
            .disabled(isClosing)

            VStack(alignment: .leading, spacing: 2) {
                Text(space.name).font(.headline)
                Text(String(localized: "Preparedness View")).font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 16, style: .continuous))
        }
        .foregroundStyle(.white)
    }

    @ViewBuilder
    private var statusBanner: some View {
        switch sessionManager.relocalizationState {
        case .relocalizing, .notStarted:
            VStack(alignment: .leading, spacing: 6) {
                Label(String(localized: "Lining up with your room…"), systemImage: "arkit")
                    .font(.subheadline.weight(.semibold))
                Text(String(localized: "Stand where you scanned and slowly look around the walls. The spots appear once the room is recognized."))
                    .font(.footnote)
                if showsAlignmentTip {
                    Text(String(localized: "Still searching? Turn on the lights and point at large furniture you scanned."))
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.safeAmber)
                }
            }
            .banner()
        case .failed:
            Label(String(localized: "AR stopped working. Close this view and try again."), systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .banner()
        case .noSavedMap:
            Label(String(localized: "This room can't be shown in AR. Scan it again to enable the AR view."), systemImage: "arkit")
                .font(.subheadline.weight(.semibold))
                .banner()
        case .succeeded:
            if space.protectionZones.isEmpty && filter != .hazards {
                Label(String(localized: "No protection spot in this room. Drop, Cover, and Hold On where you are."), systemImage: "shield.slash")
                    .font(.subheadline.weight(.semibold))
                    .banner()
            } else if selection == nil {
                Label(String(localized: "Tap a highlighted area to learn more."), systemImage: "hand.tap")
                    .font(.footnote.weight(.medium))
                    .banner()
            }
        }
    }

    private var filterBar: some View {
        Picker(String(localized: "Filter"), selection: $filter) {
            ForEach(SafetyMapFilter.allCases, id: \.self) { filter in
                Text(filter.title).tag(filter)
            }
        }
        .pickerStyle(.segmented)
        .padding(10)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func selectedZoneCard(_ selection: ZoneSelection, zones: [ProtectionZone]) -> some View {
        Group {
            if selection.kind == .protection, let index = zones.firstIndex(where: { $0.id == selection.id }) {
                let zone = zones[index]
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        ZoneNumberBadge(number: index + 1, tint: zone.type.tier.tintColor)
                        Text(zone.type.shortInstruction).font(.headline)
                    }
                    ZoneBadge(tier: zone.type.tier)
                    Button(String(localized: "Why this location?")) { explanation = selection }
                        .buttonStyle(.bordered)
                }
            } else if selection.kind == .hazard, let hazard = space.hazardZones.first(where: { $0.id == selection.id }) {
                VStack(alignment: .leading, spacing: 8) {
                    Label(String(localized: "Avoid This Area"), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.safeRed)
                    Text(hazard.kind.displayName).font(.headline)
                    Text(hazard.kind.explanation).font(.subheadline).foregroundStyle(.secondary)
                    Button(String(localized: "Why avoid this area?")) { explanation = selection }
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 20, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Button(String(localized: "Dismiss"), systemImage: "xmark.circle.fill") { self.selection = nil }
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)
                .padding(10)
        }
    }

    // MARK: Actions

    /// Saves a refreshed world map only if this session actually aligned with the room — a map from
    /// an unaligned session would misplace every overlay next time (spec §28).
    private func close() {
        isClosing = true
        Task {
            if let data = await sessionManager.captureAlignedWorldMap() {
                RoomPersistenceService.saveWorldMap(data, for: space, context: modelContext)
            }
            sessionManager.stop()
            dismiss()
        }
    }

    private func explanationContent(for selection: ZoneSelection, zones: [ProtectionZone]) -> ExplainabilityView.Content? {
        switch selection.kind {
        case .protection:
            guard let index = zones.firstIndex(where: { $0.id == selection.id }) else { return nil }
            return .protection(zones[index], number: index + 1)
        case .hazard:
            guard let hazard = space.hazardZones.first(where: { $0.id == selection.id }) else { return nil }
            return .hazard(hazard)
        }
    }
}

private extension View {
    func banner() -> some View {
        self
            .foregroundStyle(.white)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 14, style: .continuous))
    }
}

private extension ProtectionZone {
    var asResult: ProtectionZoneResult {
        ProtectionZoneResult(id: id, type: type, footprint: footprint, relatedObjectID: relatedObjectID, reasons: reasons, warnings: warnings)
    }
}

private extension HazardZone {
    var asResult: HazardZoneResult {
        HazardZoneResult(id: id, kind: kind, footprint: footprint, relatedObjectID: relatedObjectID)
    }
}
