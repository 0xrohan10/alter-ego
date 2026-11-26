import XCTest

final class KioskTests: XCTestCase {
    @MainActor func testPrinterPickerPresentsAboveSettings() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["Settings and print jobs"].tap()
        app.buttons["Choose AirPrint printer"].tap()
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        cancel.tap()
        XCTAssertTrue(app.navigationBars["Settings & jobs"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
    }
    @MainActor func testKeychainConfigurationAndTypedFactNavigation() throws {
        #if !targetEnvironment(simulator)
        throw XCTSkip("Credential tests run only on a dedicated simulator, never the event iPad.")
        #else
        let app = XCUIApplication()
        app.launch()
        app.buttons["Settings and print jobs"].tap()
        XCTAssertTrue(app.navigationBars["Settings & jobs"].waitForExistence(timeout: 5))
        guard !app.buttons["Remove key"].exists else {
            throw XCTSkip("Do not replace an existing event key.")
        }
        var savedFixtureKey = false
        defer {
            if savedFixtureKey {
                app.terminate(); app.launch()
                app.buttons["Settings and print jobs"].tap()
                app.buttons["Remove key"].tap()
                app.popovers.buttons["Remove key"].tap()
            }
        }
        let key = app.secureTextFields["Enter dedicated event key"]
        key.tap(); key.typeText("test-fixture-not-a-real-api-key")
        app.buttons["Save key"].tap()
        guard app.buttons["Remove key"].waitForExistence(timeout: 5) else {
            XCTFail("Keychain save failed: \(app.debugDescription)"); return
        }
        savedFixtureKey = true
        app.buttons["Done"].tap()
        let name = app.textFields["Your first name"]
        name.tap(); name.typeText("Alex")
        app.buttons["Begin"].tap()
        let fact = app.textFields["I collect mechanical watches…"]
        XCTAssertTrue(fact.waitForExistence(timeout: 5))
        fact.tap(); fact.typeText("I collect watches")
        app.buttons["Next: selfie"].tap()
        XCTAssertTrue(app.buttons["Take a selfie"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Create my alter ego"].isEnabled)
        // No guest is submitted and no API request is made.
        app.buttons["Settings and print jobs"].tap()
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
        XCTAssertTrue(app.textFields["Your first name"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Begin"].isEnabled)
        app.buttons["Settings and print jobs"].tap()
        XCTAssertTrue(app.navigationBars["Settings & jobs"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.secureTextFields["Enter dedicated event key"].exists)
        XCTAssertTrue(app.buttons["Choose AirPrint printer"].exists)
        XCTAssertFalse(app.buttons["Test print · calibration card"].isEnabled)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.textFields["Your first name"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Settings and print jobs"].exists)
    }
}
