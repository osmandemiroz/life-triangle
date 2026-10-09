//
//  AppRouter.swift
//  life-triangle
//
//  Type-safe navigation for the main stack. The scan flow is several screens
//  deep (setup → scan → review → verify → results), so screens need to
//  replace, return to, and pop back to earlier routes programmatically.
//

import SwiftUI

enum Route: Hashable {
    case scanSetup
    case scan
    case review(ScannedSpace)
    case verify(ScannedSpace)
    case results(ScannedSpace)
    case rooms
    case practice
    case checklist
    case lifeTriangleGuide
    case howToUse
    case settings
    case sources
    case privacy
    case fixItPlan
    case quakeMethod
    #if DEBUG
    case debugSpatial
    #endif
}

@MainActor
@Observable
final class AppRouter {
    var path: [Route] = []

    func push(_ route: Route) {
        path.append(route)
    }

    func popToRoot() {
        path.removeAll()
    }

    /// After a scan is saved, the scanning screens are dropped so Back from Review returns home
    /// rather than to a finished camera session.
    func showNewScan(_ space: ScannedSpace) {
        path = [.review(space)]
    }

    /// Returns to this room's results if they are already on the stack (e.g. the user came from
    /// results to answer more questions); otherwise pushes them.
    func showResults(for space: ScannedSpace) {
        if let index = path.lastIndex(of: .results(space)) {
            path.removeSubrange((index + 1)...)
        } else {
            path.append(.results(space))
        }
    }

    /// Returns to this room's Verify screen if it's already on the stack; otherwise pushes it.
    func showVerify(for space: ScannedSpace) {
        if let index = path.lastIndex(of: .verify(space)) {
            path.removeSubrange((index + 1)...)
        } else {
            path.append(.verify(space))
        }
    }

    /// True when a screen for this room is part of the first-time scan flow rather than opened
    /// later from My Rooms, so it can show step progress.
    func isInScanFlow(_ space: ScannedSpace) -> Bool {
        path.first == .review(space)
    }
}

extension View {
    /// Registers every `Route` destination on the main navigation stack.
    func appRouteDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .scanSetup: CompatibilityCheckView()
            case .scan: RoomScanView()
            case .review(let space): RoomReviewView(space: space)
            case .verify(let space): VerifyHazardsView(space: space)
            case .results(let space): SafetyAnalysisView(space: space)
            case .rooms: MyRoomsView()
            case .practice: PracticeView()
            case .checklist: PrepareHomeChecklistView()
            case .lifeTriangleGuide: LifeTriangleGuideView()
            case .howToUse: HowToUseView()
            case .settings: SettingsView()
            case .sources: SourcesView()
            case .privacy: PrivacyView()
            case .fixItPlan: FixItPlanView()
            case .quakeMethod: QuakeMethodView()
            #if DEBUG
            case .debugSpatial: DebugSpatialView()
            #endif
            }
        }
    }
}
