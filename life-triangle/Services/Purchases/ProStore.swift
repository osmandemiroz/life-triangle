//
//  ProStore.swift
//  life-triangle
//
//  SafeZone Pro, sold through RevenueCat: monthly and yearly subscriptions
//  and a one-time lifetime unlock, each for one person or for a whole Apple
//  family (see ProPlan). This is the app's only network use. RevenueCat sees
//  an anonymous ID and the purchase, never a room, a scan, or a photo.
//
//  RevenueCat project "life-triangle": entitlement `life_triangle_pro`. The
//  plans live in the `safezone_pro` offering; the `default` offering keeps
//  the original one-time unlock for app versions before subscriptions.
//

import Foundation
import OSLog
import RevenueCat

@MainActor
@Observable
final class ProStore {
    static let shared = ProStore()

    static let entitlementID = "life_triangle_pro"
    /// The offering with the subscription plans, used until it becomes the current offering.
    static let plansOfferingID = "safezone_pro"

    enum Activity: Equatable {
        case idle, purchasing, restoring
    }

    /// True when this Apple Account (or someone in its family) has SafeZone Pro.
    private(set) var isPro = false
    /// The plan behind `isPro`, when RevenueCat knows it.
    private(set) var membership: ProMembership?
    /// Every plan on sale, once prices have loaded.
    private(set) var plans: [ProPlan] = []
    /// Products whose free trial this Apple Account may still start.
    private(set) var trialEligibleProductIDs: Set<String> = []
    private(set) var isLoadingPlans = false
    private(set) var activity: Activity = .idle
    /// A problem to show the person, already in plain language.
    var message: String?

    private var isConfigured = false

    /// True when Pro came from a family member's purchase.
    var isFamilyShared: Bool { membership?.isSharedWithMe == true }

    func plans(for audience: ProPlan.Audience) -> [ProPlan] {
        plans.filter { $0.audience == audience }
    }

    func plan(_ audience: ProPlan.Audience, _ term: ProPlan.Term) -> ProPlan? {
        plans.first { $0.audience == audience && $0.term == term }
    }

    func isEligibleForTrial(_ plan: ProPlan) -> Bool {
        plan.freeTrial != nil && trialEligibleProductIDs.contains(plan.productID)
    }

    /// The free trial to mention outside the Pro screen, e.g. "7 days", if this person can start one.
    var featuredTrialDuration: String? {
        guard let annual = plan(.individual, .annual), isEligibleForTrial(annual) else { return nil }
        return annual.freeTrialDuration
    }

    /// Sets up RevenueCat and starts following the customer's purchases. Call once at launch.
    func configure() {
        guard !isConfigured else { return }
        isConfigured = true

        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains(LaunchArgument.proUnlocked) {
            isPro = true
            membership = ProMembership(
                productID: "safezone_family_annual",
                willRenew: true,
                expirationDate: Calendar.current.date(byAdding: .year, value: 1, to: .now)
            )
            if arguments.contains(LaunchArgument.proTrial) {
                membership = ProMembership(
                    productID: "safezone_pro_annual",
                    isTrial: true,
                    willRenew: true,
                    expirationDate: Calendar.current.date(byAdding: .day, value: 7, to: .now)
                )
            }
            TrialReminder.shared.follow(membership)
            return
        }
        if arguments.contains(LaunchArgument.proPreviewPlans) {
            plans = ProPlan.previews
            trialEligibleProductIDs = Set(plans.filter { $0.freeTrial != nil }.map(\.productID))
            return
        }
        Purchases.logLevel = .warn
        #endif

        Purchases.configure(withAPIKey: RevenueCatKeys.current)
        Task { await followCustomerInfo() }
        Task { await loadPlans() }
    }

