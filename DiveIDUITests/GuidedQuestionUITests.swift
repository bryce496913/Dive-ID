import XCTest

/// Follow-up questions on the results screen: optional, answered in place, and reversible.
final class GuidedQuestionUITests: XCTestCase {
    @MainActor
    func testResultsStayUsableWhileAQuestionIsAnsweredChangedAndCleared() {
        let app = search("yellow fish with stripes")
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'result_'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 15), "matches come first, without any answer")
        let question = app.staticTexts["guidedQuestion"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        XCTAssertLessThan(question.frame.minY, first.frame.minY, "directly above the matches")
        let asked = question.label
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'guided_'")).firstMatch.tap()
        let next = expectation(for: NSPredicate(format: "label != %@", asked), evaluatedWith: question)
        wait(for: [next], timeout: 10)
        XCTAssertTrue(first.exists)

        // A detail page and back keeps the answer.
        first.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let review = app.descendants(matching: .any)["guidedReview"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        app.staticTexts["1 answer"].tap()
        let clear = app.buttons["guidedClear"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        let back = expectation(for: NSPredicate(format: "label == %@", asked), evaluatedWith: question)
        wait(for: [back], timeout: 10)
    }

    @MainActor
    func testQuestionsCanBeSkippedAndPickedUpAgain() {
        let app = search("Fish.")
        XCTAssertTrue(app.staticTexts["guidedQuestion"].waitForExistence(timeout: 15), "asked even when nothing matches yet")
        XCTAssertTrue(app.buttons["refineResults"].exists, "Add Details stays available")
        app.buttons["guidedSkip"].tap()
        XCTAssertTrue(app.buttons["guidedResume"].waitForExistence(timeout: 5)); XCTAssertFalse(app.staticTexts["guidedQuestion"].exists)
        app.buttons["guidedResume"].tap()
        XCTAssertTrue(app.staticTexts["guidedQuestion"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testASpeciesSearchedByNameIsNotQuestioned() {
        let app = search("Amphiprion ocellaris")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'result_'")).firstMatch.waitForExistence(timeout: 15))
        XCTAssertFalse(app.staticTexts["guidedQuestion"].exists)
    }

    /// Every answer is full size and on screen at the largest text size.
    @MainActor
    func testAnswersFitAtTheLargestTextSize() {
        let app = search("yellow fish with stripes", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.staticTexts["guidedQuestion"].waitForExistence(timeout: 15))
        let answers = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'guided_'")).allElementsBoundByIndex, width = app.windows.firstMatch.frame.width
        XCTAssertFalse(answers.isEmpty)
        for answer in answers {
            XCTAssertGreaterThanOrEqual(answer.frame.height, 44, answer.label)
            XCTAssertGreaterThanOrEqual(answer.frame.minX, 0); XCTAssertLessThanOrEqual(answer.frame.maxX, width, answer.label)
        }
    }

    @MainActor
    private func search(_ description: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-selectedDiveRegion", "global"] + extra
        app.launch()
        app.buttons["describeAction"].tap()
        let editor = app.textViews["descriptionText"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap(); editor.typeText(description)
        let find = app.buttons["findMatches"]
        for _ in 0..<6 where !find.isHittable { app.swipeUp(velocity: .slow) }
        find.tap()
        return app
    }
}
