import XCTest

/// The visual builder from Home to matches and back, without typing.
final class VisualIdentificationUITests: XCTestCase {
    @MainActor
    private func open(extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-selectedDiveRegion", "global"] + extra
        app.launch()
        let action = app.buttons["visualAction"]
        XCTAssertTrue(action.waitForExistence(timeout: 15))
        for _ in 0..<4 where !action.isHittable { app.swipeUp() }
        action.tap()
        XCTAssertTrue(app.buttons["visual_animal_fish"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 12) {
        for _ in 0..<swipes where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(element.exists && element.isHittable, "\(element)")
    }

    @MainActor
    func testFromHomeToMatchesASpeciesAndBackKeepsTheChoices() {
        let app = open()
        XCTAssertFalse(app.buttons["visualSearch"].isEnabled, "nothing chosen yet")
        app.buttons["visual_animal_fish"].tap()
        XCTAssertTrue(app.buttons["visual_animal_fish"].isSelected)
        XCTAssertTrue(app.buttons["visualSearch"].isEnabled)
        let shape = app.buttons["visualSection_shape"]
        reveal(shape, in: app); shape.tap()
        let tall = app.buttons["visual_shape_tall"]
        reveal(tall, in: app); tall.tap()
        let yellow = app.buttons["visualColor_body_yellow"]
        reveal(yellow, in: app); yellow.tap()

        app.buttons["visualSearch"].tap()
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'result_'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["resultsVisualChoices"].exists)
        for _ in 0..<4 where !first.isHittable { app.swipeUp() }
        first.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let change = app.buttons["changeVisual"]
        XCTAssertTrue(change.waitForExistence(timeout: 5))
        for _ in 0..<4 where !change.isHittable { app.swipeDown() }
        change.tap()
        XCTAssertTrue(app.buttons["visualColor_body_yellow"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["visualColor_body_yellow"].isSelected)
    }

    @MainActor
    func testClearAllAndUndo() {
        let app = open()
        app.buttons["visual_animal_shark"].tap()
        let clear = app.buttons["visualClearAll"]
        for _ in 0..<3 where !clear.isHittable { app.swipeDown() }
        clear.tap()
        XCTAssertFalse(app.buttons["visual_animal_shark"].isSelected)
        XCTAssertFalse(app.buttons["visualSearch"].isEnabled)
        app.buttons["visualUndoClear"].tap()
        XCTAssertTrue(app.buttons["visual_animal_shark"].isSelected)
    }

    /// Every tile is full size and inside the screen at the largest text size.
    @MainActor
    func testTilesFitAtTheLargestTextSize() {
        let app = open(extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        let width = app.windows.firstMatch.frame.width
        for tile in app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'visual_animal_'")).allElementsBoundByIndex {
            XCTAssertGreaterThanOrEqual(tile.frame.height, 44, tile.label)
            XCTAssertGreaterThanOrEqual(tile.frame.minX, 0); XCTAssertLessThanOrEqual(tile.frame.maxX, width, tile.label)
        }
        XCTAssertTrue(app.buttons["visualSearch"].isHittable)
    }
}
