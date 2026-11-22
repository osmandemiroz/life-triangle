//
//  AppStateTests.swift
//  life-triangleTests
//
//  How the widget, Siri, and the quick action ask Earthquake Mode for a
//  phase and a check-in, and that each request is acted on only once.
//

import Testing
@testable import life_triangle

@MainActor
struct AppStateTests {

    @Test func openingEarthquakeModeAsksForDuringShaking() {
        let state = AppState()
        state.openEarthquakeMode()

        #expect(state.isEarthquakeModePresented)
        #expect(state.requestedPhase == .during)
        #expect(state.requestedCheckIn == nil)
    }

    @Test func checkInOpensTheAfterTabWithThatStatus() {
        let state = AppState()
        state.startCheckIn(.needHelp)

        #expect(state.isEarthquakeModePresented)
        #expect(state.requestedPhase == .after)
        #expect(state.requestedCheckIn == .needHelp)
    }

    @Test func requestsAreActedOnOnce() {
        let state = AppState()
        state.startCheckIn(.safe)

        #expect(state.takeRequestedPhase() == .after)
        #expect(state.takeRequestedPhase() == nil)
        #expect(state.takeRequestedCheckIn() == .safe)
        #expect(state.takeRequestedCheckIn() == nil)
    }

    @Test func laterCheckInReplacesAnEarlierOne() {
        let state = AppState()
        state.startCheckIn(.safe)
        state.startCheckIn(.needHelp)

        #expect(state.takeRequestedCheckIn() == .needHelp)
    }

    /// Opening Earthquake Mode for the shaking drops a check-in that hasn't started, so it can't
    /// pop up later when the user switches to the After tab.
    @Test func plainOpenDropsAPendingCheckIn() {
        let state = AppState()
        state.startCheckIn(.safe)
        state.openEarthquakeMode()

        #expect(state.requestedPhase == .during)
        #expect(state.requestedCheckIn == nil)
    }
}
