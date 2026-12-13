// Concatenate after Planning.swift, Entry, TagStore.swift, and ReviewSession.swift.
@MainActor
func verifyReview() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let configuration = ModelConfiguration(url: url)
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   configurations: configuration)
    let context = model.mainContext
    let store = TagStore(context: context)
    let first = CaptureDraft(kind: .plan, title: "Review the homepage", day: nil, tagNames: ["Huddle"])
    let second = CaptureDraft(kind: .idea, title: "Program sharing", day: nil, tagNames: ["Bruut"])
    let third = CaptureDraft(kind: .plan, title: "Call the designer", day: nil, tagNames: ["Huddle"])
    let batch = UUID()
    var state = ReviewState(source: "Review the homepage. An idea for Bruut: program sharing. Call the designer.",
                            drafts: [first, second, third], flagged: [second.id])
    precondition(state.eligible.map(\.id) == [first.id, third.id])
    try store.storeReview(state, key: batch)
    let before = try context.fetch(FetchDescriptor<Entry>())
    let provisional = try store.index().tags
    precondition(before.isEmpty && provisional.isEmpty)

    _ = try store.save([first], batch: batch, source: nil, demo: false)
    // A retry after the save returns the same references.
    let duplicate = try store.save([first], batch: batch, source: nil, demo: false)
    precondition(duplicate.keys == [first.id])
    state.approved.formUnion(try store.approvedKeys(in: batch))
    state.approvalSnapshots[first.id] = try store.snapshot(first.id)
    state.failed.insert(third.id)
    try store.storeReview(state, key: batch)
    let afterOne = try context.fetch(FetchDescriptor<Entry>())
    precondition(afterOne.count == 1 && !afterOne[0].completed)
    precondition(state.eligible.map(\.id) == [third.id])

    let independent = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                        configurations: ModelConfiguration(url: url))
    let sessions = try independent.mainContext.fetch(FetchDescriptor<ReviewSession>())
    let resumed = sessions.first!.review!
    precondition(resumed.approved == [first.id] && resumed.flagged == [second.id])
    precondition(resumed.failed == [third.id] && resumed.pending.map(\.id) == [second.id, third.id])

    let expected = state.approvalSnapshots.removeValue(forKey: first.id)!
    state.approved.remove(first.id)
    try store.undoApproval(first.id, batch: batch, snapshot: expected, review: state)
    let restored = try context.fetch(FetchDescriptor<ReviewSession>()).first!.review!
    let active = try context.fetch(FetchDescriptor<Entry>())
    precondition(restored.pending.count == 3 && active.isEmpty)

    _ = try store.save(restored.eligible, batch: batch, source: nil, demo: false)
    let final = try context.fetch(FetchDescriptor<Entry>())
    let finalTags = try store.index().tags
    precondition(Set(final.map(\.key)) == [first.id, third.id])
    precondition(finalTags.map(\.name) == ["Huddle"])
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let planned = calendar.date(from: DateComponents(year: 2027, month: 3, day: 13))!
    let recurrence = Entry("Submit report", day: planned, minutes: 540)
    recurrence.repeatRule = TaskRepeatRule.weekly.rawValue
    recurrence.deadline = planned
    recurrence.tagKeys = finalTags.map(\.key)
    context.insert(recurrence)
    let original = EntryLifecycle(recurrence)
    EntryLifecycle(completed: true, completedAt: .now).apply(to: recurrence)
    let successor = TaskRepeatRule.successor(after: recurrence, calendar: calendar)!
    context.insert(successor)
    try context.save()
    precondition(successor.plannedDay == calendar.date(byAdding: .day, value: 7, to: planned))
    precondition(successor.minutes == 540 && successor.deadline == nil)
    precondition(successor.tagKeys == recurrence.tagKeys && successor.seriesKey == recurrence.seriesKey)
    original.apply(to: recurrence)
    try context.save()
    precondition(EntryLifecycle(recurrence).isActive && EntryLifecycle(successor).isActive)
    precondition(TaskRepeatRule.successor(after: recurrence, calendar: calendar) == nil)
    let archived = Entry("Keep the idea", kind: .idea)
    EntryLifecycle(archivedAt: .now).apply(to: archived)
    precondition(!EntryLifecycle(archived).isActive && !EntryLifecycle(archived).isComplete)
    print("Recurring successor, reopen, and archive state examples passed.")
    print("Persisted review, provisional tags, partial and batch approval, safe retry, and Undo Add passed.")
}

