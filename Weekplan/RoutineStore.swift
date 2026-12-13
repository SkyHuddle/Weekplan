import Foundation
import SwiftData

@Model
final class RoutineDefinition {
    var key: UUID
    var createdAt: Date
    var revisionMarker: UUID
    // Type and notification choices apply at once, so they live here rather than in the dated spec.
    // All three are optional so stores written before they existed open unchanged.
    var typeName: String? = nil
    var typeSourceName: String? = nil
    var notifyData: Data? = nil

    init(key: UUID, createdAt: Date, revisionMarker: UUID) {
        self.key = key
        self.createdAt = createdAt
        self.revisionMarker = revisionMarker
    }
}

extension RoutineDefinition {
    var itemType: ItemType? { typeName.flatMap(ItemType.init(rawValue:)) }
    var typeSource: TypeSource? { typeSourceName.flatMap(TypeSource.init(rawValue:)) }

    /// A routine with no stored choice notifies only at its clock times.
    var notifyChoice: RoutineNotifyChoice {
        guard let notifyData, let choice = try? JSONDecoder().decode(RoutineNotifyChoice.self, from: notifyData) else {
            return RoutineNotifyChoice().protectingMedicine(itemType)
        }
        return choice.protectingMedicine(itemType)
    }
}

/// Schedule and visibility are independent. Editing a schedule does not unpause it.
@Model
final class RoutineRevision {
    var key: UUID
    var routineID: UUID
    var effectiveDayKey: Int
    var sequence: Int
    var specData: Data?
    var stateName: String?
    var resumeDayKey: Int?

    fileprivate init(routineID: UUID, effective: RoutineDay, sequence: Int, specData: Data? = nil,
                     state: RoutineDefinitionState? = nil, resumeDay: RoutineDay? = nil) {
        key = UUID()
        self.routineID = routineID
        effectiveDayKey = effective.rawValue
        self.sequence = sequence
        self.specData = specData
        stateName = state?.rawValue
        resumeDayKey = resumeDay?.rawValue
    }
}

/// Only an explicit change creates a record. Untouched occurrences are projected.
@Model
final class RoutineOccurrenceRecord {
    var key: String
    var routineID: UUID
    var revisionID: UUID
    var slotID: UUID
    var originalDayKey: Int
    var scheduledDayKey: Int
    var progressData: Data
    var completedAt: Date?
    var skippedAt: Date?
    var mutationID: UUID

    fileprivate init(occurrence: RoutineOccurrence, values: RoutineProgress, progressData: Data, mutationID: UUID) {
        key = occurrence.id
        routineID = occurrence.routineID
        revisionID = occurrence.revisionID
        slotID = occurrence.slot.id
        originalDayKey = occurrence.originalDay.rawValue
        scheduledDayKey = values.scheduledDay.rawValue
        self.progressData = progressData
        completedAt = values.completedAt
        skippedAt = values.skippedAt
        self.mutationID = mutationID
    }

    fileprivate func progress() throws -> RoutineProgress {
        RoutineProgress(scheduledDay: RoutineDay(rawValue: scheduledDayKey),
                        completedSteps: try JSONDecoder().decode([UUID: Date].self, from: progressData),
                        completedAt: completedAt, skippedAt: skippedAt)
    }

    fileprivate func apply(_ values: RoutineProgress, mutationID: UUID) throws {
        progressData = try JSONEncoder().encode(values.completedSteps)
        scheduledDayKey = values.scheduledDay.rawValue
        completedAt = values.completedAt
        skippedAt = values.skippedAt
        self.mutationID = mutationID
    }
}

fileprivate struct RoutineProgress: Equatable {
    var scheduledDay: RoutineDay
    var completedSteps: [UUID: Date] = [:]
    var completedAt: Date?
    var skippedAt: Date?

    var hasRecordedOutcome: Bool {
        completedAt != nil || skippedAt != nil || !completedSteps.isEmpty
    }

    mutating func updateParent(using steps: [RoutineStep]) {
        let stamps = steps.compactMap { completedSteps[$0.id] }
        completedAt = stamps.count == steps.count ? stamps.max() : nil
    }
}

