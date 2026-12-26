//
//  ProPaywallView.swift
//  life-triangle
//
//  SafeZone Pro: what it adds, what stays free, how to earn a second room
//  without paying, and the plans — for one person or the whole family,
//  monthly, yearly, or once. Opened from Settings, Home, or a room's
//  earthquake test, and on its own at two moments (see ProOffer): right after
//  onboarding, and after the first test of one of the user's own rooms. Never
//  shown during Earthquake Mode, which closes it, the drill, or the guides.
//
//  From top to bottom: a picture (the user's own rooms once there are any), a
//  short pitch, free and Pro side by side, and how the trial works. The plans,
//  the purchase button, and exactly what it charges stay pinned to the bottom,
//  on screen from the first moment. The button is the only orange thing here.
//

import StoreKit
import SwiftData
import SwiftUI
import UIKit

/// Where the Pro screen was opened from, which decides its picture and its pitch.
enum ProPaywallEntry: Hashable, Identifiable {
    /// Settings, or a card about Pro.
    case general
    /// On its own, right after onboarding.
    case welcome
    /// On its own, after the first test of one of the user's rooms.
    case testedRoom
    /// The earthquake test of a room that needs Pro.
    case lockedRoom(id: UUID, name: String)

    var id: Self { self }
}

struct ProPaywallView: View {
    var entry: ProPaywallEntry = .general
    /// Closes the screen when it isn't presented as a sheet.
    var onClose: (() -> Void)?