    /// Loads the plans and their prices, if they aren't loaded already.
    func loadPlans() async {
        guard Purchases.isConfigured, plans.isEmpty, !isLoadingPlans else { return }
        isLoadingPlans = true
        defer { isLoadingPlans = false }
        do {
            let offerings = try await Purchases.shared.offerings()
            let offering = ProPlan.plansOffering(
                current: offerings.current,
                named: offerings.offering(identifier: Self.plansOfferingID)
            )
            let loaded = (offering?.availablePackages ?? []).compactMap(ProPlan.init(package:))
            await checkTrialEligibility(for: loaded)
            plans = loaded
        } catch {
            AppLog.purchases.error("Could not load SafeZone Pro plans: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Buys a plan. Returns true when Pro is unlocked afterwards.
    @discardableResult
    func purchase(_ plan: ProPlan) async -> Bool {
        guard Purchases.isConfigured else {
            message = String(localized: "SafeZone Pro isn't available right now. Check your internet connection and try again.")
            return false
        }
        guard activity == .idle else { return isPro }
        message = nil
        activity = .purchasing
        defer { activity = .idle }
        do {
            let result = try await Purchases.shared.purchase(package: plan.package)
            if !result.userCancelled { apply(result.customerInfo) }
        } catch {
            message = Self.message(for: error)
        }
        return isPro
    }

    /// Restores purchases made on another device, or by a family member.
    func restore() async {
        guard Purchases.isConfigured, activity == .idle else { return }
        message = nil
        activity = .restoring
        defer { activity = .idle }
        do {
            apply(try await Purchases.shared.restorePurchases())
            if !isPro {
                message = String(localized: "No SafeZone Pro purchase was found for this Apple Account.")
            }
        } catch {
            message = Self.message(for: error)
        }
    }

    private func checkTrialEligibility(for plans: [ProPlan]) async {
        let packages = plans.filter { $0.freeTrial != nil }.map(\.package)
        guard !packages.isEmpty else {
            trialEligibleProductIDs = []
            return
        }
        let eligibility = await Purchases.shared.checkTrialOrIntroDiscountEligibility(packages: packages)
        trialEligibleProductIDs = Set(
            eligibility.filter { $0.value.status == .eligible }.map(\.key.storeProduct.productIdentifier)
        )
    }

    private func followCustomerInfo() async {
        for await info in Purchases.shared.customerInfoStream {
            apply(info)
        }
    }

    private func apply(_ info: CustomerInfo) {
        let entitlement = info.entitlements[Self.entitlementID]
        let wasPro = isPro
        isPro = entitlement?.isActive == true
        membership = isPro ? entitlement.map(ProMembership.init(entitlement:)) : nil
        TrialReminder.shared.follow(membership)
        // A lapsed subscriber has used their trial; ask the store again rather than keep offering it.
        if wasPro != isPro, !plans.isEmpty {
            let current = plans
            Task { await checkTrialEligibility(for: current) }
        }
    }

    private static func message(for error: Error) -> String? {
        switch error as? ErrorCode {
        case .purchaseCancelledError:
            return nil
        case .paymentPendingError:
            return String(localized: "Your purchase is waiting for approval. SafeZone Pro unlocks as soon as it's approved.")
        case .networkError, .offlineConnectionError:
            return String(localized: "You're offline. Connect to the internet and try again.")
        default:
            AppLog.purchases.error("Purchase failed: \(error.localizedDescription, privacy: .public)")
            return String(localized: "The purchase couldn't be completed. Please try again.")
        }
    }
}

/// RevenueCat's public SDK keys. They identify the app to RevenueCat and are meant to ship inside
/// it; they grant no access to the RevenueCat account.
enum RevenueCatKeys {
    /// Debug builds use RevenueCat's Test Store, so purchases can be tried in the Simulator with no
    /// App Store setup. Launch with `-revenueCatAppStore` to use the App Store sandbox instead.
    static var current: String {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(LaunchArgument.revenueCatAppStore) ? appStore : testStore
        #else
        appStore
        #endif
    }

    private static let appStore = "appl_VHLwrUWcgvnxkXvxxNKOeGMtpPB"
    #if DEBUG
    private static let testStore = "test_gGbhkQUuoDRadHFZqRAcfLAgOKN"
    #endif
}
