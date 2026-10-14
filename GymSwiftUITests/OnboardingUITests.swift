import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreatePreviewReviewsRulesBeforeShowingSampleHome() {
        let app = XCUIApplication()
        reachChoice(in: app)

        app.buttons["Create a challenge, preview"].tap()
        app.buttons["Preview challenge setup"].tap()
        XCTAssertTrue(app.staticTexts["How often are we training?"].waitForExistence(timeout: 5))
        app.buttons["5 times per week"].tap()
        app.buttons["Continue"].tap()
        app.buttons["6 weeks"].tap()
        app.buttons["Continue"].tap()
        XCTAssertTrue(app.staticTexts["What's on the line?"].waitForExistence(timeout: 5))
        let stake = app.textFields["Reward or forfeit description"]
        XCTAssertTrue(stake.waitForExistence(timeout: 5))
        stake.tap()
        stake.typeText("Loser buys dinner")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Continue"].tap()

        let challengeName = app.textFields["Challenge name"]
        XCTAssertTrue(challengeName.waitForExistence(timeout: 5))
        challengeName.tap()
        challengeName.typeText("Morning Crew")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        XCTAssertTrue(app.staticTexts["5 visits per week"].exists)
        app.buttons["Explore Madrid Grind sample"].tap()

        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Demo mode, no real workouts or challenges"].exists)
        XCTAssertTrue(app.buttons["Check in"].exists)
    }

    func testJoinPreviewRequiresSampleCodeAndShowsRules() {
        let app = XCUIApplication()
        reachChoice(in: app)

        app.buttons["Join a challenge, preview"].tap()
        app.buttons["Preview invitation"].tap()
        let explore = app.buttons["Explore Madrid Grind sample"]
        XCTAssertTrue(explore.waitForExistence(timeout: 5))
        XCTAssertFalse(explore.isEnabled)
        let code = app.textFields["Challenge code"]
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(explore.isEnabled)
        explore.tap()
        XCTAssertTrue(app.buttons["Check in"].waitForExistence(timeout: 5))
    }

    private func reachChoice(in app: XCUIApplication) {
        app.launchArguments.append("-reset-demo-for-ui-tests")
        app.launch()
        let start = app.buttons["Get started"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let name = app.textFields["Your name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Dani")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Continue"].tap()
    }
}