struct RoutineUndo {
    fileprivate enum Change {
        case creation
        case revision(UUID)
        case typeCorrection(TypeMemoryUndo?)
        case occurrence(String, before: RoutineProgress?)
    }

    fileprivate struct TypeState {
        let typeName: String?
        let sourceName: String?
        let notifyData: Data?

        init(_ definition: RoutineDefinition) {
            typeName = definition.typeName
            sourceName = definition.typeSourceName
            notifyData = definition.notifyData
        }

        func restore(_ definition: RoutineDefinition) {
            definition.typeName = typeName
            definition.typeSourceName = sourceName
            definition.notifyData = notifyData
        }
    }

    fileprivate var previousType: TypeState? = nil
    fileprivate let change: Change
    fileprivate let routineID: UUID
    fileprivate let mutationID: UUID
}

/// All mutations are serialized on the main actor with the other Weekplan writes.
@MainActor
struct RoutineStore {
    let context: ModelContext
    var calendar: Calendar = .current

    func definition(_ id: UUID) throws -> RoutineDefinition? {
        try context.fetch(FetchDescriptor<RoutineDefinition>(predicate: #Predicate { $0.key == id })).first
    }

    /// Capture can stage this inside its own transaction with the approval receipt.
    @discardableResult
    func stageCreation(_ spec: RoutineSpec, key: UUID, now: Date = .now, type: ItemType? = nil,
                       typeSource: TypeSource? = nil, notify: RoutineNotifyChoice? = nil) throws -> RoutineDefinition {
        if let existing = try definition(key) { return existing }
        let effective = RoutineDay(now, calendar: calendar)
        let normalized = try normalizedSpec(spec, defaultStart: effective)
        guard let start = normalized.startDay, start.weekday != nil else {
            throw RoutineError.invalid("Choose a valid start date for this routine.")
        }
        let data = try JSONEncoder().encode(normalized)
        let definition = RoutineDefinition(key: key, createdAt: now, revisionMarker: UUID())
        definition.typeName = type?.rawValue
        definition.typeSourceName = typeSource?.rawValue ?? (type == nil ? nil : TypeSource.recognised.rawValue)
        if notify != nil || type == .medicine {
            let choice = notify ?? .defaults(for: type)
            definition.notifyData = try JSONEncoder().encode(choice.protectingMedicine(type))
        }
        context.insert(definition)
        context.insert(RoutineRevision(routineID: key, effective: min(start, effective), sequence: 0,
                                       specData: data, state: .active))
        return definition
    }

    func create(_ spec: RoutineSpec, key: UUID = UUID(), now: Date = .now, type: ItemType? = nil,
                typeSource: TypeSource? = nil, notify: RoutineNotifyChoice? = nil) throws -> RoutineUndo {
        try transaction {
            var inferred = type
            if type == nil, typeSource == nil {
                let memory = try TypeMemoryStore(context: context).memory()
                inferred = TypeRecognizer.recogniseRoutine(spec, memory: memory).type
            }
            let definition = try stageCreation(spec, key: key, now: now, type: inferred, typeSource: typeSource, notify: notify)
            return RoutineUndo(change: .creation, routineID: key, mutationID: definition.revisionMarker)
        }
    }

    /// Sets or clears a routine's type at once (no dated revision). Notification choices that still equal the
    /// old type's defaults follow the new type; anything the person chose stays. Returns the previous values.
    @discardableResult
    func setType(_ type: ItemType?, source: TypeSource = .person, for id: UUID,
                 now: Date = .now) throws -> (type: ItemType?, notify: RoutineNotifyChoice, undo: RoutineUndo) {
        try transaction {
            guard let definition = try definition(id) else { throw RoutineError.missing }
            let oldType = definition.itemType
            let oldChoice = definition.notifyChoice
            let before = RoutineUndo.TypeState(definition)
            var memoryUndo: TypeMemoryUndo?
            if source == .person {
                let revisions = try history(of: id)
                let active = specRevision(for: RoutineDay(now, calendar: calendar), in: revisions)
                let spec = try decodeSpec(active ?? firstSpec(in: revisions))
                let store = TypeMemoryStore(context: context)
                let memory = try store.memory()
                let entries = TypeRecognizer.corrections(title: spec.title, items: TypeRecognizer.routineItems(spec),
                    from: oldType, to: type, recognised: TypeRecognizer.recogniseRoutine(spec, memory: memory),
                    memory: memory)
                memoryUndo = try store.stageRemember(entries, now: now)
            }
            try applyType(type, source: source, definition: definition)
            let undo = RoutineUndo(previousType: before, change: .typeCorrection(memoryUndo),
                                   routineID: id, mutationID: definition.revisionMarker)
            return (type: oldType, notify: oldChoice, undo: undo)
        }
    }

    /// Called inside the type correction or rename transaction.
    func applyType(_ type: ItemType?, source: TypeSource, definition: RoutineDefinition) throws {
        let oldChoice = definition.notifyChoice
        let choice = oldChoice.adjusted(from: definition.itemType, to: type)
        definition.typeName = type?.rawValue
        definition.typeSourceName = type == nil && source == .recognised ? nil : source.rawValue
        if choice != oldChoice || definition.notifyData != nil {
            definition.notifyData = try JSONEncoder().encode(choice)
        }
        definition.revisionMarker = UUID()
    }

    /// Notification choices apply from now, today included.
    func setNotifyChoice(_ choice: RoutineNotifyChoice, for id: UUID) throws {
        try transaction {
            guard let definition = try definition(id) else { throw RoutineError.missing }
            definition.notifyData = try JSONEncoder().encode(choice.protectingMedicine(definition.itemType))
            definition.revisionMarker = UUID()
        }
    }

    /// The stored choice of every routine, for the notification planner.
    func notifyChoices() throws -> [UUID: RoutineNotifyChoice] {
        var result: [UUID: RoutineNotifyChoice] = [:]
        for definition in try context.fetch(FetchDescriptor<RoutineDefinition>()) {
            result[definition.key] = definition.notifyChoice
        }
        return result
    }

    /// Used by capture so deletion and reopening the draft are one save.
    func stageUndoCreation(_ key: UUID, expectedRevision: UUID) throws {
        guard let definition = try definition(key), definition.revisionMarker == expectedRevision,
              try history(of: key).count == 1, try records(for: key).isEmpty else {
            throw RoutineError.changed
        }
        try stageDelete(definition)
    }

    func summaries(asOf day: RoutineDay) throws -> [RoutineSummary] {
        let histories = try timelines()
        return try histories.compactMap { id, versions -> RoutineSummary? in
            // Show future-starting templates in Manage Routines as soon as they are saved.
            guard let version = specRevision(for: day, in: versions) ?? versions.first(where: { $0.specData != nil }) else {
                return nil
            }
            let state = visibility(on: day, in: versions)
            return RoutineSummary(id: id, revisionID: version.key, spec: try decodeSpec(version),
                                  state: state.state, effectiveDay: RoutineDay(rawValue: version.effectiveDayKey),
                                  resumeDay: state.resumeDay)
        }.sorted { first, second in
            let comparison = first.spec.title.localizedStandardCompare(second.spec.title)
            return comparison == .orderedSame ? first.id.uuidString < second.id.uuidString : comparison == .orderedAscending
        }
    }

    func occurrences(on day: RoutineDay) throws -> [RoutineOccurrence] {
        try occurrences(from: day, through: day)
    }

    /// Reads logged outcomes across the requested dates without projecting untouched occurrences.
    func recordedOccurrences(from start: RoutineDay? = nil, through end: RoutineDay? = nil) throws -> [RoutineOccurrence] {
        if let start, start.weekday == nil { return [] }
        if let end, end.weekday == nil { return [] }
        let startKey = start?.rawValue ?? Int.min
        let endKey = end?.rawValue ?? Int.max
        guard startKey <= endKey else { return [] }
        let records = try context.fetch(FetchDescriptor<RoutineOccurrenceRecord>(predicate: #Predicate {
            $0.scheduledDayKey >= startKey && $0.scheduledDayKey <= endKey
        }))
        guard !records.isEmpty else { return [] }
        let histories = try timelines()
        var decoded: [UUID: RoutineSpec] = [:]
        return try records.compactMap {
            try persistedOccurrence($0, histories: histories, decoded: &decoded, recordedOnly: true)
        }.sorted(by: Self.occurrenceOrder)
    }

    func occurrences(from start: RoutineDay, through end: RoutineDay) throws -> [RoutineOccurrence] {
        guard start <= end, start.weekday != nil, end.weekday != nil else { return [] }
        let histories = try timelines()
        let startKey = start.rawValue
        let endKey = end.rawValue
        // Read both date columns so moving out suppresses the source and moving in is visible.
        let records = try context.fetch(FetchDescriptor<RoutineOccurrenceRecord>(predicate: #Predicate {
            ($0.originalDayKey >= startKey && $0.originalDayKey <= endKey) ||
                ($0.scheduledDayKey >= startKey && $0.scheduledDayKey <= endKey)
        }))
        let recordedKeys = Set(records.map(\.key))
        var decoded: [UUID: RoutineSpec] = [:]
        var byKey: [String: RoutineOccurrence] = [:]
        for record in records where (startKey...endKey).contains(record.scheduledDayKey) {
            byKey[record.key] = try persistedOccurrence(record, histories: histories, decoded: &decoded)
        }

        let definitions = try context.fetch(FetchDescriptor<RoutineDefinition>())
        let created = Dictionary(definitions.map { ($0.key, $0.createdAt) }, uniquingKeysWith: { first, _ in first })
        var day = start
        while day <= end {
            for (id, versions) in histories {
                guard visibility(on: day, in: versions).state == .active,
                      let revision = specRevision(for: day, in: versions) else { continue }
                let spec = try decoded[revision.key] ?? decodeSpec(revision)
                decoded[revision.key] = spec
                guard spec.includes(day) else { continue }
                for slot in spec.slots {
                    let key = RoutineOccurrence.key(routineID: id, day: day, slotID: slot.id)
                    if !recordedKeys.contains(key) {
                        if let createdAt = created[id], endedBeforeCreation(slot, on: day, createdAt: createdAt) { continue }
                        byKey[key] = makeOccurrence(routineID: id, revision: revision, spec: spec, slot: slot, origin: day)
                    }
                }
            }
            guard let next = day.adding(days: 1), next > day else { break }
            day = next
        }

        return byKey.values.sorted(by: Self.occurrenceOrder)
    }

