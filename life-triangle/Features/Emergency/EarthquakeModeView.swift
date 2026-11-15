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
            // A faint red glow from the top: urgent, without reducing contrast where the text is.
            RadialGradient(colors: [Color(red: 0.55, green: 0.06, blue: 0.06).opacity(0.55), .clear], center: .top, startRadius: 10, endRadius: 520)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            ScrollView {
                VStack(spacing: 22) {
                    topBar

                    stepTiles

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
                    Label(String(localized: "Shaking Has Stopped"), systemImage: "checkmark.circle.fill")
                        .font(.title3.bold())
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 62)
                        .background(Color(red: 0.98, green: 0.72, blue: 0.22), in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.card)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
                .padding(.top, 8)
                .background(Color.black)
            }
        }
        .environment(\.colorScheme, .dark)
        .onAppear {
            // It may be a real earthquake: no rating prompts for a few days.
            ReviewPrompt.noteEarthquakeModeOpened()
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
                    .frame(width: 46, height: 46)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassSurface(interactive: true, in: .circle)
            .accessibilityIdentifier("earthquake.close")
            Spacer()
            Label(String(localized: "Earthquake Mode"), systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.safeRed)
                .padding(.horizontal, 14)
                .frame(height: 46)
                .glassSurface(in: .capsule)
            Spacer()
            if TorchService.isAvailable {
                Button {
                    isTorchOn.toggle()
                    TorchService.setOn(isTorchOn)
                } label: {
                    Image(systemName: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.headline)
                        .foregroundStyle(isTorchOn ? .black : .white)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 46, height: 46)
                        .background(isTorchOn ? Color.safeAmber : .clear, in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassSurface(interactive: true, in: .circle)
                .accessibilityLabel(String(localized: "Flashlight"))
                .accessibilityValue(isTorchOn ? String(localized: "On") : String(localized: "Off"))
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .foregroundStyle(.white)
        .padding(.top, 8)
    }

    /// The protective action as picture panels with big captions, like the official Drop, Cover, and
    /// Hold On graphics — readable at a glance, and changing with the situation.
    private var stepTiles: some View {
        let isSingle = situation.steps.count == 1
        return HStack(spacing: 8) {
            ForEach(situation.steps) { step in
                ProtectiveActionTile(
                    action: step.action,
                    caption: step.caption,
                    background: .white.opacity(0.09),
                    captionFont: .system(size: isSingle ? 34 : 26, weight: .heavy, design: .rounded),
                    pictogramHeight: isSingle ? 190 : nil
                )
                .foregroundStyle(.white)
                .transition(.blurReplace)
            }
        }
        // Equal-height tiles even when one caption scales down.
        .fixedSize(horizontal: false, vertical: true)
        .animation(.easeInOut(duration: 0.2), value: situation)
    }

    private var situationPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(String(localized: "Where are you?"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                ForEach(Situation.allCases) { option in
                    Button {
                        withAnimation(.lively) { situation = option }
                    } label: {
                        Label(option.title, systemImage: option.symbol)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(situation == option ? .black : .white)
                            .background(situation == option ? Color.white : Color.white.opacity(0.12), in: .capsule)
                    }
                    .buttonStyle(.card)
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
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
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

    /// Picture panels for this situation, in order: Drop, Cover, Hold On indoors, and Lock, Cover,
    /// Hold On in a wheelchair, as in the Earthquake Country Alliance graphics.
    var steps: [EmergencyStep] {
        switch self {
        case .indoors:
            return [
                EmergencyStep(action: .drop, caption: String(localized: "DROP")),
                EmergencyStep(action: .cover, caption: String(localized: "COVER")),
                EmergencyStep(action: .holdOn, caption: String(localized: "HOLD ON")),
            ]
        case .bed:
            return [EmergencyStep(action: .stayInBed, caption: String(localized: "STAY IN BED"))]
        case .wheelchair:
            return [
                EmergencyStep(action: .lockWheels, caption: String(localized: "LOCK")),
                EmergencyStep(action: .coverInWheelchair, caption: String(localized: "COVER")),
                EmergencyStep(action: .holdOnInWheelchair, caption: String(localized: "HOLD ON")),
            ]
        case .outdoors:
            return [EmergencyStep(action: .moveToOpenArea, caption: String(localized: "MOVE AWAY, THEN DROP"))]
        case .driving:
            return [EmergencyStep(action: .pullOverAndStop, caption: String(localized: "PULL OVER & STOP"))]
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

private struct EmergencyStep: Identifiable {
    let action: ProtectiveAction
    let caption: String

    var id: ProtectiveAction { action }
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
            .screenTitle(String(localized: "After Shaking Stops"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }
}
