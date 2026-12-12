// This entry point is compiled by verify-models.sh with the models as they were before a step could belong
// to one time (commit cbbae6a): routines have no type, no notification choice, and steps have no times or amounts.
@MainActor
func writeStepTimesFixture(to url: URL) throws {
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                                   configurations: ModelConfiguration(url: url))
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let store = RoutineStore(context: model.mainContext, calendar: calendar)
    let monday = RoutineDay(rawValue: 20261207)
    let mondayAtNoon = monday.date(in: calendar)!
    let routineID = UUID(uuidString: "5E1F0000-0000-4000-8000-000000000001")!
    let morning = RoutineSlot(id: UUID(uuidString: "5E1F0000-0000-4000-8000-000000000011")!, daypart: .morning)
    let evening = RoutineSlot(id: UUID(uuidString: "5E1F0000-0000-4000-8000-000000000012")!, daypart: .evening)
    let cleanse = RoutineStep(id: UUID(uuidString: "5E1F0000-0000-4000-8000-000000000021")!, title: "Cleanse")
    let moisturize = RoutineStep(id: UUID(uuidString: "5E1F0000-0000-4000-8000-000000000022")!, title: "Moisturize")
    _ = try store.create(RoutineSpec(title: "Skincare", slots: [morning, evening], steps: [cleanse, moisturize], startDay: monday),
                         key: routineID, now: mondayAtNoon)
    let morningRow = try store.occurrences(on: monday).first { $0.slot.id == morning.id }!
    _ = try store.toggle(morningRow, stepID: cleanse.id, now: mondayAtNoon)
}

try await writeStepTimesFixture(to: URL(fileURLWithPath: CommandLine.arguments[1]))
