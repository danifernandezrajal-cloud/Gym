import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreateReviewsRulesThenInvitesTheCrewBeforeShowingToday() {
        let app = XCUIApplication()
        launchFresh(app)

        app.buttons["Start a challenge"].tap()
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
        app.buttons["Create challenge"].tap()
        signInAndName(in: app, provider: "Apple")

        // Right after creating: invite the crew. Sharing says invites aren't live yet.
        XCTAssertTrue(app.staticTexts["Morning Crew"].waitForExistence(timeout: 5))
        app.buttons["Share invite"].tap()
        let notice = app.alerts["Invites aren't available yet"]
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        notice.buttons["OK"].tap()
        app.buttons["I'll invite them later"].tap()

        // A fresh creator sees their own challenge waiting for friends, not the sample crew.
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Invite friends"].exists)
        XCTAssertFalse(app.staticTexts["Madrid Grind"].exists)

        // Nothing has started, so a check-in has nowhere to count yet.
        app.buttons["Check in"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Nothing to check in to yet."].waitForExistence(timeout: 5))
        app.buttons["Got it"].tap()
    }

    func testJoinNeedsTheCodeAndAsksToSignInOnlyAfterImIn() {
        let app = XCUIApplication()
        launchFresh(app)

        app.buttons["Join with an invite"].tap()
        let explore = app.buttons["I'm in"]
        XCTAssertTrue(explore.waitForExistence(timeout: 5))
        XCTAssertFalse(explore.isEnabled)
        let code = app.textFields["Challenge code"]
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(explore.isEnabled)
        explore.tap()
        XCTAssertTrue(app.buttons["Continue with Apple"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Continue with Google"].exists)
        signInAndName(in: app, provider: "Google")
        XCTAssertTrue(app.buttons["Check in"].firstMatch.waitForExistence(timeout: 5))
    }

    func testRoundSwitchesChallengeAndOpensTheVerdict() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.tabBars.buttons["Round"].tap()
        XCTAssertTrue(app.staticTexts["The race"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Rules and history for Madrid Grind"].exists)
        app.buttons["Early Birds"].tap()
        XCTAssertTrue(app.buttons["Rules and history for Early Birds"].waitForExistence(timeout: 5))
        app.buttons["Madrid Grind"].tap()

        app.buttons["See October's verdict"].tap()
        XCTAssertTrue(app.staticTexts["Willy wins October."].waitForExistence(timeout: 5))
        let proposal = app.buttons["Propose November rematch"]
        app.swipeUp()
        XCTAssertFalse(proposal.isEnabled)
        app.buttons["Loser buys coffee for a week"].tap()
        XCTAssertTrue(proposal.isEnabled)
        proposal.tap()
        XCTAssertTrue(app.alerts["Rematch isn't available yet"].waitForExistence(timeout: 5))
        app.alerts.buttons["OK"].tap()
        app.buttons["Close verdict"].tap()

        app.buttons["Rules and history for Madrid Grind"].tap()
        app.buttons["History"].tap()
        XCTAssertTrue(app.buttons["See October's verdict"].waitForExistence(timeout: 5))
    }

    func testRoundCanInviteMoreFriends() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.tabBars.buttons["Round"].tap()
        let invite = app.buttons["Invite friends to Madrid Grind"]
        XCTAssertTrue(invite.waitForExistence(timeout: 5))
        invite.tap()
        XCTAssertTrue(app.staticTexts["Bring someone in."].waitForExistence(timeout: 5))
        app.buttons["Share invite"].tap()
        XCTAssertTrue(app.alerts["Invites aren't available yet"].waitForExistence(timeout: 5))
    }

    func testAChallengeThatHasntStartedShowsTheStartingLine() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.tabBars.buttons["Round"].tap()
        let upcoming = app.buttons["Morning Crew, starts tomorrow"]
        XCTAssertTrue(upcoming.waitForExistence(timeout: 5))
        upcoming.tap()
        XCTAssertTrue(app.staticTexts["The starting line"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Day one is tomorrow."].exists)
        XCTAssertFalse(app.buttons["Nudge Santi"].exists)
        app.buttons["Invite friends"].tap()
        XCTAssertTrue(app.staticTexts["Bring someone in."].waitForExistence(timeout: 5))
    }

    func testNotificationSettingsAreChosenPerKindWithQuietHours() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.tabBars.buttons["You"].tap()
        let row = app.buttons["Notifications"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.staticTexts["Danger zone"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Nudges"].exists)

        let quiet = app.switches["Quiet hours"]
        XCTAssertTrue(quiet.waitForExistence(timeout: 5))
        let wasOn = (quiet.value as? String) == "1"
        quiet.tap()
        XCTAssertNotEqual((quiet.value as? String) == "1", wasOn)
        quiet.tap()
    }

    func testDeletingTheAccountAsksForConfirmationAndStartsOver() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.tabBars.buttons["You"].tap()
        let delete = app.buttons["Delete account"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()

        XCTAssertTrue(app.staticTexts["Delete your account?"].waitForExistence(timeout: 5))
        let confirm = app.buttons["confirm-delete-account"]
        XCTAssertFalse(confirm.isEnabled)

        let field = app.textFields["Type DELETE to confirm"]
        field.tap()
        field.typeText("DELETE")
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()

        XCTAssertTrue(app.buttons["Join with an invite"].waitForExistence(timeout: 5))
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

    func testCheckInIsCameraOnlyWithOnePhoto() {
        let app = XCUIApplication()
        joinSample(in: app)

        app.buttons["Check in"].firstMatch.tap()
        let shutter = app.buttons["Take photo"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Choose from library"].exists)
        XCTAssertFalse(app.buttons["confirm-check-in"].exists)

        // The simulator has no camera, so the shutter uses a sample photo.
        shutter.tap()
        XCTAssertTrue(app.buttons["confirm-check-in"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["One check-in counts in all your challenges: Madrid Grind · Early Birds."].exists)
        app.buttons["confirm-check-in"].tap()
        XCTAssertTrue(app.alerts["Check-in isn't available yet"].waitForExistence(timeout: 5))
    }

    // MARK: Real accounts, against a server in memory

    func testRealJoinSignsInFirstThenShowsTheRulesForTheCode() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        app.buttons["Join with an invite"].tap()
        signInForReal(in: app)

        let code = app.textFields["Challenge code"]
        XCTAssertTrue(code.waitForExistence(timeout: 10))
        code.tap()
        code.typeText("WRONG222")
        XCTAssertTrue(app.staticTexts["That code doesn't exist. Check it with your friend."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["I'm in"].isEnabled)
        code.tap()
        code.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + "FR2END22")
        XCTAssertTrue(app.staticTexts["LUCAS INVITED YOU"].waitForExistence(timeout: 10))
        app.buttons["I'm in"].tap()

        // Only the real challenge shows, with no example history.
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Lucas"].exists)
        XCTAssertFalse(app.staticTexts["Madrid Grind"].exists)

        app.tabBars.buttons["You"].tap()
        XCTAssertTrue(app.staticTexts["1 challenge starting soon"].waitForExistence(timeout: 10))
        app.buttons["Sign out"].tap()
        XCTAssertTrue(app.buttons["Join with an invite"].waitForExistence(timeout: 10))
    }

    func testRealCreateShowsTheServersCode() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        app.buttons["Start a challenge"].tap()
        XCTAssertTrue(app.staticTexts["How often will you show up?"].waitForExistence(timeout: 10))
        app.buttons["Continue"].tap()
        app.buttons["Continue"].tap()
        let stake = app.textFields["Reward or forfeit description"]
        XCTAssertTrue(stake.waitForExistence(timeout: 10))
        stake.tap()
        stake.typeText("Loser buys dinner\n")
        app.buttons["Continue"].tap()
        let name = app.textFields["Challenge name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Night Crew\n")
        app.buttons["Create challenge"].tap()
        signInForReal(in: app)

        XCTAssertTrue(app.staticTexts["NEWC2DE3"].waitForExistence(timeout: 10)
                      || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'NEWC2DE3'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Go back"].exists)
        app.buttons["Go to my challenge"].tap()
        XCTAssertTrue(app.buttons["Invite friends"].waitForExistence(timeout: 10))
    }

    private func signInForReal(in app: XCUIApplication) {
        let apple = app.buttons["Continue with Apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Continue with Google"].exists)
        apple.tap()
        let name = app.textFields["Your name"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap()
        name.typeText("Dani\n")
        app.buttons["Continue"].tap()
    }

    private func joinSample(in app: XCUIApplication) {
        launchFresh(app)
        app.buttons["Join with an invite"].tap()
        let code = app.textFields["Challenge code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["I'm in"].tap()
        signInAndName(in: app, provider: "Apple")
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 5))
    }

    private func launchFresh(_ app: XCUIApplication) {
        app.launchArguments.append("-reset-demo-for-ui-tests")
        app.launch()
        XCTAssertTrue(app.buttons["Join with an invite"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["All in.\nTogether."].exists)
    }

    /// Sign-in is not available yet: the alert lets the person keep exploring with a local name.
    private func signInAndName(in app: XCUIApplication, provider: String) {
        let signIn = app.buttons["Continue with \(provider)"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 5))
        signIn.tap()
        let alert = app.alerts["Sign-in isn't available yet"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Keep exploring"].tap()
        let name = app.textFields["Your name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Dani")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Continue"].tap()
    }
}
