//
//  EarthquakeModeView.swift
//  life-triangle
//
//  Spec §4, §21, §24. Works instantly, fully offline, never requires the
//  camera or a scan. Never encourages crossing the room during shaking.
//  Readable at a glance: huge Drop · Cover · Hold On first, everything else
//  secondary.
//

import SwiftData
import SwiftUI
import UIKit

struct EarthquakeModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    @State private var situation: Situation = .indoors
    @State private var isTorchOn = false
    @State private var showsAfterShaking = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    topBar

                    VStack(spacing: 0) {
                        Text(String(localized: "DROP"))
                        Text(String(localized: "COVER"))
                        Text(String(localized: "HOLD ON"))
                    }
                    .font(.system(size: 56, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)

                    Text(situation.instruction)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 8)
                        .contentTransition(.opacity)
                        .animation(.easeInOut, value: situation)

                    situationPicker

                    if situation == .indoors, !savedSpots.isEmpty {
                        savedSpotsCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom) {
                Button {
                    showsAfterShaking = true
                } label: {
                    Text(String(localized: "Shaking Has Stopped"))
                        .font(.title3.bold())
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.98, green: 0.72, blue: 0.22))
                .controlSize(.large)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .background(Color.black)
            }
        }
        .environment(\.colorScheme, .dark)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            HapticsService.shared.playCriticalPulse()
            AccessibilityNotification.Announcement(String(localized: "Drop, Cover, and Hold On. Protect your head and neck.")).post()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            if isTorchOn { TorchService.setOn(false) }
        }
        .sheet(isPresented: $showsAfterShaking) {
            AfterShakingView()
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Label(String(localized: "Close"), systemImage: "xmark")
                    .font(.headline)
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.15), in: .circle)
            }
            .accessibilityIdentifier("earthquake.close")
            Spacer()
            Label(String(localized: "Earthquake Mode"), systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.safeRed)
            Spacer()
            if TorchService.isAvailable {
                Button {
                    isTorchOn.toggle()
                    TorchService.setOn(isTorchOn)
                } label: {
                    Image(systemName: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(isTorchOn ? Color.safeAmber : .white.opacity(0.15), in: .circle)
                }
                .accessibilityLabel(String(localized: "Flashlight"))
                .accessibilityValue(isTorchOn ? String(localized: "On") : String(localized: "Off"))
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .foregroundStyle(.white)
        .padding(.top, 8)
    }

    private var situationPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "Where are you?"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                ForEach(Situation.allCases) { option in
                    Button {
                        situation = option
                    } label: {
                        Label(option.title, systemImage: option.symbol)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(situation == option ? .black : .white)
                            .background(situation == option ? Color.white : Color.white.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(situation == option ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Saved spots

    private struct SavedSpot: Identifiable {
        let id: UUID
        let roomName: String
        let zoneType: ProtectionZoneType
    }

    /// The best protection zone per room, most recently updated rooms first. Labeled by room, since
    /// the app doesn't know which room the user is in right now.
    private var savedSpots: [SavedSpot] {
        spaces.prefix(3).compactMap { space in
            guard let zone = space.bestProtectionZone else { return nil }
            return SavedSpot(id: space.id, roomName: space.name, zoneType: zone.type)
        }
    }

    private var savedSpotsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(String(localized: "Your saved spots"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
            ForEach(savedSpots) { spot in
                HStack(spacing: 12) {
                    Image(systemName: spot.zoneType.tier.symbolName)
                        .foregroundStyle(spot.zoneType.tier.tintColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(spot.roomName)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                        Text(spot.zoneType.shortInstruction)
                            .font(.headline)
                            .foregroundStyle(.white)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text(String(localized: "Only move to it if you can reach it immediately without crossing the room."))
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.safeAmber)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Situations

private enum Situation: String, CaseIterable, Identifiable {
    case indoors, bed, wheelchair, outdoors, driving

    var id: String { rawValue }

    var title: String {
        switch self {
        case .indoors: return String(localized: "Indoors")
        case .bed: return String(localized: "In bed")
        case .wheelchair: return String(localized: "Wheelchair")
        case .outdoors: return String(localized: "Outdoors")
        case .driving: return String(localized: "Driving")
        }
    }

    var symbol: String {
        switch self {
        case .indoors: return "house.fill"
        case .bed: return "bed.double.fill"
        case .wheelchair: return "figure.roll"
        case .outdoors: return "tree.fill"
        case .driving: return "car.fill"
        }
    }

    var instruction: String {
        switch self {
        case .indoors:
            return String(localized: "Protect your head and neck where you are. Stay away from windows. Don't run outside.")
        case .bed:
            return String(localized: "Stay in bed. Turn face down and cover your head and neck with a pillow.")
        case .wheelchair:
            return String(localized: "Lock your wheels. Bend forward and cover your head and neck with your arms.")
        case .outdoors:
            return String(localized: "Move away from buildings, trees, and power lines if you can, then drop and cover your head.")
        case .driving:
            return String(localized: "Pull over away from bridges and power lines. Set the parking brake and stay inside.")
        }
    }
}

// MARK: - After shaking

private struct AfterShakingView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(String(localized: "When the shaking stops, assess hazards before moving."))
                        .font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 14) {
                        IconBulletRow(systemImage: "cross.case.fill", title: String(localized: "Check yourself and others for injuries."), tint: .safeRed)
                        IconBulletRow(systemImage: "waveform.path.ecg", title: String(localized: "Expect aftershocks."), detail: String(localized: "Drop, Cover, and Hold On again each time the ground shakes."), tint: .safeAmber)
                        IconBulletRow(systemImage: "shoe.fill", title: String(localized: "Watch for broken glass and fallen objects."), detail: String(localized: "Put on sturdy shoes before walking around."), tint: .safeAmber)
                        IconBulletRow(systemImage: "building.2.crop.circle", title: String(localized: "If the building is damaged, get out carefully."), detail: String(localized: "Use stairs, never elevators, and move to an open area away from buildings."), tint: .safeAmber)
                        IconBulletRow(systemImage: "flame", title: String(localized: "If you smell gas, leave right away."), detail: String(localized: "Don't use light switches, matches, or lighters."), tint: .safeRed)
                        IconBulletRow(systemImage: "speaker.wave.2.fill", title: String(localized: "If you're trapped, stay still and signal."), detail: String(localized: "Cover your mouth from dust, tap on a pipe or wall, or use a whistle. Shout only as a last resort."), tint: .safeBlue)
                        IconBulletRow(systemImage: "message.fill", title: String(localized: "Text instead of calling when you can."), detail: String(localized: "It keeps phone lines free for emergencies."), tint: .safeBlue)
                        IconBulletRow(systemImage: "antenna.radiowaves.left.and.right", title: String(localized: "Follow instructions from local emergency authorities."), tint: .safeBlue)
                    }
                }
                .padding(20)
            }
            .navigationTitle(String(localized: "After Shaking Stops"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}