try await verifyReview()

@MainActor
func verifyDailyPriorities() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let model = try ModelContainer(for: Entry.self, configurations: ModelConfiguration(url: url))
    let context = model.mainContext
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let day = calendar.date(from: DateComponents(year: 2027, month: 3, day: 13))!
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: day)!
    let list = (1...4).map { Entry("Task \($0)", day: day) }
    for entry in list { context.insert(entry) }
    try context.save()
    precondition(list.allSatisfy { !$0.isDailyPriority(calendar: calendar) })
    let beforePin = EntrySnapshot(list[0])
    for entry in list.prefix(3) {
        try DailyPriorities.assign(true, to: entry, on: day, replacing: nil, context: context, calendar: calendar)
        try context.save()
    }
    precondition(beforePin != EntrySnapshot(list[0]))
    EntryLifecycle(completed: true, completedAt: day).apply(to: list[0])
    do {
        try DailyPriorities.assign(true, to: list[3], on: day, replacing: nil, context: context, calendar: calendar)
        preconditionFailure("A completed priority still occupies its day slot")
    } catch DailyPriorities.SelectionError.dayIsFull {}
    try DailyPriorities.assign(true, to: list[3], on: day, replacing: list[1].key, context: context, calendar: calendar)
    try context.save()
    let savedDay = list[1].plannedDay.map { RoutineDay($0, calendar: calendar).rawValue }
    DailyPriorities.restore(savedDay, to: list[1], among: list, calendar: calendar)
    precondition(list[1].priorityDay == nil && list[3].isDailyPriority(calendar: calendar))

    list[0].repeatRule = "daily"
    let successor = TaskRepeatRule.successor(after: list[0], calendar: calendar)!
    precondition(successor.priorityDay == nil && successor.plannedDay == tomorrow)
    list[2].plannedDay = tomorrow
    try DailyPriorities.assign(false, to: list[2], on: tomorrow, replacing: nil, context: context, calendar: calendar)
    DailyPriorities.restore(savedDay, to: list[1], among: list, calendar: calendar)
    precondition(list[1].isDailyPriority(calendar: calendar) && list[2].priorityDay == nil)
    try context.save()
    let reopened = try ModelContainer(for: Entry.self, configurations: ModelConfiguration(url: url))
    let persisted = try reopened.mainContext.fetch(FetchDescriptor<Entry>())
    precondition(Set(persisted.filter { $0.isDailyPriority(calendar: calendar) }.map(\.key)) == Set([list[0], list[1], list[3]].map(\.key)))
    print("Daily priority selection, replacement, completion, move, capacity-safe Undo and disk persistence passed.")
}

try await verifyDailyPriorities()

