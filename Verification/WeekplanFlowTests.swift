import XCTest

final class WeekplanFlowTests: XCTestCase {
    @MainActor
    func testFlaggedDraftSurvivesClosingAndIsExcludedFromBatchApproval() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let capture = app.buttons["Add a task"]
        XCTAssertTrue(capture.waitForExistence(timeout: 12))
        capture.tap()
        let words = app.descendants(matching: .any)["What would you like to add?"].firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("For Huddle, fix signup and email the designer Friday. For family, book dinner. Also save an idea for Bruut about program sharing.")
        let review = app.buttons["Review"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        if !review.isHittable { app.swipeUp() }
        review.tap()

        let addAll = app.buttons["Add all 4"]
        XCTAssertTrue(addAll.waitForExistence(timeout: 12))
        let draft = app.buttons["Fix signup"]
        XCTAssertTrue(draft.waitForExistence(timeout: 5))
        draft.tap()
        let flag = app.buttons["Needs changes"]
        XCTAssertTrue(flag.waitForExistence(timeout: 5))
        flag.tap()

        let addRemaining = app.buttons["Add remaining 3"]
        XCTAssertTrue(addRemaining.waitForExistence(timeout: 5))
        addRemaining.tap()
        XCTAssertTrue(app.staticTexts["Review 1 item"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()

        let waiting = app.buttons["1 waiting for review"]
        XCTAssertTrue(waiting.waitForExistence(timeout: 5))
        waiting.tap()
        let fix = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Fix now")).firstMatch
        XCTAssertTrue(fix.waitForExistence(timeout: 5))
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
        XCTAssertTrue(app.staticTexts["history.empty"].waitForExistence(timeout: 5))
        app.buttons["Back to Plan"].tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
    }

    @MainActor
    func testDockNavigatesBetweenPlanIdeasAndVoiceCapture() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let ideas = app.buttons["Ideas"]
        XCTAssertTrue(ideas.waitForExistence(timeout: 12))
        ideas.tap()
        XCTAssertTrue(app.buttons["Add an idea"].waitForExistence(timeout: 5))

        app.buttons["History"].tap()
        XCTAssertTrue(app.buttons["Back to Ideas"].waitForExistence(timeout: 5))
        app.buttons["Plan"].tap()
        XCTAssertTrue(app.buttons["Add a task"].waitForExistence(timeout: 5))

        app.buttons["Start voice capture"].tap()
        XCTAssertTrue(app.staticTexts["Review 2 items"].waitForExistence(timeout: 12))
    }

    @MainActor
    func testRoutineCaptureApprovalAndIndependentNextWeek() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let capture = app.buttons["Add a task"]
        XCTAssertTrue(capture.waitForExistence(timeout: 12))
        capture.tap()
        let words = app.descendants(matching: .any)["What would you like to add?"].firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("Add skincare every evening.")
        let review = app.buttons["Review"]
        if !review.isHittable { app.swipeUp() }
        review.tap()

        let approve = app.buttons["Add routine"]
        XCTAssertTrue(approve.waitForExistence(timeout: 8))
        approve.tap()
        app.buttons["Close"].tap()

        let complete = app.buttons["Complete Skincare"]
        XCTAssertTrue(complete.waitForExistence(timeout: 6))
        complete.tap()
        XCTAssertTrue(app.buttons["Reopen Skincare"].waitForExistence(timeout: 5))

        app.buttons["Next week"].tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Reopen Skincare"].exists)
    }
}