    func edit(_ id: UUID, spec: RoutineSpec, effectiveOn day: RoutineDay, now: Date = .now) throws -> RoutineUndo {
        try transaction {
            let (definition, versions) = try requireTimeline(id)
            let today = RoutineDay(now, calendar: calendar)
            guard day >= today else { throw RoutineError.invalid("Choose today or a future date for this edit.") }
            let first = try decodeSpec(firstSpec(in: versions))
            if day == today,
               try records(for: id).contains(where: { $0.originalDayKey == day.rawValue }) {
                throw RoutineError.invalid("Today has recorded activity. Apply the edit to future occurrences.")
            }
            let normalized = try normalizedSpec(spec, defaultStart: first.startDay ?? day)
            let data = try JSONEncoder().encode(normalized)
            let previous = try decodeSpec(specRevision(for: day, in: versions) ?? firstSpec(in: versions))
            var receipt = insertRevision(routine: definition, history: versions, effective: day, specData: data)
            if previous.title != normalized.title, definition.typeSource != .person {
                let memory = try TypeMemoryStore(context: context).memory()
                let inferred = TypeRecognizer.recogniseRoutine(normalized, memory: memory).type
                if inferred != definition.itemType {
                    receipt.previousType = RoutineUndo.TypeState(definition)
                    try applyType(inferred, source: .recognised, definition: definition)
                    definition.revisionMarker = receipt.mutationID
                }
            }
            return receipt
        }
    }

