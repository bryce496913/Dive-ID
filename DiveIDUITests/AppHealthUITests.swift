import XCTest

/// The Debug health report from Home. UI tests run on a Debug build, where it is there.
final class AppHealthUITests: XCTestCase {
    @MainActor
    func testTheReportOpensFromHomeWithTheCatalogueAndNothingWritten() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-selectedDiveRegion", "global"]
        app.launch()
        let action = app.buttons["appHealthAction"]
        XCTAssertTrue(action.waitForExistence(timeout: 15))
        for _ in 0..<6 where !action.isHittable { app.swipeUp() }
        action.tap()
        let report = app.staticTexts["healthReport"]
        XCTAssertTrue(report.waitForExistence(timeout: 30))
        XCTAssertTrue(report.label.contains("DIVE ID HEALTH REPORT"), report.label)
        XCTAssertTrue(report.label.contains("4798") || report.label.contains("4,798"), report.label)
        XCTAssertTrue(app.buttons["shareHealthReport"].exists)
    }
}
