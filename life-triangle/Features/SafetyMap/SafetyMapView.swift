//
//  SafetyMapView.swift
//  life-triangle
//
//  Spec §22 Screen 7 — the AR Safety Map. Overlays only ever appear once
//  relocalization succeeds (or there is nothing to relocalize against yet).
//

import SwiftData
import SwiftUI

struct SafetyMapView: View {
    @Bindable var space: ScannedSpace
    @State private var sessionManager = ARSessionManager()
    @State private var filter: SafetyMapFilter = .all
    @State private var selection: (id: UUID, kind: SelectedZoneKind)?
    @State private var showExplainability = false

    var body: some View {
        ZStack {
            SafetyARView(
                sessionManager: sessionManager,
                savedWorldMapData: space.worldMapData,
                protectionZones: space.protectionZones.map(\.asResult),
                hazardZones: space.hazardZones.map(\.asResult),
                filter: filter,
                selection: $selection
            )
            .ignoresSafeArea()

            VStack(spacing: 12) {
                topBar
                if sessionManager.relocalizationState == .relocalizing {
                    relocalizingBanner
                }
                Spacer()
                filterBar
                if let selection {
                    selectedZoneCard(selection)
                }
            }
            .padding()
        }
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear {
            Task {
                if let data = await sessionManager.captureWorldMap() {
                    RoomPersistenceService.saveWorldMap(data, for: space)
                }
                sessionManager.stop()
            }
        }
        .sheet(isPresented: $showExplainability) {
            if let selection, let content = explainabilityContent(for: selection) {
                ExplainabilityView(content: content)
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 4) {
            Text(space.name).font(.title3.bold())
            Text(String(localized: "Preparedness View")).font(.caption).foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var relocalizingBanner: some View {
        Label(String(localized: "Room alignment needed. Move slowly around the room."), systemImage: "arkit")
            .font(.subheadline)
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var filterBar: some View {
        Picker(String(localized: "Filter"), selection: $filter) {
            Text(String(localized: "Protection")).tag(SafetyMapFilter.protection)
            Text(String(localized: "Hazards")).tag(SafetyMapFilter.hazards)
            Text(String(localized: "All")).tag(SafetyMapFilter.all)
        }
        .pickerStyle(.segmented)
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func selectedZoneCard(_ selection: (id: UUID, kind: SelectedZoneKind)) -> some View {
        if selection.kind == .protection, let zone = space.protectionZones.first(where: { $0.id == selection.id }) {
            SafetyCard {
                VStack(alignment: .leading, spacing: 8) {
                    ZoneBadge(tier: zone.type.tier)
                    Text(zone.type.displayName).font(.headline)
                    Text(zone.type.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    Button(String(localized: "Why this location?")) { showExplainability = true }
                        .buttonStyle(.bordered)
                }
            }
        } else if selection.kind == .hazard, let hazard = space.hazardZones.first(where: { $0.id == selection.id }) {
            SafetyCard {
                VStack(alignment: .leading, spacing: 8) {
                    Label(String(localized: "Avoid This Area"), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.safeRed)
                    Text(hazard.kind.displayName).font(.headline)
                    Text(hazard.kind.explanation).font(.subheadline).foregroundStyle(.secondary)
                    Button(String(localized: "Why avoid this area?")) { showExplainability = true }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private func explainabilityContent(for selection: (id: UUID, kind: SelectedZoneKind)) -> ExplainabilityView.Content? {
        switch selection.kind {
        case .protection:
            guard let zone = space.protectionZones.first(where: { $0.id == selection.id }) else { return nil }
            return .protection(zone)
        case .hazard:
            guard let hazard = space.hazardZones.first(where: { $0.id == selection.id }) else { return nil }
            return .hazard(hazard)
        }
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
