// Steps that belong to one time, the first-day rule, a routine's type and notification choice,
// and remembered type corrections, against a real SwiftData store.
@MainActor
private func verifyRoutineStepTimes() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    calendar.firstWeekday = 2
    func at(_ day: RoutineDay, _ minutes: Int) -> Date { day.instant(at: minutes, in: calendar)! }

    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let configuration = ModelConfiguration(url: folder.appendingPathComponent("step-times.store"))
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                                   TypeMemory.self, configurations: configuration)
    let context = model.mainContext
    let store = RoutineStore(context: context, calendar: calendar)
    let saturday = RoutineDay(rawValue: 20261212)
    let sunday = saturday.adding(days: 1)!

    // Vitamins: two steps in the morning, one before bed, water at both times.
    let morning = RoutineSlot(daypart: .morning)
    let bed = RoutineSlot(daypart: .beforeBed)
    let vitaminD = RoutineStep(title: "Vitamin D", amount: " 1 capsule ", slotIDs: [morning.id])
    let omega = RoutineStep(title: "Omega 3", amount: "", slotIDs: [morning.id, morning.id])
    let magnesium = RoutineStep(title: "Magnesium", slotIDs: [bed.id])
    let water = RoutineStep(title: "Water", slotIDs: [morning.id, bed.id])
    let vitaminsID = UUID()
    _ = try store.create(RoutineSpec(title: "Vitamins", slots: [morning, bed], steps: [vitaminD, omega, magnesium, water]),
                         key: vitaminsID, now: at(saturday, 7 * 60), type: .medicine,
                         notify: RoutineNotifyChoice.defaults(for: .medicine))

    let saturdayRows = try store.occurrences(on: saturday).filter { $0.routineID == vitaminsID }
    precondition(saturdayRows.count == 2)
    let morningRow = saturdayRows.first { $0.slot.id == morning.id }!
    let bedRow = saturdayRows.first { $0.slot.id == bed.id }!
    let stored = morningRow.spec
    precondition(stored.steps.map(\.slotIDs) == [[morning.id], [morning.id], [bed.id], nil],
                 "Repeated times are removed and a step on every time is stored as every time.")
    precondition(stored.steps.map(\.amount) == ["1 capsule", nil, nil, nil], "Amounts are trimmed; an empty amount is none.")
    precondition(morningRow.steps.map(\.title) == ["Vitamin D", "Omega 3", "Water"])
    precondition(bedRow.steps.map(\.title) == ["Magnesium", "Water"])

    do {
        _ = try store.toggle(morningRow, stepID: magnesium.id, now: at(saturday, 8 * 60))
        preconditionFailure("A step of another time cannot be checked off here.")
    } catch RoutineError.changed { }

    _ = try store.toggle(morningRow, stepID: vitaminD.id, now: at(saturday, 8 * 60))
    var morningNow = try store.occurrences(on: saturday).first { $0.id == morningRow.id }!
    precondition(morningNow.status(asOf: saturday) == .partial && morningNow.completedStepCount == 1 &&
                 morningNow.steps.count == 3, "1 of 3 steps, counted on this time's steps only.")
    var bedNow = try store.occurrences(on: saturday).first { $0.id == bedRow.id }!
    precondition(bedNow.status(asOf: saturday) == .pending && bedNow.completedStepCount == 0)

    _ = try store.markAllDone(morningNow, now: at(saturday, 8 * 60 + 5))
    morningNow = try store.occurrences(on: saturday).first { $0.id == morningRow.id }!
    precondition(morningNow.status(asOf: saturday) == .completed &&
                 Set(morningNow.completedSteps.keys) == Set([vitaminD.id, omega.id, water.id]),
                 "Mark all done checks off this time's steps and nothing else.")
    bedNow = try store.occurrences(on: saturday).first { $0.id == bedRow.id }!
    precondition(bedNow.status(asOf: saturday) == .pending, "Before bed is done on its own.")

    _ = try store.toggle(bedNow, stepID: magnesium.id, now: at(saturday, 21 * 60))
    bedNow = try store.occurrences(on: saturday).first { $0.id == bedRow.id }!
    _ = try store.markAllDone(bedNow, now: at(saturday, 21 * 60 + 5))
    bedNow = try store.occurrences(on: saturday).first { $0.id == bedRow.id }!
    precondition(bedNow.status(asOf: saturday) == .completed)
    _ = try store.reopen(bedNow, now: at(saturday, 21 * 60 + 10))
    bedNow = try store.occurrences(on: saturday).first { $0.id == bedRow.id }!
    precondition(bedNow.status(asOf: saturday) == .partial && Set(bedNow.completedSteps.keys) == Set([magnesium.id]),
                 "Reopen opens this time's last step.")
    let history = try store.recordedOccurrences().filter { $0.routineID == vitaminsID }
    precondition(history.map { $0.status(asOf: sunday) } == [.completed, .partial], "History keeps each time's own result.")

    // A time without steps of its own is checked off once, like a routine without steps.
    let cleanserMorning = RoutineSlot(daypart: .morning)
    let cleanserEvening = RoutineSlot(daypart: .evening)
    let skincareID = UUID()
    _ = try store.create(RoutineSpec(title: "Skincare", slots: [cleanserMorning, cleanserEvening],
                                     steps: [RoutineStep(title: "Cleanser", slotIDs: [cleanserMorning.id])]),
                         key: skincareID, now: at(saturday, 7 * 60))
    let eveningRow = try store.occurrences(on: saturday).first { $0.routineID == skincareID && $0.slot.id == cleanserEvening.id }!
    precondition(eveningRow.steps.isEmpty)
    _ = try store.toggle(eveningRow, now: at(saturday, 19 * 60))
    let eveningDone = try store.occurrences(on: saturday).first { $0.id == eveningRow.id }!
    precondition(eveningDone.status(asOf: saturday) == .completed)

    // The first-day rule: a time whose part of the day has ended is not shown on the day the routine is made.
    func firstDay(createdAt minutes: Int) throws -> (saturday: [UUID], sunday: Int, slots: [RoutineSlot]) {
        let slots = [RoutineSlot(daypart: .morning), RoutineSlot(daypart: .afternoon, minutes: 720),
                     RoutineSlot(daypart: .afternoon), RoutineSlot(daypart: .evening)]
        let id = UUID()
        _ = try store.create(RoutineSpec(title: "Made at \(minutes)", slots: slots), key: id, now: at(saturday, minutes))
        let first = try store.occurrences(on: saturday).filter { $0.routineID == id }.map(\.slot.id)
        let next = try store.occurrences(on: sunday).filter { $0.routineID == id }.count
        return (saturday: first, sunday: next, slots: slots)
    }
    let afternoonMade = try firstDay(createdAt: 15 * 60)
    precondition(afternoonMade.saturday == [afternoonMade.slots[2].id, afternoonMade.slots[3].id] && afternoonMade.sunday == 4,
                 "Made at 3:00 PM: Morning and 12:00 PM start tomorrow.")
    let lunchMade = try firstDay(createdAt: 12 * 60 + 30)
    precondition(lunchMade.saturday == [lunchMade.slots[1].id, lunchMade.slots[2].id, lunchMade.slots[3].id],
                 "Made at 12:30 PM: a 12:00 PM time lasts an hour, Morning ended at noon.")
    let morningMade = try firstDay(createdAt: 11 * 60)
    precondition(morningMade.saturday.count == 4)

    // Removing a time moves the steps that belonged only to it onto every time.
    var oneTime = stored
    oneTime.slots = [stored.slots[0]]
    do {
        _ = try store.edit(vitaminsID, spec: oneTime, effectiveOn: sunday, now: at(saturday, 22 * 60))
        preconditionFailure("The store must not silently widen an orphaned step to all times.")
    } catch RoutineError.invalid(let message) {
        precondition(message == "Choose a time for Magnesium.")
    }
    let warned = oneTime.keepStepsOnExistingTimes()
    precondition(warned == ["Magnesium"])
    _ = try store.edit(vitaminsID, spec: oneTime, effectiveOn: sunday, now: at(saturday, 22 * 60))
    let sundayRows = try store.occurrences(on: sunday).filter { $0.routineID == vitaminsID }
    precondition(sundayRows.count == 1 && sundayRows[0].steps.map(\.title) == ["Vitamin D", "Omega 3", "Magnesium", "Water"])
    precondition(sundayRows[0].spec.steps.allSatisfy { $0.slotIDs == nil })
    let saturdayAfterEdit = try store.occurrences(on: saturday).filter { $0.routineID == vitaminsID }
    precondition(saturdayAfterEdit.count == 2, "Saturday keeps its own times.")

    // Type and notification choices live on the definition and apply at once.
    let definition = try store.definition(vitaminsID)!
    precondition(definition.itemType == .medicine && definition.typeSource == .recognised)
    precondition(definition.notifyChoice == RoutineNotifyChoice.defaults(for: .medicine))
    let plain = try store.definition(skincareID)!
    precondition(plain.itemType == .personalCare && plain.typeSource == .recognised && plain.notifyChoice == RoutineNotifyChoice())
    var chosen = RoutineNotifyChoice.defaults(for: .medicine)
    chosen.followUpMinutes = 120
    try store.setNotifyChoice(chosen, for: vitaminsID)
    let previous = try store.setType(nil, for: vitaminsID)
    precondition(previous.type == .medicine && previous.notify == chosen)
    let untyped = try store.definition(vitaminsID)!
    precondition(untyped.itemType == nil && untyped.typeSource == .person)
    precondition(untyped.notifyChoice == RoutineNotifyChoice(followUpMinutes: 120),
                 "The type's defaults follow the type; the follow-up the person chose stays.")
    try store.setType(.personalCare, for: vitaminsID)
    let retyped = try store.definition(vitaminsID)!
    precondition(retyped.itemType == .personalCare && retyped.typeSource == .person)
    let choices = try store.notifyChoices()
    precondition(choices[vitaminsID] == RoutineNotifyChoice(followUpMinutes: 120) && choices[skincareID] == RoutineNotifyChoice())
    do {
        try store.setType(.chores, for: UUID())
        preconditionFailure("A missing routine has no type.")
    } catch RoutineError.missing { }

    // A later choice makes the creation receipt stale even without a dated revision.
    for changeType in [true, false] {
        let key = UUID()
        let creation = try store.create(RoutineSpec(title: "Stretch"), key: key)
        if changeType { try store.setType(.chores, for: key) }
        else { try store.setNotifyChoice(RoutineNotifyChoice(mode: .off), for: key) }
        do {
            try store.undo(creation)
            preconditionFailure("Creation undo must respect later changes.")
        } catch RoutineError.changed { }
        let stillSaved = try store.definition(key)
        precondition(stillSaved != nil)
    }

    // Captured doses, their time assignments and a declined reminder survive saving.
    let today = saturday.date(in: calendar)!
    let parser = CaptureParser(calendar: calendar, today: today, week: PlanningWeek(calendar: calendar, selected: today),
                               defaultDay: nil, defaultKind: .plan, category: .projects)
    var approved = parser.drafts(from: "vitamin D and omega 3 in the morning, magnesium before bed, remind me")[0]
    let originalStep = approved.routine!.steps[2]
    guard case .applied(let edits, _) = parser.applyCorrection("Change magnesium step in Vitamins to magnesium 100 mg",
                                                               to: [approved]) else {
        preconditionFailure("Expected a replacement step.")
    }
    approved = edits[0]
    approved.continueWithoutReminder()
    precondition(approved.canApprove)
    var renamedDraft = approved
    renamedDraft.title = "Evening checklist"
    let nameMemory = ItemTypeMemory(entries: [TypeMemoryEntry(key: "name:evening checklist", type: .chores, notType: nil)])
    renamedDraft.refreshRoutineType(memory: nameMemory)
    precondition(renamedDraft.itemType == .chores && renamedDraft.routineNotify?.mode == .off)
    renamedDraft.itemTypeSource = .person
    renamedDraft.title = "Vitamins"
    renamedDraft.refreshRoutineType(memory: ItemTypeMemory())
    precondition(renamedDraft.itemType == .chores && renamedDraft.routine?.title == "Vitamins")
    guard case .applied(let ideas, _) = parser.applyCorrection("Change Vitamins to an idea", to: [approved]) else {
        preconditionFailure("Expected conversion to an idea.")
    }
    precondition(ideas[0].routine == nil && ideas[0].itemType == nil && ideas[0].itemTypeSource == nil &&
                 ideas[0].routineNotify == nil && ideas[0].routineIssues.isEmpty)
    let receipt = try TagStore(context: context).save([approved], batch: UUID(), source: nil, demo: false,
                                                      calendar: calendar, routineNow: at(saturday, 7 * 60))
    precondition(receipt.keys == [approved.id])
    let saved = try store.definition(approved.id)!
    precondition(saved.itemType == .medicine && saved.typeSource == .recognised)
    precondition(saved.notifyChoice.mode == .off && saved.notifyChoice.followUpMinutes == nil && saved.notifyChoice.privateText)
    let savedRows = try store.occurrences(on: saturday).filter { $0.routineID == approved.id }
    precondition(savedRows.map { $0.steps.map(\.title) } == [["Vitamin D", "Omega 3"], ["Magnesium"]])
    let corrected = savedRows[1].steps[0]
    precondition(corrected.id == originalStep.id && corrected.slotIDs == originalStep.slotIDs && corrected.amount == "100 mg")

    // Remembered corrections: kept, replaced, undone and capped at 500.
    let memoryStore = TypeMemoryStore(context: context)
    try memoryStore.removeAll()
    let items = ["cream", "serum", "milk"]
    let learned = TypeRecognizer.corrections(title: "Face things", items: items, from: nil, to: .personalCare,
                                             recognised: TypeRecognizer.recogniseList(title: "", items: items))
    let first = try memoryStore.remember(learned, now: at(saturday, 9 * 60))
    let remembered = try memoryStore.memory()
    precondition(remembered == ItemTypeMemory(entries: learned))
    precondition(TypeRecognizer.recogniseList(title: "", items: items, memory: remembered).type == .personalCare)
    let second = try memoryStore.remember([TypeMemoryEntry(key: "name:face thing", type: .shopping, notType: nil)],
                                          now: at(saturday, 10 * 60))
    let replaced = try memoryStore.memory()
    precondition(replaced.names["face thing"]?.type == .shopping && replaced.words.count == 2)
    do {
        try memoryStore.undo(first)
        preconditionFailure("A stale receipt must not overwrite a later correction.")
    } catch RoutineError.changed { }
    try memoryStore.undo(second, now: at(saturday, 11 * 60))
    let restored = try memoryStore.memory()
    precondition(restored == ItemTypeMemory(entries: learned))
    try memoryStore.undo(first, now: at(saturday, 11 * 60))
    let emptied = try memoryStore.memory()
    precondition(emptied == ItemTypeMemory())

    try memoryStore.remember([TypeMemoryEntry(key: "word:oldest", type: .chores, notType: nil)], now: at(saturday, 8 * 60))
    let many = (1...499).map { TypeMemoryEntry(key: "word:entry\($0)", type: .shopping, notType: nil) }
    try memoryStore.remember(many, now: at(saturday, 9 * 60))
    let fullCount = try context.fetchCount(FetchDescriptor<TypeMemory>())
    precondition(fullCount == 500)
    let overflow = try memoryStore.remember([TypeMemoryEntry(key: "word:newest", type: .packing, notType: nil)],
                                            now: at(saturday, 10 * 60))
    let capped = try memoryStore.memory()
    precondition(capped.words.count == 500 && capped.words["oldest"] == nil && capped.words["newest"]?.type == .packing,
                 "The oldest correction goes first.")
    try memoryStore.undo(overflow)
    let uncapped = try memoryStore.memory()
    precondition(uncapped.words.count == 500 && uncapped.words["oldest"]?.type == .chores && uncapped.words["newest"] == nil)
    try memoryStore.removeAll()
    let clearedCount = try context.fetchCount(FetchDescriptor<TypeMemory>())
    precondition(clearedCount == 0)
    print("Steps by time, the first-day rule, routine types, notification choices and remembered corrections passed.")
}

try await verifyRoutineStepTimes()
