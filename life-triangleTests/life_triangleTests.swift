//
//  life_triangleTests.swift
//  life-triangleTests
//
//  Navigation rules for the multi-screen scan flow.
//

import Testing
@testable import life_triangle

@MainActor
struct AppRouterTests {

    private let space = ScannedSpace(name: "Room", isLidarScan: true, scanQuality: .good)

    @Test func newScanReplacesTheScanningScreens() {
        let router = AppRouter()
        router.path = [.scanSetup, .scan]
        router.showNewScan(space)
        #expect(router.path == [.review(space)])
        #expect(router.isInScanFlow(space))
    }

    @Test func showResultsReturnsToExistingResultsInsteadOfStacking() {
        let router = AppRouter()
        router.path = [.results(space), .verify(space)]
        router.showResults(for: space)
        #expect(router.path == [.results(space)])
        #expect(!router.isInScanFlow(space))
    }

    @Test func showResultsPushesWhenNotOnStack() {
        let router = AppRouter()
        router.path = [.review(space), .verify(space)]
        router.showResults(for: space)
        #expect(router.path == [.review(space), .verify(space), .results(space)])
    }

    @Test func popToRootClearsThePath() {
        let router = AppRouter()
        router.path = [.rooms, .results(space)]
        router.popToRoot()
        #expect(router.path.isEmpty)
    }
}