    func pause(_ id: UUID, on day: RoutineDay, resumeOn: RoutineDay? = nil, now: Date = .now) throws -> RoutineUndo {
        if let resumeOn, resumeOn <= day { throw RoutineError.invalid("Choose a later day to resume.") }
        return try changeVisibility(id, state: .paused, on: day, resumeOn: resumeOn, now: now)
    }

    func resume(_ id: UUID, on day: RoutineDay, now: Date = .now) throws -> RoutineUndo {
        try changeVisibility(id, state: .active, on: day, now: now)
    }

    func archive(_ id: UUID, on day: RoutineDay, now: Date = .now) throws -> RoutineUndo {
        try changeVisibility(id, state: .archived, on: day, now: now)
    }

    func toggle(_ occurrence: RoutineOccurrence, stepID: UUID? = nil, now: Date = .now) throws -> RoutineUndo {
        try update(occurrence) { values in
            try ensureRecordable(values, now: now)
            let steps = occurrence.steps
            if let stepID {
                guard steps.contains(where: { $0.id == stepID }) else { throw RoutineError.changed }
                values.completedSteps[stepID] = values.completedSteps[stepID] == nil ? now : nil
                values.updateParent(using: steps)
            } else if steps.isEmpty {
                values.completedAt = values.completedAt == nil ? now : nil
            } else {
                throw RoutineError.invalid("Choose a step or mark all steps done.")
            }
        }
    }

