import XCTest

/// The pilot candidates in the ordinary Debug app, on a simulator or an iPhone. The
/// screenshots are kept in the test report for a person to judge.
final class PilotIllustrationUITests: XCTestCase {
    @MainActor
    func testTheGalleryLoadsAllTwentyAndOpensASpeciesPage() {
        let app = launch()
        openPilots(app)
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
        openPilots(app)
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

    /// Every row size, picture and background, on the animals that need the closest look.
    @MainActor
    func testThePresentationControlsChangeTheListAndReset() {
        let app = launch()
        openPilots(app)
        let frame = app.staticTexts["pilotFrameSize"], reset = app.buttons["pilotReset"]
        XCTAssertFalse(reset.isEnabled)
        keep(app, "row-default")
        for (size, text) in [("64 pt", "85 × 64"), ("72 pt", "96 × 72"), ("96 pt", "128 × 96"), ("108 pt", "144 × 108")] {
            choose(app, "pilotRowSize", size)
            XCTAssertTrue(frame.label.contains(text), frame.label)
            keep(app, "row-\(size)")
        }
        for picture in ["A. Thumbnail, 256 px", "B. Display at 512 px", "C. Display, 1,024 px"] {
            choose(app, "pilotRendition", picture)
            Thread.sleep(forTimeInterval: 1)
            keep(app, "picture-\(picture.prefix(1))")
        }
        for background in ["App screen", "Black", "Light grey", "White"] {
            choose(app, "pilotBackground", background)
            keep(app, "background-\(background)")
        }
        XCTAssertTrue(app.buttons["pilot_01"].label.contains("01 ·"), "names stay")
        reset.tap()
        XCTAssertFalse(reset.isEnabled)
        XCTAssertFalse(frame.label.contains("144 × 108"), frame.label)
    }

    @MainActor
    func testFullScreenZoomsMovesOnAndStartsAgain() {
        let app = launch()
        openPilots(app)
        tap(app, app.buttons["pilot_01"])
        tapShown(app, "pilotFullScreen")
        let title = app.staticTexts["pilotInspectorTitle"], reset = app.buttons["pilotResetZoom"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        for number in 1...20 {
            XCTAssertTrue(title.label.hasPrefix(String(format: "%02d ·", number)), title.label)
            if number == 8 { XCTAssertTrue(title.label.hasSuffix("r3"), title.label) }
            Thread.sleep(forTimeInterval: 1)
            keep(app, String(format: "full-screen-%02d", number))
            let picture = app.descendants(matching: .any)["pilotInspectorPicture"].firstMatch
            XCTAssertFalse(reset.isEnabled, "each animal starts unzoomed")
            if number == 1 { picture.pinch(withScale: 3, velocity: 2) } else { picture.doubleTap() }
            XCTAssertTrue(reset.isEnabled)
            keep(app, String(format: "zoomed-%02d", number))
            if number < 20 { app.buttons["pilotInspectorNext"].tap() }
        }
        reset.tap()
        XCTAssertFalse(reset.isEnabled)
        app.buttons["pilotInspectorDone"].tap()
        XCTAssertTrue(app.navigationBars["20 of 20"].waitForExistence(timeout: 10), "the preview follows")
    }

    /// In a notes file of its own, which it leaves empty.
    @MainActor
    func testANoteSurvivesARelaunchAndIsInTheExport() {
        let arguments = ["-pilotIllustrations", "YES", "-pilotReviewFolder", "PilotReviewUITests"]
        var app = launch(arguments)
        openPilots(app)
        tap(app, app.buttons["pilot_02"])
        tapShown(app, "pilotObservation_backgroundProblem")
        // Half written, it waits while the preview is closed and the app is reopened.
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["pilot_02"].waitForExistence(timeout: 5))
        app.terminate()
        app = launch(arguments)
        openPilots(app)
        tap(app, app.buttons["pilot_02"])
        XCTAssertTrue(app.buttons.matching(identifier: "pilotObservation_backgroundProblem").firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons.matching(identifier: "pilotObservation_backgroundProblem").allElementsBoundByIndex.contains { $0.isSelected })
        tapShown(app, "pilotSaveNote")
        XCTAssertTrue(app.descendants(matching: .any)["pilotSavedNote"].firstMatch.waitForExistence(timeout: 5))
        app.terminate()

        app = launch(arguments)
        openPilots(app)
        XCTAssertTrue(app.buttons["pilot_02"].label.contains("note"), app.buttons["pilot_02"].label)
        tap(app, app.buttons["pilotExport"])
        XCTAssertTrue(app.buttons["pilotShare"].waitForExistence(timeout: 10))
        keep(app, "export")
        for _ in 0..<8 where !app.buttons["pilot_02"].isHittable { app.swipeDown() }
        app.buttons["pilot_02"].tap()
        let delete = app.buttons["Delete note"].firstMatch
        for _ in 0..<20 where delete.waitForExistence(timeout: 1) {
            for _ in 0..<6 where !delete.isHittable { app.swipeUp(velocity: .slow) }
            delete.tap()
        }
        XCTAssertFalse(delete.exists)
    }

    /// The new candidates: a batch, a group, a name, and the species that have no picture yet.
    @MainActor
    func testTheCandidatesCanBeFilteredAndSearched() {
        let app = launch()
        tap(app, app.buttons["pilotIllustrationsAction"])
        XCTAssertTrue(app.descendants(matching: .any)["galleryOverview"].firstMatch.waitForExistence(timeout: 20))
        choose(app, "galleryScope", "New candidates")
        XCTAssertTrue(app.staticTexts["galleryCount"].label.hasPrefix("458 of 478"), app.staticTexts["galleryCount"].label)
        choose(app, "galleryBatch", "003")
        XCTAssertTrue(app.buttons["pilot_003-01"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["pilot_01"].exists)
        keep(app, "batch-003")
        tap(app, app.buttons["pilot_003-01"])
        XCTAssertTrue(app.navigationBars["1 of 12"].waitForExistence(timeout: 10))
        keep(app, "candidate-003-01")
        app.buttons["Done"].tap()
        app.buttons["galleryClear"].tap()
        choose(app, "galleryScope", "Species without one")
        XCTAssertTrue(app.staticTexts["4,320 species"].firstMatch.waitForExistence(timeout: 10) || app.staticTexts["4,320 SPECIES"].firstMatch.exists)
        keep(app, "without-an-illustration")
    }

    /// Switched off, the same build looks as it does for divers.
    @MainActor
    func testPilotsCanBeSwitchedOff() {
        let app = launch(["-pilotIllustrations", "NO"])
        tap(app, app.buttons["pilotIllustrationsAction"])
        XCTAssertTrue(app.staticTexts["Unapproved illustrations are switched off."].waitForExistence(timeout: 20))
        keep(app, "switched-off")
    }

    // MARK: Helpers

    /// The review screen with only the twenty pilots listed.
    @MainActor
    private func openPilots(_ app: XCUIApplication) {
        tap(app, app.buttons["pilotIllustrationsAction"])
        XCTAssertTrue(app.descendants(matching: .any)["galleryOverview"].firstMatch.waitForExistence(timeout: 20))
        choose(app, "galleryScope", "Pilots")
        XCTAssertTrue(app.buttons["pilot_01"].waitForExistence(timeout: 20))
    }

    /// The preview keeps its neighbours loaded, so the same button can exist three times.
    @MainActor
    private func tapShown(_ app: XCUIApplication, _ identifier: String) {
        let buttons = app.buttons.matching(identifier: identifier)
        XCTAssertTrue(buttons.firstMatch.waitForExistence(timeout: 10), identifier)
        for _ in 0..<8 {
            if let shown = buttons.allElementsBoundByIndex.first(where: { $0.isHittable }) { shown.tap(); return }
            app.swipeUp(velocity: .slow)
        }
        XCTFail("\(identifier) never came on screen")
    }

    @MainActor
    private func choose(_ app: XCUIApplication, _ menu: String, _ choice: String) {
        let button = app.buttons[menu]
        button.tap()  // scrolls the row of controls to it first
        let item = app.buttons[choice].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 5), choice)
        item.tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5))
    }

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
