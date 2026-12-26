//
//  SeasonalEventTests.swift
//  life-triangleTests
//
//  App Store events: the link on the card opens the right event, the dates
//  match App Store Connect, and only what's done while an event runs counts.
//

import Foundation
import Testing
@testable import life_triangle

@MainActor
struct SeasonalEventTests {

    private let event = SeasonalEvent.newYear2027
    private let day: TimeInterval = 24 * 60 * 60

    private func progress(tests: [Date] = [], secured: [Date] = [], drill: Date? = nil) -> SeasonalEventProgress {
        SeasonalEventProgress(event: event, roomTests: tests, securedItems: secured, lastDrill: drill)
    }

    @Test func opensFromItsAppStoreLinkOnly() throws {
        #expect(SeasonalEvent.event(for: try #require(URL(string: "safezonear://event/new-year-2027"))) == event)
        for other in ["safezonear://event/unknown", "safezonear://event", "safezonear://room/new-year-2027", "https://event/new-year-2027"] {
            #expect(SeasonalEvent.event(for: try #require(URL(string: other))) == nil, "\(other)")
        }
    }

    /// These instants are also entered in App Store Connect, which allows at most 31 days.
    @Test func runsWhenAppStoreConnectSaysItDoes() throws {
        #expect(event.start == (try Date("2027-01-04T08:00:00Z", strategy: .iso8601)))
        #expect(event.end == (try Date("2027-02-01T08:00:00Z", strategy: .iso8601)))
        #expect(event.phase(at: event.start.addingTimeInterval(-1)) == .upcoming)
        #expect(event.phase(at: event.start) == .running)
        #expect(event.phase(at: event.end) == .ended)
        #expect(SeasonalEvent.current(at: event.start.addingTimeInterval(-7 * day)) == event)
        #expect(SeasonalEvent.current(at: event.end) == nil)
    }

    @Test func countsOnlyWhatIsDoneWhileItRuns() {
        let before = event.start.addingTimeInterval(-day)
        let during = event.start.addingTimeInterval(3 * day)
        #expect(progress(tests: [before], secured: [event.end], drill: before).doneSteps.isEmpty)
        #expect(progress(tests: [before, during]).doneSteps == [.shakeTest])
        #expect(progress(secured: [during], drill: during).doneSteps == [.secure, .drill])
        let all = progress(tests: [during], secured: [during], drill: during)
        #expect(all.isComplete)
        #expect(all.fraction == 1)
        #expect(!progress(tests: [during], drill: during).isComplete)
    }

    @Test func aLinkLeadsHomeWithoutLosingAnotherTabsPlace() {
        let router = AppRouter()
        router.selectedTab = .prepare
        router.push(.checklist)
        #expect(!router.isShowingEvent)
        router.showEvent(event)
        #expect(router.selectedTab == .home)
        #expect(router.path == [.seasonalEvent(event)])
        #expect(router.isShowingEvent)
        #expect(router.paths[.prepare] == [.checklist])
    }
}
