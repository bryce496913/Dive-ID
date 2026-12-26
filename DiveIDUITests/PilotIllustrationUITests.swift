import XCTest

/// The CX-005 pilot candidates in the ordinary Debug app, on a simulator or an iPhone. The
/// screenshots are kept in the test report for a person to judge.
final class PilotIllustrationUITests: XCTestCase {
    @MainActor
    func testTheGalleryLoadsAllTwentyAndOpensASpeciesPage() {
        let app = launch()
        tap(app, app.buttons["pilotIllustrationsAction"])
        XCTAssertTrue(app.buttons["pilot_01"].waitForExistence(timeout: 20))
        keep(app, "gallery")
        tap(app, app.buttons["pilot_01"])
        for number in 1...20 {
            XCTAssertTrue(app.navigationBars["\(number) of 20"].waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1)
            keep(app, String(format: "preview-%02d", number))
            if number < 20 { app.buttons["Next"].tap() }
        }
        XCTAssertFalse(app.buttons["Next"].isEnabled)
        app.buttons["Done"].tap()
        tap(app, app.buttons["pilotLoadAll"])
        let result = app.staticTexts["pilotLoadResult"]
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'pictures loaded'"), object: result)
        XCTAssertEqual(XCTWaiter().wait(for: [done], timeout: 60), .completed)
        XCTAssertTrue(result.label.hasPrefix("40 of 40"), result.label)
        XCTAssertFalse(result.label.contains("Failed"), result.label)
        keep(app, "load-check")
    }

    @MainActor
    func testASpeciesPageShowsTheAnimalItsLabelAndItsText() {
        let app = launch()
        tap(app, app.buttons["pilotIllustrationsAction"])
        tap(app, app.buttons["pilot_05"])
        let page = app.buttons["pilotOpenSpecies"].firstMatch
        tap(app, page)
        XCTAssertTrue(app.buttons["toggleSaved"].waitForExistence(timeout: 20))
        let caption = app.staticTexts["speciesIllustrationCaption"]
        XCTAssertTrue(caption.waitForExistence(timeout: 10))
        XCTAssertEqual(caption.label, "AI-generated illustration · Adult male · Pilot 05, not approved")
        XCTAssertTrue(app.staticTexts["Mandarinfish"].exists)
        keep(app, "species-page")
    }

    @MainActor
    func testTheFieldGuideAndSearchShowIllustratedAndPlainSpeciesTogether() {
        let app = launch()
        tap(app, app.buttons["fieldGuideAction"])
        XCTAssertTrue(app.navigationBars["Field Guide"].waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 1)
        keep(app, "field-guide-groups")
        tap(app, app.buttons["fieldGuideGroup_shark"])
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        keep(app, "field-guide-sharks")
    }

    /// Switched off, the same build looks as it does for divers.
    @MainActor
    func testPilotsCanBeSwitchedOff() {
        let app = launch(["-pilotIllustrations", "NO"])
        tap(app, app.buttons["pilotIllustrationsAction"])
        XCTAssertTrue(app.staticTexts["Pilots are switched off."].waitForExistence(timeout: 20))
        keep(app, "switched-off")
    }

    // MARK: Helpers

    @MainActor
    private func launch(_ arguments: [String] = ["-pilotIllustrations", "YES"]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-resetDiveLogForUITests"] + arguments
        app.launch()
        return app
    }

    @MainActor
    private func keep(_ app: XCUIApplication, _ name: String) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "pilot-\(name).png"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    private func tap(_ app: XCUIApplication, _ element: XCUIElement) {
        for _ in 0..<8 where !element.waitForExistence(timeout: 2) || !element.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists, "\(element) missing")
        element.tap()
    }
}
