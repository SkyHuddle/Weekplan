import CoreGraphics
import XCTest

final class WeekplanFlowTests: XCTestCase {
    // Keep the selector used by the simulator-preview focused Plan workflow.
    @MainActor
    func testDateRailAndFoldedDaysOpenTheSamePlan() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let groceries = app.buttons["Mark Pick up groceries done"]
        let park = app.buttons["Mark Take kids to the park done"]
        let monday = app.buttons["plan.date.2"]
        let sunday = app.buttons["plan.date.1"]
        let thursday = app.buttons["plan.date.5"]
        let dock = app.buttons["dock.capture"]
        let header = app.descendants(matching: .any)["plan.openDay.header"].firstMatch
        let returnToday = app.buttons["plan.returnToday"]
        let dateRail = app.descendants(matching: .any)["plan.dateRail"].firstMatch
        let title = app.descendants(matching: .any)["plan.openDay.title"].firstMatch
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        let emptyDay = app.staticTexts["plan.openDay.empty"]

        XCTAssertTrue(groceries.waitForExistence(timeout: 25))
        // The launch snapshot may expose every date before its header can receive touches.
        waitUntilHittable(groceries, timeout: 25)
        waitUntilHittable(title, timeout: 25)
        for weekday in 1...7 {
            waitUntilHittable(app.buttons["plan.date.\(weekday)"], timeout: 15)
        }
        XCTAssertTrue(sunday.isSelected)
        XCTAssertFalse(returnToday.exists)
        XCTAssertTrue(dayTitle(app).lowercased().contains("sunday"))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        XCTAssertFalse(app.buttons["plan.foldedDay.5"].exists)
        XCTAssertTrue(dock.isHittable)
        attachPlan(app, named: "Weekplan Plan")

        let currentWeek = sunday.label
        XCTAssertTrue(currentWeek.hasPrefix("Today,"))
        XCTAssertTrue(dateRail.exists)
        let left = dateRail.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        let right = dateRail.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        right.press(forDuration: 0.1, thenDragTo: left)
        XCTAssertTrue(emptyDay.waitForExistence(timeout: 8))
        XCTAssertNotEqual(sunday.label, currentWeek)
        XCTAssertTrue(sunday.isSelected)
        XCTAssertFalse(sunday.label.hasPrefix("Today,"))
        XCTAssertTrue(returnToday.isHittable)
        left.press(forDuration: 0.1, thenDragTo: right)
        XCTAssertTrue(groceries.waitForExistence(timeout: 8))
        XCTAssertEqual(sunday.label, currentWeek)

        thursday.tap()
        let dentist = app.buttons["Mark Dentist done"]
        XCTAssertTrue(dentist.waitForExistence(timeout: 8))
        XCTAssertTrue(thursday.isSelected)
        XCTAssertFalse(sunday.isSelected)
        XCTAssertTrue(sunday.label.hasPrefix("Today,"))
        XCTAssertTrue(dayTitle(app).lowercased().contains("thursday"))
        XCTAssertEqual(progress.value as? String, "0 of 2 tasks completed")

