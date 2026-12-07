import XCTest

final class WeekplanFlowTests: XCTestCase {
    @MainActor
    func testFlaggedDraftSurvivesClosingAndIsExcludedFromBatchApproval() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-tag-receipt"]
        app.launch()

        let addAll = app.buttons["Add all 4"]
        XCTAssertTrue(addAll.waitForExistence(timeout: 12))
        let flag = app.buttons.matching(identifier: "Needs changes").firstMatch
        XCTAssertTrue(flag.exists)
        flag.tap()

        let addRemaining = app.buttons["Add remaining 3"]
        XCTAssertTrue(addRemaining.waitForExistence(timeout: 5))
        addRemaining.tap()
        XCTAssertTrue(app.staticTexts["Review 1 item"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()

        let waiting = app.buttons["1 waiting for review"]
        XCTAssertTrue(waiting.waitForExistence(timeout: 5))
        waiting.tap()
        XCTAssertTrue(app.buttons["Fix now"].waitForExistence(timeout: 5))
        XCTAssertFalse(addAll.exists)
        XCTAssertFalse(addRemaining.exists)
    }

    @MainActor
    func testCompletingATaskMovesItToHistoryAndReopenRestoresIt() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let complete = app.buttons["Mark Pick up groceries done"]
        XCTAssertTrue(complete.waitForExistence(timeout: 12))
        complete.tap()
        XCTAssertFalse(complete.exists)
        app.buttons["History"].tap()

        let reopen = app.buttons["Reopen Pick up groceries"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5))
        reopen.tap()
        XCTAssertTrue(app.staticTexts["No completed items match these filters."].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
    }
}
