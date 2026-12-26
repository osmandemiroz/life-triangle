//
//  ReviewPromptPolicyTests.swift
//  life-triangleTests
//
//  When SafeZone AR may ask for an App Store rating: only after finishing
//  something, never soon after Earthquake Mode or the SafeZone Pro screen, at
//  most once per version.
//

import Foundation
import Testing
@testable import life_triangle

struct ReviewPromptPolicyTests {

    private typealias State = ReviewPromptPolicy.State
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let hour: TimeInterval = 60 * 60
    private let day: TimeInterval = 24 * 60 * 60

    private func ask(_ state: State, after moment: ReviewMoment = .drillCompleted, version: String = "1.0") -> Bool {
        ReviewPromptPolicy.shouldAsk(after: moment, state: state, now: now, version: version)
    }

    @Test func asksAfterEnoughFinishedMoments() {
        #expect(ask(State(momentCount: 3)))
        #expect(ask(State(momentCount: 5), after: .fixCompleted))
        #expect(ask(State(momentCount: 3), after: .protectionSpotFound))
    }

    @Test func waitsUntilTheAppHasBeenUsedForReal() {
        #expect(!ask(State(momentCount: 1)))
        #expect(!ask(State(momentCount: 2)))
    }

    @Test func neverAsksOverResultsOrASimulation() {
        #expect(!ask(State(momentCount: 10), after: .roomAnalyzed))
        #expect(!ask(State(momentCount: 10), after: .simulationFinished))
    }

    @Test func neverAsksForOpeningTheApp() {
        #expect(!ask(State(momentCount: 10), after: .returnedAnotherDay))
        // Coming back can't reach the threshold by itself.
        #expect(ReviewPromptPolicy.countedReturnDays < ReviewPromptPolicy.momentsBeforeAsking)
    }

    @Test func keepsItsDistanceFromTheProScreen() {
        #expect(!ask(State(momentCount: 5, lastProScreenDate: now.addingTimeInterval(-60))))
        #expect(ask(State(momentCount: 5, lastProScreenDate: now.addingTimeInterval(-11 * 60))))
    }

    @Test func staysQuietForDaysAfterEarthquakeMode() {
        #expect(!ask(State(momentCount: 5, lastEarthquakeModeDate: now.addingTimeInterval(-2 * hour))))
        #expect(!ask(State(momentCount: 5, lastEarthquakeModeDate: now.addingTimeInterval(-71 * hour))))
        #expect(ask(State(momentCount: 5, lastEarthquakeModeDate: now.addingTimeInterval(-73 * hour))))
    }

    @Test func asksOncePerVersion() {
        let askedThisVersion = ReviewPromptPolicy.State(momentCount: 9, lastAskDate: now.addingTimeInterval(-200 * day), lastAskVersion: "1.0")
        #expect(!ask(askedThisVersion, version: "1.0"))
        #expect(ask(askedThisVersion, version: "1.1"))
    }

    @Test func leavesMonthsBetweenAsks() {
        let askedRecently = ReviewPromptPolicy.State(momentCount: 9, lastAskDate: now.addingTimeInterval(-30 * day), lastAskVersion: "1.0")
        #expect(!ask(askedRecently, version: "1.1"))
    }
}
