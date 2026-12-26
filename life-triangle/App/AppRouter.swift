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
    case drawRoom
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
    case emergencyPlan
    case seasonalEvent(SeasonalEvent)
    #if DEBUG
    case debugSpatial
    #endif
}

/// The app's main sections, switched with the floating dock.
enum AppTab: String, CaseIterable, Hashable {
    case home
    case rooms
    case learn
    case prepare

    var title: String {
        switch self {
        case .home: return String(localized: "Home")
        case .rooms: return String(localized: "Rooms")
        case .learn: return String(localized: "Learn")
        case .prepare: return String(localized: "Prepare")
        }
    }

    var symbolName: String {
        switch self {
        case .home: return "house"
        case .rooms: return "square.stack.3d.up"
        case .learn: return "book"
        case .prepare: return "checklist"
        }
    }
}

@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    /// Each tab keeps its own navigation stack, so switching tabs never loses your place.
    var paths: [AppTab: [Route]] = [:]
    /// Routes opened from a card that zooms into the new screen (and shrinks back on Back).
    private(set) var zoomedRoutes: Set<Route> = []

    /// The selected tab's navigation stack.
    var path: [Route] {
        get { paths[selectedTab] ?? [] }
        set {
            paths[selectedTab] = newValue
            zoomedRoutes.formIntersection(Set(paths.values.flatMap { $0 }))
        }
    }

    func path(for tab: AppTab) -> Binding<[Route]> {
        Binding(
            get: { self.paths[tab] ?? [] },
            set: { newValue in
                self.paths[tab] = newValue
                self.zoomedRoutes.formIntersection(Set(self.paths.values.flatMap { $0 }))
            }
        )
    }

    func push(_ route: Route) {
        path.append(route)
    }

    /// Pushes a route that grows out of the card that was tapped.
    func zoom(to route: Route) {
        zoomedRoutes.insert(route)
        path.append(route)
    }

    func isZoomed(_ route: Route) -> Bool { zoomedRoutes.contains(route) }

    func popToRoot() {
        path.removeAll()
    }

    /// Adds a room from anywhere: it happens in the Rooms tab, where the room will be saved. Devices
    /// with LiDAR scan it; the rest go straight to drawing it.
    func startScan() {
        selectedTab = .rooms
        paths[.rooms] = [CompatibilityChecker.canScanRooms ? .scanSetup : .drawRoom]
    }

    /// Opens an event from its App Store card. It lands on Home's own stack, so Back leads to Home
    /// and nothing open in another tab is lost. During onboarding it waits there until Home appears.
    func showEvent(_ event: SeasonalEvent) {
        selectedTab = .home
        paths[.home] = [.seasonalEvent(event)]
    }

    /// True while an event opened from the App Store is what Home shows first.
    var isShowingEvent: Bool {
        if case .seasonalEvent = paths[.home]?.first { return true }
        return false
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

/// The namespace a tab's cards and the screens they open share for zoom transitions.
extension EnvironmentValues {
    @Entry var zoomNamespace: Namespace.ID?
}

extension View {
    /// Marks a card as the place a route's screen zooms out of.
    @ViewBuilder
    func zoomSource(for route: Route) -> some View {
        modifier(ZoomSourceModifier(route: route))
    }

    /// Registers every `Route` destination on a tab's navigation stack.
    func appRouteDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            ZoomDestination(route: route) {
                RouteView(route: route)
            }
        }
    }
}

private struct ZoomSourceModifier: ViewModifier {
    let route: Route
    @Environment(\.zoomNamespace) private var namespace

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: route, in: namespace) { source in
                source.clipShape(.rect(cornerRadius: Metrics.cardRadius, style: .continuous))
            }
        } else {
            content
        }
    }
}

/// Applies the zoom transition only when the route was opened from a card that can zoom.
private struct ZoomDestination<Content: View>: View {
    let route: Route
    @ViewBuilder var content: Content
    @Environment(AppRouter.self) private var router
    @Environment(\.zoomNamespace) private var namespace

    var body: some View {
        if let namespace, router.isZoomed(route) {
            content.navigationTransition(.zoom(sourceID: route, in: namespace))
        } else {
            content
        }
    }
}

private struct RouteView: View {
    let route: Route

    var body: some View {
            switch route {
            case .scanSetup: CompatibilityCheckView()
            case .scan: RoomScanView()
            case .drawRoom: DrawRoomView()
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
            case .emergencyPlan: EmergencyPlanView()
            case .seasonalEvent(let event): SeasonalEventView(event: event)
            #if DEBUG
            case .debugSpatial: DebugSpatialView()
            #endif
            }
    }
}
