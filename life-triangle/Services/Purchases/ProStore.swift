//
//  ProStore.swift
//  life-triangle
//
//  SafeZone Pro, the app's one purchase: a one-time, non-consumable unlock
//  with Family Sharing, sold through RevenueCat. This is the app's only
//  network use. RevenueCat sees an anonymous ID and the purchase, never a
//  room, a scan, or a photo.
//
//  RevenueCat project "life-triangle": entitlement `life_triangle_pro`, the
//  `default` offering's `$rc_lifetime` package, product `safezone_pro_lifetime`.
//

import Foundation
import OSLog
import RevenueCat

@MainActor
@Observable
final class ProStore {
    static let shared = ProStore()

    static let entitlementID = "life_triangle_pro"

    enum Activity: Equatable {
        case idle, purchasing, restoring
    }

    /// True when this Apple Account (or someone in its family) owns SafeZone Pro.
    private(set) var isPro = false
    /// True when Pro came from a family member's purchase.
    private(set) var isFamilyShared = false
    /// The one-time purchase, once its price has loaded.
    private(set) var package: Package?
    private(set) var isLoadingProduct = false
    private(set) var activity: Activity = .idle
    /// A problem to show the person, already in plain language.
    var message: String?

    private var isConfigured = false

    /// The local price, e.g. "$9.99" or "₺499,99".
    var priceText: String? { package?.storeProduct.localizedPriceString }

    /// Sets up RevenueCat and starts following the customer's purchases. Call once at launch.
    func configure() {
        guard !isConfigured else { return }
        isConfigured = true

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(LaunchArgument.proUnlocked) {
            isPro = true
            return
        }
        Purchases.logLevel = .warn
        #endif

        Purchases.configure(withAPIKey: RevenueCatKeys.current)
        Task { await followCustomerInfo() }
        Task { await loadProduct() }
    }

    /// Loads the purchase and its price, if they aren't loaded already.
    func loadProduct() async {
        guard Purchases.isConfigured, package == nil, !isLoadingProduct else { return }
        isLoadingProduct = true
        defer { isLoadingProduct = false }
        do {
            let current = try await Purchases.shared.offerings().current
            package = current?.lifetime ?? current?.availablePackages.first
        } catch {
            AppLog.purchases.error("Could not load SafeZone Pro: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Buys SafeZone Pro. Returns true when Pro is unlocked afterwards.
    @discardableResult
    func purchase() async -> Bool {
        guard Purchases.isConfigured, activity == .idle else { return isPro }
        guard let package else {
            message = String(localized: "SafeZone Pro isn't available right now. Check your internet connection and try again.")
            return false
        }
        message = nil
        activity = .purchasing
        defer { activity = .idle }
        do {
            let result = try await Purchases.shared.purchase(package: package)
            if !result.userCancelled { apply(result.customerInfo) }
        } catch {
            message = Self.message(for: error)
        }
        return isPro
    }

    /// Restores a purchase made on another device, or by a family member.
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

    private func followCustomerInfo() async {
        for await info in Purchases.shared.customerInfoStream {
            apply(info)
        }
    }

    private func apply(_ info: CustomerInfo) {
        let entitlement = info.entitlements[Self.entitlementID]
        isPro = entitlement?.isActive == true
        isFamilyShared = isPro && entitlement?.ownershipType == .familyShared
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
