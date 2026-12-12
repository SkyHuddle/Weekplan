// This entry point is compiled with the current models by verify-models.sh.
@MainActor
func verifyRoutineMigration(at url: URL, addRoutine: Bool) throws {
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self, PlanningPreference.self,
                                   TypeMemory.self,
                                   configurations: ModelConfiguration(url: url))
    let context = model.mainContext
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
    let deadline = calendar.date(byAdding: .day, value: 4, to: day)!
    let items = try context.fetch(FetchDescriptor<Entry>())
    precondition(items.count == 4)
    let idea = items.first { $0.title == "Private groups" }!
    let reports = items.filter { $0.title == "Submit the report" }
    let original = reports.first(where: \.completed)!
    let successor = reports.first { !$0.completed }!
    precondition(items.allSatisfy { $0.priorityDay == nil })
    precondition(idea.note == "Keep the original idea." && idea.kind == .idea && idea.archivedAt == day)
    precondition(original.completedAt == day && original.deadline == deadline && original.sourceIdea == idea.key)
    precondition(original.nextOccurrenceKey == successor.key && original.seriesKey == successor.seriesKey)
    precondition(successor.plannedDay == calendar.date(byAdding: .day, value: 7, to: day))

    let tagStore = TagStore(context: context)
    let tags = try tagStore.index()
    let huddle = tags.resolve("The studio")!
    let work = tags.resolve("Work")!
    precondition(tags.matches(original.tagKeys, filter: work.key) && original.tagKeys == [huddle.key])
    let session = try context.fetch(FetchDescriptor<ReviewSession>()).first!
    let review = session.review!
    let approval = review.drafts.first { $0.title == "Email the designer" }!
    let pending = review.drafts.first { $0.title == "Program sharing" }!
    precondition(review.approved == [approval.id] && review.flagged == [pending.id])
    precondition(review.pending.map(\.id) == [pending.id] && review.approvalSnapshots[approval.id] != nil)
    let approvedKeys = try tagStore.approvedKeys(in: session.key)
    precondition(approvedKeys == [approval.id] && items.contains { $0.key == approval.id })

    let routineDay = RoutineDay(day, calendar: calendar)
    let routines = RoutineStore(context: context, calendar: calendar)
    if addRoutine {
        _ = try routines.create(RoutineSpec(title: "Skincare", tagKeys: [huddle.key],
                                            slots: [RoutineSlot(daypart: .evening)], startDay: routineDay), now: day)
    }
    let projected = try routines.occurrences(on: routineDay)
    precondition(projected.count == 1 && projected.first?.spec.title == "Skincare")
    precondition(projected.first?.spec.tagKeys == [huddle.key])
    print("Audited Weekplan store migrated with repeat links, deadlines, completed/archive history, tags, and review state intact.")
}

try await verifyRoutineMigration(at: URL(fileURLWithPath: CommandLine.arguments[1]),
                                 addRoutine: CommandLine.arguments.contains("--add-routine"))
