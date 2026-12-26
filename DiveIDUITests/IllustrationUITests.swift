import XCTest

/// Species illustrations on screen, using the test shapes in DiveIDTests/Fixtures (a Debug
/// build reads them from DIVEID_TEST_ILLUSTRATIONS). Simulator only: an iPhone can't see the
/// Mac's files. Each step keeps a screenshot for a person to look at.
final class IllustrationUITests: XCTestCase {
    // UUIDs print in upper case.
    private let tang = "00000000-0000-0000-0000-000000000003"
    private let seahorse = "B21F6B66-E27F-53F5-A189-2B64882A888F"
    private let moray = "8EF8C40C-4B53-5A1A-8168-31BA296605A8"
    private let parrotfish = "00000000-0000-0000-0000-000000000005"
    private let undrawn = "FC213EFF-6BA6-53AB-B288-F6E654299E68"  // Queen Angelfish

    /// What divers see today.
    @MainActor
    func testWithNoIllustrationsPagesStartWithTheName() {
        let app = launch(nil, ["-pilotIllustrations", "NO"])
        openSpecies(app, group: "fish", named: "Holacanthus ciliaris", id: undrawn)
        XCTAssertFalse(app.descendants(matching: .any)["speciesIllustration"].exists)
        XCTAssertFalse(app.staticTexts["speciesIllustrationCaption"].exists)
        XCTAssertTrue(app.staticTexts["Queen Angelfish"].isHittable)
        keep(app, "none-species-page")
    }

    @MainActor
    func testEveryShapeIsShownWholeAndLabelled() throws {
        let folder = try fixtures()
        for (name, id, group, query) in [("landscape", tang, "fish", "Acanthurus coeruleus"), ("portrait", seahorse, "seahorse", "Hippocampus kuda"),
                                         ("elongated", moray, "eel", "Gymnothorax favagineus"), ("phase", parrotfish, "fish", "Sparisoma viride")] {
            let app = launch(folder)
            openSpecies(app, group: group, named: query, id: id)
            let picture = app.descendants(matching: .any)["speciesIllustration"]
            XCTAssertTrue(picture.waitForExistence(timeout: 10), name)
            let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label BEGINSWITH 'Illustration of'"), object: picture)
            XCTAssertEqual(XCTWaiter().wait(for: [loaded], timeout: 10), .completed, "\(name) never loaded: \(picture.label)")
            let caption = app.staticTexts["speciesIllustrationCaption"].label
            XCTAssertEqual(caption, name == "phase" ? "AI-generated illustration · Adult, initial phase" : "AI-generated illustration")
            keep(app, "\(name)-species-page")
            app.terminate()
        }
    }

    /// Some species drawn, most not, at the ordinary and the largest text size.
    @MainActor
    func testListsWithPartialCoverage() throws {
        let folder = try fixtures()
        for size in ["UICTContentSizeCategoryL", "UICTContentSizeCategoryAccessibilityXXXL"] {
            let app = launch(folder, ["-UIPreferredContentSizeCategoryName", size])
            keep(app, "partial-groups-\(size)")
            openGroup(app, "seahorse", filter: "seahorse")
            let row = app.buttons["fieldGuideSpecies_\(seahorse)"]
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            XCTAssertTrue(row.label.hasSuffix(", illustrated"), row.label)
            keep(app, "partial-species-\(size)")
            app.terminate()
        }
    }

    /// A lost or damaged file leaves an ordinary page, with no error for the diver.
    @MainActor
    func testADamagedPictureLeavesAnOrdinaryPage() throws {
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.copyItem(at: fixtures(), to: copy)
        addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
        let display = copy.appendingPathComponent("display")
        for file in try FileManager.default.contentsOfDirectory(at: display, includingPropertiesForKeys: nil) { try Data("damaged".utf8).write(to: file) }
        let app = launch(copy)
        openSpecies(app, group: "seahorse", named: "Hippocampus kuda", id: seahorse)
        XCTAssertTrue(app.buttons["toggleSaved"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["speciesIllustration"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["speciesIllustrationCaption"].exists)
        keep(app, "damaged-species-page")
    }

    // MARK: Helpers

    private func fixtures() throws -> URL {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("DiveIDTests/Fixtures/Illustrations", isDirectory: true)
        try XCTSkipUnless(FileManager.default.fileExists(atPath: folder.path), "The test shapes are on the Mac; run this in the simulator")
        return folder
    }

    @MainActor
    private func launch(_ illustrations: URL? = nil, _ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-resetDiveLogForUITests"] + arguments
        if let illustrations { app.launchEnvironment["DIVEID_TEST_ILLUSTRATIONS"] = illustrations.path }
        app.launch()
        tap(app, app.buttons["fieldGuideAction"])
        XCTAssertTrue(app.navigationBars["Field Guide"].waitForExistence(timeout: 10))
        // The region is remembered between tests.
        tap(app, app.buttons["fieldGuideRegion"])
        let all = app.buttons["All regions"].firstMatch
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        all.tap()
        XCTAssertTrue(all.waitForNonExistence(timeout: 5))
        return app
    }

    @MainActor
    private func openGroup(_ app: XCUIApplication, _ group: String, filter: String) {
        tap(app, app.buttons["fieldGuideGroup_\(group)"])
        let field = app.searchFields.firstMatch
        if !field.waitForExistence(timeout: 5) { app.swipeDown(velocity: .slow) }
        tap(app, field)
        field.typeText(filter)
    }

    @MainActor
    private func openSpecies(_ app: XCUIApplication, group: String, named filter: String, id: String) {
        openGroup(app, group, filter: filter)
        tap(app, app.buttons["fieldGuideSpecies_\(id)"])
        XCTAssertTrue(app.buttons["toggleSaved"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func keep(_ app: XCUIApplication, _ name: String) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "illustrations-\(name).png"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    private func tap(_ app: XCUIApplication, _ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element) missing")
        for _ in 0..<8 where !element.isHittable { app.swipeUp(velocity: .slow) }
        var frame = element.frame
        for _ in 0..<12 {
            Thread.sleep(forTimeInterval: 0.25)
            if element.frame == frame { break }
            frame = element.frame
        }
        element.tap()
    }
}