    func markAllDone(_ occurrence: RoutineOccurrence, now: Date = .now) throws -> RoutineUndo {
        try update(occurrence) { values in
            try ensureRecordable(values, now: now)
            let steps = occurrence.steps
            for step in steps where values.completedSteps[step.id] == nil { values.completedSteps[step.id] = now }
            if steps.isEmpty {
                values.completedAt = values.completedAt ?? now
            } else {
                values.updateParent(using: steps)
            }
        }
    }

    func skip(_ occurrence: RoutineOccurrence, now: Date = .now) throws -> RoutineUndo {
        try update(occurrence) { values in
            guard values.completedAt == nil else { throw RoutineError.invalid("Reopen this occurrence before skipping it.") }
            values.skippedAt = values.skippedAt ?? now
        }
    }

    func reopen(_ occurrence: RoutineOccurrence, now: Date = .now) throws -> RoutineUndo {
        try update(occurrence) { values in
            if values.skippedAt != nil {
                values.skippedAt = nil
            } else if values.completedAt != nil {
                // Reopen one step and keep the rest of the checklist's progress intact.
                let steps = occurrence.steps
                let lastCompleted = steps.reversed().max {
                    (values.completedSteps[$0.id] ?? .distantPast) < (values.completedSteps[$1.id] ?? .distantPast)
                }
                if let step = lastCompleted { values.completedSteps[step.id] = nil }
                values.completedAt = nil
            }
        }
    }

    func move(_ occurrence: RoutineOccurrence, to day: RoutineDay, allowCollision: Bool = false,
              now: Date = .now) throws -> RoutineUndo {
        try update(occurrence) { values in
            guard day.weekday != nil, day != values.scheduledDay else {
                throw RoutineError.invalid("Choose a different scheduled day.")
            }
            guard values.completedAt == nil, values.skippedAt == nil else {
                throw RoutineError.invalid("Reopen this occurrence before moving it.")
            }
            let history = try self.history(of: occurrence.routineID)
            guard visibility(on: day, in: history).state == .active else {
                throw RoutineError.invalid("Choose a day when this routine is active.")
            }
            if !allowCollision, try occurrences(on: day).contains(where: {
                $0.routineID == occurrence.routineID && $0.id != occurrence.id && $0.skippedAt == nil
            }) {
                throw RoutineError.collision
            }
            values.scheduledDay = day
        }
    }

