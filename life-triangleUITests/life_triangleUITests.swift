//
//  life_triangleUITests.swift
//  life-triangleUITests
//
//  End-to-end checks of the flows a first-time user depends on. Each launch
//  uses a throwaway in-memory store and English, so runs are independent.
//

import XCTest

final class life_triangleUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(onboardingDone: Bool, sampleRoom: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        // Flags carry explicit values so UserDefaults' "-key value" argument parsing doesn't
        // swallow the next argument.
        app.launchArguments = [
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
            "-inMemoryStore", "YES",
            "-resetDefaults", "YES",
        ]
        if onboardingDone {
            app.launchArguments += ["-hasCompletedOnboarding", "YES"]
        }
        if sampleRoom {
            app.launchArguments += ["-sampleRoom", "YES"]
        }
        app.launch()
        return app
    }

    @MainActor
    func testOnboardingLeadsToHomeAndEarthquakeModeOpensInOneTap() throws {
        let app = launch(onboardingDone: false)

        let primary = app.buttons["onboarding.primaryButton"]
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        // Advance page by page until the final acknowledgement button appears. (TabView keeps
        // neighboring pages in the accessibility tree, so page text alone isn't a reliable signal.)
        let finalLabel = NSPredicate(format: "label BEGINSWITH 'I Understand'")
        for _ in 0..<4 where !finalLabel.evaluate(with: primary) {
            primary.tap()
            _ = XCTWaiter.wait(for: [expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: primary)], timeout: 2)
        }
        XCTAssertTrue(finalLabel.evaluate(with: primary))
        primary.tap()

        let earthquakeButton = app.buttons["home.earthquakeButton"]
        XCTAssertTrue(earthquakeButton.waitForExistence(timeout: 5))
        earthquakeButton.tap()

        XCTAssertTrue(app.buttons["Shaking Has Stopped"].waitForExistence(timeout: 3))
        app.buttons["earthquake.close"].tap()
        XCTAssertTrue(earthquakeButton.waitForExistence(timeout: 3))
    }

    @MainActor
    func testGuidesAreReachableFromHome() throws {
        let app = launch(onboardingDone: true)
        let guide = app.buttons["Life Triangle or Drop, Cover, Hold On?, What to do during shaking, and why"]
        app.swipeUp()
        XCTAssertTrue(guide.waitForExistence(timeout: 5))
        guide.tap()
        XCTAssertTrue(app.staticTexts["Why it isn't recommended"].waitForExistence(timeout: 3))
    }

    #if DEBUG
    /// Uses the DEBUG-only sample room, since the Simulator can't run RoomPlan.
    @MainActor
    func testSampleRoomShowsVerdictAndQuestions() throws {
        let app = launch(onboardingDone: true, sampleRoom: true)

        let room = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Living Room'")).firstMatch
        XCTAssertTrue(room.waitForExistence(timeout: 5))
        room.tap()

        XCTAssertTrue(app.staticTexts["Almost there"].waitForExistence(timeout: 5))
        app.buttons["Answer 6 questions"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["0 of 6 answered"].waitForExistence(timeout: 5))
    }
    #endif
}
