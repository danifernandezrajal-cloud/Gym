import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreatePreviewReviewsRulesBeforeShowingToday() {
        let app = XCUIApplication()
        reachChoice(in: app)

        app.buttons["Create a challenge, preview"].tap()
        app.buttons["Preview challenge setup"].tap()
        XCTAssertTrue(app.staticTexts["How often will you show up?"].waitForExistence(timeout: 5))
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

        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Check in"].firstMatch.exists)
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
        XCTAssertTrue(app.buttons["Check in"].firstMatch.waitForExistence(timeout: 5))
    }

    func testRoundSwitchesChallengeAndOpensRematchPreview() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.tabBars.buttons["Round"].tap()
        XCTAssertTrue(app.staticTexts["The race"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Rules and history for Madrid Grind"].exists)
        app.buttons["Early Birds"].tap()
        XCTAssertTrue(app.buttons["Rules and history for Early Birds"].waitForExistence(timeout: 5))
        app.buttons["Madrid Grind"].tap()

        app.buttons["Rules and history for Madrid Grind"].tap()
        app.buttons["History"].tap()
        app.buttons["Explore monthly rematch"].tap()
        XCTAssertTrue(app.staticTexts["Willy wins October!"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3 days to the finish line"].exists)
        let proposal = app.buttons["Preview November's rematch"]
        XCTAssertFalse(proposal.isEnabled)
        let stake = app.textFields["Next round social stake"]
        stake.tap()
        stake.typeText("Winner picks brunch")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.swipeUp()
        XCTAssertTrue(proposal.isEnabled)
        proposal.tap()
        XCTAssertTrue(app.alerts["Rematch preview only"].waitForExistence(timeout: 5))
    }

    func testLatestCheckInOpensTheChallengeChat() {
        let app = XCUIApplication()
        joinSample(in: app)

        let latest = app.buttons["Willy checked in, 4/4. Open the chat"]
        XCTAssertTrue(latest.waitForExistence(timeout: 5))
        latest.tap()
        XCTAssertTrue(app.staticTexts["The chat"].waitForExistence(timeout: 5))
        let field = app.textFields["Message Madrid Grind"]
        app.swipeUp()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Send message"].isEnabled)
        field.tap()
        field.typeText("On my way")
        app.buttons["Send message"].tap()
        XCTAssertTrue(app.alerts["Chat isn't available yet"].waitForExistence(timeout: 5))
    }

    func testCheckInNeedsAPhotoAndCountsForEveryChallenge() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.buttons["Check in"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["One photo counts in all your challenges: Madrid Grind · Early Birds."]
            .waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["confirm-check-in"].isEnabled)
        XCTAssertTrue(app.buttons["Choose photo"].exists)
    }

    private func joinSample(in app: XCUIApplication) {
        reachChoice(in: app)
        app.buttons["Join a challenge, preview"].tap()
        app.buttons["Preview invitation"].tap()
        let code = app.textFields["Challenge code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Explore Madrid Grind sample"].tap()
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
    }

    private func reachChoice(in app: XCUIApplication) {
        app.launchArguments.append("-reset-demo-for-ui-tests")
        app.launch()
        let start = app.buttons["Get started"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["All in.\nTogether."].exists)
        start.tap()
        let name = app.textFields["Your name"]
        if !name.waitForExistence(timeout: 8), start.exists {
            start.tap()
        }
        XCTAssertTrue(name.waitForExistence(timeout: 8))
        name.tap()
        let focusedName = app.textFields.matching(NSPredicate(
            format: "label == %@ AND hasKeyboardFocus == 1", "Your name"
        )).firstMatch
        if !focusedName.waitForExistence(timeout: 3) {
            name.tap()
        }
        XCTAssertTrue(focusedName.waitForExistence(timeout: 5))
        name.typeText("Dani")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Continue"].tap()
    }
}
