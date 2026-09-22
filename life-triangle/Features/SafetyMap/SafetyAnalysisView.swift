//
//  SafetyAnalysisView.swift
//  life-triangle
//
//  Spec §22 Screen 6. Calculation happens locally, immediately — no fake
//  server delay (spec §17, §37).
//

import SwiftData
import SwiftUI

struct SafetyAnalysisView: View {
    @Bindable var space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @State private var didAnalyze = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !didAnalyze {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text(String(localized: "Analyzing visible hazards…"))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
                } else {
                    if space.protectionZones.isEmpty {
                        SafetyCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Label(String(localized: "No Recommended Protection Location"), systemImage: "questionmark.shield")
                                    .font(.headline)
                                    .foregroundStyle(Color.safeAmber)
                                Text(String(localized: "No recommended protection location could be identified from this scan."))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text(String(localized: "Drop · Cover · Hold On"))
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    } else {
                        ForEach(space.protectionZones) { zone in
                            SafetyCard {
                                VStack(alignment: .leading, spacing: 8) {
                                    ZoneBadge(tier: zone.type.tier)
                                    Text(zone.type.displayName).font(.headline)
                                    Text(zone.type.subtitle).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    if !space.hazardZones.isEmpty {
                        Text(String(localized: "Hazards Identified"))
                            .font(.headline)
                            .padding(.top, 8)
                        ForEach(space.hazardZones) { hazard in
                            SafetyCard {
                                Label(hazard.kind.displayName, systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Color.safeRed)
                            }
                        }
                    }

                    NavigationLink {
                        SafetyMapView(space: space)
                    } label: {
                        Text(String(localized: "View AR Safety Map"))
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.safeEmerald)
                    .controlSize(.large)
                    .padding(.top, 8)
                }
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "Safety Analysis"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            RoomPersistenceService.recomputeSafety(for: space, context: modelContext)
            didAnalyze = true
        }
    }
}