        XCTAssertTrue(header.waitForExistence(timeout: 5))
        let headerStart = header.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.75))
        let headerEnd = header.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.75))
        headerStart.press(forDuration: 0.1, thenDragTo: headerEnd)
        XCTAssertTrue(emptyDay.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["plan.date.6"].isSelected)
        XCTAssertTrue(dayTitle(app).lowercased().contains("friday"))
        XCTAssertEqual(sunday.label, currentWeek)

        monday.tap()
        XCTAssertTrue(monday.isSelected)
        XCTAssertTrue(dayTitle(app).lowercased().contains("monday"))
        XCTAssertEqual(progress.value as? String, "No tasks")
        XCTAssertTrue(emptyDay.exists)

        XCTAssertTrue(returnToday.isHittable)
        returnToday.tap()
        XCTAssertTrue(groceries.waitForExistence(timeout: 8))
        XCTAssertTrue(sunday.isSelected)
        XCTAssertFalse(returnToday.exists)
        XCTAssertTrue(dayTitle(app).lowercased().contains("sunday"))

        app.buttons["Pick up groceries"].tap()
        XCTAssertTrue(app.navigationBars["Edit task"].waitForExistence(timeout: 5))
        let editTags = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR value == %@", "Tags", "Add tags")).firstMatch
        XCTAssertTrue(editTags.waitForExistence(timeout: 5))
        editTags.tap()
        let tagName = app.textFields["New tag"]
        XCTAssertTrue(tagName.waitForExistence(timeout: 5))
        tagName.tap()
        tagName.typeText("Family")
        app.buttons["Add"].tap()
        app.navigationBars["Tags"].buttons["Done"].tap()
        app.navigationBars["Edit task"].buttons["Save"].tap()

        XCTAssertTrue(groceries.waitForExistence(timeout: 8))
        XCTAssertTrue(park.exists)
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        let dayEnd = app.buttons["plan.dayEnd"]
        XCTAssertTrue(dayEnd.exists)
        XCTAssertTrue((dayEnd.value as? String)?.hasPrefix("Nothing after 3:00") == true)
        attachPlan(app, named: "Weekplan Plan with tags")

        // Filters live in the date line's menu; the active filter shows as a chip that clears it.
        openDateMenu(app)
        let family = app.buttons["Family"]
        XCTAssertTrue(family.waitForExistence(timeout: 5))
        family.tap()
        let clearFilter = app.buttons["plan.tag.clear"]
        XCTAssertTrue(clearFilter.waitForExistence(timeout: 5))
        XCTAssertEqual(clearFilter.label, "Filtered by Family")
        XCTAssertFalse(park.exists)
        XCTAssertEqual(progress.value as? String, "0 of 1 task completed")
        // The dashed row speaks for the whole day, so it is hidden while a filter leaves tasks out.
        XCTAssertFalse(dayEnd.exists)

        groceries.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(groceries.exists)
        XCTAssertEqual(progress.value as? String, "1 of 1 task completed")
        undo.tap()
        XCTAssertTrue(groceries.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 1 task completed")

        clearFilter.tap()
        XCTAssertFalse(clearFilter.exists)
        XCTAssertTrue(park.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        XCTAssertTrue(dayEnd.waitForExistence(timeout: 5))
    }

    /// CI sets WEEKPLAN_SCREENSHOTS=0 (through TEST_RUNNER_WEEKPLAN_SCREENSHOTS) on faster runs without screenshots.
    private static let takesScreenshots = ProcessInfo.processInfo.environment["WEEKPLAN_SCREENSHOTS"] != "0"

    @MainActor
    private func attachPlan(_ app: XCUIApplication, named name: String) {
        guard Self.takesScreenshots else { return }
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    /// Opens the week, filter and routine shortcuts by touching and holding the title in the top bar.
    @MainActor
    private func openDateMenu(_ app: XCUIApplication) {
        let compact = app.descendants(matching: .any)["plan.collapsedHeader"].firstMatch
        let title = app.descendants(matching: .any)["plan.openDay.title"].firstMatch
        let target = compact.exists ? compact : title
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        // Like the dock's menu, this context menu can be slow to appear on a busy simulator; touch and hold
        // again if it has not opened. Every caller still checks the item it needs.
        let menuItem = app.buttons["History"]
        for _ in 0..<3 where !menuItem.exists {
            target.press(forDuration: 1.2)
            if menuItem.waitForExistence(timeout: 5) { break }
        }
    }

    /// The spoken title of the open day, from the heading in the top bar.
    @MainActor
    private func dayTitle(_ app: XCUIApplication) -> String {
        let compact = app.descendants(matching: .any)["plan.collapsedHeader"].firstMatch
        if compact.exists { return compact.label }
        return app.descendants(matching: .any)["plan.openDay.title"].firstMatch.label
    }

    /// Scrolls Today until the element sits between the pinned header and the dock.
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        let dock = app.buttons["dock.plan"]
        for _ in 0..<6 {
            guard element.exists else { app.swipeUp(); continue }
            let frame = element.frame
            // The Undo receipt and the Back to today pill float above the dock.
            let floaters = [dock, app.buttons["Undo"], app.buttons["plan.returnToday"]].filter(\.exists)
            // Keep clear of the dark fade above the dock as well.
            let floor = min((floaters.map(\.frame.minY).min() ?? app.frame.maxY) - 4, app.frame.maxY - 170)
            if element.isHittable && frame.minY >= 180 && frame.maxY <= floor { return }
            if frame.minY < 180 { app.swipeDown() } else { app.swipeUp() }
        }
    }

    /// Waits out the first-open greeting and other settling motion before a tap.
    @MainActor
    private func waitUntilHittable(_ element: XCUIElement, timeout: TimeInterval = 8) {
        let hittable = expectation(for: NSPredicate(format: "hittable == true AND enabled == true"), evaluatedWith: element)
        wait(for: [hittable], timeout: timeout)
    }

    /// The arrow button of a routine row on Today.
    @MainActor
    private func routineButton(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ AND label ENDSWITH %@", "plan.routine.open", title)).firstMatch
    }

    @MainActor
    func testFlaggedDraftSurvivesClosingAndIsExcludedFromBatchApproval() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let words = openTypedCapture(in: app)
        words.tap()
        words.typeText("For Huddle, fix signup and email the designer Friday. For family, book dinner. Also save an idea for Bruut about program sharing.")
        submitTypedCapture(in: app)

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
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        XCTAssertTrue(complete.waitForExistence(timeout: 12))
        complete.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "1 of 3 tasks completed")
        XCTAssertFalse(complete.exists)
        undo.tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        complete.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        openDateMenu(app)
        app.buttons["History"].tap()

        let reopen = app.buttons["Reopen Pick up groceries"]
        XCTAssertTrue(reopen.waitForExistence(timeout: 5))
        reopen.tap()
        XCTAssertTrue(app.staticTexts["history.empty"].waitForExistence(timeout: 5))
        app.buttons["Back to Plan"].tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
    }

    @MainActor
    func testMissedTaskCanMoveToInboxAndUndoRestoresItsOriginalTime() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let thursday = app.buttons["plan.date.5"]
        XCTAssertTrue(thursday.waitForExistence(timeout: 15))
        thursday.tap()
        let title = app.buttons["Bins"]
        let completion = app.buttons["Mark Bins done"]
        let time = app.buttons["Replan Bins"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let originalTime = time.value as? String
        XCTAssertNotNil(originalTime)
        time.tap()
        let move = app.buttons["Move to Inbox"]
        XCTAssertTrue(move.waitForExistence(timeout: 5))
        move.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(completion.exists)
        XCTAssertTrue(app.buttons["Mark Dentist done"].exists)
        app.buttons["dock.inbox"].tap()
        XCTAssertEqual(app.buttons.matching(identifier: "Bins").count, 1)
        undo.tap()
        XCTAssertFalse(title.exists)
        app.buttons["dock.plan"].tap()
        thursday.tap()
        XCTAssertTrue(completion.waitForExistence(timeout: 5))
        XCTAssertEqual(time.value as? String, originalTime)
    }

    @MainActor
    func testDockNavigatesBetweenPlanIdeasInboxAndVoiceCapture() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let ideas = app.buttons["Ideas"]
        XCTAssertTrue(ideas.waitForExistence(timeout: 12))
        ideas.tap()
        XCTAssertTrue(app.buttons["Add an idea"].waitForExistence(timeout: 5))

        app.buttons["History"].tap()
        XCTAssertTrue(app.buttons["Back to Ideas"].waitForExistence(timeout: 5))
        let inbox = app.buttons["dock.inbox"]
        inbox.tap()
        XCTAssertTrue(inbox.isSelected)
        let gift = app.buttons["Order a birthday gift"]
        XCTAssertTrue(gift.waitForExistence(timeout: 5))
        gift.tap()
        XCTAssertTrue(app.navigationBars["Edit task"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(inbox.isSelected)
        let plan = app.buttons["dock.plan"]
        plan.tap()
        XCTAssertTrue(plan.isSelected)
        XCTAssertTrue(app.buttons["Add a task"].waitForExistence(timeout: 5))

        app.buttons["dock.capture"].tap()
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

        attachPlan(app, named: "Inline earlier time")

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

    // These two tests exercise a real deletion and Undo, not the production timeout.
    // The DEBUG demo clock lets a slow simulator resolve the receipt and physical tap.
    @MainActor
    private func deleteReceipt(for title: String, in app: XCUIApplication) -> XCUIElement {
        let undo = app.buttons.matching(identifier: "receipt.undo").firstMatch
        XCTAssertTrue(app.staticTexts[title + " · deleted"].waitForExistence(timeout: 20))
        waitUntilHittable(undo, timeout: 15)
        XCTAssertEqual(undo.label, "Undo")
        return undo
    }

    @MainActor
    func testTaskDetailsOffersDeleteWithConfirmationAndUndo() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-extended-delete-undo"]
        app.launch()

        let task = app.buttons["Call the dentist"]
        XCTAssertTrue(task.waitForExistence(timeout: 12))
        reveal(task, in: app)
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
        let undo = deleteReceipt(for: "Call the dentist", in: app)
        XCTAssertFalse(task.exists)
        undo.tap()
        XCTAssertTrue(task.waitForExistence(timeout: 12))
        XCTAssertTrue(disappears(undo, timeout: 12))
    }

    @MainActor
    func testBlueHourLightBusyAndRoutineScreens() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-blue-hour", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let routine = routineButton("Morning reset", in: app)
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        XCTAssertTrue(app.buttons["Mark Review the homepage done"].waitForExistence(timeout: 25))
        XCTAssertEqual(progress.value as? String, "0 of 10 tasks completed")
        XCTAssertEqual(routine.value as? String, "2 of 4 steps done")
        attachPlan(app, named: "Blue Hour - Busy day")
        let morningGroup = app.buttons["plan.agenda.group.morning"]
        let morningTask = app.buttons["Mark Review the homepage done"]
        XCTAssertEqual(app.buttons.matching(identifier: "plan.agenda.group.morning").count, 1)
        waitUntilHittable(morningGroup)
        morningGroup.tap()
        XCTAssertFalse(morningTask.exists)
        XCTAssertTrue((morningGroup.value as? String)?.contains("3") == true)
        XCTAssertTrue(app.buttons["Mark School pickup done"].exists)
        XCTAssertEqual(progress.value as? String, "0 of 10 tasks completed")
        waitUntilHittable(morningGroup)
        morningGroup.tap()
        XCTAssertTrue(morningTask.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(identifier: "Mark Review the homepage done").count, 1)
        waitUntilHittable(morningGroup)
        morningGroup.tap()


        app.buttons["plan.date.3"].tap()
        XCTAssertTrue(app.buttons["Mark Review the new logo done"].waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        XCTAssertEqual(routine.value as? String, "0 of 4 steps done")
        attachPlan(app, named: "Blue Hour - Light day")
        XCTAssertFalse(app.buttons["plan.agenda.group.scheduled"].exists)

        app.buttons["plan.date.2"].tap()
        XCTAssertTrue(app.buttons["Mark Review the homepage done"].waitForExistence(timeout: 5))
        XCTAssertEqual(routine.label, "Resume Morning reset")
        XCTAssertEqual(routine.value as? String, "2 of 4 steps done")
        routine.tap()
        XCTAssertTrue(app.buttons["routine.done"].waitForExistence(timeout: 5))
        let steps = ["Drink a glass of water", "Stretch for five minutes", "Make the bed", "Review today’s schedule"]
        for (index, title) in steps.enumerated() {
            let step = app.buttons[title]
            XCTAssertTrue(step.exists)
            XCTAssertEqual(step.value as? String == "Done", index < 2)
        }
        attachPlan(app, named: "Blue Hour - Routine sheet")
        let nextStep = app.buttons["Make the bed"]
        XCTAssertTrue(nextStep.isHittable)
        XCTAssertEqual(nextStep.value as? String, "Next. Not checked off")
        nextStep.tap()
        XCTAssertEqual(nextStep.value as? String, "Done")
        app.buttons["routine.done"].tap()
        XCTAssertEqual(routine.value as? String, "3 of 4 steps done")
        routine.tap()
        let lastStep = app.buttons["Review today’s schedule"]
        XCTAssertTrue(lastStep.waitForExistence(timeout: 5))
        XCTAssertEqual(lastStep.value as? String, "Next. Not checked off")
        XCTAssertTrue(lastStep.isHittable)
    }

    @MainActor
    func testPremiumDailyPlannerShowsRealCompletionAndRoutineStates() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-premium-day", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let review = app.buttons["Mark Review design brief done"]
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        let routine = routineButton("Morning reset", in: app)
        let dock = app.buttons["dock.plan"]
        XCTAssertTrue(review.waitForExistence(timeout: 25))
        XCTAssertEqual(progress.value as? String, "3 of 8 tasks completed")
        XCTAssertEqual(routine.value as? String, "2 of 4 steps done")
        XCTAssertGreaterThanOrEqual(review.frame.width, 44)
        XCTAssertGreaterThanOrEqual(review.frame.height, 44)
        let morningDone = app.buttons["plan.done"]
        XCTAssertEqual(morningDone.value as? String, "3, collapsed")
        let evening = app.buttons["plan.agenda.group.evening"]
        if app.frame.width >= 390 && app.frame.height >= 844 {
            XCTAssertTrue(evening.isHittable)
            XCTAssertLessThanOrEqual(evening.frame.maxY, dock.frame.minY)
        }
        attachPlan(app, named: "Premium Today 01 - Main daily planner")

        routine.tap()
        let close = app.buttons["routine.done"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        let steps = ["Drink a glass of water", "Stretch for five minutes", "Make the bed", "Review today’s schedule"]
        for (index, title) in steps.enumerated() {
            let step = app.buttons[title]
            XCTAssertTrue(step.exists)
            XCTAssertEqual(step.value as? String == "Done", index < 2)
        }
        attachPlan(app, named: "Premium Today 02 - Active routine sheet")
        close.tap()

        review.tap()
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "4 of 8 tasks completed")
        attachPlan(app, named: "Premium Today 03 - Newly completed task")
        undo.tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "3 of 8 tasks completed")

        reveal(morningDone, in: app)
        morningDone.tap()
        XCTAssertTrue(app.buttons["Reopen Wake up on time"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Reopen Gym / workout"].exists)
        XCTAssertTrue(review.exists)
        XCTAssertEqual(progress.value as? String, "3 of 8 tasks completed")
        XCTAssertEqual(morningDone.value as? String, "3, expanded")
        attachPlan(app, named: "Premium Today 04 - Expanded completed tasks")
        reveal(morningDone, in: app)
        morningDone.tap()
        XCTAssertFalse(app.buttons["Reopen Gym / workout"].exists)
    }

    @MainActor
    func testPremiumBusyDayCollapsesHeaderAndKeepsLastRowAboveDock() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-premium-day", "--preview-premium-busy",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        let longTitle = "Review the accessibility notes and share the changes with the design team"
        XCTAssertTrue(app.buttons["Mark Review design brief done"].waitForExistence(timeout: 25))
        XCTAssertEqual(progress.value as? String, "3 of 14 tasks completed")
        let dock = app.buttons["dock.plan"]
        let finalRow = app.buttons["Mark Choose a book for next week done"]
        let compact = app.descendants(matching: .any)["plan.collapsedHeader"].firstMatch
        XCTAssertTrue(app.buttons["Mark \(longTitle) done"].exists)
        // Swipes start over task rows once the list has moved, so this also checks that a row's swipe actions
        // leave vertical swipes to the list.
        for _ in 0..<5 {
            if finalRow.isHittable && finalRow.frame.maxY <= dock.frame.minY { break }
            app.swipeUp()
        }
        XCTAssertTrue(compact.waitForExistence(timeout: 5))
        let cleared = finalRow.isHittable && finalRow.frame.maxY <= dock.frame.minY
        if !cleared {
            let hierarchy = XCTAttachment(string: app.debugDescription)
            hierarchy.name = "Busy day hierarchy at the end of the list"
            hierarchy.lifetime = .keepAlways
            add(hierarchy)
        }
        XCTAssertTrue(finalRow.isHittable)
        XCTAssertLessThanOrEqual(finalRow.frame.maxY, dock.frame.minY)
        XCTAssertGreaterThanOrEqual(finalRow.frame.height, 44)
        attachPlan(app, named: "Premium Today 05 - Scrolled busy day")
    }

    @MainActor
    func testTaskRowSwipesCompleteOrDeleteOnlyPastTheThreshold() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-extended-delete-undo", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let complete = app.buttons["Mark Pick up groceries done"]
        let task = app.buttons["Pick up groceries"]
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        let undo = app.buttons["Undo"]
        let editor = app.navigationBars["Edit task"]
        XCTAssertTrue(complete.waitForExistence(timeout: 25))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        reveal(task, in: app)
        waitUntilHittable(task)
        let restingX = task.frame.minX

        // A 40-point drag is below both the reveal and commit thresholds.
        for distance: CGFloat in [40, -40] {
            swipeRow(task, by: distance, in: app)
            XCTAssertTrue(settles(task, atX: restingX), "The row should spring back after a \(distance) point swipe.")
            closeIfOpened(editor, after: "a \(distance) point swipe")
            XCTAssertTrue(complete.exists)
            XCTAssertFalse(undo.exists)
            XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        }

        // Swiping right past the threshold marks the task done.
        swipeRow(task, by: 180, in: app)
        closeIfOpened(editor, after: "a swipe to the right")
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "1 of 3 tasks completed")
        XCTAssertFalse(complete.exists)
        undo.tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        XCTAssertTrue(disappears(undo))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")

        // A left swipe now requires an explicit choice. Verify removal and Undo after the move.
        reveal(task, in: app)
        waitUntilHittable(task)
        XCTAssertTrue(settles(task, atX: restingX))
        swipeRow(task, by: -180, in: app)
        let tomorrow = app.buttons["reschedule.tomorrow"]
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5))
        XCTAssertFalse(editor.exists)
        XCTAssertFalse(undo.exists)
        tomorrow.tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertTrue(disappears(task))
        XCTAssertFalse(complete.exists)
        XCTAssertEqual(progress.value as? String, "0 of 2 tasks completed")
        undo.tap()
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        XCTAssertTrue(complete.exists)
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")

        // Deletion remains available independently of the direction or speed of a swipe.
        reveal(task, in: app)
        waitUntilHittable(task)
        task.press(forDuration: 1.2)
        let delete = app.buttons["Delete"]
        waitUntilHittable(delete)
        delete.tap()
        let confirm = app.sheets.firstMatch.buttons["Delete task"]
        waitUntilHittable(confirm)
        confirm.tap()

        let deletion = deleteReceipt(for: "Pick up groceries", in: app)
        XCTAssertFalse(task.exists)
        XCTAssertFalse(complete.exists)
        XCTAssertEqual(progress.value as? String, "0 of 2 tasks completed")
        deletion.tap()
        XCTAssertTrue(task.waitForExistence(timeout: 12))
        XCTAssertTrue(disappears(deletion, timeout: 12))
        XCTAssertTrue(complete.exists)
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
    }

    @MainActor
    func testVerticalSwipeFromATaskRowScrollsTheBusyDay() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-premium-day", "--preview-premium-busy",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let complete = app.buttons["Mark Review design brief done"]
        let task = app.buttons["Review design brief"]
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        XCTAssertTrue(complete.waitForExistence(timeout: 25))
        XCTAssertEqual(progress.value as? String, "3 of 14 tasks completed")
        waitUntilHittable(task)
        let before = task.frame

        // A quick upward swipe that starts on the row, not just somewhere on the list, moves the list. The finger
        // rests before lifting so the list stops where it was dragged and the row stays on screen.
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: before.midX, dy: before.midY))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -200)),
                    withVelocity: .fast, thenHoldForDuration: 0.3)
        XCTAssertLessThanOrEqual(task.frame.minY, before.minY - 80, "The list should scroll under the finger.")
        XCTAssertEqual(task.frame.minX, before.minX, accuracy: 1)
        XCTAssertTrue(complete.exists)
        XCTAssertFalse(app.buttons["Undo"].exists)
        XCTAssertFalse(app.navigationBars["Edit task"].exists)
        XCTAssertEqual(progress.value as? String, "3 of 14 tasks completed")
    }

    /// Drags sideways along a task row, starting on its title near the side the finger moves away from.
    @MainActor
    private func swipeRow(_ title: XCUIElement, by distance: CGFloat, in app: XCUIApplication) {
        let frame = title.frame
        let startX = distance > 0 ? frame.minX + 24 : frame.maxX - 24
        let endX = min(max(startX + distance, 8), app.frame.maxX - 8)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: startX, dy: frame.midY))
        start.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: endX, dy: frame.midY)))
    }

    /// Waits for a row's title to come back to where it rests after a swipe.
    @MainActor
    private func settles(_ element: XCUIElement, atX x: CGFloat, timeout: TimeInterval = 3) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if element.exists && abs(element.frame.minX - x) < 1 { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        return false
    }

    /// Fails if a swipe opened the task editor, then closes it so the rest of the test still runs.
    @MainActor
    private func closeIfOpened(_ editor: XCUIElement, after swipe: String) {
        guard editor.waitForExistence(timeout: 1) else { return }
        XCTFail("The task editor opened after \(swipe).")
        editor.buttons["Cancel"].tap()
        XCTAssertTrue(disappears(editor))
    }

    @MainActor
    private func disappears(_ element: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    @MainActor
    func testLargeRoutineCollectionLeavesTheThreeScheduledTasksVisible() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "--preview-routines"]
        app.launch()

        // Many routines in one part of the day share a single summary row.
        let routines = app.buttons["plan.routines.morning"]
        XCTAssertTrue(routines.waitForExistence(timeout: 15))
        XCTAssertEqual(routines.label, "Morning routines")
        XCTAssertEqual(routines.value as? String, "4 of 8 done")
        XCTAssertEqual(app.buttons["plan.routines.afternoon"].value as? String, "2 of 7 done")
        XCTAssertEqual(app.buttons["plan.routines.evening"].value as? String, "2 of 9 done")
        XCTAssertFalse(app.buttons["Complete Make the bed"].exists)
        attachPlan(app, named: "Blue Hour with 24 daily routines")
        for title in ["Review the Huddle homepage", "Email the designer", "Send the Bruut brief"] {
            let row = app.buttons["Mark \(title) done"]
            reveal(row, in: app)
            XCTAssertTrue(row.isHittable)
        }
        reveal(routines, in: app)
        routines.tap()
        XCTAssertTrue(app.buttons["routine.done"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Manage routines"].exists)
        app.buttons["routine.done"].tap()
        XCTAssertTrue(routines.isHittable)
        XCTAssertEqual(routines.value as? String, "4 of 8 done")
    }

    @MainActor
    func testRoutineCaptureApprovalAndIndependentNextWeek() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let words = openTypedCapture(in: app)
        words.tap()
        words.typeText("Add skincare every evening.")
        submitTypedCapture(in: app)

        let approve = app.buttons["Add routine Skincare"]
        XCTAssertTrue(approve.waitForExistence(timeout: 8))
        approve.tap()
        app.buttons["Close"].tap()

        let complete = app.buttons["Complete Skincare"]
        XCTAssertTrue(complete.waitForExistence(timeout: 6))
        reveal(complete, in: app)
        complete.tap()
        // A finished routine joins Done today at the end of the day.
        let done = app.buttons["plan.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertFalse(complete.exists)
        let dismissUndo = app.buttons["Dismiss undo"]
        if dismissUndo.exists { dismissUndo.tap() }
        reveal(done, in: app)
        done.tap()
        XCTAssertTrue(app.buttons["Reopen Skincare"].waitForExistence(timeout: 5))

        openDateMenu(app)
        app.buttons["Next week"].tap()
        XCTAssertTrue(complete.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Reopen Skincare"].exists)
    }

    @MainActor
    func testRoutineChecklistKeepsStepsVisibleAndUndoesOneChange() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let words = openTypedCapture(in: app)
        words.tap()
        words.typeText("Every evening, I want to cleanse my face, apply my serum, and moisturize.")
        submitTypedCapture(in: app)

        let approve = app.buttons["Add routine Evening routine"]
        XCTAssertTrue(approve.waitForExistence(timeout: 8))
        approve.tap()
        app.buttons["Close"].tap()

        let routine = routineButton("Evening routine", in: app)
        XCTAssertTrue(routine.waitForExistence(timeout: 8))
        let first = app.buttons["Cleanse my face"]
        XCTAssertFalse(first.exists)
        reveal(routine, in: app)
        routine.tap()
        XCTAssertTrue(app.buttons["routine.done"].waitForExistence(timeout: 5))
        let second = app.buttons["Apply my serum"]
        let third = app.buttons["Moisturize"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        first.tap()
        XCTAssertTrue((first.value as? String)?.contains("Done") ?? false)
        second.tap()
        XCTAssertTrue((second.value as? String)?.contains("Done") ?? false)
        XCTAssertTrue(third.exists)

        attachPlan(app, named: "Routine checklist")

        app.buttons["Undo"].tap()
        XCTAssertTrue((first.value as? String)?.contains("Done") ?? false)
        XCTAssertFalse((second.value as? String)?.contains("Done") ?? false)
        XCTAssertTrue(third.exists)

        app.buttons["routine.done"].tap()
        XCTAssertFalse(first.exists)
        XCTAssertTrue(routine.isHittable)
        routine.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue((first.value as? String)?.contains("Done") ?? false)
        XCTAssertFalse((second.value as? String)?.contains("Done") ?? false)
    }

    @MainActor
    func testQuickAddSavesOnceAndTopThreeRequiresAnExplicitChoice() {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()

        let add = app.buttons["Add a task"]
        XCTAssertTrue(add.waitForExistence(timeout: 12))
        add.tap()
        let field = app.descendants(matching: .any)["plan.quickAdd.title"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Check winter bookings")
        app.buttons["plan.quickAdd.save"].tap()

        let markDone = app.buttons["Mark Check winter bookings done"]
        XCTAssertTrue(markDone.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", "Mark Check winter bookings done")).count, 1)
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        XCTAssertEqual(progress.value as? String, "0 of 4 tasks completed")
        let task = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Check winter bookings")).firstMatch
        reveal(task, in: app)
        task.tap()
        let priority = app.switches["entry.topThree"].firstMatch
        XCTAssertTrue(priority.waitForExistence(timeout: 5))
        XCTAssertEqual(priority.value as? String, "0")
        if !priority.isHittable { app.swipeUp() }
        priority.tap()
        XCTAssertEqual(priority.value as? String, "1", "The switch must change before Save.")
        app.navigationBars["Edit task"].buttons["Save"].tap()
        XCTAssertTrue(markDone.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 4 tasks completed")
        task.tap()
        XCTAssertTrue(priority.waitForExistence(timeout: 5))
        XCTAssertEqual(priority.value as? String, "1")
    }

    @MainActor
    private func openTypedCapture(in app: XCUIApplication, captureToday: Bool = false) -> XCUIElement {
        continueAfterFailure = false
        let orb = app.buttons.matching(identifier: "dock.capture").firstMatch
        waitForCaptureControl(orb)
        if captureToday {
            frame(app, app.launchArguments.contains("--preview-reduce-motion") ? "A02-reduced-today" : "C01-today")
        }
        let type = app.buttons["Type a capture"]
        // The dock's context menu can be slow to appear on a busy simulator; touch and hold again if needed.
        for _ in 0..<3 where !type.exists {
            orb.press(forDuration: 1.2)
            if type.waitForExistence(timeout: 6) { break }
        }
        XCTAssertTrue(type.exists)
        type.tap()
        return captureEditor(in: app)
    }

    @MainActor
    private func captureEditor(in app: XCUIApplication) -> XCUIElement {
        let editor = app.textViews.matching(identifier: "capture.input").firstMatch
        waitForCaptureControl(editor)
        return editor
    }

    @MainActor
    private func submitTypedCapture(in app: XCUIApplication) {
        let review = app.buttons.matching(identifier: "capture.submit").firstMatch
        waitForCaptureControl(review)
        XCTAssertEqual(review.label, "Review")
        review.tap()
    }

    /// During keyboard transitions the simulator can return a snapshot with a null
    /// window frame. Asking for its hit point throws instead of returning false.
    /// Require a real, enabled target and only then ask XCTest to hit-test it.
    @MainActor
    private func waitForCaptureControl(_ control: XCUIElement) {
        let deadline = Date().addingTimeInterval(45)
        repeat {
            if control.exists {
                let bounds = control.frame
                if bounds.minX.isFinite && bounds.minY.isFinite && !bounds.isEmpty &&
                    control.isEnabled && control.isHittable { return }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        XCTFail("Capture control never became hittable: \(control)")
    }

    // MARK: - M01 interaction recordings
    // Each method is a separate recording. Assert durable state, and use the recording
    // for the frames between gestures. A screenshot after tap() cannot prove a 140 ms fade.
    @MainActor
    private func motionApp(_ options: [String] = [], reduced: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--demo", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            + options + (reduced ? ["--preview-reduce-motion"] : [])
        app.launch()
        return app
    }

    @MainActor
    private func frame(_ app: XCUIApplication, _ step: String) {
        let mode = app.launchArguments.contains("--preview-reduce-motion") ? "reduced-" : ""
        attachPlan(app, named: "M01-\(mode)\(step)")
    }

    @MainActor
    private func review(_ text: String, in app: XCUIApplication, frames: Bool = false) {
        let field = app.launchArguments.contains("--preview-type")
            ? captureEditor(in: app) : openTypedCapture(in: app, captureToday: frames)
        field.tap()
        if frames { frame(app, "C03-keyboard") }
        field.typeText(text)
        if frames { frame(app, "C05-typed-recognition") }
        submitTypedCapture(in: app)
    }

    @MainActor
    private func reviewSingle(reduced: Bool) {
        let app = motionApp(reduced: reduced)
        review("Call Sam today.", in: app, frames: true)
        let add = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Add task Call Sam to ")).firstMatch
        waitUntilHittable(add)
        frame(app, "R01-single")
        add.tap()
        let show = app.buttons["review.show.day.20261206"]
        waitUntilHittable(show)
        frame(app, "R04-individual")
        show.tap()
        XCTAssertTrue(app.buttons["Mark Call Sam done"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["plan.date.1"].isSelected)
        frame(app, "R09-today")
    }

    @MainActor
    func testM01ReviewSingle() {
        reviewSingle(reduced: false)
    }

    @MainActor
    func testM01ReducedMotionSingle() {
        reviewSingle(reduced: true)
    }

    @MainActor
    private func partialUndo(reduced: Bool) {
        // Demo Sunday, Dec 6. Weekday references resolve inside the open Monday-first week.
        let app = motionApp(reduced: reduced)
        review("Call Sam Monday. Book dentist Monday. Send agenda Friday.", in: app)
        let batch = app.buttons["Add all 3"]
        waitUntilHittable(batch)
        frame(app, "R02-multiple")
        batch.tap()
        let undo = app.buttons.matching(NSPredicate(format: "label == %@", "Undo adding task Send agenda")).firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["review.added"].label, "Added · 3")
        frame(app, "R05-batch")
        if !undo.isHittable { app.swipeUp() }
        waitUntilHittable(undo)
        frame(app, "R06-added")
        undo.tap()
        XCTAssertTrue(app.staticTexts["Review 1 item"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Send agenda"].exists)
        XCTAssertFalse(app.buttons["review.show.day.20261204"].exists)
        XCTAssertEqual(app.buttons["review.added"].label, "Added · 2")
        frame(app, "R07-undo-friday")
        let show = app.buttons["review.show.day.20261130"]
        if !show.isHittable { app.swipeUp() }
        waitUntilHittable(show)
        frame(app, "R08-monday")
        show.tap()
        XCTAssertTrue(app.buttons["Mark Call Sam done"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Mark Book dentist done"].exists)
        XCTAssertTrue(app.buttons["plan.date.2"].isSelected)
        frame(app, "R09-monday")
        app.buttons["plan.date.6"].tap()
        XCTAssertTrue(app.buttons["plan.date.6"].isSelected)
        XCTAssertFalse(app.buttons["Mark Send agenda done"].exists)
    }

    @MainActor
    func testM01ReviewPartialUndo() {
        partialUndo(reduced: false)
    }

    @MainActor
    func testM01ReducedMotionPartialUndo() {
        partialUndo(reduced: true)
    }

    @MainActor
    func testM01ReviewMixed() {
        // Isolate mixed routing. Single and partial Undo each start at the dock.
        let app = motionApp(["--preview-type"])
        review("Call Jo today. Save an idea for Garden sketch. Book tickets.", in: app)
        let batch = app.buttons["Add all 3"]
        waitUntilHittable(batch)
        // A capitalized idea after “for” must not become an Inbox task with a tag.
        XCTAssertTrue(app.staticTexts["2 tasks · 1 idea"].exists)
        let idea = app.buttons.matching(NSPredicate(
            format: "label BEGINSWITH %@", "Save idea Garden sketch"
        )).firstMatch
        XCTAssertTrue(idea.exists)
        frame(app, "R03-mixed")
        batch.tap()
        XCTAssertTrue(app.buttons["review.show.ideas"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["review.show.inbox"].exists)
        XCTAssertTrue(app.buttons["review.show.day.20261206"].exists)
        frame(app, "R06-mixed-destinations")
        app.buttons["Close"].tap()
        XCTAssertTrue(app.buttons["Mark Call Jo done"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["dock.plan"].isSelected)
        frame(app, "C07-close-at-origin")
    }

    @MainActor
    func testM01ReviewFailureRetry() {
        let app = motionApp(["--preview-type", "--preview-review-fail-first"])
        review("Call Sam today. Send agenda today.", in: app)
        let batch = app.buttons["Add all 2"]
        waitUntilHittable(batch)
        batch.tap()
        let retry = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'review.retry.'")).firstMatch
        waitUntilHittable(retry)
        XCTAssertTrue(app.staticTexts["Review 1 item"].exists)
        frame(app, "R10-retry")
        retry.tap()
        let show = app.buttons["review.show.day.20261206"]
        waitUntilHittable(show)
        XCTAssertFalse(retry.exists)
        XCTAssertEqual(app.buttons["review.added"].label, "Added · 2")
        frame(app, "R10-recovered")
        show.tap()
        XCTAssertTrue(app.buttons["Mark Call Sam done"].waitForExistence(timeout: 8))
        for label in ["Mark Call Sam done", "Mark Send agenda done"] {
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == %@", label)).count, 1)
        }
    }

    @MainActor
    func testM01SpeechSample() {
        let app = motionApp()
        let dock = app.buttons.matching(identifier: "dock.capture").firstMatch
        waitForCaptureControl(dock)
        dock.tap()
        // Resolve the label and identifier together. The sample can finish between
        // two snapshots, so assert its content in the persistent Review below.
        let status = app.staticTexts.matching(
            NSPredicate(format: "identifier == %@ AND label == %@", "capture.status", "Sample capture")
        ).firstMatch
        if status.waitForExistence(timeout: 2) {
            frame(app, "C04-simulated-sample")
        }
        XCTAssertTrue(app.staticTexts["Review 2 items"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["Dentist"].exists)
        XCTAssertTrue(app.staticTexts["Family recipe app"].exists)
        frame(app, "C05-sample-recognized")
    }

    @MainActor
    func testM01SpeechCancelTyping() {
        let app = motionApp()
        let field = openTypedCapture(in: app)
        XCTAssertTrue(field.isHittable)
        frame(app, "C02-open")
        app.buttons["capture.cancel"].tap()
        waitUntilHittable(app.buttons["dock.capture"])
        XCTAssertFalse(field.exists)
        frame(app, "C07-close-empty")
    }

    @MainActor
    private func speechFallback(_ reason: String) {
        let app = motionApp(["--preview-speech-\(reason)"])
        let issue = app.staticTexts.matching(identifier: "capture.issue").firstMatch
        XCTAssertTrue(issue.waitForExistence(timeout: 45))
        let field = captureEditor(in: app)
        frame(app, "C08-\(reason)")
        field.tap()
        if reason == "interrupted" {
            XCTAssertEqual(field.value as? String, "Call Sam tomorrow")
        } else {
            field.typeText("Call Sam tomorrow")
        }
        if reason == "interrupted" {
            // Switching back to the scripted voice path must keep the edit intact.
            app.buttons["capture.voice"].tap()
            waitForCaptureControl(field)
            XCTAssertEqual(field.value as? String, "Call Sam tomorrow")
            // Place the caret beyond the retained line, then exercise the keyboard
            // on the replacement editor before submitting the same task.
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.35)).tap()
            field.typeText(".")
            XCTAssertEqual(field.value as? String, "Call Sam tomorrow.")
        }
        frame(app, "C06-typing-after-\(reason)")
        submitTypedCapture(in: app)
        XCTAssertTrue(app.buttons["Call Sam"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testM01SpeechInterruption() {
        speechFallback("interrupted")
    }

    @MainActor
    func testM01SpeechDenied() {
        speechFallback("denied")
    }

    @MainActor
    func testM01SpeechSilence() {
        speechFallback("silence")
    }

    @MainActor
    private func taskReversal(reduced: Bool) {
        let app = motionApp(reduced: reduced)
        let mark = app.buttons["Mark Pick up groceries done"]
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        waitUntilHittable(mark, timeout: 25)
        frame(app, "T01-before")
        // Target the button in one native gesture. Resolving a relative coordinate
        // repeatedly during event synthesis can outlast the hold on a busy Simulator.
        mark.doubleTap()
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 3 tasks completed")
        XCTAssertFalse(app.buttons["plan.done"].exists)
        frame(app, "T07-reversed")
        mark.tap()
        XCTAssertTrue(app.buttons["plan.done"].waitForExistence(timeout: 5))
        XCTAssertTrue(disappears(mark))
        XCTAssertEqual(progress.value as? String, "1 of 3 tasks completed")
        frame(app, "T06-relocated")
    }

    @MainActor
    func testM01TaskReversal() {
        taskReversal(reduced: false)
    }

    @MainActor
    func testM01ReducedMotionTaskReversal() {
        taskReversal(reduced: true)
    }

    @MainActor
    private func taskLast(reduced: Bool) {
        let app = motionApp(["--preview-last-task"], reduced: reduced)
        let mark = app.buttons["Mark Pick up groceries done"]
        waitUntilHittable(mark, timeout: 25)
        let progress = app.descendants(matching: .any)["plan.openDay.progress"].firstMatch
        XCTAssertEqual(progress.value as? String, "0 of 1 task completed")
        frame(app, "T01-last-open")
        mark.tap()
        let done = app.buttons["plan.done"]
        waitUntilHittable(done)
        XCTAssertEqual(progress.value as? String, "1 of 1 task completed")
        frame(app, "T08-last-complete")
        done.tap()
        let reopen = app.buttons["Reopen Pick up groceries"]
        waitUntilHittable(reopen)
        reopen.tap()
        XCTAssertTrue(mark.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.value as? String, "0 of 1 task completed")
        frame(app, "T08-reopened")
    }

    @MainActor
    func testM01TaskLast() {
        taskLast(reduced: false)
    }

    @MainActor
    func testM01ReducedMotionTaskLast() {
        taskLast(reduced: true)
    }

    @MainActor
    private func routineDoubleTap(reduced: Bool) {
        let app = motionApp(["--preview-blue-hour"], reduced: reduced)
        let routine = routineButton("Morning reset", in: app)
        let bed = app.buttons["Check off Make the bed"]
        let schedule = app.buttons["Check off Review today’s schedule"]
        waitUntilHittable(bed, timeout: 25)
        XCTAssertEqual(routine.value as? String, "2 of 4 steps done")
        frame(app, "RT01-before")
        bed.doubleTap()
        XCTAssertTrue(bed.waitForExistence(timeout: 5))
        XCTAssertEqual(routine.value as? String, "2 of 4 steps done")
        XCTAssertFalse(schedule.exists)
        frame(app, "RT06-rapid-reversal")
        bed.tap()
        waitUntilHittable(schedule)
        XCTAssertEqual(routine.value as? String, "3 of 4 steps done")
        frame(app, "RT04-next")
        routine.tap()
        let next = app.buttons["Review today’s schedule"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertEqual(next.value as? String, "Next. Not checked off")
        XCTAssertEqual(app.buttons["Make the bed"].value as? String, "Done")
        frame(app, "RT03-progress")
    }

    @MainActor
    func testM01RoutineDoubleTap() {
        routineDoubleTap(reduced: false)
    }

    @MainActor
    func testM01ReducedMotionRoutineDoubleTap() {
        routineDoubleTap(reduced: true)
    }

    @MainActor
    func testM01RoutineFinish() {
        let app = motionApp(["--preview-blue-hour"])
        let bed = app.buttons["Check off Make the bed"]
        let schedule = app.buttons["Check off Review today’s schedule"]
        waitUntilHittable(bed, timeout: 25)
        bed.tap()
        waitUntilHittable(schedule)
        frame(app, "RT04-last-step")
        schedule.tap()
        XCTAssertTrue(app.buttons["plan.done"].waitForExistence(timeout: 5))
        frame(app, "RT05-finished")
        app.buttons["receipt.undo"].tap()
        XCTAssertTrue(schedule.waitForExistence(timeout: 5))
        XCTAssertEqual(routineButton("Morning reset", in: app).value as? String, "3 of 4 steps done")
        frame(app, "RT06-restored")
    }

    @MainActor
    private func planReschedule(reduced: Bool) {
        let app = motionApp(reduced: reduced)
        let task = app.buttons["Pick up groceries"]
        waitUntilHittable(task, timeout: 25)
        let original = task.value as? String
        let restingX = task.frame.minX
        swipeRow(task, by: -40, in: app)
        XCTAssertTrue(settles(task, atX: restingX))
        let cancel = app.buttons["reschedule.cancel"]
        XCTAssertFalse(cancel.exists)
        frame(app, "Plan-below-threshold")
        swipeRow(task, by: -180, in: app)
        waitUntilHittable(cancel)
        frame(app, "Plan-reschedule")
        cancel.tap()
        waitUntilHittable(task)
        XCTAssertTrue(settles(task, atX: restingX))
        XCTAssertEqual(task.value as? String, original)
        XCTAssertFalse(app.buttons["receipt.undo"].exists)
        frame(app, "Plan-cancelled")
        swipeRow(task, by: -180, in: app)
        let tomorrow = app.buttons["reschedule.tomorrow"]
        waitUntilHittable(tomorrow)
        tomorrow.tap()
        let undo = app.buttons["receipt.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertTrue(disappears(task))
        frame(app, "Plan-moved")
        undo.tap()
        XCTAssertTrue(task.waitForExistence(timeout: 5))
        XCTAssertEqual(task.value as? String, original)
        frame(app, "Plan-restored")
    }

    @MainActor
    func testM01PlanReschedule() {
        planReschedule(reduced: false)
    }

    @MainActor
    func testM01ReducedMotionPlanReschedule() {
        planReschedule(reduced: true)
    }

    @MainActor
    func testM01InboxPickDay() {
        let app = motionApp()
        let inbox = app.buttons["dock.inbox"]
        waitUntilHittable(inbox, timeout: 25)
        inbox.tap()
        let gift = app.buttons["Order a birthday gift"]
        waitUntilHittable(gift)
        swipeRow(gift, by: -180, in: app)
        let cancel = app.buttons["reschedule.cancel"]
        waitUntilHittable(cancel)
        frame(app, "Inbox-picker")
        cancel.tap()
        waitUntilHittable(gift)
        frame(app, "Inbox-cancelled")
        swipeRow(gift, by: 180, in: app)
        let undo = app.buttons["receipt.undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertTrue(disappears(gift))
        frame(app, "Inbox-today")
        undo.tap()
        XCTAssertTrue(gift.waitForExistence(timeout: 5))
        frame(app, "Inbox-restored")
    }

    @MainActor
    func testM01LargeText() {
        let app = motionApp(["--preview-ax2"])
        waitUntilHittable(app.buttons["dock.capture"], timeout: 25)
        frame(app, "A01-AX2-today")
        review("Call Sam today.", in: app)
        let add = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Add task Call Sam to ")).firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        if !add.isHittable { app.swipeUp() }
        waitUntilHittable(add)
        frame(app, "A01-AX2-review")
        add.tap()
        let show = app.buttons["review.show.day.20261206"]
        waitUntilHittable(show)
        frame(app, "A01-AX2-added")
        show.tap()
        XCTAssertTrue(app.buttons["Mark Call Sam done"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testM01ContrastLongReview() {
        let app = motionApp(["--preview-type", "--preview-solid-glass", "--preview-increase-contrast"])
        review("Call Sam today. Send the meeting notes to the design team today. Book train tickets today. "
               + "File receipts today. Check the revised conference schedule today. "
               + "Print badges today. Email Dana today. Pack cables today. Confirm venue today.", in: app)
        let batch = app.buttons["Add all 9"]
        let more = app.buttons["Add more"]
        let close = app.buttons["Close"]
        waitUntilHittable(batch, timeout: 25)
        XCTAssertTrue(close.isHittable)
        XCTAssertTrue(more.isHittable)
        frame(app, "A04-long-review")

        let last = app.buttons["Confirm venue"]
        let addLast = app.buttons.matching(NSPredicate(
            format: "label BEGINSWITH %@", "Add task Confirm venue to "
        )).firstMatch
        // A partly visible row may still have a hit point above the pinned footer.
        // Check the full bounds as well, and stop moving as soon as both actions fit.
        for _ in 0..<3 {
            if last.exists, addLast.exists, last.isHittable, addLast.isHittable,
               max(last.frame.maxY, addLast.frame.maxY) <= batch.frame.minY { break }
            app.swipeUp()
        }
        waitUntilHittable(last, timeout: 20)
        waitUntilHittable(addLast, timeout: 20)
        waitUntilHittable(batch)
        XCTAssertTrue(close.isHittable)
        XCTAssertTrue(more.isHittable)
        XCTAssertLessThanOrEqual(max(last.frame.maxY, addLast.frame.maxY), batch.frame.minY)
        frame(app, "A04-last-draft")
        batch.tap()

        let show = app.buttons["review.show.day.20261206"]
        waitUntilHittable(show, timeout: 20)
        let added = app.buttons["review.added"]
        for _ in 0..<3 {
            if added.exists, added.isHittable { break }
            app.swipeDown()
        }
        waitUntilHittable(added)
        XCTAssertEqual(added.label, "Added · 9")
        frame(app, "A04-batch-added")
        show.tap()
        XCTAssertTrue(app.buttons["Mark Call Sam done"].waitForExistence(timeout: 12))
        let savedLast = app.buttons["Mark Confirm venue done"]
        for _ in 0..<3 {
            if savedLast.exists, savedLast.isHittable { break }
            app.swipeUp()
        }
        waitUntilHittable(savedLast, timeout: 12)
    }

    @MainActor
    func testM01Contrast() {
        let app = motionApp(["--preview-solid-glass", "--preview-increase-contrast", "--preview-blue-hour"])
        let routine = routineButton("Morning reset", in: app)
        waitUntilHittable(routine, timeout: 25)
        frame(app, "A03-solid-glass")
        routine.tap()
        XCTAssertTrue(app.buttons["routine.done"].waitForExistence(timeout: 5))
        frame(app, "A04-increased-contrast")
    }
}