    @Environment(ProStore.self) private var store
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(StorageKey.drillCount) private var drillCount = 0
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]
    @State private var doneFixCount = 0
    @State private var openedAt = Date.now
    @State private var audience: ProPlan.Audience = .individual
    @State private var term: ProPlan.Term = .annual
    @State private var isManagingSubscription = false

    /// The plan the button buys: the chosen one, or the closest one on sale.
    private var selectedPlan: ProPlan? {
        store.plan(audience, term) ?? store.plans(for: audience).first ?? store.plans.first
    }

    /// The selected plan's trial, if this person can start it.
    private var trialSchedule: ProTrialSchedule? {
        guard let selectedPlan, store.isEligibleForTrial(selectedPlan) else { return nil }
        return selectedPlan.trialSchedule(startingAt: openedAt)
    }

    private var freeRoomName: String? {
        ProRoomSlots.freeRoomID.flatMap { id in spaces.first { $0.id == id }?.name }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                header
                    .padding(.top, 18)
                    .padding(.horizontal, 4)
                details
                    .padding(.top, 16)
            }
            .screenContent(bottomClearance: 20)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.screenBackground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            purchasePanel
        }
        .task {
            store.message = nil
            ProOffer.noteProScreen()
            doneFixCount = RoomPersistenceService.doneFixCount(context: modelContext)
            await store.loadPlans()
        }
        .onDisappear { ProOffer.noteProScreen() }
        .onChange(of: store.isPro) { _, isPro in
            // Bought from a room's test: go straight back so the simulator can open.
            if isPro, case .lockedRoom = entry { close() }
        }
        .onChange(of: appState.isEarthquakeModePresented) { _, isPresented in
            // Nothing may stand between someone and Earthquake Mode.
            if isPresented { close() }
        }
        .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 0) {
            heroBar
            Group {
                if store.isPro {
                    PaywallUnlockedSeal()
                } else if spaces.isEmpty {
                    PaywallHomeStage()
                } else {
                    PaywallRoomsStage(spaces: spaces, lockedRoomID: lockedRoomID)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous).strokeBorder(Color.hairline, lineWidth: 0.5)
        }
    }

    private var lockedRoomID: UUID? {
        if case .lockedRoom(let id, _) = entry { return id }
        return nil
    }

    /// Restore on the left, what this is in the middle, and the way out on the right. Where large
    /// text leaves no room for all three, the buttons stay and the name goes.
    private var heroBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                ZStack {
                    if !store.isPro { restoreButton.fixedSize() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                TagChip(text: String(localized: "SafeZone Pro"), tint: .ink)
                    .fixedSize()
                    .accessibilityHidden(true)
                closeButton
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            HStack(spacing: 8) {
                if !store.isPro { restoreButton }
                Spacer(minLength: 0)
                closeButton
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, 6)
        .padding(.top, 4)
    }

    private var restoreButton: some View {
        Button {
            Task { await store.restore() }
        } label: {
            Group {
                if store.activity == .restoring {
                    ProgressView().controlSize(.small)
                } else {
                    Text(String(localized: "Restore"))
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(Color.surfaceMuted, in: .capsule)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(store.activity != .idle)
        .accessibilityLabel(String(localized: "Restore Purchases"))
        .accessibilityIdentifier("pro.restore")
    }

    /// Says "Not Now" where the screen opened on its own, so it's plain that Pro is optional.
    private var closeButton: some View {
        Button(action: close) {
            if entry == .welcome && !store.isPro {
                Text(String(localized: "Not Now"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 30)
                    .background(Color.surfaceMuted, in: .capsule)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            } else {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 30, height: 30)
                    .background(Color.surfaceMuted, in: .circle)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
                    .accessibilityLabel(String(localized: "Close"))
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pro.close")
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            title
                .font(.title.bold())
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var title: Text {
        if store.isPro {
            let highlight = Text("unlocked.").foregroundStyle(Color.safeEmerald)
            return Text("Every room is \(highlight)")
        }
        switch entry {
        case .general, .welcome:
            return Text(String(localized: "See what falls before it happens"))
        case .testedRoom:
            return Text(String(localized: "One room tested. Now the rest of your home."))
        case .lockedRoom(_, let roomName):
            return Text("Test \(roomName) and every other room.")
        }
    }

    private var subtitle: String {
        if store.isPro {
            if store.isFamilyShared {
                return String(localized: "Shared with you by a member of your family. Every room can use the earthquake simulator.")
            }
            if store.membership?.isFamilyPlan == true {
                return String(localized: "SafeZone Pro is yours, and your Apple family’s too. Thank you for supporting SafeZone AR.")
            }
            return String(localized: "SafeZone Pro is active on this Apple Account. Thank you for supporting SafeZone AR.")
        }
        switch entry {
        case .general, .welcome:
            return String(localized: "Shake every room of your home in the earthquake simulator, then fix the worst things first.")
        case .testedRoom:
            return String(localized: "Every room has its own hazards. SafeZone Pro tests all of them and tells you what to fix first.")
        case .lockedRoom:
            if let freeRoomName {
                return String(localized: "“\(freeRoomName)” is your free room. SafeZone Pro brings the earthquake simulator to all the rest.")
            }
            return String(localized: "Your free room stays free. SafeZone Pro brings the earthquake simulator to every other room.")
        }
    }

    // MARK: Details

    @ViewBuilder
    private var details: some View {
        if store.isPro {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    UnlockedRow(title: String(localized: "Earthquake simulator for every room"))
                    UnlockedRow(title: String(localized: "A fix-it plan for the whole home"))
                    UnlockedRow(title: String(localized: "A PDF report for every room"))
                }
                .padding(.horizontal, 4)
                if let membership = store.membership {
                    MembershipCard(membership: membership) { isManagingSubscription = true }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                if store.plans.contains(where: { $0.audience == .family }) {
                    ProAudiencePicker(audience: $audience)
                }
                if dynamicTypeSize.isAccessibilitySize {
                    ProPlanRows(plans: store.plans, audience: audience, term: $term)
                }
                ProComparison()
                if let trialSchedule, let selectedPlan {
                    ProTrialTimeline(schedule: trialSchedule, billedPrice: selectedPlan.billedPrice)
                }
                if lockedRoomID != nil, ProRoomSlots.earnedRoomID == nil {
                    earnCard
                }
                FinePrint()
            }
        }
    }

    private var earnCard: some View {
        let drillDone = drillCount >= ProAccessPolicy.drillsToEarnRoom
        let fixesNeeded = ProAccessPolicy.fixesToEarnRoom
        let fixesDone = min(doneFixCount, fixesNeeded)
        let stepsDone = (drillDone ? 1 : 0) + (fixesDone >= fixesNeeded ? 1 : 0)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(String(localized: "Or earn this room for free"))
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                TagChip(text: String(localized: "\(stepsDone) of \(2) done"))
            }

            VStack(alignment: .leading, spacing: 14) {
                EarnStepRow(title: String(localized: "Finish a practice drill"), isDone: drillDone) {
                    if drillDone {
                        Text(String(localized: "Done"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.safeEmerald)
                    }
                }
                EarnStepRow(
                    title: String(localized: "Mark \(fixesNeeded) fixes as done"),
                    detail: freeRoomName.map { String(localized: "In the fix-it plan of “\($0)”") }
                        ?? String(localized: "In your free room’s fix-it plan"),
                    progress: Double(fixesDone) / Double(fixesNeeded),
                    isDone: fixesDone >= fixesNeeded
                ) {
                    Text(String(localized: "\(fixesDone) of \(fixesNeeded)"))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 14)
        }
        .cardSurface(radius: 22, padding: 16)
    }

    // MARK: Purchase panel

    private var purchasePanel: some View {
        VStack(spacing: 10) {
            if store.isPro {
                Button(String(localized: "Done"), action: close)
                    .buttonStyle(.pill(.primary))
                    .accessibilityIdentifier("pro.done")
            } else {
                planTiles
                purchaseButton
                statusMessage
            }
            LegalLinks()
        }
        .padding(.horizontal, Metrics.screenPadding)
        .padding(.top, 14)
        .frame(maxWidth: Metrics.maxContentWidth)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                .fill(Color.cardBackground)
                .shadow(color: .black.opacity(0.07), radius: 14, y: -6)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// The plans, directly above the button that buys them.
    @ViewBuilder
    private var planTiles: some View {
        if !dynamicTypeSize.isAccessibilitySize {
            if !store.plans.isEmpty {
                ProPlanTiles(plans: store.plans, audience: audience, term: $term)
                    .padding(.top, 6)
                    .padding(.bottom, 4)
            } else if store.isLoadingPlans {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 84)
            }
        }
    }

    private var purchaseButton: some View {
        Button {
            guard let selectedPlan else { return }
            Task { await store.purchase(selectedPlan) }
        } label: {
            if store.activity == .purchasing {
                ProgressView().tint(.white)
            } else {
                Text(purchaseTitle)
                    .contentTransition(.opacity)
            }
        }
        .buttonStyle(.pill(.brand))
        .disabled(selectedPlan == nil || store.activity != .idle)
        .accessibilityHint(purchaseSummary ?? "")
        .accessibilityIdentifier("pro.purchase")
    }

    private var purchaseTitle: String {
        guard let selectedPlan else { return String(localized: "Unlock Every Room") }
        switch selectedPlan.term {
        case .lifetime:
            return String(localized: "Get Lifetime Access")
        case .annual, .monthly:
            return store.isEligibleForTrial(selectedPlan)
                ? String(localized: "Start Free Trial")
                : String(localized: "Unlock Every Room")
        }
    }

    /// Exactly what the button will charge, in one line.
    private var purchaseSummary: String? {
        guard let selectedPlan else { return nil }
        switch selectedPlan.term {
        case .lifetime:
            return String(localized: "One-time payment of \(selectedPlan.price). No subscription.")
        case .annual, .monthly:
            if store.isEligibleForTrial(selectedPlan), let trial = selectedPlan.freeTrialDuration {
                return String(localized: "Free for \(trial), then \(selectedPlan.billedPrice). Cancel anytime.")
            }
            return String(localized: "\(selectedPlan.billedPrice), renews automatically. Cancel anytime.")
        }
    }

    @ViewBuilder
    private var statusMessage: some View {
        if let message = store.message {
            Label(message, systemImage: "exclamationmark.circle")
                .font(.footnote)
                .foregroundStyle(Color.safeRed)
                .fixedSize(horizontal: false, vertical: true)
        } else if let purchaseSummary {
            Text(purchaseSummary)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
                .accessibilityHidden(true)
        }
        if store.plans.isEmpty && !store.isLoadingPlans {
            Button(String(localized: "Try Loading Again")) {
                Task { await store.loadPlans() }
            }
            .font(.footnote.weight(.semibold))
        }
    }
}

// MARK: - Parts

/// One step toward earning a second room: a circle that fills when it's done, the step, a trailing
/// status, and optionally a line of detail with a progress bar.
private struct EarnStepRow<Trailing: View>: View {
    let title: String
    var detail: String?
    var progress: Double?
    let isDone: Bool
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isDone ? Color.safeEmerald : Color.secondary.opacity(0.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    trailing
                }
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let progress {
                    ThinProgressBar(value: progress)
                        .padding(.top, 6)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.map { "\(title), \($0)" } ?? title)
        .accessibilityValue(isDone ? String(localized: "Done") : String(localized: "Not done yet"))
    }
}

/// Something SafeZone Pro has unlocked, ticked in green.
private struct UnlockedRow: View {
    let title: String

    var body: some View {
        Label {
            Text(title)
                .font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "checkmark")
                .font(.caption.weight(.heavy))
                .foregroundStyle(Color.safeEmerald)
                .frame(width: 24, height: 24)
                .background(Color.safeEmerald.opacity(0.12), in: .circle)
        }
        .labelStyle(.titleAndIcon)
    }
}

/// The auto-renewal terms Apple asks every subscription screen to state.
private struct FinePrint: View {
    var body: some View {
        Text(String(localized: "Subscriptions renew automatically unless canceled at least 24 hours before the end of the current period. Payment is charged to your Apple Account. Manage or cancel anytime in your Apple Account settings."))
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}

/// The plan this Apple Account has: which one, and when it renews or ends.
private struct MembershipCard: View {
    let membership: ProMembership
    let onManage: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                TagChip(text: String(localized: "Your Plan"), tint: .ink)
                Text(title)
                    .font(.headline)
                    .padding(.top, 4)
                if let detail {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)

            // A trial that will turn into a payment can still be reminded of.
            if membership.trialReminderDate() != nil {
                TrialReminderButton()
            }
            if membership.isManageableSubscription {
                Button(String(localized: "Manage Subscription"), action: onManage)
                    .buttonStyle(.pill(.tonal, compact: true))
                    .accessibilityIdentifier("pro.manageSubscription")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(radius: 22, padding: 16)
    }

    private var title: String {
        if membership.isSharedWithMe { return String(localized: "Family Sharing") }
        let term = membership.term?.title ?? String(localized: "SafeZone Pro")
        return membership.isFamilyPlan ? "\(term) · \(String(localized: "Family"))" : term
    }

    private var detail: String? {
        guard let end = membership.expirationDate?.formatted(date: .abbreviated, time: .omitted) else {
            return membership.isSharedWithMe ? nil : String(localized: "Paid once. Yours to keep.")
        }
        switch (membership.isTrial, membership.willRenew) {
        case (true, true): return String(localized: "Free trial. Your first payment is on \(end).")
        case (true, false): return String(localized: "Free trial ends on \(end).")
        case (false, true): return String(localized: "Renews on \(end).")
        case (false, false): return String(localized: "Ends on \(end).")
        }
    }
}

/// Terms of Use, Privacy Policy, and Support, in one quiet line. At large text sizes they stack.
private struct LegalLinks: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 2) { links(separated: true) }
            VStack(spacing: 0) { links(separated: false) }
        }
        .font(.caption.weight(.medium))
        .tint(Color.primary.opacity(0.62))
    }

    @ViewBuilder
    private func links(separated: Bool) -> some View {
        link(String(localized: "Terms of Use"), to: AppLinks.termsOfUse)
        if separated { separator }
        link(String(localized: "Privacy Policy"), to: AppLinks.privacyPolicy)
        if separated { separator }
        link(String(localized: "Support"), to: AppLinks.support)
    }

    private var separator: some View {
        Text(verbatim: "·")
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }

    private func link(_ title: String, to url: URL) -> some View {
        Link(title, destination: url)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .frame(minHeight: 32)
            .contentShape(.rect)
    }
}

/// The app's pages on the web: the terms, the privacy policy, and support.
enum AppLinks {
    static let termsOfUse = URL(string: "https://safezone-ar-app.web.app/eula")!
    static let privacyPolicy = URL(string: "https://safezone-ar-app.web.app/privacy")!
    static let support = URL(string: "https://safezone-ar-app.web.app/support")!
}
