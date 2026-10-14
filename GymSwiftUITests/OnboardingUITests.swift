import XCTest

final class OnboardingUITests: XCTestCase {
    func testPreviewOnboardingReachesHomeWithoutCreatingAnAccount() {
        let app = XCUIApplication()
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

        let create = app.buttons["Create a challenge, preview"]
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()
        app.buttons["Explore sample challenge"].tap()

        XCTAssertTrue(app.staticTexts["Madrid Grind"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Demo mode, no real workouts or challenges"].exists)
        XCTAssertTrue(app.buttons["Check in"].exists)
    }
}
