//
//  ProPaywallView.swift
//  life-triangle
//
//  SafeZone Pro: what it adds, what stays free, how to earn a second room
//  without paying, and the plans — for one person or the whole family,
//  monthly, yearly, or once. Opened from Settings, Home, or when a room's
//  earthquake test needs Pro. Never shown during Earthquake Mode, the drill,
//  onboarding, or the guides.
//
//  One illustrated card at the top (with Restore and Close in its corners),
//  a short pitch, the plan picker, and a panel pinned to the bottom with the
//  button, what it will charge, and the legal links.
//

import StoreKit
import SwiftData
import SwiftUI
import UIKit

struct ProPaywallView: View {
    /// The room whose earthquake test led here, if any.
    var lockedRoomName: String?

    @Environment(ProStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage(StorageKey.drillCount) private var drillCount = 0
    @State private var doneFixCount = 0
    @State private var freeRoomName: String?
    @State private var audience: ProPlan.Audience = .individual
    @State private var term: ProPlan.Term = .annual
    @State private var isManagingSubscription = false

    private enum Context: Equatable {
        /// Opened from Settings or Home.
        case general
        /// Opened from this room's earthquake test.
        case lockedRoom(String)
        /// SafeZone Pro is already unlocked.
        case unlocked
    }

    private var context: Context {
        if store.isPro { return .unlocked }
        if let lockedRoomName { return .lockedRoom(lockedRoomName) }
        return .general
    }

    /// The plan the button buys: the chosen one, or the closest one on sale.
    private var selectedPlan: ProPlan? {
        store.plan(audience, term) ?? store.plans(for: audience).first ?? store.plans.first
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
            doneFixCount = RoomPersistenceService.doneFixCount(context: modelContext)
            freeRoomName = ProRoomSlots.freeRoomID.flatMap {
                RoomPersistenceService.roomName(for: $0, context: modelContext)
            }
            await store.loadPlans()
        }
        .onChange(of: store.isPro) { _, isPro in
            // Bought from a room's test: go straight back so the simulator can open.
            if isPro && lockedRoomName != nil { dismiss() }
        }
        .manageSubscriptionsSheet(isPresented: $isManagingSubscription)
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 0) {
            heroBar
            Group {
                switch context {
                case .general:
                    PaywallHomeStage()
                case .lockedRoom(let roomName):
                    PaywallRoomStage(roomName: roomName)
                case .unlocked:
                    PaywallUnlockedSeal()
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

    /// Restore on the left, what this is about in the middle, Close on the right.
    private var heroBar: some View {
        ZStack {
            heroChip
                .padding(.horizontal, 96)
            HStack {
                if !store.isPro { restoreButton }
                Spacer(minLength: 0)
                closeButton
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
    }

    @ViewBuilder
    private var heroChip: some View {
        if case .lockedRoom(let roomName) = context {
            HStack(spacing: 5) {
                Circle().fill(Color.brandOrange).frame(width: 5, height: 5)
                Text(roomName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .frame(height: 22)
            .background(Color.surfaceMuted, in: .capsule)
            .accessibilityHidden(true)
        } else {
            TagChip(text: String(localized: "SafeZone Pro"), tint: .brandOrangeText)
                .accessibilityHidden(true)
        }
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

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Color.primary)
                .frame(width: 30, height: 30)
                .background(Color.surfaceMuted, in: .circle)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Close"))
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
        switch context {
        case .general:
            let highlight = Text("quake‑ready.").foregroundStyle(Self.headlineOrange)
            return Text("Make every room \(highlight)")
        case .lockedRoom(let roomName):
            let highlight = Text(roomName).foregroundStyle(Self.headlineOrange)
            return Text("Test \(highlight) and every other room.")
        case .unlocked:
            let highlight = Text("unlocked.").foregroundStyle(Color.safeEmerald)
            return Text("Every room is \(highlight)")
        }
    }

    private var subtitle: String {
        switch context {
        case .general:
            return String(localized: "Test your whole home in the earthquake simulator. Your scans never leave this iPhone.")
        case .lockedRoom:
            if let freeRoomName {
                return String(localized: "“\(freeRoomName)” is your free room. SafeZone Pro brings the earthquake simulator to all the rest.")
            }
            return String(localized: "Your free room stays free. SafeZone Pro brings the earthquake simulator to every other room.")
        case .unlocked:
            if store.isFamilyShared {
                return String(localized: "Shared with you by a member of your family. Every room can use the earthquake simulator.")
            }
            if store.membership?.isFamilyPlan == true {
                return String(localized: "SafeZone Pro is yours, and your Apple family’s too. Thank you for supporting SafeZone AR.")
            }
            return String(localized: "SafeZone Pro is active on this Apple Account. Thank you for supporting SafeZone AR.")
        }
    }

    /// Orange that reads as a headline on the canvas in both appearances.
    private static let headlineOrange = Color(
        light: UIColor(red: 0.76, green: 0.32, blue: 0.10, alpha: 1),
        dark: UIColor(red: 1.0, green: 0.56, blue: 0.30, alpha: 1)
    )

    // MARK: Details

    @ViewBuilder
    private var details: some View {
        switch context {
        case .general:
            VStack(alignment: .leading, spacing: 16) {
                planPicker
                benefits
                FreeNote(text: Text("**Always free for everyone:** Earthquake Mode, protection spots, the drill, and the guides."))
                FinePrint()
            }
        case .lockedRoom:
            VStack(alignment: .leading, spacing: 16) {
                planPicker
                if ProRoomSlots.earnedRoomID == nil {
                    earnCard
                } else {
                    benefits
                }
                FreeNote(text: Text("**Always free:** protection spots for this room."))
                FinePrint()
            }
        case .unlocked:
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
        }
    }

    @ViewBuilder
    private var planPicker: some View {
        if store.plans.isEmpty {
            if store.isLoadingPlans {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        } else {
            ProPlanPicker(
                plans: store.plans,
                trialEligibleProductIDs: store.trialEligibleProductIDs,
                audience: $audience,
                term: $term
            )
        }
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 10) {
            BenefitRow(
                systemImage: "waveform.path",
                title: String(localized: "Earthquake simulator for every room"),
                detail: String(localized: "See what slides, tips over, or falls.")
            )
            BenefitRow(
                systemImage: "wrench.and.screwdriver.fill",
                title: String(localized: "A fix-it plan for the whole home"),
                detail: String(localized: "Tick off fixes and watch results improve.")
            )
            BenefitRow(
                systemImage: "doc.richtext",
                title: String(localized: "A PDF report for every room"),
                detail: String(localized: "Share it with family or your landlord.")
            )
        }
        .padding(.horizontal, 4)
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
                Button(String(localized: "Done")) { dismiss() }
                    .buttonStyle(.pill(.primary))
                    .accessibilityIdentifier("pro.done")
            } else {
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
        guard let selectedPlan else { return String(localized: "Subscribe") }
        switch selectedPlan.term {
        case .lifetime:
            return String(localized: "Get Lifetime Access")
        case .annual, .monthly:
            return store.isEligibleForTrial(selectedPlan) ? String(localized: "Start Free Trial") : String(localized: "Subscribe")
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

/// One thing SafeZone Pro adds: an orange symbol in a white well, a title, and one line about it.
private struct BenefitRow: View {
    let systemImage: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.brandOrangeText)
                .frame(width: 36, height: 36)
                .background(Color.cardBackground, in: .rect(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.hairline, lineWidth: 1)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What stays free, on a green tint.
private struct FreeNote: View {
    let text: Text

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "checkmark.shield.fill")
                .foregroundStyle(Color.safeEmerald)
                .accessibilityHidden(true)
            text
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.safeEmerald.opacity(0.1), in: .rect(cornerRadius: 16, style: .continuous))
    }
}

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
                TagChip(text: String(localized: "Your Plan"), tint: .brandOrangeText)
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
