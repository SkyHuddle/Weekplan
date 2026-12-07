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

func verifyEarlierStarts() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day = RoutineDay(rawValue: 20261207)
    let yesterday = day.adding(days: -1)!
    let date = day.date(in: calendar)!
    let now = day.instant(at: 8 * 60, in: calendar)!
    let task = Entry("Finish outline", day: date, minutes: 11 * 60)
    let outsideFilter = Entry("Meet the illustrator", day: date, minutes: 10 * 60 + 45)
    task.tagKeys = [UUID()]
    outsideFilter.tagKeys = [UUID()]

    func routine(_ name: String, on day: RoutineDay, at minute: Int, duration: Int?, scheduled: Bool = true) -> RoutineOccurrence {
        let slot = RoutineSlot(minutes: minute)
        let spec = RoutineSpec(title: name, slots: [slot], durationMinutes: duration)
        return RoutineOccurrence(id: name, routineID: UUID(), revisionID: UUID(), spec: spec, slot: slot,
                                 originalDay: day, scheduledDay: day, completedSteps: [:], completedAt: nil,
                                 skippedAt: nil, mutationID: nil, isScheduled: scheduled)
    }

    let block = routine("Exercise", on: day, at: 10 * 60, duration: 30)
    let startOnly = routine("Call home", on: day, at: 10 * 60 + 30, duration: nil)
    let paused = routine("Paused study", on: day, at: 9 * 60 + 45, duration: 15, scheduled: false)
    let routines = [block, startOnly, paused]
    let found = RoutineAvailability.earlierStart(for: task, among: [task, outsideFilter], routines: routines,
                                                 calendar: calendar, now: now)
    precondition(found?.minutes == 9 * 60 + 45,
                 "An unrelated active task, occupied routine, and unknown-duration routine start all block a suggestion.")
    precondition(RoutineAvailability.earlierStart(for: task, among: [task], routines: routines,
                                                  calendar: calendar, now: now)?.minutes == 10 * 60 + 45,
                 "An unknown duration protects its saved start without inventing an occupied span.")
    precondition(RoutineAvailability.isEarlierStartAvailable(9 * 60 + 45, for: task, among: [task], routines: routines,
                                                              calendar: calendar, now: now),
                 "A displayed suggestion can still be accepted when a nearer candidate opens up.")
    precondition(!RoutineAvailability.isEarlierStartAvailable(10 * 60 + 45, for: task, among: [task, outsideFilter],
                                                               routines: routines, calendar: calendar, now: now),
                 "Revalidate against a new collision before saving a suggested start.")

    let leaving = routine("Morning practice", on: day, at: 10 * 60 + 30, duration: 15)
    precondition(RoutineAvailability.earlierStart(for: task, among: [task], routines: [leaving],
                                                  calendar: calendar, now: now)?.minutes == 10 * 60 + 45,
                 "A routine's end leaves its boundary minute open.")
    let afterLastCandidate = day.instant(at: 10 * 60 + 45, in: calendar)!
    precondition(RoutineAvailability.earlierStart(for: task, among: [task], routines: [], calendar: calendar,
                                                  now: afterLastCandidate) == nil,
                 "A start at the current instant or in the past is unavailable.")

    let midnightTask = Entry("Morning delivery", day: date, minutes: 45)
    let overnight = routine("Night shift", on: yesterday, at: 23 * 60 + 45, duration: 60)
    let nightNow = yesterday.instant(at: 23 * 60 + 30, in: calendar)!
    precondition(RoutineAvailability.earlierStart(for: midnightTask, among: [], routines: [overnight],
                                                  calendar: calendar, now: nightNow) == nil,
                 "A known routine interval from the preceding date can occupy the entire earlier range.")

    task.repeatRule = TaskRepeatRule.weekly.rawValue
    precondition(!RoutineAvailability.canSuggestEarlierStart(for: task))
    task.repeatRule = nil
    task.seriesKey = UUID()
    precondition(!RoutineAvailability.canSuggestEarlierStart(for: task))
    task.seriesKey = nil
    task.completed = true
    precondition(!RoutineAvailability.canSuggestEarlierStart(for: task))
    task.completed = false
    task.kindName = "Appointment"
    precondition(!RoutineAvailability.canSuggestEarlierStart(for: task), "An unrecognized entry type never becomes an eligible task.")

    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let spring = RoutineDay(rawValue: 20270314)
    let gapTask = Entry("Morning call", day: spring.date(in: calendar), minutes: 3 * 60 + 15)
    let afterGap = routine("Routine", on: spring, at: 3 * 60, duration: 15)
    let beforeGap = spring.instant(at: 60, in: calendar)!
    precondition(RoutineAvailability.earlierStart(for: gapTask, among: [], routines: [afterGap],
                                                  calendar: calendar, now: beforeGap)?.minutes == 1 * 60 + 45,
                 "Skip nonexistent clock labels during a DST gap without offering a busy shifted minute.")
}

try await verifyPlanningPreferences()
verifyRoutineAvailability()
verifyEarlierStarts()
print("Explicit planning preferences, persistence, removal, known-duration availability and earlier-start examples passed.")
