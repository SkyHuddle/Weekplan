// Concatenate after the Weekplan models, the preferences store, and RoutineAvailability.
@MainActor
func verifyPlanningPreferences() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let configuration = ModelConfiguration(url: url)
    let model = try ModelContainer(for: WeekTag.self, PlanningPreference.self, configurations: configuration)
    let context = model.mainContext
    let store = PlanningPreferenceStore(context: context)
    let work = WeekTag("Work")
    context.insert(work)
    try context.save()
    let workKey = work.key

    func expectRejected(_ action: () throws -> Void) {
        do {
            try action()
            preconditionFailure("Expected the preference to be rejected")
        } catch is OrganizationError {
            // A controlled validation error leaves the saved preferences untouched.
        } catch {
            preconditionFailure("Unexpected error: \(error)")
        }
    }

    let createdAt = Date(timeIntervalSince1970: 10_000)
    let initialDraft = PlanningPreferenceDraft(time: .afternoon, activity: "  Errands\n  and shopping  ", tagKey: workKey)
    let timing = try store.save(initialDraft, now: createdAt)
    let key = timing.key
    let initialRevision = timing.revision
    precondition(timing.source == "settings" && timing.revisedAt == createdAt)
    precondition(timing.draft?.time == .afternoon && timing.draft?.tagKey == workKey)
    precondition(timing.draft?.activity == "Errands and shopping")

    expectRejected {
        try store.save(PlanningPreferenceDraft(time: .evening, activity: "ERRANDS and shopping", tagKey: workKey))
    }
    let global = try store.save(PlanningPreferenceDraft(time: .morning, activity: "Errands and shopping"))
    precondition(global.key != key && global.scopeTagKey == nil)
    expectRejected {
        try store.save(PlanningPreferenceDraft(time: .anytime, tagKey: UUID()))
    }

    let revisedAt = createdAt.addingTimeInterval(60)
    let revisedDraft = PlanningPreferenceDraft(time: .evening, activity: "Errands", tagKey: workKey)
    let revised = try store.save(revisedDraft, editing: key, now: revisedAt)
    precondition(revised.key == key && revised.revisedAt == revisedAt && revised.revision != initialRevision)
    precondition(revised.draft == revisedDraft)
    let revision = revised.revision
    let replay = try store.save(revisedDraft, editing: key, now: revisedAt.addingTimeInterval(60))
    precondition(replay.revision == revision && replay.revisedAt == revisedAt)

    let weekend = try store.save(PlanningPreferenceDraft(kind: .lighterWeekends, activity: "Unused", tagKey: workKey))
    let reset = try store.save(PlanningPreferenceDraft(kind: .weeklyReset, weekday: .sunday, tagKey: workKey))
    precondition(weekend.activity == nil && weekend.scopeTagKey == workKey)
    precondition(reset.draft?.weekday == .sunday && reset.scopeTagKey == nil)
    expectRejected {
        try store.save(PlanningPreferenceDraft(kind: .weeklyReset, weekday: .monday))
    }

    let reopened = try ModelContainer(for: WeekTag.self, PlanningPreference.self,
                                      configurations: ModelConfiguration(url: url))
    let reopenedContext = reopened.mainContext
    let reopenedStore = PlanningPreferenceStore(context: reopenedContext)
    let saved = try reopenedContext.fetch(FetchDescriptor<PlanningPreference>())
    precondition(saved.count == 4 && saved.first { $0.key == key }?.draft == revisedDraft)
    precondition(saved.first { $0.key == reset.key }?.draft?.weekday == .sunday)

    // A removed tag cannot broaden a preference to all planning silently.
    let reopenedTag = try reopenedContext.fetch(FetchDescriptor<WeekTag>()).first!
    reopenedContext.delete(reopenedTag)
    try reopenedContext.save()
    precondition(saved.first { $0.key == key }?.scopeTagKey == workKey)
    expectRejected {
        try reopenedStore.save(revisedDraft, editing: key)
    }
    let recovered = try reopenedStore.save(PlanningPreferenceDraft(time: .evening, activity: "Errands"), editing: key)
    precondition(recovered.scopeTagKey == nil && recovered.key == key)
    try reopenedStore.remove(key)
    try reopenedStore.remove(key)
    let final = try reopenedContext.fetch(FetchDescriptor<PlanningPreference>())
    precondition(final.count == 3 && !final.contains { $0.key == key })
}

func verifyRoutineAvailability() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day = RoutineDay(rawValue: 20261207)
    let start = day.instant(at: 480, in: calendar)!

    func occurrence(_ id: String, minutes: Int? = 480, duration: Int? = 30,
                    completedAt: Date? = nil, skippedAt: Date? = nil) -> RoutineOccurrence {
        let slot = RoutineSlot(daypart: .morning, minutes: minutes)
        let steps = [RoutineStep(title: "Make bed"), RoutineStep(title: "Review the day")]
        let spec = RoutineSpec(title: "Morning routine", slots: [slot], steps: steps, durationMinutes: duration)
        return RoutineOccurrence(id: id, routineID: UUID(), revisionID: UUID(), spec: spec, slot: slot,
                                 originalDay: day, scheduledDay: day, completedSteps: [steps[0].id: start],
                                 completedAt: completedAt, skippedAt: skippedAt, mutationID: nil)
    }

    let fixed = RoutineAvailability.interval(for: occurrence("fixed"), calendar: calendar)!
    precondition(fixed.id == "routine/fixed" && fixed.start == start)
    precondition(fixed.end == start.addingTimeInterval(1_800))
    precondition(RoutineAvailability.interval(for: occurrence("flexible", minutes: nil), calendar: calendar) == nil)
    precondition(RoutineAvailability.interval(for: occurrence("unknown-duration", duration: nil), calendar: calendar) == nil)
    precondition(RoutineAvailability.interval(for: occurrence("completed", completedAt: start), calendar: calendar) == nil)
    precondition(RoutineAvailability.interval(for: occurrence("skipped", skippedAt: start), calendar: calendar) == nil)
    precondition(RoutineAvailability.BusyInterval(id: "zero", start: start, durationMinutes: 0) == nil)

    let pastBoundary = RoutineAvailability.BusyInterval(id: "before", start: start.addingTimeInterval(-900), durationMinutes: 15)!
    let futureBoundary = RoutineAvailability.BusyInterval(id: "after", start: fixed.end, durationMinutes: 15)!
    precondition(!fixed.overlaps(pastBoundary) && !fixed.overlaps(futureBoundary))
    let earlier = RoutineAvailability.BusyInterval(id: "earlier", start: start.addingTimeInterval(-60), durationMinutes: 2)!
    let later = RoutineAvailability.BusyInterval(id: "later", start: start.addingTimeInterval(600), durationMinutes: 30)!
    let repeated = RoutineAvailability.BusyInterval(id: later.id, start: start.addingTimeInterval(660), durationMinutes: 25)!
    let scheduled = [later, fixed, repeated, earlier, pastBoundary, futureBoundary]
    precondition(RoutineAvailability.conflicts(for: fixed, among: scheduled) == [earlier, later])
}

try await verifyPlanningPreferences()
verifyRoutineAvailability()
print("Explicit planning preferences, persistence, removal, and known-duration availability examples passed.")
