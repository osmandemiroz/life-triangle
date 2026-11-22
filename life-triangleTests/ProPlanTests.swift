//
//  ProPlanTests.swift
//  life-triangleTests
//
//  How RevenueCat packages become SafeZone Pro plans, which offering the
//  Pro screen sells from, and how an active purchase is described.
//

import Foundation
import RevenueCat
import Testing
@testable import life_triangle

struct ProPlanTests {

    private func plan(_ audience: ProPlan.Audience, _ term: ProPlan.Term) throws -> ProPlan {
        try #require(ProPlan.previews.first { $0.audience == audience && $0.term == term })
    }

    @Test func everyPreviewPackageBecomesAPlan() {
        let plans = ProPlan.previews
        #expect(plans.count == 6)
        for audience in ProPlan.Audience.allCases {
            for term in ProPlan.Term.allCases {
                #expect(plans.contains { $0.audience == audience && $0.term == term }, "missing \(audience) \(term)")
            }
        }
    }

    @Test func familyComesFromThePackageOrProductIdentifier() {
        #expect(ProPlan.Audience(packageID: "family_annual", productID: "x") == .family)
        #expect(ProPlan.Audience(packageID: "$rc_annual", productID: "safezone_family_annual") == .family)
        #expect(ProPlan.Audience(packageID: "$rc_annual", productID: "safezone_pro_annual") == .individual)
        #expect(ProPlan.Audience(packageID: "$rc_lifetime", productID: "safezone_pro_lifetime") == .individual)
    }

    @Test func termsComeFromTheProductIdentifier() {
        #expect(ProPlan.Term(productID: "safezone_pro_monthly") == .monthly)
        #expect(ProPlan.Term(productID: "safezone_family_annual") == .annual)
        #expect(ProPlan.Term(productID: "safezone_pro_lifetime") == .lifetime)
        #expect(ProPlan.Term(productID: "safezone_pro_lifetime_individual") == .lifetime)
        #expect(ProPlan.Term(productID: "something_else") == nil)
    }

    @Test func annualSavingsAreMeasuredAgainstTwelveMonths() throws {
        let annual = try plan(.individual, .annual)
        let monthly = try plan(.individual, .monthly)
        // $29.99 against 12 × $6.99 = $83.88.
        let savings = try #require(annual.savings(comparedTo: monthly))
        #expect(abs(savings - 0.6425) < 0.001)
        #expect(annual.savings(comparedTo: nil) == nil)
        #expect(monthly.savings(comparedTo: monthly) == nil)
    }

    @Test func onlySubscriptionsHaveABilledPeriod() throws {
        #expect(try plan(.individual, .annual).billedPrice.contains("/"))
        #expect(try plan(.family, .monthly).billedPrice.contains("/"))
        let lifetime = try plan(.individual, .lifetime)
        #expect(lifetime.billedPrice == lifetime.price)
        #expect(lifetime.pricePerMonth == nil)
    }

    @Test func onlyAnnualPlansStartWithAFreeTrial() throws {
        #expect(try plan(.individual, .annual).freeTrialDuration?.isEmpty == false)
        #expect(try plan(.family, .annual).freeTrialDuration?.isEmpty == false)
        #expect(try plan(.individual, .monthly).freeTrialDuration == nil)
        #expect(try plan(.family, .lifetime).freeTrialDuration == nil)
    }

    // MARK: Which offering

    private func offering(_ id: String, _ plans: [ProPlan]) -> Offering {
        Offering(identifier: id, serverDescription: id, availablePackages: plans.map(\.package), webCheckoutUrl: nil)
    }

    @Test func theCurrentOfferingWinsOnceItSellsSubscriptions() throws {
        let current = offering("experiment", ProPlan.previews)
        let named = offering(ProStore.plansOfferingID, ProPlan.previews)
        #expect(ProPlan.plansOffering(current: current, named: named)?.identifier == "experiment")
    }

    @Test func aOneTimeOnlyCurrentOfferingFallsBackToThePlans() throws {
        let legacy = offering("default", [try plan(.individual, .lifetime)])
        let named = offering(ProStore.plansOfferingID, ProPlan.previews)
        #expect(ProPlan.plansOffering(current: legacy, named: named)?.identifier == ProStore.plansOfferingID)
        #expect(ProPlan.plansOffering(current: legacy, named: nil)?.identifier == "default")
        #expect(ProPlan.plansOffering(current: nil, named: nil) == nil)
    }

    // MARK: Membership

    @Test func theOriginalUnlockIsAFamilyLifetime() {
        let membership = ProMembership(productID: ProMembership.legacyLifetimeProductID)
        #expect(membership.term == .lifetime)
        #expect(membership.isFamilyPlan)
        #expect(!membership.isManageableSubscription)
    }

    @Test func individualSubscriptionsCanBeManaged() {
        let membership = ProMembership(productID: "safezone_pro_annual", willRenew: true, expirationDate: .now.addingTimeInterval(86_400))
        #expect(membership.term == .annual)
        #expect(!membership.isFamilyPlan)
        #expect(membership.isManageableSubscription)
    }

    @Test func aSharedFamilySubscriptionIsManagedByWhoeverPaid() {
        let membership = ProMembership(
            productID: "safezone_family_monthly",
            isSharedWithMe: true,
            willRenew: true,
            expirationDate: .now.addingTimeInterval(86_400)
        )
        #expect(membership.isFamilyPlan)
        #expect(!membership.isManageableSubscription)
    }
}
