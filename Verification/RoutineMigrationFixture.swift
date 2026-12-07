// This entry point is compiled with the audited, pre-routine models by verify-models.sh.
@MainActor
func writeBaselineRoutineFixture(to url: URL) throws {
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   configurations: ModelConfiguration(url: url))
    let context = model.mainContext
    let zone = TimeZone(identifier: "America/Los_Angeles")!
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7))!
    let deadline = calendar.date(byAdding: .day, value: 4, to: day)!
    let work = WeekTag("Work")
    let huddle = WeekTag("Huddle")
    huddle.parentKey = work.key
    huddle.aliases = ["The studio"]
    context.insert(work)
    context.insert(huddle)
    let idea = Entry("Private groups", kind: .idea, note: "Keep the original idea.")
    idea.archivedAt = day
    idea.updateTags([huddle.key])
    context.insert(idea)
    let report = Entry("Submit the report", day: day, minutes: 540, sourceIdea: idea.key)
    report.deadline = deadline
    report.repeatRule = TaskRepeatRule.weekly.rawValue
    report.updateTags([huddle.key])
    EntryLifecycle(completed: true, completedAt: day).apply(to: report)
    let successor = TaskRepeatRule.successor(after: report, calendar: calendar)!
    context.insert(report)
    context.insert(successor)
    try context.save()

    let approved = CaptureDraft(kind: .plan, title: "Email the designer", day: day, tagNames: ["Huddle"])
    let pending = CaptureDraft(kind: .idea, title: "Program sharing", tagNames: ["Huddle"])
    let batchID = UUID()
    let store = TagStore(context: context)
    _ = try store.save([approved], batch: batchID, source: nil, demo: false)
    var review = ReviewState(source: "Email the designer and save an idea for program sharing.",
                             drafts: [approved, pending], flagged: [pending.id], approved: [approved.id])
    review.approvalSnapshots[approved.id] = try store.snapshot(approved.id)
    try store.storeReview(review, key: batchID)
}

try await writeBaselineRoutineFixture(to: URL(fileURLWithPath: CommandLine.arguments[1]))
