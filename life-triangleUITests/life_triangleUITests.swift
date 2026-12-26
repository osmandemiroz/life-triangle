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

    private func launch(onboardingDone: Bool, sampleRoom: Bool = false, previewPlans: Bool = false, eventRunning: Bool = false) -> XCUIApplication {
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
        if previewPlans {
            app.launchArguments += ["-proPreviewPlans", "YES"]
        }
        if eventRunning {
            app.launchArguments += ["-eventRunning", "YES"]
        }
        app.launch()
        return app
    }

    /// Goes through onboarding and accepts its last page.
    @MainActor
    private func finishOnboarding(_ app: XCUIApplication) {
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
    }

    @MainActor
    func testOnboardingLeadsToHomeAndEarthquakeModeOpensInOneTap() throws {
        let app = launch(onboardingDone: false)

        finishOnboarding(app)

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
    /// The Pro screen introduces itself once after onboarding, and one tap leaves it for Home.
    @MainActor
    func testWelcomeOfferClosesInOneTap() throws {
        let app = launch(onboardingDone: false, previewPlans: true)
        finishOnboarding(app)

        XCTAssertTrue(app.buttons["pro.purchase"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["pro.plan.$rc_annual"].isSelected)
        app.buttons["pro.plan.$rc_lifetime"].tap()
        XCTAssertEqual(app.buttons["pro.purchase"].label, "Get Lifetime Access")

        app.buttons["pro.close"].tap()
        XCTAssertTrue(app.buttons["home.earthquakeButton"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["pro.purchase"].exists)
    }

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

    /// Someone new opens the App Store event's card: onboarding first, then straight to the event,
    /// without the Pro offer in between. A step done during the event ticks itself off.
    @MainActor
    func testEventLinkLeadsThroughOnboardingToTheEvent() throws {
        let app = launch(onboardingDone: false, previewPlans: true, eventRunning: true)
        app.open(try XCTUnwrap(URL(string: "safezonear://event/new-year-2027")))
        finishOnboarding(app)

        let secure = app.buttons["event.step.1"]
        XCTAssertTrue(secure.waitForExistence(timeout: 8))
        XCTAssertEqual(secure.value as? String, "Not done")
        secure.tap()

        let task = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Secure tall furniture to the wall'")).firstMatch
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        task.tap()
        app.navigationBars.buttons.firstMatch.tap()

        XCTAssertTrue(secure.waitForExistence(timeout: 5))
        XCTAssertEqual(secure.value as? String, "Done")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["home.event"].waitForExistence(timeout: 5))
    }
}
