private func requireRoutine(_ condition: @autoclosure () throws -> Bool, _ description: String) throws {
    let result = try condition()
    precondition(result, description)
}

@MainActor
private func verifyRoutineExamples() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    calendar.firstWeekday = 2

    let spring = RoutineDay(rawValue: 20270314)
    let fall = RoutineDay(rawValue: 20271107)
    let springInstant = spring.instant(at: 150, in: calendar)!
    try requireRoutine(calendar.component(.hour, from: springInstant) == 3, "A local DST gap must move forward within the civil day.")
    let fallInstant = fall.instant(at: 90, in: calendar)!
    try requireRoutine(calendar.timeZone.secondsFromGMT(for: fallInstant) == -7 * 3_600, "A repeated local time uses its first instant.")
    try requireRoutine(spring.adding(days: 1)?.rawValue == 20270315, "Civil arithmetic must advance one date across daylight saving.")

    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let configuration = ModelConfiguration(url: folder.appendingPathComponent("routines.store"))
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                                   TypeMemory.self, configurations: configuration)
    let context = model.mainContext
    let store = RoutineStore(context: context, calendar: calendar)
    let monday = RoutineDay(rawValue: 20261207)
    let tuesday = monday.adding(days: 1)!
    let wednesday = monday.adding(days: 2)!
    let thursday = monday.adding(days: 3)!
    let friday = monday.adding(days: 4)!
    let saturday = monday.adding(days: 5)!
    let sunday = monday.adding(days: 6)!
    let mondayAtNoon = monday.date(in: calendar)!
    let tuesdayAtNoon = tuesday.date(in: calendar)!

    let work = WeekTag("Work")
    let project = WeekTag("Huddle")
    project.parentKey = work.key
    context.insert(work)
    context.insert(project)
    try context.save()

    let routineID = UUID()
    let morning = RoutineSlot(daypart: .morning)
    let evening = RoutineSlot(daypart: .evening)
    let cleanse = RoutineStep(title: "Cleanse")
    let moisturize = RoutineStep(title: "Moisturize")
    let original = RoutineSpec(title: "Skincare", tagKeys: [project.key, project.key], rule: .daily,
                               slots: [morning, evening], steps: [cleanse, moisturize], startDay: monday)
    _ = try store.create(original, key: routineID, now: mondayAtNoon)
    _ = try store.create(original, key: routineID, now: mondayAtNoon)
    try requireRoutine(try store.summaries(asOf: monday).count == 1, "Retrying the same creation must not duplicate a routine.")

    let week = try store.occurrences(from: monday, through: sunday)
    try requireRoutine(week.count == 14 && Set(week.map(\.id)).count == 14, "Morning and evening have independent stable IDs each day.")
    try requireRoutine(try context.fetchCount(FetchDescriptor<RoutineOccurrenceRecord>()) == 0, "Projection must not persist untouched occurrences.")
    let first = week.first { $0.originalDay == monday && $0.slot.id == morning.id }!
    let second = week.first { $0.originalDay == monday && $0.slot.id == evening.id }!
    try requireRoutine(first.status(asOf: tuesday) == .notCheckedOff, "An untouched past occurrence is unknown rather than failed.")
    try requireRoutine(first.spec.tagKeys == [project.key] && first.spec.tagLabels[project.key] == "Huddle", "The version keeps deduplicated applied tags and label snapshots.")
    let tags = TagIndex(tags: [work, project])
    try requireRoutine(tags.matches(first.spec.tagKeys, filter: work.key), "A routine linked to Huddle matches its Work parent.")

    _ = try store.toggle(first, stepID: cleanse.id, now: mondayAtNoon)
    let savedMonday = try store.occurrences(on: monday)
    let partial = savedMonday.first { $0.id == first.id }!
    try requireRoutine(partial.status(asOf: tuesday) == .partial && partial.completedStepCount == 1,
                       "A single marked step must preserve partial progress after the day ends.")
    try requireRoutine(savedMonday.first { $0.id == second.id }?.status(asOf: monday) == .pending,
                       "Logging the AM slot must leave the PM slot untouched.")
    try requireRoutine(try store.occurrences(on: tuesday).allSatisfy { $0.completedStepCount == 0 }, "The next day starts fresh.")

    let resumable = RoutineOccurrence.resumeCandidate(in: savedMonday, today: monday)
    try requireRoutine(resumable?.id == first.id && resumable?.nextUncheckedStep?.id == moisturize.id,
                       "Resume opens the partial occurrence at its first unchecked step.")
    try requireRoutine(RoutineOccurrence.resumeCandidate(in: savedMonday, today: tuesday) == nil,
                       "Yesterday’s partial occurrence must not take over today’s resume action.")
    let eveningCheck = try store.toggle(second, stepID: moisturize.id, now: mondayAtNoon.addingTimeInterval(60))
    let twoPartial = try store.occurrences(on: monday)
    let latest = RoutineOccurrence.resumeCandidate(in: twoPartial, today: monday)
    try requireRoutine(latest?.id == second.id && latest?.nextUncheckedStep?.id == cleanse.id,
                       "The latest checked slot wins even when its steps were completed out of order.")
    try requireRoutine(RoutineOccurrence.resumeCandidate(in: twoPartial.filter { $0.id == first.id }, today: monday)?.id == first.id,
                       "Only visible occurrences are eligible for resume.")
    try store.undo(eveningCheck)

    let completion = try store.markAllDone(partial, now: tuesdayAtNoon)
    let recorded = try store.occurrences(on: monday).first { $0.id == first.id }!
    try requireRoutine(RoutineOccurrence.resumeCandidate(in: [recorded], today: monday) == nil,
                       "A completed occurrence has no resume action.")
    try requireRoutine(recorded.completedAt == tuesdayAtNoon && recorded.completedSteps[cleanse.id] == mondayAtNoon,
                       "Late completion preserves the original scheduled day and each recording timestamp.")
    let reopened = try store.reopen(recorded, now: tuesdayAtNoon)
    do {
        try store.undo(completion)
        preconditionFailure("A stale undo must not overwrite a later action.")
    } catch RoutineError.changed { }
    try store.undo(reopened)
    try requireRoutine(try store.occurrences(on: monday).first { $0.id == first.id }?.completedAt == tuesdayAtNoon,
                       "Undo must restore the exact pre-action progress.")

    var edited = original
    edited.title = "Face care"
    edited.steps = [RoutineStep(id: moisturize.id, title: "Apply moisturizer"), RoutineStep(title: "Apply lip balm")]
    _ = try store.edit(routineID, spec: edited, effectiveOn: wednesday, now: tuesdayAtNoon)
    try requireRoutine(try store.occurrences(on: monday).first { $0.id == first.id }?.spec == first.spec,
                       "Historical rows keep their previous title, step order, and membership.")
    let wednesdayRows = try store.occurrences(on: wednesday)
    try requireRoutine(wednesdayRows.allSatisfy { $0.spec.title == "Face care" && $0.spec.steps == edited.steps },
                       "The edited schedule starts on the selected future date.")

    let skipped = try store.skip(wednesdayRows[0], now: wednesday.date(in: calendar)!)
    try requireRoutine(try store.occurrences(on: wednesday).first { $0.id == wednesdayRows[0].id }?.status(asOf: thursday) == .skipped,
                       "Skip only the chosen slot.")
    try requireRoutine(try store.occurrences(on: thursday).count == 2, "Skipping must leave recurrence intact.")
    try store.undo(skipped)
    try requireRoutine(try store.occurrences(on: wednesday).first { $0.id == wednesdayRows[0].id }?.skippedAt == nil,
                       "Undo Skip permits the next check-in on that slot.")

    let moving = try store.occurrences(on: wednesday).first { $0.id == wednesdayRows[0].id }!
    do {
        _ = try store.move(moving, to: thursday)
        preconditionFailure("An existing target-day occurrence requires explicit confirmation.")
    } catch RoutineError.collision { }
    let moved = try store.move(moving, to: thursday, allowCollision: true)
    try requireRoutine(try store.occurrences(on: wednesday).count == 1, "The moved row must not remain on its source day.")
    let destination = try store.occurrences(on: thursday)
    try requireRoutine(destination.count == 3 && destination.contains { $0.id == moving.id && $0.originalDay == wednesday },
                       "A confirmed move preserves the source identity and other destination slots.")
    try requireRoutine(try store.recordedOccurrences().map(\.id) == [first.id],
                       "History excludes a move without recorded progress and never projects untouched slots.")
    try store.undo(moved)
    try requireRoutine(try store.occurrences(on: wednesday).count == 2, "Undo Move must restore the source only.")

    let wednesdayAfterUndo = try store.occurrences(on: wednesday)
    let rescheduled = wednesdayAfterUndo.first { $0.id == moving.id }!
    let skippedSlot = wednesdayAfterUndo.first { $0.id != moving.id }!
    _ = try store.skip(skippedSlot, now: wednesday.date(in: calendar)!)
    _ = try store.move(rescheduled, to: thursday, allowCollision: true, now: wednesday.date(in: calendar)!)
    let movedSlot = try store.occurrences(on: thursday).first { $0.id == moving.id }!
    _ = try store.toggle(movedSlot, stepID: edited.steps[0].id, now: thursday.date(in: calendar)!)

    _ = try store.pause(routineID, on: friday, resumeOn: sunday, now: thursday.date(in: calendar)!)
    try requireRoutine(try store.occurrences(on: friday).isEmpty && store.occurrences(on: saturday).isEmpty,
                       "Paused dates have no required routine slots.")
    try requireRoutine(try store.occurrences(on: sunday).count == 2, "The approved schedule resumes independently of missed or paused days.")
    _ = try store.archive(routineID, on: sunday, now: sunday.date(in: calendar)!)
    try requireRoutine(try store.occurrences(on: sunday).isEmpty, "Archive suppresses future schedule projection.")

    let reopenedModel = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                           RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                                           TypeMemory.self, configurations: configuration)
    let reloaded = RoutineStore(context: reopenedModel.mainContext, calendar: calendar)
    let old = try reloaded.occurrences(on: monday).first { $0.id == first.id }!
    try requireRoutine(old.completedAt == tuesdayAtNoon && old.spec.title == "Skincare", "Progress and revisions must survive opening a new model container.")

    let outcomes = try reloaded.recordedOccurrences()
    try requireRoutine(outcomes.count == 3 && Set(outcomes.map(\.id)) == [first.id, skippedSlot.id, movedSlot.id],
                       "Unbounded History returns exactly the recorded completed, skipped, and partial outcomes after archive and reload.")
    try requireRoutine(outcomes.first { $0.id == first.id } == old && tags.matches(old.spec.tagKeys, filter: work.key),
                       "The History result shares its planner identity, historical revision, and inherited tag membership.")
    let wednesdayHistory = try reloaded.recordedOccurrences(from: wednesday, through: wednesday)
    let thursdayHistory = try reloaded.recordedOccurrences(from: thursday, through: thursday)
    try requireRoutine(wednesdayHistory.map(\.id) == [skippedSlot.id] && wednesdayHistory.first?.status(asOf: sunday) == .skipped &&
                       thursdayHistory.map(\.id) == [movedSlot.id] && thursdayHistory.first?.status(asOf: sunday) == .partial,
                       "History date bounds use the moved occurrence's scheduled day, and preserve its partial progress.")

    let futureStart = monday.adding(days: 9)!
    let futureID = UUID()
    let future = RoutineSpec(title: "Reading", startDay: futureStart)
    let creation = try store.create(future, key: futureID, now: mondayAtNoon)
    try requireRoutine(try store.occurrences(on: monday).allSatisfy { $0.routineID != futureID }, "A future start must not project early slots.")
    try store.undo(creation)
    try requireRoutine(try store.definition(futureID) == nil, "Undo creation removes the unused routine.")

    for number in 1...30 {
        _ = try store.create(RoutineSpec(title: "Routine \(number)", slots: [RoutineSlot(daypart: .morning), RoutineSlot(daypart: .evening)]),
                             now: mondayAtNoon)
    }
    let countBefore = try context.fetchCount(FetchDescriptor<RoutineOccurrenceRecord>())
    let denseWeek = try store.occurrences(from: monday, through: sunday)
    try requireRoutine(denseWeek.filter { $0.routineID != routineID }.count == 420, "Thirty twice-daily templates project an entire week without database writes.")
    try requireRoutine(try context.fetchCount(FetchDescriptor<RoutineOccurrenceRecord>()) == countBefore,
                       "Projection must remain sparse with a crowded collection.")

    try store.delete(routineID)
    try requireRoutine(try store.definition(routineID) == nil && store.occurrences(on: monday).allSatisfy { $0.routineID != routineID },
                       "Explicit deletion removes the routine, its history, and its exceptions.")
    try requireRoutine(try store.recordedOccurrences().isEmpty, "Deleted routines no longer appear in unbounded History.")
    // Rename on approval and on a saved routine. Approval must not keep stale Workout defaults.
    let draft = CaptureDraft(kind: .plan, title: "Pills", tagNames: ["Work"],
                             routine: RoutineSpec(title: "Workout"), itemType: .workout, itemTypeSource: .recognised)
    _ = try TagStore(context: context).save([draft], batch: UUID(), source: nil, demo: false,
                                            calendar: calendar, routineNow: mondayAtNoon)
    let renamed = try store.definition(draft.id)!
    precondition(renamed.itemType == .medicine && renamed.notifyChoice == .defaults(for: .medicine))
    let saved = try store.occurrences(on: monday).first { $0.routineID == draft.id }!.spec
    precondition(saved.title == "Pills" && saved.tagKeys == [work.key])
    var workout = saved
    workout.title = "Workout"
    let rename = try store.edit(draft.id, spec: workout, effectiveOn: monday, now: mondayAtNoon)
    precondition(renamed.itemType == .workout && !renamed.notifyChoice.privateText)
    try store.undo(rename)
    precondition(renamed.itemType == .medicine && renamed.notifyChoice.privateText)
    let clear = try store.setType(nil, for: draft.id, now: mondayAtNoon)
    let memories = TypeMemoryStore(context: context)
    let learned = try memories.memory()
    precondition(learned.names["pill"] != nil && learned.names["pill"]?.type == nil)
    try store.undo(clear.undo)
    let reverted = try memories.memory()
    precondition(reverted.names["pill"] == nil && renamed.itemType == .medicine && renamed.typeSource == .recognised)
    try store.setType(nil, for: draft.id, now: mondayAtNoon)
    _ = try store.edit(draft.id, spec: workout, effectiveOn: monday, now: mondayAtNoon)
    precondition(renamed.itemType == nil && renamed.typeSource == .person)
    let manualID = UUID()
    _ = try store.create(saved, key: manualID, now: mondayAtNoon)
    try requireRoutine(try store.definition(manualID)?.itemType == nil, "Manual creation reads the remembered no-type choice.")

    let initial = TypeRecognizer.corrections(title: "Face", items: ["milk"], from: .shopping, to: .personalCare)
    let followOn = TypeRecognizer.corrections(title: "Other", items: ["milk"], from: .personalCare,
                                            to: nil, memory: ItemTypeMemory(entries: initial))
    let corrected = TypeRecognizer.recogniseList(title: "Another", items: ["milk"],
                                                memory: ItemTypeMemory(entries: initial + followOn))
    precondition(corrected.type == nil, "A learned word can itself be corrected.")
    precondition(TypeRecognizer.recogniseList(title: "For Lisbon", items: ["passport", "notebook"]).type == .packing)
    precondition(TypeRecognizer.recogniseList(title: "", items: ["sourdough", "quinoa"]).type == .shopping)
    precondition(TypeRecognizer.recogniseList(title: "", items: ["packing cubes", "earplugs"]).type == .packing)
    precondition(TypeRecognizer.hasMedicineWord("semaglutide"))

    print("Routine recurrence, DST, independent slots, versioning, persistence, skip, move, pause, archive, History, and undo examples passed.")
}

try await verifyRoutineExamples()
