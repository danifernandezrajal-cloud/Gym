import XCTest

/// Walks the demo app and saves PNGs for the CI screenshot workflow.
/// Runs only when SCREENSHOT_DIR is set (via TEST_RUNNER_SCREENSHOT_DIR).
final class ScreenshotTourUITests: XCTestCase {
    private var outputDir: URL?
    private var index = 0

    override func setUpWithError() throws {
        continueAfterFailure = true
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else {
            throw XCTSkip("SCREENSHOT_DIR not set; screenshot tour only runs in CI")
        }
        outputDir = URL(fileURLWithPath: dir)
        try FileManager.default.createDirectory(at: outputDir!, withIntermediateDirectories: true)
    }

    func testScreenshotTour() {
        let app = XCUIApplication()
        app.launchArguments.append("-reset-demo-for-ui-tests")
        app.launch()

        let start = app.buttons["Get started"]
        _ = start.waitForExistence(timeout: 15)
        snap(app, "welcome")
        start.tap()

        let name = app.textFields["Your name"]
        if !name.waitForExistence(timeout: 8), start.exists { start.tap() }
        _ = name.waitForExistence(timeout: 8)
        snap(app, "name")
        name.tap()
        let focusedName = app.textFields.matching(NSPredicate(
            format: "label == %@ AND hasKeyboardFocus == 1", "Your name"
        )).firstMatch
        if !focusedName.waitForExistence(timeout: 3) { name.tap() }
        _ = focusedName.waitForExistence(timeout: 5)
        name.typeText("Dani")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        let join = app.buttons["Join a challenge, preview"]
        for _ in 0..<3 where !join.exists {
            app.buttons["Continue"].firstMatch.tap()
            _ = join.waitForExistence(timeout: 5)
        }
        snap(app, "choice")
        app.buttons["Join a challenge, preview"].tap()
        app.buttons["Preview invitation"].tap()
        let code = app.textFields["Challenge code"]
        _ = code.waitForExistence(timeout: 5)
        code.tap()
        code.typeText("MADRID24")
        if app.keyboards.buttons["Done"].exists { app.keyboards.buttons["Done"].tap() }
        _ = app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5)
        snap(app, "join-invitation")
        app.buttons["Explore Madrid Grind sample"].tap()

        _ = app.buttons["Check in"].waitForExistence(timeout: 8)
        snap(app, "home")

        app.tabBars.buttons["Challenge"].tap()
        _ = app.staticTexts["Your challenges"].waitForExistence(timeout: 5)
        snap(app, "challenges")
        app.buttons["Open Madrid Grind"].tap()
        sleep(1)
        snap(app, "challenge-detail")
        if app.buttons["History"].exists {
            app.buttons["History"].tap()
            sleep(1)
            snap(app, "challenge-history")
        }

        app.tabBars.buttons["You"].tap()
        sleep(1)
        snap(app, "profile")

        app.tabBars.buttons["Home"].tap()
        app.buttons["Check in"].tap()
        _ = app.staticTexts["+ Check in"].waitForExistence(timeout: 5)
        snap(app, "check-in")
    }

    private func snap(_ app: XCUIApplication, _ label: String) {
        sleep(1)
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = label
        attachment.lifetime = .keepAlways
        add(attachment)
        index += 1
        guard let outputDir else { return }
        let file = outputDir.appendingPathComponent(String(format: "%02d-%@.png", index, label))
        try? shot.pngRepresentation.write(to: file)
    }
}
