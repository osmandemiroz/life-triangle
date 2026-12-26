//
//  SeasonalEvent.swift
//  life-triangle
//
//  A time-limited challenge that's also published as an In-App Event on the
//  App Store: three steps to finish between two dates. Its card on the App
//  Store opens the event screen through a link such as
//  `safezonear://event/new-year-2027`. Every step is free, and progress comes
//  from what the app already records, so nothing has to be ticked off by hand.
//

import Foundation

nonisolated struct SeasonalEvent: Identifiable, Hashable, Sendable {
    enum Phase: Equatable, Sendable {
        case upcoming
        case running
        case ended
    }

    /// Part of the link in App Store Connect. Never change it once the event has been submitted.
    let id: String
    let title: String
    let summary: String
    /// The same instants as in App Store Connect: the event has to happen when its card says.
    let start: Date
    let end: Date

    static let linkScheme = "safezonear"
    static let linkHost = "event"

    /// 4 January to 1 February 2027, midnight in California (08:00 UTC).
    static let newYear2027: SeasonalEvent = {
        var start = Date(timeIntervalSince1970: 1_799_049_600)
        var end = Date(timeIntervalSince1970: 1_801_468_800)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains(LaunchArgument.eventRunning) {
            start = .now.addingTimeInterval(-24 * 60 * 60)
            end = start.addingTimeInterval(28 * 24 * 60 * 60)
        }
        #endif
        return SeasonalEvent(
            id: "new-year-2027",
            title: String(localized: "Earthquake-Ready New Year"),
            summary: String(localized: "Three small steps to start the year in a safer home."),
            start: start,
            end: end
        )
    }()

    static let all: [SeasonalEvent] = [newYear2027]

    /// The event to show on Home: the first one that isn't over.
    static func current(at now: Date) -> SeasonalEvent? {
        all.first { $0.phase(at: now) != .ended }
    }

    /// The event an App Store link points to, or nil for any other link.
    static func event(for url: URL) -> SeasonalEvent? {
        guard url.scheme?.lowercased() == linkScheme, url.host()?.lowercased() == linkHost else { return nil }
        let id = url.lastPathComponent
        return all.first { $0.id == id }
    }

    func phase(at now: Date) -> Phase {
        if now < start { return .upcoming }
        return now < end ? .running : .ended
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }
}

nonisolated enum SeasonalEventStep: Int, CaseIterable, Identifiable, Sendable {
    /// One of the user's own rooms was tested in the earthquake simulator.
    case shakeTest
    /// A fix from the plan, or a Secure Your Home step, was finished.
    case secure
    /// The Drop, Cover, Hold On drill was finished.
    case drill

    var id: Self { self }
}

/// Which steps were done while the event was running.
nonisolated struct SeasonalEventProgress: Equatable, Sendable {
    let doneSteps: Set<SeasonalEventStep>

    init(event: SeasonalEvent, roomTests: [Date], securedItems: [Date], lastDrill: Date?) {
        var done: Set<SeasonalEventStep> = []
        if roomTests.contains(where: event.contains) { done.insert(.shakeTest) }
        if securedItems.contains(where: event.contains) { done.insert(.secure) }
        if let lastDrill, event.contains(lastDrill) { done.insert(.drill) }
        doneSteps = done
    }

    var isComplete: Bool { doneSteps.count == SeasonalEventStep.allCases.count }
    var fraction: Double { Double(doneSteps.count) / Double(SeasonalEventStep.allCases.count) }
}

extension SeasonalEventProgress {
    /// Reads progress from the saved rooms, the home checklist, and the last drill
    /// (`StorageKey.lastDrillDate`; 0 means never).
    @MainActor
    init(event: SeasonalEvent, spaces: [ScannedSpace], checklist: [PreparednessItem], lastDrillTimestamp: Double) {
        self.init(
            event: event,
            roomTests: spaces.compactMap { $0.quakeSummary?.runAt },
            securedItems: spaces.flatMap(\.fixItTasks).compactMap(\.completedAt)
                + checklist.filter { $0.isDone && $0.task?.group == .secureHome }.map(\.updatedAt),
            lastDrill: lastDrillTimestamp > 0 ? Date(timeIntervalSinceReferenceDate: lastDrillTimestamp) : nil
        )
    }
}
