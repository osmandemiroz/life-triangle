//
//  ProOfferPolicyTests.swift
//  life-triangleTests
//
//  When SafeZone Pro may open without being tapped: once after onboarding,
//  once after the first test of an own room, never twice for the same moment,
//  and never around Earthquake Mode. Also the dates of a free trial.
//

import Foundation
import Testing
@testable import life_triangle

struct ProOfferPolicyTests {

    private typealias State = ProOfferPolicy.State
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let minute: TimeInterval = 60
    private let hour: TimeInterval = 60 * 60

    private func offers(_ moment: ProOfferMoment, _ state: State) -> Bool {
        ProOfferPolicy.shouldOffer(at: moment, state: state, now: now)
    }

    @Test func introducesProOnceAtEachMoment() {
        #expect(offers(.welcome, State()))
        #expect(offers(.roomTested, State()))
        #expect(offers(.roomTested, State(shownMoments: [.welcome])))
        #expect(!offers(.welcome, State(shownMoments: [.welcome])))
        #expect(!offers(.roomTested, State(shownMoments: [.welcome, .roomTested])))
    }

    @Test func neverShowsToSubscribersOrWithoutPrices() {
        #expect(!offers(.roomTested, State(isPro: true)))
        #expect(!offers(.welcome, State(hasPlans: false)))
    }

    @Test func leavesTimeAfterTheProScreenWasOpen() {
        #expect(!offers(.roomTested, State(lastProScreenDate: now.addingTimeInterval(-9 * minute))))
        #expect(offers(.roomTested, State(lastProScreenDate: now.addingTimeInterval(-11 * minute))))
    }

    @Test func staysAwayForDaysAfterEarthquakeMode() {
        #expect(!offers(.roomTested, State(lastEarthquakeModeDate: now.addingTimeInterval(-71 * hour))))
        #expect(offers(.roomTested, State(lastEarthquakeModeDate: now.addingTimeInterval(-73 * hour))))
    }
}

struct ProTrialScheduleTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test func aWeekLongTrialRemindsTwoDaysBeforeItEnds() throws {
        let annual = try #require(ProPlan.previews.first { $0.audience == .individual && $0.term == .annual })
        let schedule = try #require(annual.trialSchedule(startingAt: date(2026, 12, 28), calendar: calendar))
        #expect(schedule.end == date(2027, 1, 4))
        #expect(schedule.reminder == date(2027, 1, 2))
    }

    @Test func plansWithoutATrialHaveNoSchedule() throws {
        let monthly = try #require(ProPlan.previews.first { $0.audience == .individual && $0.term == .monthly })
        #expect(monthly.trialSchedule(startingAt: .now) == nil)
    }

    @Test func aVeryShortTrialHasNoReminder() {
        let schedule = ProTrialSchedule(start: date(2026, 12, 28), end: date(2026, 12, 30), calendar: calendar)
        #expect(schedule.reminder == nil)
    }

    @Test func onlyATrialThatWillBePaidForIsRemindedOf() {
        let end = date(2027, 1, 4)
        let now = date(2026, 12, 28)
        func reminder(isTrial: Bool = true, willRenew: Bool = true, isSharedWithMe: Bool = false, at now: Date) -> Date? {
            ProMembership(
                productID: "safezone_pro_annual", isSharedWithMe: isSharedWithMe,
                isTrial: isTrial, willRenew: willRenew, expirationDate: end
            ).trialReminderDate(now: now, calendar: calendar)
        }
        #expect(reminder(at: now) == date(2027, 1, 2))
        #expect(reminder(willRenew: false, at: now) == nil)
        #expect(reminder(isTrial: false, at: now) == nil)
        #expect(reminder(isSharedWithMe: true, at: now) == nil)
        #expect(reminder(at: date(2027, 1, 3)) == nil)
    }
}