    func undo(_ receipt: RoutineUndo) throws {
        try transaction {
            guard let definition = try definition(receipt.routineID) else { throw RoutineError.missing }
            switch receipt.change {
            case .creation:
                try stageUndoCreation(receipt.routineID, expectedRevision: receipt.mutationID)
            case .typeCorrection(let memory):
                guard definition.revisionMarker == receipt.mutationID else { throw RoutineError.changed }
                if let memory { try TypeMemoryStore(context: context).stageUndo(memory) }
                receipt.previousType?.restore(definition)
                definition.revisionMarker = UUID()
            case .revision(let revisionID):
                guard definition.revisionMarker == receipt.mutationID,
                      let revision = try history(of: receipt.routineID).first(where: { $0.key == revisionID }) else {
                    throw RoutineError.changed
                }
                context.delete(revision)
                receipt.previousType?.restore(definition)
                definition.revisionMarker = UUID()
            case .occurrence(let key, let before):
                guard let record = try record(key), record.mutationID == receipt.mutationID else {
                    throw RoutineError.changed
                }
                if let before {
                    try record.apply(before, mutationID: UUID())
                } else {
                    context.delete(record)
                }
                definition.revisionMarker = UUID()
            }
        }
    }

    func delete(_ id: UUID) throws {
        try transaction {
            guard let definition = try definition(id) else { throw RoutineError.missing }
            try stageDelete(definition)
        }
    }

    private func update(_ occurrence: RoutineOccurrence, change: (inout RoutineProgress) throws -> Void) throws -> RoutineUndo {
        try transaction {
            guard let definition = try definition(occurrence.routineID) else { throw RoutineError.missing }
            let existing = try record(occurrence.id)
            guard existing?.mutationID == occurrence.mutationID,
                  try occurrences(on: occurrence.scheduledDay).contains(where: { $0 == occurrence }) else {
                throw RoutineError.changed
            }
            let before = try existing?.progress()
            var values = before ?? RoutineProgress(scheduledDay: occurrence.scheduledDay)
            let oldValues = values
            try change(&values)
            guard values != oldValues else { throw RoutineError.invalid("This occurrence already has that state.") }

            let mutationID = UUID()
            if let existing {
                try existing.apply(values, mutationID: mutationID)
            } else {
                let data = try JSONEncoder().encode(values.completedSteps)
                context.insert(RoutineOccurrenceRecord(occurrence: occurrence, values: values,
                                                       progressData: data, mutationID: mutationID))
            }
            definition.revisionMarker = mutationID
            return RoutineUndo(change: .occurrence(occurrence.id, before: before),
                               routineID: occurrence.routineID, mutationID: mutationID)
        }
    }

    /// The first-day rule: on the day a routine is made, a time whose part of the day had already ended is not shown.
    private func endedBeforeCreation(_ slot: RoutineSlot, on day: RoutineDay, createdAt: Date) -> Bool {
        guard day == RoutineDay(createdAt, calendar: calendar), let end = slot.firstDayEnd,
              let instant = day.instant(at: end, in: calendar) else { return false }
        return createdAt > instant
    }

    private func ensureRecordable(_ values: RoutineProgress, now: Date) throws {
        guard values.skippedAt == nil else { throw RoutineError.invalid("Reopen this skipped occurrence first.") }
        guard values.scheduledDay <= RoutineDay(now, calendar: calendar) else {
            throw RoutineError.invalid("You can check off this routine on or after its scheduled day.")
        }
    }

    private func changeVisibility(_ id: UUID, state: RoutineDefinitionState, on day: RoutineDay,
                                  resumeOn: RoutineDay? = nil, now: Date) throws -> RoutineUndo {
        try transaction {
            let (definition, versions) = try requireTimeline(id)
            guard day >= RoutineDay(now, calendar: calendar) else {
                throw RoutineError.invalid("Choose today or a future date for this change.")
            }
            return insertRevision(routine: definition, history: versions, effective: day,
                                  state: state, resumeOn: resumeOn)
        }
    }

