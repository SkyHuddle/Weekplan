// This entry point is compiled with the current models by verify-models.sh. It opens a store written by
// RoutineStepTimesMigrationFixture.swift with the models from before steps could belong to one time.
@MainActor
func verifyStepTimesMigration(at url: URL) throws {
    let model = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                                   RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                                   PlanningPreference.self, TypeMemory.self, configurations: ModelConfiguration(url: url))
    let context = model.mainContext
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
    let store = RoutineStore(context: context, calendar: calendar)
    let monday = RoutineDay(rawValue: 20261207)
    let tuesday = monday.adding(days: 1)!
    let routineID = UUID(uuidString: "5E1F0000-0000-4000-8000-000000000001")!
    let morningID = UUID(uuidString: "5E1F0000-0000-4000-8000-000000000011")!
    let eveningID = UUID(uuidString: "5E1F0000-0000-4000-8000-000000000012")!
    let cleanseID = UUID(uuidString: "5E1F0000-0000-4000-8000-000000000021")!
    let moisturizeID = UUID(uuidString: "5E1F0000-0000-4000-8000-000000000022")!

    let definition = try store.definition(routineID)!
    precondition(definition.typeName == nil && definition.typeSourceName == nil && definition.notifyData == nil)
    precondition(definition.itemType == nil && definition.notifyChoice == RoutineNotifyChoice(),
                 "A routine made before types has no type and notifies only at its clock times.")

    let rows = try store.occurrences(on: monday)
    precondition(rows.count == 2)
    let morningRow = rows.first { $0.slot.id == morningID }!
    let eveningRow = rows.first { $0.slot.id == eveningID }!
    precondition(morningRow.spec.steps.allSatisfy { $0.slotIDs == nil && $0.amount == nil })
    precondition(morningRow.steps.map(\.id) == [cleanseID, moisturizeID] && eveningRow.steps.map(\.id) == [cleanseID, moisturizeID],
                 "Every step stays on every time.")
    precondition(morningRow.status(asOf: tuesday) == .partial && morningRow.completedStepCount == 1,
                 "Recorded progress keeps its meaning.")
    precondition(eveningRow.status(asOf: tuesday) == .notCheckedOff)

    _ = try store.markAllDone(morningRow, now: tuesday.date(in: calendar)!)
    let done = try store.occurrences(on: monday).first { $0.id == morningRow.id }!
    precondition(done.status(asOf: tuesday) == .completed && Set(done.completedSteps.keys) == Set([cleanseID, moisturizeID]))

    try store.setType(.personalCare, for: routineID)
    precondition(definition.itemType == .personalCare && definition.typeSource == .person)
    try TypeMemoryStore(context: context).remember([TypeMemoryEntry(key: "name:skincare", type: .personalCare, notType: nil)])
    let memory = try TypeMemoryStore(context: context).memory()
    precondition(memory.names["skincare"]?.type == .personalCare)

    // Steps written before amounts and times decode with neither.
    let oldSteps = try JSONDecoder().decode([RoutineStep].self,
                                            from: Data(#"[{"id":"5E1F0000-0000-4000-8000-000000000021","title":"Cleanse"}]"#.utf8))
    precondition(oldSteps.count == 1 && oldSteps[0].id == cleanseID && oldSteps[0].slotIDs == nil && oldSteps[0].amount == nil)
    print("A store from before steps by time opened with every step on every time, its progress, and room for types.")
}

try await verifyStepTimesMigration(at: URL(fileURLWithPath: CommandLine.arguments[1]))