// Review handoff uses the saved IDs after each individual commit and reversal, including a cold reopen.
@MainActor
private func verifyApprovalDestinations() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("review-ledger.store")
    func container() throws -> ModelContainer {
        try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                           RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                           configurations: ModelConfiguration(url: url))
    }
    let model = try container()
    let store = TagStore(context: model.mainContext)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
    let friday = calendar.date(byAdding: .day, value: 4, to: monday)!
    func groups(_ state: ReviewState) -> [ApprovalDestination] {
        ApprovalDestination.groups(in: state, calendar: calendar, today: monday, entries: state.approvalSnapshots)
    }

    // Atomic happy path, mixed destinations, dropped retry taps and duplicate IDs.
    for size in [1, 2, 4, 10, 30] {
        let items = (0..<size).map { number in
            CaptureDraft(kind: number % 3 == 1 ? .idea : .plan, title: "Sample \(size) \(number)",
                         day: number % 3 == 0 ? monday : nil)
        }
        let batch = UUID()
        let state = ReviewState(source: "Test", drafts: items)
        let first = store.saveReviewed(items + [items[0]], batch: batch, source: nil, demo: false,
                                       review: state, calendar: calendar, routineNow: monday)
        precondition(first.issue == nil && first.state.approved == Set(items.map(\.id)))
        let retry = store.saveReviewed(items, batch: batch, source: nil, demo: false,
                                       review: first.state, calendar: calendar, routineNow: monday)
        let ids = try store.approvedKeys(in: batch)
        precondition(ids == items.map(\.id) && retry.state.approved == first.state.approved)
        let destinations = groups(retry.state)
        precondition(destinations.flatMap(\.ids).count == size)
        if size >= 4 {
            precondition(destinations.map(\.target) == [.day(monday), .ideas, .inbox])
        }
    }

    let a = CaptureDraft(kind: .plan, title: "Call Sam", day: monday)
    let b = CaptureDraft(kind: .plan, title: "Book dentist", day: monday)
    let c = CaptureDraft(kind: .plan, title: "Send agenda", day: friday)
    var invalid = b
    invalid.title = ""
    let batch = UUID()
    let initial = ReviewState(source: "Two days", drafts: [a, b, c])
    let partial = store.saveReviewed([a, invalid, c], batch: batch, source: nil, demo: false,
                                     review: initial, calendar: calendar, routineNow: monday)
    precondition(partial.state.approved == [a.id, c.id] && partial.state.failed == [b.id])
    precondition(groups(partial.state).map(\.target) == [.day(monday), .day(friday)])
    let retried = store.saveReviewed([b], batch: batch, source: nil, demo: false,
                                     review: partial.state, calendar: calendar, routineNow: monday)
    var after = retried.state
    precondition(after.approved.count == 3 && after.failed.isEmpty)
    after.approved.remove(c.id)
    let snapshot = after.approvalSnapshots.removeValue(forKey: c.id)!
    try store.undoApproval(c.id, batch: batch, snapshot: snapshot, review: after)
    let reopened = try container()
    let sessions = try reopened.mainContext.fetch(FetchDescriptor<ReviewSession>())
    let restored = sessions.first { $0.key == batch }!.review!
    precondition(groups(restored) == [ApprovalDestination(target: .day(monday), ids: [a.id, b.id])])
    precondition(restored.pending.map(\.id) == [c.id])
    let surviving = try TagStore(context: reopened.mainContext).approvedKeys(in: batch)
    precondition(Set(surviving) == [a.id, b.id])
    // A restored receipt survives changes to the occurrence it originally opened.
    let routines = RoutineStore(context: reopened.mainContext, calendar: calendar)
    let day = RoutineDay(monday, calendar: calendar)
    var daily = CaptureDraft(kind: .plan, title: "Stretch", day: monday)
    daily.routine = RoutineSpec(title: daily.title, startDay: day, endDay: day.adding(days: 1))
    let routineBatch = UUID()
    let pending = ReviewState(source: "Stretch and call", drafts: [daily, a])
    let ledger = TagStore(context: reopened.mainContext)
    _ = ledger.saveReviewed([daily], batch: routineBatch, source: nil, demo: false,
                            review: pending, calendar: calendar, routineNow: monday)
    let records = try reopened.mainContext.fetch(FetchDescriptor<ReviewSession>())
    let receipt = records.first { $0.key == routineBatch }!.review!
    func live() -> [ApprovalDestination] {
        ApprovalDestination.liveGroups(in: receipt, calendar: calendar, today: monday,
                                       entries: [:], store: routines)
    }
    precondition(live().map(\.target) == [.day(monday)])
    let firstOccurrence = try routines.occurrences(on: day).first!
    _ = try routines.toggle(firstOccurrence, stepID: nil, now: monday)
    let tuesday = day.adding(days: 1)!
    precondition(live().map(\.target) == [.day(calendar.startOfDay(for: tuesday.date(in: calendar)!))])
    let secondOccurrence = try routines.occurrences(on: tuesday).first!
    _ = try routines.skip(secondOccurrence, now: monday)
    precondition(live().isEmpty && groups(receipt).map(\.target) == [.day(monday)])
    precondition(receipt.approved == [daily.id] && receipt.pending.map(\.id) == [a.id])
    print("Review counts, mixed destinations, retry, durable partial saves and removal of the last Friday passed.")
}

try await verifyApprovalDestinations()
