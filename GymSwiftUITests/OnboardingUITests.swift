import XCTest

final class OnboardingUITests: XCTestCase {
    func testCreateReviewsRulesThenInvitesTheCrewBeforeShowingTheChallenge() {
        let app = XCUIApplication()
        launchFresh(app)

        tap(app.buttons["Start a challenge"], until: app.staticTexts["How often will you show up?"])
        app.buttons["5 times per week"].tap()
        tap(app.buttons["Continue"], until: app.buttons["6 weeks"])
        app.buttons["6 weeks"].tap()
        let stake = app.textFields["What last place does"]
        tap(app.buttons["Continue"], until: stake)
        XCTAssertTrue(app.staticTexts["What's on the line?"].exists)
        app.buttons["Picks the plan"].tap()
        type("Buys everyone dinner\n", into: stake)
        let challengeName = app.textFields["Challenge name"]
        tap(app.buttons["Continue"], until: challengeName)
        type("Morning Crew\n", into: challengeName)
        XCTAssertTrue(app.staticTexts["5 visits per week"].exists)
        XCTAssertTrue(app.staticTexts["Winner: Picks the plan · Last place: Buys everyone dinner"].exists)
        tap(app.buttons["Create challenge"], until: app.textFields["Your name"])
        enterName(in: app)

        // Right after creating: invite the crew. Sharing says invites aren't live yet.
        XCTAssertTrue(app.staticTexts["Morning Crew"].waitForExistence(timeout: 5))
        app.buttons["Share invite"].tap()
        let notice = app.alerts["Invites aren't available yet"]
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        notice.buttons["OK"].tap()
        app.buttons["I'll invite them later"].tap()

        // A fresh creator sees their own challenge waiting for friends, not the sample crew.
        XCTAssertTrue(app.buttons["Invite friends"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Challenge: Morning Crew"].exists)
        XCTAssertFalse(app.staticTexts["Madrid Grind"].exists)

        // Nothing has started, so the camera says there is nothing to check in to.
        tap(app.buttons["Check in"].firstMatch, until: app.staticTexts["Nothing to check in to yet."])
    }

    func testAChallengeCanHaveNoWeeklyGoal() {
        let app = XCUIApplication()
        launchFresh(app)

        tap(app.buttons["Start a challenge"], until: app.staticTexts["How often will you show up?"])
        app.buttons["No goal · most visits wins"].tap()
        tap(app.buttons["Continue"], until: app.buttons["4 weeks"])
        let stake = app.textFields["What last place does"]
        tap(app.buttons["Continue"], until: stake)
        type("Buys everyone dinner\n", into: stake)
        let challengeName = app.textFields["Challenge name"]
        tap(app.buttons["Continue"], until: challengeName)
        type("Free Crew\n", into: challengeName)
        XCTAssertTrue(app.staticTexts["Most visits wins"].waitForExistence(timeout: 5))
        tap(app.buttons["Create challenge"], until: app.textFields["Your name"])
        enterName(in: app)

        let notice = app.alerts["Invites aren't available yet"]
        XCTAssertTrue(app.staticTexts["Free Crew"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Most visits wins'")).firstMatch.exists)
        XCTAssertFalse(notice.exists)
        app.buttons["I'll invite them later"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No weekly goal'")).firstMatch
            .waitForExistence(timeout: 5))
    }

    func testJoinNeedsTheCodeAndNeverAsksToSignIn() {
        let app = XCUIApplication()
        launchFresh(app)

        let explore = app.buttons["I'm in"]
        let code = app.textFields["Challenge code"]
        tap(app.buttons["Join with an invite"], until: code)
        XCTAssertFalse(explore.isEnabled)
        type("MADRID24", into: code)
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(explore.isEnabled)
        tap(explore, until: app.textFields["Your name"])
        XCTAssertFalse(app.buttons["Continue with Apple"].exists)
        enterName(in: app)
        XCTAssertTrue(app.buttons["Check in"].firstMatch.waitForExistence(timeout: 5))
    }

    func testTappingSomeoneInTheStandingsShowsTheirStats() {
        let app = XCUIApplication()
        joinSample(in: app)
        XCTAssertTrue(app.staticTexts["Leading the race"].waitForExistence(timeout: 5))

        let leader = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(leader.waitForExistence(timeout: 5))
        XCTAssertTrue(leader.label.contains("this week"))
        tap(leader, until: app.staticTexts["Week by week"])
        // A short card: who, this week and week by week; no tiles or photos.
        XCTAssertTrue(app.staticTexts["This week"].exists)
        XCTAssertFalse(app.staticTexts["Latest check-ins"].exists)
        tap(app.buttons["Done"], until: app.staticTexts["Leading the race"])
        // The last-place line and its nudge left the page: nudging is in each friend's card.
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Nudge '")).firstMatch.exists)

        // A friend's card offers the nudge lines; with example data nothing is sent.
        let friend = app.buttons.matching(NSPredicate(format: "label CONTAINS 'this week' AND NOT label CONTAINS '. You,'")).firstMatch
        tap(friend, until: app.staticTexts["Week by week"])
        // One button opens five lines inside the card, and "Other lines" deals five more.
        let menu = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Nudge '")).firstMatch
        for _ in 0..<4 where !menu.isHittable || menu.frame.maxY > app.frame.maxY - 120 { app.swipeUp() }
        let other = app.buttons["Other lines"]
        tap(menu, until: other)
        XCTAssertEqual(app.buttons.matching(identifier: "nudge-line").count, 5)
        let before = app.buttons.matching(identifier: "nudge-line").firstMatch.label
        other.tap()
        XCTAssertNotEqual(app.buttons.matching(identifier: "nudge-line").firstMatch.label, before)
        tap(app.buttons.matching(identifier: "nudge-line").firstMatch, until: app.alerts["Nudges aren't available yet"])
    }

    func testACancelledChallengeIsExplainedOnce() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running", "-fake-cancelled"]
        app.launch()
        let notice = app.alerts["\u{201C}Beach Crew\u{201D} was cancelled"]
        XCTAssertTrue(notice.waitForExistence(timeout: 10))
        notice.buttons["OK"].tap()
        XCTAssertTrue(app.buttons["Nudge Lucas"].exists || app.buttons.matching(NSPredicate(format: "label CONTAINS 'Lucas' AND label CONTAINS 'this week'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    func testNudgingAFriendFromTheirCard() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running"]
        app.launch()
        let lucas = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Lucas' AND label CONTAINS 'this week'")).firstMatch
        XCTAssertTrue(lucas.waitForExistence(timeout: 10))
        let menu = app.buttons["Nudge Lucas"]
        tap(lucas, until: menu)
        for _ in 0..<4 where !menu.isHittable || menu.frame.maxY > app.frame.maxY - 120 { app.swipeUp() }
        let line = app.buttons.matching(identifier: "nudge-line").firstMatch
        tap(menu, until: line)
        let sent = app.descendants(matching: .any)["Nudged Lucas."]
        tap(line, until: sent)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }

    func testTheNameSwitchesChallengeAndOpensTheVerdict() {
        let app = XCUIApplication()
        joinSample(in: app)

        pick("Early Birds", in: app)
        pick("Madrid Grind", in: app)
        XCTAssertTrue(app.staticTexts["Leading the race"].waitForExistence(timeout: 5))

        tap(app.buttons["challenge-select"], until: app.buttons["Rules & history"])
        tap(app.buttons["Rules & history"], until: app.buttons["History"])
        tap(app.buttons["History"], until: app.buttons["See October's verdict"])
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
        let close = app.buttons["Close verdict"]
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        tap(app.buttons["Back"], until: app.staticTexts["Leading the race"])
    }

    func testTheChallengeCanInviteMoreFriends() {
        let app = XCUIApplication()
        joinSample(in: app)

        pick("Madrid Grind", in: app)
        let invite = app.buttons["Invite friends to Madrid Grind"]
        XCTAssertTrue(invite.waitForExistence(timeout: 5))
        tap(invite, until: app.staticTexts["Bring someone in."])
        app.buttons["Share invite"].tap()
        XCTAssertTrue(app.alerts["Invites aren't available yet"].waitForExistence(timeout: 5))
    }

    func testAChallengeThatHasntStartedShowsTheStartingLine() {
        let app = XCUIApplication()
        joinSample(in: app)

        pick("Morning Crew · Starts tomorrow", in: app)
        XCTAssertTrue(app.staticTexts["Day one is tomorrow."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Nudge Santi"].exists)
        app.buttons["Invite friends"].tap()
        XCTAssertTrue(app.staticTexts["Bring someone in."].waitForExistence(timeout: 5))
    }

    func testAppearanceIsChosenInYou() {
        let app = XCUIApplication()
        joinSample(in: app)
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Appearance'")).firstMatch
        tap(app.buttons["You"], until: picker)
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

        app.buttons["You"].tap()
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

        app.buttons["You"].tap()
        let delete = app.buttons["Delete account"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        delete.tap()

        XCTAssertTrue(app.staticTexts["Delete your account?"].waitForExistence(timeout: 5))
        let confirm = app.buttons["confirm-delete-account"]
        XCTAssertFalse(confirm.isEnabled)

        let field = app.textFields["Type DELETE to confirm"]
        type("DELETE", into: field)
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()

        XCTAssertTrue(app.buttons["Join with an invite"].waitForExistence(timeout: 5))
    }

    func testHoldingAMessageReportsIt() {
        let app = XCUIApplication()
        joinSample(in: app)
        pick("Madrid Grind", in: app)
        tap(app.buttons["Chat"], until: app.textFields["Message Madrid Grind"])
        let message = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'see you there at 7'")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        // To the end of the chat, so the message isn't under the box for typing.
        for _ in 0..<3 { app.swipeUp() }
        message.press(forDuration: 1.2)
        let report = app.buttons["Report"]
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        report.tap()
        tap(app.buttons["Spam"], until: app.alerts["Reporting and blocking aren't available yet"])
    }

    func testBlockingAFriendFromTheirCard() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running"]
        app.launch()
        let lucas = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Lucas' AND label CONTAINS 'this week'")).firstMatch
        XCTAssertTrue(lucas.waitForExistence(timeout: 10))
        let more = app.buttons["More for Lucas"]
        tap(lucas, until: more)
        XCTAssertTrue(app.buttons["Nudge Lucas"].exists)
        tap(more, until: app.buttons["Block Lucas"])
        tap(app.buttons["Block Lucas"], until: app.buttons["Block"])
        app.buttons["Block"].tap()
        let blocked = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'blocked'")).firstMatch
        XCTAssertTrue(blocked.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Nudge Lucas"].exists, "no nudging someone you blocked")
        tap(more, until: app.buttons["Unblock Lucas"])
        app.buttons["Unblock Lucas"].tap()
        XCTAssertTrue(app.buttons["Nudge Lucas"].waitForExistence(timeout: 5))
    }

    func testTheChatOpensOnItsOwnScreen() {
        let app = XCUIApplication()
        joinSample(in: app)

        pick("Madrid Grind", in: app)
        let field = app.textFields["Message Madrid Grind"]
        tap(app.buttons["Chat"], until: field)
        // The chat has its own screen: no menu and no camera over it.
        XCTAssertFalse(app.buttons["Check in"].firstMatch.exists)
        XCTAssertFalse(app.buttons["Send message"].isEnabled)
        type("On my way", into: field)
        app.buttons["Send message"].tap()
        XCTAssertTrue(app.alerts["Chat isn't available yet"].waitForExistence(timeout: 5))
    }

    func testSwipingFromTheLeftEdgeLeavesTheChat() {
        let app = XCUIApplication()
        joinSample(in: app)

        pick("Madrid Grind", in: app)
        let field = app.textFields["Message Madrid Grind"]
        tap(app.buttons["Chat"], until: field)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(app.buttons["Check in"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(field.exists)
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

    func testRealJoinAsksForANameThenShowsTheRulesForTheCode() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        tap(app.buttons["Join with an invite"], until: app.textFields["Your name"])
        let code = app.textFields["Challenge code"]
        nameForReal(in: app, until: code)

        XCTAssertTrue(code.waitForExistence(timeout: 10))
        type("WRONG222", into: code)
        XCTAssertTrue(app.staticTexts["That code doesn't exist. Check it with your friend."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["I'm in"].isEnabled)
        type(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8) + "FR2END22", into: code)
        XCTAssertTrue(app.staticTexts["LUCAS INVITED YOU"].waitForExistence(timeout: 10))
        app.buttons["I'm in"].tap()

        // Only the real challenge shows, with no example history.
        XCTAssertTrue(app.buttons["Invite friends"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Madrid Grind"].exists)

        tap(app.buttons["Check in"].firstMatch, until: app.staticTexts["Nothing to check in to yet."])
        tap(app.buttons["Got it"], until: app.buttons["Invite friends"])
        tap(app.buttons["You"], until: app.buttons["Sign out"])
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

    func testAnInviteLinkAsksForANameThenShowsTheRules() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-open-link", "https://allingym.github.io/join/#FR2END22"]
        app.launch()
        XCTAssertTrue(app.textFields["Your name"].waitForExistence(timeout: 10))
        let invited = app.staticTexts["LUCAS INVITED YOU"]
        nameForReal(in: app, until: invited)
        XCTAssertFalse(app.textFields["Challenge code"].exists, "nothing to type")
        // What they're signing up for, before "I'm in".
        XCTAssertTrue(app.staticTexts["Starts tomorrow"].exists)
        XCTAssertTrue(app.staticTexts["Nobody can leave once it starts"].exists)
        app.buttons["I'm in"].tap()
        XCTAssertTrue(app.buttons["Invite friends"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["You're invited."].exists)
    }

    func testAnInviteLinkForMyOwnChallengeJustOpensIt() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running", "-open-link", "https://allingym.github.io/join/#FR2END22"]
        app.launch()
        XCTAssertTrue(app.buttons["Challenge: Real Crew"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["You're invited."].waitForExistence(timeout: 2))
    }

    func testAnUnknownInviteLinkSaysSoInsideTheApp() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running", "-open-link", "https://allingym.github.io/join/#WRONG222"]
        app.launch()
        XCTAssertTrue(app.staticTexts["That code doesn't exist. Check it with your friend."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["I'm in"].isEnabled)
        tap(app.buttons["Go back"], until: app.buttons["Challenge: Real Crew"])
    }

    func testRealCreateShowsTheServersCode() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        tap(app.buttons["Start a challenge"], until: app.staticTexts["How often will you show up?"])
        tap(app.buttons["Continue"], until: app.staticTexts["How long is the challenge?"])
        let stake = app.textFields["What last place does"]
        tap(app.buttons["Continue"], until: stake)
        type("Buys everyone dinner\n", into: stake)
        let name = app.textFields["Challenge name"]
        tap(app.buttons["Continue"], until: name)
        type("Night Crew\n", into: name)
        tap(app.buttons["Create challenge"], until: app.textFields["Your name"])
        nameForReal(in: app, until: app.buttons["Go to my challenge"])

        XCTAssertTrue(app.staticTexts["NEWC2DE3"].waitForExistence(timeout: 10)
                      || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'NEWC2DE3'")).firstMatch.exists)
        XCTAssertFalse(app.buttons["Go back"].exists)
        tap(app.buttons["Go to my challenge"], until: app.buttons["Invite friends"])
    }

    func testTappingCreateTwiceMakesOneChallenge() {
        let app = XCUIApplication()
        app.launchArguments += ["-fake-backend", "-fake-running"]
        app.launch()
        tap(app.buttons["challenge-select"], until: app.buttons["New challenge"])
        tap(app.buttons["New challenge"], until: app.staticTexts["How often will you show up?"])
        tap(app.buttons["Continue"], until: app.staticTexts["How long is the challenge?"])
        tap(app.buttons["Continue"], until: app.buttons["Does a dare"])
        app.buttons["Does a dare"].tap()
        let name = app.textFields["Challenge name"]
        tap(app.buttons["Continue"], until: name)
        type("Twice\n", into: name)
        app.buttons["Create challenge"].doubleTap()

        let invite = app.staticTexts["Bring someone in."]
        XCTAssertTrue(invite.waitForExistence(timeout: 15))
        for _ in 0..<3 where invite.exists {
            app.swipeDown(velocity: .fast)
            if invite.waitForNonExistence(timeout: 5) { break }
        }
        let made = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Twice'"))
        tap(app.buttons["challenge-select"], until: made.firstMatch)
        XCTAssertEqual(made.count, 1)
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
        close(with: done)

        // One visit a day: the camera says so until tomorrow.
        let doneForToday = app.staticTexts["You're done for today."]
        tap(app.buttons["Check in"].firstMatch, until: doneForToday)
        close(with: app.buttons["Got it"])

        tap(app.buttons["Chat"], until: post)
        let message = app.textFields["Message Real Crew"]
        type("See you tomorrow\n", into: message)
        let sent = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'See you tomorrow'")).firstMatch
        XCTAssertTrue(sent.waitForExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        let react = app.buttons["Add a reaction"]
        for _ in 0..<4 where !react.isHittable { app.swipeUp() }
        let fire = app.buttons["🔥"]
        tap(react, until: fire)
        tap(fire, until: app.buttons["🔥 1"])
        // Another one takes its place.
        tap(react, until: app.buttons["👏"])
        tap(app.buttons["👏"], until: app.buttons["👏 1"])
        XCTAssertFalse(app.buttons["🔥 1"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testRealChallengeCanBeLeftBeforeItStarts() {
        let app = XCUIApplication()
        app.launchArguments.append("-fake-backend")
        app.launch()
        tap(app.buttons["Join with an invite"], until: app.textFields["Your name"])
        let code = app.textFields["Challenge code"]
        nameForReal(in: app, until: code)
        type("FR2END22", into: code)
        XCTAssertTrue(app.staticTexts["LUCAS INVITED YOU"].waitForExistence(timeout: 10))
        tap(app.buttons["I'm in"], until: app.buttons["Invite friends"])
        let leave = app.buttons["Leave challenge"]
        XCTAssertTrue(leave.waitForExistence(timeout: 10))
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
        // What each one gets or owes is next to their name.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Last place' AND label CONTAINS 'Buys everyone dinner'")).firstMatch.exists
                      || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Last place' AND label CONTAINS 'Buys everyone dinner'")).firstMatch.exists)
        let rematch = app.buttons["Start a rematch"]
        XCTAssertTrue(rematch.waitForExistence(timeout: 10))
        for _ in 0..<4 where !rematch.isHittable { app.swipeUp() }
        // Straight to the new round's starting line: it starts today, as soon as a friend is in.
        tap(rematch, until: app.buttons["Invite friends"])
        XCTAssertTrue(app.staticTexts["Day one is the day a friend joins."].exists)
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

    /// Closes what covers the page. What's behind it already exists, so only its own button going away counts.
    private func close(with button: XCUIElement, line: UInt = #line) {
        for attempt in 1...3 {
            if button.exists, button.isHittable { button.tap() }
            if button.waitForNonExistence(timeout: 8) { return }
            print("\(button) needed another tap, attempt \(attempt)")
        }
        XCTFail("\(button) didn't close the screen", line: line)
    }

    /// Types once the field really has the keyboard: on a busy Mac the first tap can get lost.
    private func type(_ text: String, into field: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(field.waitForExistence(timeout: 20), line: line)
        for _ in 0..<4 {
            if field.isHittable { field.tap() }
            let focused = expectation(for: NSPredicate(format: "hasKeyboardFocus == true"), evaluatedWith: field)
            if XCTWaiter.wait(for: [focused], timeout: 6) == .completed { return field.typeText(text) }
        }
        XCTFail("\(field) never got the keyboard", line: line)
    }

    private func nameForReal(in app: XCUIApplication, until next: XCUIElement) {
        XCTAssertFalse(app.buttons["Continue with Apple"].exists)
        let name = app.textFields["Your name"]
        type("Dani\n", into: name)
        tap(app.buttons["Continue"], until: next)
    }

    private func joinSample(in app: XCUIApplication) {
        launchFresh(app)
        let code = app.textFields["Challenge code"]
        tap(app.buttons["Join with an invite"], until: code)
        type("MADRID24", into: code)
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        tap(app.buttons["I'm in"], until: app.textFields["Your name"])
        enterName(in: app)
        XCTAssertTrue(app.buttons["challenge-select"].waitForExistence(timeout: 20))
    }

    /// Picks a challenge from the menu under its name, at the top of the page.
    private func pick(_ item: String, in app: XCUIApplication, line: UInt = #line) {
        let option = app.buttons[item]
        tap(app.buttons["challenge-select"], until: option, line: line)
        option.tap()
        XCTAssertTrue(app.buttons["Challenge: \(item.components(separatedBy: " · ")[0])"].waitForExistence(timeout: 15), line: line)
    }

    private func launchFresh(_ app: XCUIApplication) {
        app.launchArguments.append("-reset-demo-for-ui-tests")
        app.launch()
        XCTAssertTrue(app.buttons["Join with an invite"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["All in.\nTogether."].exists)
    }

    private func enterName(in app: XCUIApplication) {
        let name = app.textFields["Your name"]
        type("Dani", into: name)
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        let next = app.buttons["Continue"]
        tap(next, until: app.descendants(matching: .button).matching(
            NSPredicate(format: "identifier == 'challenge-select' OR label == 'Share invite'")).firstMatch)
    }
}
