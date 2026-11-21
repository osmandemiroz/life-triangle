//
//  AfterShakingPanel.swift
//  life-triangle
//
//  Earthquake Mode once the shaking stops: tell your people, call for help,
//  go through the safety steps in order, and signal if you're trapped.
//  Steps follow Ready.gov, AFAD, and the Earthquake Country Alliance; the
//  Emergency SOS instructions follow Apple Support.
//

import CoreLocation
import MessageUI
import SwiftUI
import UIKit

struct AfterShakingPanel: View {
    let signals: EmergencySignals

    @Environment(EmergencyPlan.self) private var plan
    @Environment(AppState.self) private var appState
    @State private var locatingFor: CheckInStatus?
    @State private var locatingTask: Task<Void, Never>?
    @State private var draft: CheckInDraft?
    @State private var sentStatus: CheckInStatus?
    @State private var isEditingPlan = false
    @State private var doneSteps: Set<AfterStep.ID> = []

    var body: some View {
        VStack(spacing: 16) {
            Text(String(localized: "When the shaking stops, assess hazards before moving."))
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)

            checkInCard
            if UIDevice.current.userInterfaceIdiom == .phone {
                emergencySOSCard
            }
            if !plan.namedMeetingPoints.isEmpty {
                meetingPointsCard
            }
            stepsCard
            trappedCard
        }
        .sheet(item: $draft) { draft in
            if MessageComposer.canSendText {
                MessageComposer(draft: draft) { result in
                    if result == .sent { sentStatus = draft.status }
                    self.draft = nil
                }
                .ignoresSafeArea()
            } else {
                ShareCheckInSheet(draft: draft)
            }
        }
        .sheet(isPresented: $isEditingPlan) {
            NavigationStack {
                EmergencyPlanView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(String(localized: "Done")) { isEditingPlan = false }
                        }
                    }
            }
            .environment(\.colorScheme, .light)
        }
        .task(id: appState.requestedCheckIn) {
            await startRequestedCheckIn()
        }
        .onDisappear { locatingTask?.cancel() }
    }

    /// I'm Safe or I Need Help from the widget or Siri: writes that text as soon as this tab is on
    /// screen, exactly as if its button had been tapped.
    private func startRequestedCheckIn() async {
        guard appState.requestedCheckIn != nil else { return }
        // One sheet at a time: the message composer replaces the plan editor.
        isEditingPlan = false
        // Earthquake Mode may still be sliding in, and a sheet asked for mid-presentation is dropped.
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled, let status = appState.takeRequestedCheckIn() else { return }
        checkIn(status)
    }

    // MARK: Check in

    private var checkInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle(String(localized: "Let your people know"))

            HStack(spacing: 10) {
                checkInButton(.safe)
                checkInButton(.needHelp)
            }

            if let locatingFor {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.white)
                    Text(String(localized: "Finding your location…"))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                    Spacer(minLength: 8)
                    Button(String(localized: "Send Without It")) {
                        locatingTask?.cancel()
                        compose(locatingFor, location: nil)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.safeAmber)
                }
                .transition(.blurReplace)
            } else if sentStatus != nil {
                Label(String(localized: "Check Messages to see that it was delivered."), systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.safeEmerald)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.blurReplace)
            }

            if plan.contacts.isEmpty {
                Button {
                    isEditingPlan = true
                } label: {
                    Label(String(localized: "Add emergency contacts to text them in one tap"), systemImage: "person.badge.plus")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
            } else {
                Text(recipientsLine)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)

                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(plan.contacts) { contact in
                            if let url = contact.callURL {
                                Link(destination: url) {
                                    Label(String(localized: "Call \(contact.shortName)"), systemImage: "phone.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .padding(.horizontal, 14)
                                        .frame(minHeight: 44)
                                        .background(.white.opacity(0.12), in: .capsule)
                                }
                                .foregroundStyle(.white)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .emergencyCard()
        .animation(.lively, value: locatingFor)
        .animation(.lively, value: sentStatus)
    }

    private var recipientsLine: String {
        let names = plan.contacts.map(\.shortName).formatted(.list(type: .and))
        return plan.sharesLocation
            ? String(localized: "To \(names), with your location")
            : String(localized: "To \(names)")
    }

    private func checkInButton(_ status: CheckInStatus) -> some View {
        let isSafe = status == .safe
        return Button {
            checkIn(status)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: isSafe ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 28, weight: .bold))
                    .accessibilityHidden(true)
                Text(isSafe ? String(localized: "I'm Safe") : String(localized: "I Need Help"))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 10)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 104)
            .background(isSafe ? Color.actionGreen : Color.actionRed, in: .rect(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if sentStatus == status {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .padding(10)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.card)
        .disabled(locatingFor != nil)
        .accessibilityValue(sentStatus == status ? String(localized: "Sent") : "")
        .accessibilityHint(String(localized: "Writes a text message for you to check and send"))
        .accessibilityIdentifier(isSafe ? "emergency.imSafe" : "emergency.needHelp")
    }

    private func checkIn(_ status: CheckInStatus) {
        // A second request (another widget tap) replaces a location lookup still in progress.
        locatingTask?.cancel()
        let authorization = CLLocationManager().authorizationStatus
        guard plan.sharesLocation, authorization != .denied, authorization != .restricted else {
            compose(status, location: nil)
            return
        }
        locatingFor = status
        locatingTask = Task {
            let location = await CheckInLocation.current()
            guard !Task.isCancelled else { return }
            compose(status, location: location)
        }
    }

    private func compose(_ status: CheckInStatus, location: CLLocation?) {
        locatingTask = nil
        locatingFor = nil
        draft = CheckInDraft(status: status, recipients: plan.contacts.map(\.dialableNumber), body: status.message(location: location))
    }

    // MARK: Emergency SOS

    /// Apple Support, "Use SOS to contact emergency services on your iPhone": India uses three
    /// presses of the side button; everywhere else, the side button and a volume button.
    private var emergencySOSCard: some View {
        let isIndia = Locale.current.region == .india
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: "sos")
                .font(.headline.weight(.heavy))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.actionRed, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Call emergency services"))
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(isIndia
                    ? String(localized: "Quickly press the side button three times until the on-screen countdown ends. Afterward, iPhone texts your location, if available, to the emergency contacts you set in the Health app.")
                    : String(localized: "Press and hold the side button and either volume button until the on-screen countdown ends. Afterward, iPhone texts your location, if available, to the emergency contacts you set in the Health app."))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .emergencyCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: Meeting points

    private var meetingPointsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(String(localized: "Meeting points"))
            ForEach(Array(plan.namedMeetingPoints.enumerated()), id: \.offset) { index, point in
                HStack(alignment: .top, spacing: 12) {
                    Text(index + 1, format: .number)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.black)
                        .frame(width: 28, height: 28)
                        .background(Color.brandOrange, in: .circle)
                        .accessibilityHidden(true)
                    Text(point)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(String(localized: "Go there only when it's safe to move."))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
        }
        .emergencyCard()
    }

    // MARK: Steps

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                sectionTitle(String(localized: "Do this now"))
                Spacer()
                Text(String(localized: "\(doneSteps.count) of \(AfterStep.all.count) done"))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
                    .contentTransition(.numericText())
            }
            ForEach(Array(AfterStep.all.enumerated()), id: \.element.id) { index, step in
                stepRow(step, number: index + 1)
            }
        }
        .emergencyCard()
    }

    private func stepRow(_ step: AfterStep, number: Int) -> some View {
        let isDone = doneSteps.contains(step.id)
        return Button {
            withAnimation(.lively) {
                if isDone { doneSteps.remove(step.id) } else { doneSteps.insert(step.id) }
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(isDone ? Color.safeEmerald : .white.opacity(0.12))
                        .frame(width: 30, height: 30)
                    if isDone {
                        Image(systemName: "checkmark")
                            .font(.caption.bold())
                            .foregroundStyle(.black)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Text(number, format: .number)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Label {
                        Text(step.title)
                    } icon: {
                        Image(systemName: step.symbol)
                            .foregroundStyle(step.tint)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(isDone ? 0.55 : 1))
                    if let detail = step.detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(isDone ? 0.4 : 0.7))
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? String(localized: "Done") : String(localized: "Not done"))
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Trapped

    private var trappedCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(String(localized: "If you're trapped, stay still and signal."))
            } icon: {
                Image(systemName: "speaker.wave.2.fill").foregroundStyle(Color.safeBlue)
            }
            .font(.headline)
            .foregroundStyle(.white)
            .accessibilityAddTraits(.isHeader)

            Text(String(localized: "Cover your mouth from dust, tap on a pipe or wall, or use a whistle. Shout only as a last resort."))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            Text(String(localized: "Don't light matches or lighters."))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.safeAmber)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                signalButton(
                    title: String(localized: "Sound Signal"),
                    symbol: "speaker.wave.3.fill",
                    isOn: signals.isSoundOn
                ) { signals.toggleSound() }
                .accessibilityIdentifier("emergency.soundSignal")

                if signals.isTorchAvailable {
                    signalButton(
                        title: String(localized: "SOS Light"),
                        symbol: "light.beacon.max.fill",
                        isOn: signals.light == .sos
                    ) { signals.toggleLight(.sos) }
                    .accessibilityIdentifier("emergency.sosLight")
                }
            }

            Text(String(localized: "Turn the volume all the way up. To save battery, signal in bursts."))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
        .emergencyCard()
    }

    private func signalButton(title: String, symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: isOn ? "stop.fill" : symbol)
                    .font(.title2.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.pulse, options: .repeat(.continuous), isActive: isOn)
                    .accessibilityHidden(true)
                Text(isOn ? String(localized: "Stop") : title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(isOn ? .black : .white)
            .frame(maxWidth: .infinity, minHeight: 80)
            .background(isOn ? Color.safeAmber : .white.opacity(0.12), in: .rect(cornerRadius: 20, style: .continuous))
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.card)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? String(localized: "On") : String(localized: "Off"))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white.opacity(0.6))
            .textCase(.uppercase)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Steps after shaking

