import XCTest

final class KioskTests: XCTestCase {
    @MainActor func testPortraitAndLandscapeKeyboardKeepActionVisible() {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        app.launch()
        screenshot("Portrait welcome", app: app)
        let name = app.textFields["First name"]
        name.tap(); name.typeText("Alex")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(app.buttons["Next"].frame.maxY, app.keyboards.firstMatch.frame.minY)
        screenshot("Portrait keyboard", app: app)
        XCUIDevice.shared.orientation = .faceUp
        XCUIDevice.shared.orientation = .landscapeLeft
        let landscape = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.windows.firstMatch.frame.width > app.windows.firstMatch.frame.height
        }, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [landscape], timeout: 5), .completed)
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(app.buttons["Next"].frame.maxY, app.keyboards.firstMatch.frame.minY)
        screenshot("Landscape keyboard", app: app)
        app.terminate(); app.launch()
        screenshot("Landscape welcome", app: app)
    }
    @MainActor func testTestModeSurvivesRelaunchAndCanBeTurnedOff() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Settings"].tap()
        let toggle = app.switches["Test mode"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        if toggle.value as? String != "1" { toggle.switches.firstMatch.tap() }
        XCTAssertTrue(waitForValue("1", of: toggle))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["TEST MODE"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(app.staticTexts["TEST MODE"].waitForExistence(timeout: 5))
        app.buttons["Settings"].tap()
        XCTAssertEqual(app.switches["Test mode"].value as? String, "1")
        app.switches["Test mode"].switches.firstMatch.tap()
        XCTAssertTrue(waitForValue("0", of: app.switches["Test mode"]))
        app.buttons["Done"].tap()
        XCTAssertFalse(app.staticTexts["TEST MODE"].exists)
    }
    @MainActor func testPrinterPickerPresentsAboveSettings() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        reveal(app.buttons["Choose printer"], in: app)
        app.buttons["Choose printer"].tap()
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        cancel.tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
    }
    @MainActor func testKeychainConfigurationAndTypedFactNavigation() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Credential tests run only on a dedicated simulator, never the event iPad.")
        #else
        let app = XCUIApplication()
        app.launch()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        guard !app.buttons["Remove key"].exists else {
            throw XCTSkip("Do not replace an existing event key.")
        }
        var savedFixtureKey = false
        defer {
            if savedFixtureKey {
                app.terminate(); app.launch()
                app.buttons["Settings"].tap()
                app.buttons["Remove key"].tap()
                app.popovers.buttons["Remove key"].tap()
            }
        }
        let key = app.secureTextFields["Paste your OpenAI API key"]
        key.tap(); key.typeText("test-fixture-not-a-real-api-key")
        app.buttons["Save key"].tap()
        guard app.buttons["Remove key"].waitForExistence(timeout: 5) else {
            XCTFail("Keychain save failed: \(app.debugDescription)"); return
        }
        savedFixtureKey = true
        app.buttons["Done"].tap()
        let name = app.textFields["First name"]
        name.tap(); name.typeText("Alex")
        app.buttons["Next"].tap()
        let fact = app.textFields["Or type your fact"]
        XCTAssertTrue(fact.waitForExistence(timeout: 5))
        fact.tap(); fact.typeText("I collect watches")
        app.buttons["Next"].tap()
        XCTAssertTrue(app.buttons["Take a selfie"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Create my card"].isEnabled)
        // No guest is submitted and no API request is made.
        app.buttons["Settings"].tap()
        app.buttons["Remove key"].tap()
        app.popovers.buttons["Remove key"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Not configured")).firstMatch.waitForExistence(timeout: 5))
        savedFixtureKey = false
        app.buttons["Done"].tap()
        #endif
    }
    @MainActor func testWelcomeAndSettingsRemainAvailableWithoutCredentials() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.textFields["First name"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["Paste your OpenAI API key"].exists)
        reveal(app.buttons["Choose printer"], in: app)
        XCTAssertTrue(app.buttons["Choose printer"].exists)
        reveal(app.buttons["Test print"], in: app)
        XCTAssertFalse(app.buttons["Test print"].isEnabled)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.textFields["First name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Settings"].exists)
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<4 {
            if element.exists && element.isHittable { return }
            app.collectionViews.firstMatch.swipeUp()
        }
    }
    private func waitForValue(_ value: String, of element: XCUIElement) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)], timeout: 5) == .completed
    }
    @MainActor private func screenshot(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }
}
