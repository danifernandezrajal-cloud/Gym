import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreateReviewsRulesThenInvitesTheCrewBeforeShowingToday() {
        let app = XCUIApplication()
        launchFresh(app)

        tap(app.buttons["Start a challenge"], until: app.staticTexts["How often will you show up?"])
        app.buttons["5 times per week"].tap()
        tap(app.buttons["Continue"], until: app.buttons["6 weeks"])
        app.buttons["6 weeks"].tap()
        let stake = app.textFields["Reward or forfeit description"]
        tap(app.buttons["Continue"], until: stake)
        XCTAssertTrue(app.staticTexts["What's on the line?"].exists)
        stake.tap()
        stake.typeText("Loser buys dinner\n")
        let challengeName = app.textFields["Challenge name"]
        tap(app.buttons["Continue"], until: challengeName)
        challengeName.tap()
        challengeName.typeText("Morning Crew\n")
        XCTAssertTrue(app.staticTexts["5 visits per week"].exists)
        tap(app.buttons["Create challenge"], until: app.buttons["Continue with Apple"])
        signInAndName(in: app, provider: "Apple")

        // Right after creating: invite the crew. Sharing says invites aren't live yet.
        XCTAssertTrue(app.staticTexts["Morning Crew"].waitForExistence(timeout: 5))
        app.buttons["Share invite"].tap()
        let notice = app.alerts["Invites aren't available yet"]
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        notice.buttons["OK"].tap()
        app.buttons["I'll invite them later"].tap()

        // A fresh creator sees their own challenge waiting for friends, not the sample crew.
        XCTAssertTrue(app.buttons["Invite friends"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["What happens next"].exists)
        XCTAssertFalse(app.staticTexts["Madrid Grind"].exists)

        // Nothing has started, so there is nothing to check in to.
        XCTAssertFalse(app.buttons["Check in"].firstMatch.exists)
    }

    func testJoinNeedsTheCodeAndAsksToSignInOnlyAfterImIn() {
        let app = XCUIApplication()
        launchFresh(app)

        let explore = app.buttons["I'm in"]
        let code = app.textFields["Challenge code"]
        tap(app.buttons["Join with an invite"], until: code)
        XCTAssertFalse(explore.isEnabled)
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(explore.isEnabled)
        tap(explore, until: app.buttons["Continue with Apple"])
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

    func testAppearanceIsChosenInYou() {
        let app = XCUIApplication()
        joinSample(in: app)
        XCTAssertTrue(app.buttons["Check in"].firstMatch.exists)
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Appearance'")).firstMatch
        tap(app.tabBars.buttons["You"], until: picker)
        // Checking in belongs to Today and Round.
        XCTAssertTrue(app.buttons["Check in"].firstMatch.waitForNonExistence(timeout: 5))
        for _ in 0..<4 where !picker.isHittable { app.swipeUp() }
        let dark = app.buttons["Dark"]
        tap(picker, until: dark)
        dark.tap()
        let chosen = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Dark' OR value CONTAINS 'Dark'")).firstMatch
        XCTAssertTrue(chosen.waitForExistence(timeout: 10))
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
        tap(shutter, until: app.buttons["confirm-check-in"])
        XCTAssertTrue(app.staticTexts["One check-in counts in all your challenges: Madrid Grind · Early Birds."].exists)
        tap(app.buttons["confirm-check-in"], until: app.alerts["Check-in isn't available yet"])
    }

    // MARK: Real accounts, against a server in memory

    func testRealJoinSignsInFirstThenShowsTheRulesForTheCode() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        tap(app.buttons["Join with an invite"], until: app.buttons["Continue with Apple"])
        let code = app.textFields["Challenge code"]
        signInForReal(in: app, until: code)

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
        XCTAssertTrue(app.buttons["Invite friends"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Madrid Grind"].exists)

        XCTAssertFalse(app.buttons["Check in"].firstMatch.exists)
        tap(app.tabBars.buttons["You"], until: app.buttons["Sign out"])
        XCTAssertFalse(app.staticTexts["Rounds won"].exists)
        // The simulator has no camera, so the photo menu offers only the library here.
        let library = app.buttons["Choose from library"]
        tap(app.buttons["Choose profile photo"], until: library)
        XCTAssertFalse(app.buttons["Take photo"].exists)
        let cancel = app.buttons["Cancel"]
        tap(library, until: cancel)
        for _ in 0..<3 where cancel.exists {
            cancel.tap()
            if cancel.waitForNonExistence(timeout: 8) { break }
        }
        XCTAssertFalse(cancel.exists)
        tap(app.buttons["Sign out"], until: app.buttons["Join with an invite"])
    }

    func testRealCreateShowsTheServersCode() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        tap(app.buttons["Start a challenge"], until: app.staticTexts["How often will you show up?"])
        tap(app.buttons["Continue"], until: app.staticTexts["How long is the challenge?"])
        let stake = app.textFields["Reward or forfeit description"]
        tap(app.buttons["Continue"], until: stake)
        stake.tap()
        stake.typeText("Loser buys dinner\n")
        let name = app.textFields["Challenge name"]
        tap(app.buttons["Continue"], until: name)
        name.tap()
        name.typeText("Night Crew\n")
        tap(app.buttons["Create challenge"], until: app.buttons["Continue with Apple"])
        signInForReal(in: app, until: app.buttons["Go to my challenge"])

        XCTAssertTrue(app.staticTexts["NEWC2DE3"].waitForExistence(timeout: 10)
                      || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'NEWC2DE3'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Go back"].exists)
        tap(app.buttons["Go to my challenge"], until: app.buttons["Invite friends"])
    }

    func testRealCheckInCountsOnceAndShowsInTheChat() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running"]
        app.launch()
        let shutter = app.buttons["Take photo"]
        tap(app.buttons["Check in"].firstMatch, until: shutter)
        let confirm = app.buttons["confirm-check-in"]
        tap(shutter, until: confirm)
        let done = app.buttons["Done"]
        tap(confirm, until: done)
        XCTAssertTrue(app.staticTexts["Checked in."].exists)
        XCTAssertFalse(app.staticTexts["PREVIEW · NOTHING WAS COUNTED"].exists)

        let post = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Dani checked in · 1/4'")).firstMatch
        let latest = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Dani' AND label CONTAINS '1/4'")).firstMatch
        tap(done, until: latest)

        // One visit a day: the button goes away until tomorrow.
        XCTAssertTrue(app.buttons["Check in"].firstMatch.waitForNonExistence(timeout: 10))

        tap(app.tabBars.buttons.element(boundBy: 1), until: app.buttons["Chat"])
        tap(app.buttons["Chat"], until: post)
        let message = app.textFields["Message Real Crew"]
        message.tap()
        message.typeText("See you tomorrow\n")
        let sent = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'See you tomorrow'")).firstMatch
        XCTAssertTrue(sent.waitForExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        let react = app.buttons["Add a reaction"]
        for _ in 0..<4 where !react.isHittable { app.swipeUp() }
        let fire = app.buttons["🔥"]
        tap(react, until: fire)
        tap(fire, until: app.buttons["🔥 1"])
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testRealChallengeCanBeLeftBeforeItStarts() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        tap(app.buttons["Join with an invite"], until: app.buttons["Continue with Apple"])
        let code = app.textFields["Challenge code"]
        signInForReal(in: app, until: code)
        code.tap()
        code.typeText("FR2END22")
        XCTAssertTrue(app.staticTexts["LUCAS INVITED YOU"].waitForExistence(timeout: 10))
        tap(app.buttons["I'm in"], until: app.buttons["Invite friends"])
        let leave = app.buttons["Leave challenge"]
        tap(app.tabBars.buttons["Round"], until: leave)
        for _ in 0..<4 where !leave.isHittable { app.swipeUp() }
        let alert = app.alerts["Leave Real Crew?"]
        tap(leave, until: alert)
        tap(alert.buttons["Leave"], until: app.buttons["Join with an invite"])
    }

    func testRealResultShowsTheWinnerAndStartsARematch() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-finished"]
        app.launch()
        XCTAssertTrue(app.staticTexts["You win."].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Check in"].firstMatch.exists)
        let rematch = app.buttons["Start a rematch"]
        tap(app.buttons["See the result"], until: rematch)
        for _ in 0..<4 where !rematch.isHittable { app.swipeUp() }
        // Straight to the new round's starting line.
        tap(rematch, until: app.staticTexts["The starting line"])
    }

    /// Taps, and taps again only if the screen didn't move on: a tap that lands while an
    /// animation or the keyboard is finishing gets lost.
    private func tap(_ element: XCUIElement, until next: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 20), line: line)
        for _ in 0..<3 {
            if element.exists, element.isHittable { element.tap() }
            if next.waitForExistence(timeout: 8) { return }
        }
        XCTFail("Nothing happened after tapping \(element)", line: line)
    }

    private func signInForReal(in app: XCUIApplication, until next: XCUIElement) {
        XCTAssertFalse(app.buttons["Continue with Google"].exists)
        let name = app.textFields["Your name"]
        tap(app.buttons["Continue with Apple"], until: name)
        name.tap()
        name.typeText("Dani\n")
        tap(app.buttons["Continue"], until: next)
    }

    private func joinSample(in app: XCUIApplication) {
        launchFresh(app)
        let code = app.textFields["Challenge code"]
        tap(app.buttons["Join with an invite"], until: code)
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        tap(app.buttons["I'm in"], until: app.buttons["Continue with Apple"])
        signInAndName(in: app, provider: "Apple")
        XCTAssertTrue(app.staticTexts["Your challenges"].waitForExistence(timeout: 20))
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
        let alert = app.alerts["Sign-in isn't available yet"]
        tap(signIn, until: alert)
        let name = app.textFields["Your name"]
        tap(alert.buttons["Keep exploring"], until: name)
        name.tap()
        name.typeText("Dani")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        app.buttons["Continue"].tap()
    }
}