/// What to do once the shaking stops, roughly in the order it matters — from injuries to the
/// gas — then what to keep doing. Sources: Ready.gov "After an Earthquake", AFAD "Deprem Anında
/// Neler Yapmalısınız?", and the Earthquake Country Alliance's Step 5 (tsunami).
struct AfterStep: Identifiable {
    let id: String
    let symbol: String
    let title: String
    var detail: String?
    let tint: Color

    static var all: [AfterStep] {
        [
            AfterStep(id: "injuries", symbol: "cross.case.fill", title: String(localized: "Check yourself and others for injuries."), tint: .safeRed),
            AfterStep(id: "glass", symbol: "shoe.fill", title: String(localized: "Watch for broken glass and fallen objects."), detail: String(localized: "Put on sturdy shoes before walking around."), tint: .safeAmber),
            AfterStep(id: "stoves", symbol: "stove.fill", title: String(localized: "Turn off stoves and heaters."), tint: .safeAmber),
            AfterStep(id: "gas", symbol: "flame.fill", title: String(localized: "If you smell gas, leave right away."), detail: String(localized: "Don't use light switches, matches, or lighters."), tint: .safeRed),
            AfterStep(id: "damage", symbol: "building.2.crop.circle", title: String(localized: "If the building is damaged, get out carefully."), detail: String(localized: "Use stairs, never elevators, and move to an open area away from buildings."), tint: .safeAmber),
            AfterStep(id: "coast", symbol: "water.waves", title: String(localized: "Near the coast? Walk to high ground now."), detail: String(localized: "A tsunami can arrive within minutes. Don't wait for an official warning."), tint: .safeBlue),
            AfterStep(id: "text", symbol: "message.fill", title: String(localized: "Text instead of calling when you can."), detail: String(localized: "It keeps phone lines free for emergencies."), tint: .safeBlue),
            AfterStep(id: "aftershocks", symbol: "waveform.path.ecg", title: String(localized: "Expect aftershocks."), detail: String(localized: "Drop, Cover, and Hold On again each time the ground shakes."), tint: .safeAmber),
            AfterStep(id: "authorities", symbol: "antenna.radiowaves.left.and.right", title: String(localized: "Follow instructions from local emergency authorities."), tint: .safeBlue),
        ]
    }
}

// MARK: - Card style

extension View {
    /// A card on Earthquake Mode's dark screen.
    func emergencyCard() -> some View {
        self
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
    }
}
