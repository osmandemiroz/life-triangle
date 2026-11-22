//
//  ProPlan.swift
//  life-triangle
//
//  The ways to get SafeZone Pro: for one person or for a whole Apple family,
//  billed monthly or yearly, or paid once. Every plan unlocks the same
//  RevenueCat entitlement; family plans reach the family through Apple's
//  Family Sharing, so the app never needs to know who is in it.
//
//  Products (App Store and RevenueCat Test Store use the same identifiers):
//  - safezone_pro_monthly, safezone_pro_annual, safezone_pro_lifetime_individual
//  - safezone_family_monthly, safezone_family_annual, safezone_family_lifetime
//  - safezone_pro_lifetime: the original $9.99 one-time unlock (family-sharable),
//    no longer sold but still honored.
//

import Foundation
import RevenueCat

/// One plan on the SafeZone Pro screen, backed by a RevenueCat package.
struct ProPlan: Identifiable {
    enum Audience: CaseIterable, Hashable {
        /// For the person who buys it, on every device with their Apple Account.
        case individual
        /// Shared with up to five family members through Family Sharing.
        case family
    }

    enum Term: CaseIterable, Hashable {
        case annual, monthly, lifetime
    }

    let package: Package
    let audience: Audience
    let term: Term

    /// Reads the plan from a package, or returns nil for a package the screen can't offer
    /// (a weekly subscription, say).
    init?(package: Package) {
        let product = package.storeProduct
        guard let term = Term(product: product) else { return nil }
        self.package = package
        self.term = term
        self.audience = Audience(packageID: package.identifier, productID: product.productIdentifier)
    }

    var id: String { package.identifier }
    var productID: String { package.storeProduct.productIdentifier }

    /// The local price, e.g. "$29.99" or "₺1.499,99".
    var price: String { package.storeProduct.localizedPriceString }

    /// What one payment buys, e.g. "$29.99/year". A lifetime plan is just its price.
    var billedPrice: String {
        switch term {
        case .annual: String(localized: "\(price)/year")
        case .monthly: String(localized: "\(price)/month")
        case .lifetime: price
        }
    }

    /// The yearly price spread over twelve months, e.g. "$2.49".
    var pricePerMonth: String? {
        term == .annual ? package.storeProduct.localizedPricePerMonth : nil
    }

    /// The free trial the plan starts with for new subscribers. Whether this person may still
    /// start it is a separate question (`ProStore.isEligibleForTrial`).
    var freeTrial: StoreProductDiscount? {
        guard let intro = package.storeProduct.introductoryDiscount, intro.paymentMode == .freeTrial else { return nil }
        return intro
    }

    /// How long the free trial lasts, e.g. "7 days".
    var freeTrialDuration: String? { freeTrial?.subscriptionPeriod.localizedDuration }

    /// How much a year of this plan saves over twelve months of `monthly`, e.g. 0.64, or nil when
    /// the difference is too small to mention.
    func savings(comparedTo monthly: ProPlan?) -> Double? {
        guard term == .annual, let monthly, monthly.term == .monthly else { return nil }
        let yearOfMonths = monthly.package.storeProduct.price * 12
        guard yearOfMonths > 0 else { return nil }
        let saving = NSDecimalNumber(decimal: 1 - package.storeProduct.price / yearOfMonths).doubleValue
        return saving >= 0.05 ? saving : nil
    }

    /// Picks the offering whose packages are subscription plans: the current offering once it
    /// has them, otherwise the named plans offering. Until the plans offering is made current in
    /// RevenueCat, the current one still serves the original one-time unlock to older app versions.
    static func plansOffering(current: Offering?, named: Offering?) -> Offering? {
        func hasSubscriptions(_ offering: Offering?) -> Bool {
            offering?.availablePackages.contains { $0.storeProduct.subscriptionPeriod != nil } == true
        }
        if hasSubscriptions(current) { return current }
        if hasSubscriptions(named) { return named }
        return current ?? named
    }
}

extension ProPlan.Term {
    init?(product: StoreProduct) {
        if let period = product.subscriptionPeriod {
            switch (period.unit, period.value) {
            case (.month, 1): self = .monthly
            case (.year, 1): self = .annual
            default: return nil
            }
        } else if product.productType == .nonConsumable {
            self = .lifetime
        } else {
            return nil
        }
    }

    /// The term a product identifier names, for purchases made before this app version.
    init?(productID: String) {
        if productID.contains("monthly") {
            self = .monthly
        } else if productID.contains("annual") {
            self = .annual
        } else if productID.contains("lifetime") {
            self = .lifetime
        } else {
            return nil
        }
    }

    var title: String {
        switch self {
        case .annual: String(localized: "Annual")
        case .monthly: String(localized: "Monthly")
        case .lifetime: String(localized: "Lifetime")
        }
    }
}

