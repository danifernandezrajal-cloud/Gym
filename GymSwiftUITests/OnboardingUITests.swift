import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreatePreviewReviewsRulesBeforeShowingSampleHome() {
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

    func testMonthlyRematchPreviewDoesNotCreateAChallenge() {
        let app = XCUIApplication()
        reachChoice(in: app)
        app.buttons["Join a challenge, preview"].tap()
        app.buttons["Preview invitation"].tap()
        let code = app.textFields["Challenge code"]
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Explore Madrid Grind sample"].tap()

        app.tabBars.buttons["Challenge"].tap()
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
        app.buttons["Open Madrid Grind"].tap()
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
        XCTAssertTrue(app.staticTexts["Your proposed stake: Winner picks brunch. No challenge was created and nobody was invited."].exists)
    }

    func testChallengeSelectionAndCheckInRequirePhoto() {
        let app = XCUIApplication()
        reachChoice(in: app)
        app.buttons["Join a challenge, preview"].tap()
        app.buttons["Preview invitation"].tap()
        let code = app.textFields["Challenge code"]
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Explore Madrid Grind sample"].tap()

        app.tabBars.buttons["Challenge"].tap()
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
        app.buttons["Open Early Birds"].tap()
        XCTAssertTrue(app.staticTexts["Early Birds"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Winner picks the next group outing"].exists)
        app.buttons["All challenges"].tap()
        app.tabBars.buttons["Home"].tap()

        app.buttons["Check in"].tap()
        XCTAssertTrue(app.staticTexts["+ Check in"].waitForExistence(timeout: 5))
        let preview = app.buttons["Preview check-in"]
        XCTAssertFalse(preview.isEnabled)
        app.buttons["Select Early Birds for check-in"].tap()
        XCTAssertFalse(preview.isEnabled)
        XCTAssertTrue(app.buttons["Choose a photo from your library"].exists)
        XCTAssertTrue(app.staticTexts["Demo only · no photo is saved, uploaded or shared. No visit is counted."].exists)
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
