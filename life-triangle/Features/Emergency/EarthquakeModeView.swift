//
//  EarthquakeModeView.swift
//  life-triangle
//
//  Spec §4, §21, §24. Works instantly, fully offline, never requires the
//  camera or a scan. Never encourages crossing the room during shaking.
//  Readable at a glance: huge Drop · Cover · Hold On first, everything else
//  secondary. Once the shaking stops, the After tab takes over: check in
//  with family, call for help, the safety steps in order, and signals for
//  being found.
//

import SwiftData
import SwiftUI
import UIKit

struct EarthquakeModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var appState
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    @State private var situation: Situation = .indoors
    @State private var phase: EarthquakeModePhase = .during
    @State private var signals = EmergencySignals()
    @State private var openedAt = Date.now
    /// When Earthquake Mode was last noted before this time, in case this turns out to be a quick look.
    @State private var previousOpening: Date?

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

                    phasePicker

                    switch phase {
                    case .during:
                        duringContent
                    case .after:
                        AfterShakingPanel(signals: signals)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
                .frame(maxWidth: Metrics.maxContentWidth)
                .frame(maxWidth: .infinity)
            }
            // A fresh scroll position for each phase, so the new one starts at its top.
            .id(phase)
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom) {
                phaseButton
            }
        }
        .environment(\.colorScheme, .dark)
        .onAppear {
            // It may be a real earthquake: no rating prompts or offers for a few days.
            openedAt = .now
            previousOpening = ReviewPrompt.noteEarthquakeModeOpened(now: openedAt)
            UIApplication.shared.isIdleTimerDisabled = true
            // The check-in widget opens straight on the After tab, without the shaking alarm.
            if let requested = appState.takeRequestedPhase() {
                phase = requested
            }
            announce(phase)
        }
        // Asked for again while already open: from the widget, Siri, or the quick action.
        .onChange(of: appState.requestedPhase) { _, requested in
            guard requested != nil, let requested = appState.takeRequestedPhase() else { return }
            show(requested)
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            signals.stopAll()
        }
    }

    // MARK: Phases

    private var duringContent: some View {
        VStack(spacing: 22) {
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

            if situation.showsSavedSpots, !savedSpots.isEmpty {
                savedSpotsCard
            }
        }
    }

    private var phasePicker: some View {
        HStack(spacing: 6) {
            ForEach(EarthquakeModePhase.allCases) { option in
                Button {
                    show(option)
                } label: {
                    Text(option.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(phase == option ? .black : .white)
                        .background(phase == option ? Color.white : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(phase == option ? .isSelected : [])
                .accessibilityIdentifier("earthquake.phase.\(option.rawValue)")
            }
        }
        .padding(4)
        .background(.white.opacity(0.1), in: .capsule)
    }

    /// "Shaking Has Stopped" moves on to what to do next; afterwards, it brings Drop, Cover, and
    /// Hold On back for an aftershock.
    private var phaseButton: some View {
        let isDuring = phase == .during
        return Button {
            show(isDuring ? .after : .during)
        } label: {
            Label(isDuring ? String(localized: "Shaking Has Stopped") : String(localized: "Shaking Again"),
                  systemImage: isDuring ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title3.bold())
                .foregroundStyle(isDuring ? .black : .white)
                .frame(maxWidth: .infinity, minHeight: 62)
                .background(isDuring ? Color(red: 0.98, green: 0.72, blue: 0.22) : Color.actionRed, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.card)
        .accessibilityIdentifier(isDuring ? "earthquake.shakingStopped" : "earthquake.shakingAgain")
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .padding(.top, 8)
        .frame(maxWidth: Metrics.maxContentWidth)
        .frame(maxWidth: .infinity)
        .background(Color.black)
    }

    private func close() {
        if phase == .during, Date.now.timeIntervalSince(openedAt) < ReviewPromptPolicy.quickLookDuration {
            ReviewPrompt.forgetEarthquakeMode(restoring: previousOpening)
        }
        dismiss()
    }

    private func show(_ newPhase: EarthquakeModePhase) {
        guard newPhase != phase else { return }
        withAnimation(.lively) { phase = newPhase }
        announce(newPhase)
    }

    /// The alarm and VoiceOver cue for a phase as it comes on screen.
    private func announce(_ phase: EarthquakeModePhase) {
        switch phase {
        case .during:
            HapticsService.shared.playCriticalPulse()
            AccessibilityNotification.Announcement(String(localized: "Drop, Cover, and Hold On. Protect your head and neck.")).post()
        case .after:
            AccessibilityNotification.Announcement(String(localized: "When the shaking stops, assess hazards before moving.")).post()
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack {
            Button {
                close()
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
            if signals.isTorchAvailable {
                let isTorchOn = signals.light != .off
                Button {
                    signals.setLight(isTorchOn ? .off : .steady)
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
                        // Icon over a two-line title, so long names ("Tekerlekli sandalye") are never cut off.
                        VStack(spacing: 4) {
                            Image(systemName: option.symbol)
                                .font(.body.weight(.semibold))
                                .accessibilityHidden(true)
                            Text(option.title)
                                .font(.footnote.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, minHeight: 70)
                        .foregroundStyle(situation == option ? .black : .white)
                        .background(situation == option ? Color.white : Color.white.opacity(0.12), in: .rect(cornerRadius: 18, style: .continuous))
                        .contentShape(.rect(cornerRadius: 18))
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

// MARK: - Phases and situations

/// Earthquake Mode's two tabs. Shared with `AppState`, so a widget or Siri can open the After tab.
enum EarthquakeModePhase: String, CaseIterable, Identifiable {
    case during, after

    var id: String { rawValue }

    var title: String {
        switch self {
        case .during: return String(localized: "During Shaking")
        case .after: return String(localized: "After Shaking")
        }
    }
}

/// Protective actions by setting, from the Earthquake Country Alliance's "Step 5: Drop, Cover,
/// and Hold On" and AFAD's "Deprem Anında Neler Yapmalısınız?".
private enum Situation: String, CaseIterable, Identifiable {
    case indoors, highRise, bed, wheelchair, outdoors, coast, driving

    var id: String { rawValue }

    var title: String {
        switch self {
        case .indoors: return String(localized: "Indoors")
        case .highRise: return String(localized: "High-rise")
        case .bed: return String(localized: "In bed")
        case .wheelchair: return String(localized: "Wheelchair")
        case .outdoors: return String(localized: "Outdoors")
        case .coast: return String(localized: "Near the coast")
        case .driving: return String(localized: "Driving")
        }
    }

    var symbol: String {
        switch self {
        case .indoors: return "house.fill"
        case .highRise: return "building.2.fill"
        case .bed: return "bed.double.fill"
        case .wheelchair: return "figure.roll"
        case .outdoors: return "tree.fill"
        case .coast: return "water.waves"
        case .driving: return "car.fill"
        }
    }

    /// Saved protection spots are rooms in a building, so they're shown where the user is inside one.
    var showsSavedSpots: Bool { self == .indoors || self == .highRise }

    /// Picture panels for this situation, in order: Drop, Cover, Hold On indoors, and Lock, Cover,
    /// Hold On in a wheelchair, as in the Earthquake Country Alliance graphics.
    var steps: [EmergencyStep] {
        switch self {
        case .indoors, .highRise:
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
        case .coast:
            return [
                EmergencyStep(action: .holdOn, caption: String(localized: "HOLD ON")),
                EmergencyStep(action: .moveToHigherGround, caption: String(localized: "THEN HIGH GROUND")),
            ]
        case .driving:
            return [EmergencyStep(action: .pullOverAndStop, caption: String(localized: "PULL OVER & STOP"))]
        }
    }

    var instruction: String {
        switch self {
        case .indoors:
            return String(localized: "Protect your head and neck where you are. Stay away from windows. Don't run outside.")
        case .highRise:
            return String(localized: "Drop, Cover, and Hold On where you are. Stay away from windows. Don't use elevators. Fire alarms and sprinklers may go off.")
        case .bed:
            return String(localized: "Stay in bed. Turn face down and cover your head and neck with a pillow.")
        case .wheelchair:
            return String(localized: "Lock your wheels. Bend forward and cover your head and neck with your arms.")
        case .outdoors:
            return String(localized: "Move away from buildings, trees, and power lines if you can, then drop and cover your head.")
        case .coast:
            return String(localized: "Drop, Cover, and Hold On. As soon as you can stand, walk quickly inland or to high ground. A tsunami can arrive within minutes. Don't wait for a warning.")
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
