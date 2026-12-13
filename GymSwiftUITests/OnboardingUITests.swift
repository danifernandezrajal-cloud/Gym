import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreatePreviewReviewsRulesBeforeShowingSampleHome() {
        let app = XCUIApplication()
        reachChoice(in: app)

        app.buttons["Create a challenge"].tap()
        app.buttons["Set up challenge"].tap()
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
        app.buttons["Let's go"].tap()

        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Check in"].exists)
    }

    func testJoinPreviewRequiresSampleCodeAndShowsRules() {
        let app = XCUIApplication()
        reachChoice(in: app)

        app.buttons["Join a challenge"].tap()
        app.buttons["Enter invite code"].tap()
        let explore = app.buttons["Join Madrid Grind"]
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
        app.buttons["Join a challenge"].tap()
        app.buttons["Enter invite code"].tap()
        let code = app.textFields["Challenge code"]
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Join Madrid Grind"].tap()

        app.tabBars.buttons["Challenge"].tap()
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
        app.buttons["Open Madrid Grind"].tap()
        app.buttons["History"].tap()
        app.buttons["Explore monthly rematch"].tap()
        XCTAssertTrue(app.staticTexts["Willy wins October!"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3 days to the finish line"].exists)
        let proposal = app.buttons["Propose November's rematch"]
        XCTAssertFalse(proposal.isEnabled)
        let stake = app.textFields["Next round social stake"]
        stake.tap()
        stake.typeText("Winner picks brunch")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.swipeUp()
        XCTAssertTrue(proposal.isEnabled)
        proposal.tap()
        XCTAssertTrue(app.alerts["Not sent yet"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Your proposed stake: Winner picks brunch. Sending rematch proposals to your crew is coming soon."].exists)
    }

    func testChallengeSelectionAndCheckInRequirePhoto() {
        let app = XCUIApplication()
        reachChoice(in: app)
        app.buttons["Join a challenge"].tap()
        app.buttons["Enter invite code"].tap()
        let code = app.textFields["Challenge code"]
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Join Madrid Grind"].tap()

        app.tabBars.buttons["Challenge"].tap()
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
        app.buttons["Open Early Birds"].tap()
        XCTAssertTrue(app.staticTexts["Early Birds"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Winner picks the next group outing"].exists)
        app.buttons["All challenges"].tap()
        app.tabBars.buttons["Home"].tap()

        app.buttons["Check in"].tap()
        XCTAssertTrue(app.staticTexts["+ Check in"].waitForExistence(timeout: 5))
        let preview = app.buttons["Confirm check-in"]
        XCTAssertFalse(preview.isEnabled)
        app.buttons["Select Early Birds for check-in"].tap()
        XCTAssertFalse(preview.isEnabled)
        XCTAssertTrue(app.buttons["Choose a photo from your library"].exists)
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
