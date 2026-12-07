import XCTest

final class WeekplanFlowTests: XCTestCase {
    @MainActor
    func testDateRailAndFoldedDaysOpenTheSamePlan() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let groceries = app.buttons["Mark Pick up groceries done"]
        let sunday = app.buttons["plan.date.1"]
        let thursday = app.buttons["plan.date.5"]
        let dock = app.buttons["Start voice capture"]
        let saturday = app.buttons["plan.foldedDay.7"]

        XCTAssertTrue(groceries.waitForExistence(timeout: 25))
        XCTAssertTrue(sunday.isSelected)
        XCTAssertTrue(saturday.isHittable)
        XCTAssertLessThanOrEqual(saturday.frame.maxY, dock.frame.minY)

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Weekplan Plan"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        thursday.tap()
        let dentist = app.buttons["Mark Dentist done"]
        XCTAssertTrue(dentist.waitForExistence(timeout: 8))
        XCTAssertTrue(thursday.isSelected)
        XCTAssertFalse(sunday.isSelected)
        XCTAssertTrue(sunday.label.hasPrefix("Today,"))

        app.buttons["plan.foldedDay.1"].tap()
        XCTAssertTrue(groceries.waitForExistence(timeout: 8))
        XCTAssertTrue(sunday.isSelected)
    }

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
        let flag = app.buttons["Mark Fix signup as needing changes"]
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
    func testInlineEarlierTimeCanBeKeptAppliedAndUndone() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let time = app.buttons.matching(NSPredicate(format: "label == %@",
                                                    "Suggest earlier time for Pick up groceries")).firstMatch
        XCTAssertTrue(time.waitForExistence(timeout: 12))
        let original = time.value as? String
        XCTAssertNotNil(original)

        time.tap()
        let keep = app.buttons["plan.earlier.keep"]
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        let save = app.buttons["plan.earlier.accept"]
        XCTAssertTrue(save.exists)
        XCTAssertEqual(time.value as? String, original)

        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Inline earlier time"
        preview.lifetime = .keepAlways
        add(preview)

        keep.tap()
        XCTAssertFalse(save.exists)
        XCTAssertEqual(time.value as? String, original)

        time.tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertNotNil(time.value)
        XCTAssertNotEqual(time.value as? String, original)

        undo.tap()
        XCTAssertEqual(time.value as? String, original)
    }

    @MainActor
    func testTaskDetailsOffersDeleteWithConfirmationAndUndo() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let task = app.buttons["Call the dentist"]
        XCTAssertTrue(task.waitForExistence(timeout: 12))
        task.tap()

        let editor = app.navigationBars["Edit task"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let delete = app.buttons["Delete task"]
        for _ in 0..<3 where !delete.isHittable { app.swipeUp() }
        XCTAssertTrue(delete.isHittable)
        delete.tap()

        let confirmation = app.sheets.firstMatch
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["Delete task"].tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(task.exists)
        undo.tap()
        XCTAssertTrue(task.waitForExistence(timeout: 5))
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

        let approve = app.buttons["Add routine Skincare"]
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

    @MainActor
    func testRoutineChecklistKeepsStepsVisibleAndUndoesOneChange() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let capture = app.buttons["Add a task"]
        XCTAssertTrue(capture.waitForExistence(timeout: 12))
        capture.tap()
        let words = app.descendants(matching: .any)["What would you like to add?"].firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        words.tap()
        words.typeText("Every evening, I want to cleanse my face, apply my serum, and moisturize.")
        let review = app.buttons["Review"]
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        if !review.isHittable { app.swipeUp() }
        review.tap()

        let approve = app.buttons["Add routine Evening routine"]
        XCTAssertTrue(approve.waitForExistence(timeout: 8))
        approve.tap()
        app.buttons["Close"].tap()

        let routines = app.buttons["View all routines"]
        XCTAssertTrue(routines.waitForExistence(timeout: 6))
        if !routines.isHittable { app.swipeUp() }
        routines.tap()
        XCTAssertTrue(app.navigationBars["Routines"].waitForExistence(timeout: 5))
        let disclosures = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@",
                                                          "Show ", " steps"))
        guard let showSteps = disclosures.allElementsBoundByIndex.first(where: \.isHittable) else {
            XCTFail("The focused routine should expose a tappable checklist disclosure.")
            return
        }
        showSteps.tap()

        let first = app.buttons["Cleanse my face"]
        let second = app.buttons["Apply my serum"]
        let third = app.buttons["Moisturize"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        XCTAssertTrue((first.value as? String)?.contains("Done") ?? false)
        second.tap()
        XCTAssertTrue((second.value as? String)?.contains("Done") ?? false)
        XCTAssertTrue(third.exists)

        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "Routine checklist"
        preview.lifetime = .keepAlways
        add(preview)

        app.buttons["Undo"].tap()
        XCTAssertTrue((first.value as? String)?.contains("Done") ?? false)
        XCTAssertFalse((second.value as? String)?.contains("Done") ?? false)
        XCTAssertTrue(third.exists)
    }
}