    private func insertRevision(routine: RoutineDefinition, history: [RoutineRevision], effective: RoutineDay,
                                specData: Data? = nil, state: RoutineDefinitionState? = nil,
                                resumeOn: RoutineDay? = nil) -> RoutineUndo {
        let revision = RoutineRevision(routineID: routine.key, effective: effective,
                                      sequence: (history.map(\.sequence).max() ?? 0) + 1,
                                      specData: specData, state: state, resumeDay: resumeOn)
        context.insert(revision)
        let mutationID = UUID()
        routine.revisionMarker = mutationID
        return RoutineUndo(change: .revision(revision.key), routineID: routine.key, mutationID: mutationID)
    }

    private func stageDelete(_ definition: RoutineDefinition) throws {
        for record in try records(for: definition.key) { context.delete(record) }
        for revision in try history(of: definition.key) { context.delete(revision) }
        context.delete(definition)
    }

    private func requireTimeline(_ id: UUID) throws -> (RoutineDefinition, [RoutineRevision]) {
        guard let definition = try definition(id) else { throw RoutineError.missing }
        return (definition, try history(of: id))
    }

    private func record(_ key: String) throws -> RoutineOccurrenceRecord? {
        try context.fetch(FetchDescriptor<RoutineOccurrenceRecord>(predicate: #Predicate { $0.key == key })).first
    }

    private func records(for id: UUID) throws -> [RoutineOccurrenceRecord] {
        try context.fetch(FetchDescriptor<RoutineOccurrenceRecord>(predicate: #Predicate { $0.routineID == id }))
    }

    private func history(of id: UUID) throws -> [RoutineRevision] {
        try context.fetch(FetchDescriptor<RoutineRevision>(predicate: #Predicate { $0.routineID == id },
                             sortBy: [SortDescriptor(\.effectiveDayKey), SortDescriptor(\.sequence)]))
    }

    private func timelines() throws -> [UUID: [RoutineRevision]] {
        let ids = Set(try context.fetch(FetchDescriptor<RoutineDefinition>()).map(\.key))
        let revisions = try context.fetch(FetchDescriptor<RoutineRevision>(
            sortBy: [SortDescriptor(\.effectiveDayKey), SortDescriptor(\.sequence)]))
        return Dictionary(grouping: revisions.filter { ids.contains($0.routineID) }, by: \.routineID)
    }

    private func firstSpec(in history: [RoutineRevision]) throws -> RoutineRevision {
        guard let version = history.first(where: { $0.specData != nil }) else { throw RoutineError.missing }
        return version
    }

    private func specRevision(for day: RoutineDay, in history: [RoutineRevision]) -> RoutineRevision? {
        history.last { $0.effectiveDayKey <= day.rawValue && $0.specData != nil }
    }

    private func visibility(on day: RoutineDay, in history: [RoutineRevision]) -> (state: RoutineDefinitionState, resumeDay: RoutineDay?) {
        guard let version = history.last(where: { $0.effectiveDayKey <= day.rawValue && $0.stateName != nil }),
              let state = version.stateName.flatMap(RoutineDefinitionState.init(rawValue:)) else { return (.active, nil) }
        let resume = version.resumeDayKey.map(RoutineDay.init(rawValue:))
        if state == .paused, let resume, day >= resume { return (.active, nil) }
        return (state, resume)
    }

    private func normalizedSpec(_ spec: RoutineSpec, defaultStart: RoutineDay) throws -> RoutineSpec {
        var result = spec
        result.title = result.title.trimmingCharacters(in: .whitespacesAndNewlines)
        result.startDay = result.startDay ?? defaultStart
        let validSlotIDs = Set(result.slots.map(\.id))
        result.steps = result.steps.map { step in
            let amount = step.amount?.trimmingCharacters(in: .whitespacesAndNewlines)
            var times: [UUID]? = nil
            if let slotIDs = step.slotIDs {
                var unique = Set<UUID>()
                times = slotIDs.filter { unique.insert($0).inserted }
                if unique.isEmpty || unique == validSlotIDs { times = nil }
            }
            return RoutineStep(id: step.id, title: step.title.trimmingCharacters(in: .whitespacesAndNewlines),
                               amount: amount?.isEmpty == false ? amount : nil, slotIDs: times)
        }
        // Leave unknown IDs intact for validate() to reject. Only the editor can reassign a step.
        var seen = Set<UUID>()
        result.tagKeys = result.tagKeys.filter { seen.insert($0).inserted }
        if !result.tagKeys.isEmpty {
            let tags = try TagStore(context: context).index()
            result.tagLabels = Dictionary(uniqueKeysWithValues: result.tagKeys.compactMap { key in
                (tags.tag(key)?.name ?? spec.tagLabels[key]).map { (key, $0) }
            })
        } else {
            result.tagLabels = [:]
        }
        try result.validate()
        return result
    }

    private func decodeSpec(_ revision: RoutineRevision) throws -> RoutineSpec {
        guard let data = revision.specData else { throw RoutineError.missing }
        return try JSONDecoder().decode(RoutineSpec.self, from: data)
    }

    private func persistedOccurrence(_ record: RoutineOccurrenceRecord, histories: [UUID: [RoutineRevision]],
                                     decoded: inout [UUID: RoutineSpec], recordedOnly: Bool = false) throws -> RoutineOccurrence? {
        guard let history = histories[record.routineID],
              let revision = history.first(where: { $0.key == record.revisionID }) else { return nil }
        let progress = try record.progress()
        let active = visibility(on: progress.scheduledDay, in: history).state == .active
        // Keep recorded outcomes when a pause or archive hides the rest of the schedule.
        guard progress.hasRecordedOutcome || (active && !recordedOnly) else { return nil }
        let spec = try decoded[revision.key] ?? decodeSpec(revision)
        decoded[revision.key] = spec
        guard let slot = spec.slots.first(where: { $0.id == record.slotID }) else { throw RoutineError.missing }
        return makeOccurrence(routineID: record.routineID, revision: revision, spec: spec, slot: slot,
                              origin: RoutineDay(rawValue: record.originalDayKey), progress: progress,
                              mutationID: record.mutationID, isScheduled: active)
    }

    private func makeOccurrence(routineID: UUID, revision: RoutineRevision, spec: RoutineSpec, slot: RoutineSlot,
                                origin: RoutineDay, progress: RoutineProgress? = nil, mutationID: UUID? = nil,
                                isScheduled: Bool = true) -> RoutineOccurrence {
        RoutineOccurrence(id: RoutineOccurrence.key(routineID: routineID, day: origin, slotID: slot.id),
                          routineID: routineID, revisionID: revision.key, spec: spec, slot: slot,
                          originalDay: origin, scheduledDay: progress?.scheduledDay ?? origin,
                          completedSteps: progress?.completedSteps ?? [:], completedAt: progress?.completedAt,
                          skippedAt: progress?.skippedAt, mutationID: mutationID, isScheduled: isScheduled)
    }

    private nonisolated static func occurrenceOrder(_ first: RoutineOccurrence, _ second: RoutineOccurrence) -> Bool {
        if first.scheduledDay != second.scheduledDay { return first.scheduledDay < second.scheduledDay }
        let firstPart = RoutineDaypart.allCases.firstIndex(of: first.slot.daypart) ?? 0
        let secondPart = RoutineDaypart.allCases.firstIndex(of: second.slot.daypart) ?? 0
        if firstPart != secondPart { return firstPart < secondPart }
        if first.slot.minutes != second.slot.minutes { return (first.slot.minutes ?? 1_440) < (second.slot.minutes ?? 1_440) }
        let comparison = first.spec.title.localizedStandardCompare(second.spec.title)
        return comparison == .orderedSame ? first.id < second.id : comparison == .orderedAscending
    }

    private func transaction<T>(_ work: () throws -> T) throws -> T {
        try TagStore(context: context).transaction(work)
    }
}
