//
//  EarthquakeModeView.swift
//  life-triangle
//
//  Spec §4, §21, §24. Works instantly, fully offline, never requires the
//  camera. Never encourages crossing the room during shaking.
//

import SwiftUI

struct EarthquakeModeView: View {
    let mostRecentSpace: ScannedSpace?
    @State private var hasFinishedShaking = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                VStack(spacing: 4) {
                    Text(String(localized: "DROP"))
                    Text(String(localized: "COVER"))
                    Text(String(localized: "HOLD ON"))
                }
                .font(.system(size: 52, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)

                if let zone = nearestZone {
                    VStack(spacing: 6) {
                        Text(String(localized: "Nearby saved location"))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                        Text(zone.type.displayName)
                            .font(.headline)
                            .foregroundStyle(Color.safeEmerald)
                        Text(String(localized: "Only move to it if you can reach it immediately without crossing the room."))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                    }
                } else {
                    Text(String(localized: "Protect your head and neck where you are."))
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }

                Spacer()

                Button {
                    hasFinishedShaking = true
                } label: {
                    Text(String(localized: "Shaking Has Stopped"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.safeAmber)
                .controlSize(.large)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
        .navigationBarBackButtonHidden(false)
        .onAppear { HapticsService.shared.playCriticalPulse() }
        .sheet(isPresented: $hasFinishedShaking) {
            AfterShakingView()
        }
    }

    private var nearestZone: ProtectionZone? {
        guard let mostRecentSpace else { return nil }
        let priority: [ProtectionZoneType] = [
            .verifiedSturdyTable, .manualProtectionPoint, .probableTableNeedsVerification,
            .secondaryFurnitureAdjacentArea, .lowHazardInteriorArea,
        ]
        for type in priority {
            if let zone = mostRecentSpace.protectionZones.first(where: { $0.type == type }) {
                return zone
            }
        }
        return nil
    }
}

private struct AfterShakingView: View {
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(String(localized: "When the shaking stops, assess hazards before moving."))
                    .font(.title3.weight(.semibold))
                VStack(alignment: .leading, spacing: 10) {
                    Label(String(localized: "Check yourself and others for injuries."), systemImage: "cross.case")
                    Label(String(localized: "Watch for broken glass and fallen objects."), systemImage: "exclamationmark.triangle")
                    Label(String(localized: "Expect aftershocks."), systemImage: "waveform.path.ecg")
                    Label(String(localized: "Follow instructions from local emergency authorities."), systemImage: "antenna.radiowaves.left.and.right")
                }
                .font(.subheadline)
                Spacer()
            }
            .padding(24)
            .navigationTitle(String(localized: "After Shaking Stops"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }
}