extension ProPlan.Audience {
    /// Family plans are the packages and products whose identifiers start with "family" /
    /// contain "family" (`family_annual`, `safezone_family_annual`, …).
    init(packageID: String, productID: String) {
        self = packageID.hasPrefix("family") || productID.contains("family") ? .family : .individual
    }
}

extension SubscriptionPeriod {
    /// The period in words with the right plural for the app's language, e.g. "7 days".
    var localizedDuration: String {
        var components = DateComponents()
        switch unit {
        case .day: components.day = value
        case .week: components.day = value * 7
        case .month: components.month = value
        case .year: components.year = value
        @unknown default: components.day = value
        }
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .full
        formatter.maximumUnitCount = 1
        formatter.allowedUnits = [.day, .month, .year]
        return formatter.string(from: components) ?? ""
    }
}

// MARK: - Membership

/// The SafeZone Pro this Apple Account has right now.
struct ProMembership: Equatable {
    let productID: String
    let term: ProPlan.Term?
    /// A family plan, or the original one-time unlock (which was always family-sharable).
    let isFamilyPlan: Bool
    /// Pro came from a family member's purchase.
    let isSharedWithMe: Bool
    let isTrial: Bool
    let willRenew: Bool
    /// When the current period ends. Nil for lifetime purchases.
    let expirationDate: Date?

    /// The original one-time unlock, sold until subscriptions arrived.
    static let legacyLifetimeProductID = "safezone_pro_lifetime"

    init(
        productID: String,
        isSharedWithMe: Bool = false,
        isTrial: Bool = false,
        willRenew: Bool = false,
        expirationDate: Date? = nil
    ) {
        self.productID = productID
        self.term = ProPlan.Term(productID: productID)
        self.isFamilyPlan = productID.contains("family") || productID == Self.legacyLifetimeProductID
        self.isSharedWithMe = isSharedWithMe
        self.isTrial = isTrial
        self.willRenew = willRenew
        self.expirationDate = expirationDate
    }

    init(entitlement: EntitlementInfo) {
        self.init(
            productID: entitlement.productIdentifier,
            isSharedWithMe: entitlement.ownershipType == .familyShared,
            isTrial: entitlement.periodType == .trial,
            willRenew: entitlement.willRenew,
            expirationDate: entitlement.expirationDate
        )
    }

    /// True for a subscription the person can manage or cancel themselves.
    var isManageableSubscription: Bool { expirationDate != nil && !isSharedWithMe }
}

// MARK: - Previews

#if DEBUG
extension ProPlan {
    /// US-priced plans for previews, screenshots, and `-proPreviewPlans`, with no network.
    static let previews: [ProPlan] = [
        preview("$rc_annual", "safezone_pro_annual", .annual, 29.99, .init(value: 1, unit: .year), trial: true),
        preview("$rc_monthly", "safezone_pro_monthly", .monthly, 6.99, .init(value: 1, unit: .month)),
        preview("$rc_lifetime", "safezone_pro_lifetime_individual", .lifetime, 74.99, nil),
        preview("family_annual", "safezone_family_annual", .custom, 49.99, .init(value: 1, unit: .year), trial: true),
        preview("family_monthly", "safezone_family_monthly", .custom, 11.99, .init(value: 1, unit: .month)),
        preview("family_lifetime", "safezone_family_lifetime", .custom, 109.99, nil),
    ]

    private static func preview(
        _ packageID: String,
        _ productID: String,
        _ type: PackageType,
        _ price: Decimal,
        _ period: SubscriptionPeriod?,
        trial: Bool = false
    ) -> ProPlan {
        let format = Decimal.FormatStyle.Currency(code: "USD")
        let product = TestStoreProduct(
            localizedTitle: productID,
            price: price,
            currencyCode: "USD",
            localizedPriceString: price.formatted(format),
            productIdentifier: productID,
            productType: period == nil ? .nonConsumable : .autoRenewableSubscription,
            localizedDescription: productID,
            subscriptionGroupIdentifier: period == nil ? nil : "safezone_pro",
            subscriptionPeriod: period,
            isFamilyShareable: productID.contains("family"),
            introductoryDiscount: trial
                ? TestStoreProductDiscount(
                    identifier: "trial",
                    price: 0,
                    localizedPriceString: Decimal(0).formatted(format),
                    paymentMode: .freeTrial,
                    subscriptionPeriod: .init(value: 1, unit: .week),
                    numberOfPeriods: 1,
                    type: .introductory
                )
                : nil,
            locale: .current
        )
        let package = Package(
            identifier: packageID,
            packageType: type,
            storeProduct: product.toStoreProduct(),
            offeringIdentifier: "safezone_pro",
            webCheckoutUrl: nil
        )
        return ProPlan(package: package)!
    }
}
#endif
