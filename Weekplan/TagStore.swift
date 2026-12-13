import Foundation
import SwiftData

@Model
final class WeekTag {
    var key: UUID
    var name: String
    var aliases: [String] = []
    var parentKey: UUID?
    var relationshipVersion: UUID?
    var pinned: Bool = false

    init(_ name: String) {
        key = UUID()
        self.name = name
    }
}

@Model
final class CaptureBatch {
    var key: UUID
    var capturedAt: Date
    var itemKeys: [UUID]

    init(key: UUID, itemKeys: [UUID]) {
        self.key = key
        capturedAt = .now
        self.itemKeys = itemKeys
    }
}

struct TagIndex {
    let tags: [WeekTag]

    func tag(_ key: UUID) -> WeekTag? { tags.first { $0.key == key } }

    func resolve(_ name: String) -> WeekTag? {
        let key = tagKey(name)
        if let exact = tags.first(where: { tagKey($0.name) == key }) { return exact }
        if let alias = tags.first(where: { $0.aliases.contains { tagKey($0) == key } }) { return alias }
        let words = key.hasPrefix("the ") ? String(key.dropFirst(4)) : key
        if words.hasSuffix(" app") {
            let base = String(words.dropLast(4))
            return tags.first { tagKey($0.name) == base }
        }
        return nil
    }

    func contains(_ descendant: UUID, in ancestor: UUID) -> Bool {
        var candidate: UUID? = descendant
        var seen: Set<UUID> = []
        while let key = candidate, seen.insert(key).inserted {
            if key == ancestor { return true }
            candidate = tag(key)?.parentKey
        }
        return false
    }

    func matches(_ keys: [UUID], filter: UUID?) -> Bool {
        guard let filter else { return true }
        return keys.contains { contains($0, in: filter) }
    }

    func direct(_ entry: Entry) -> [WeekTag] {
        let assigned = entry.tagKeys.compactMap(tag)
        // Prefer a specific project when both it and a parent were assigned.
        return assigned.filter { candidate in
            !assigned.contains { $0.key != candidate.key && contains($0.key, in: candidate.key) }
        } + assigned.filter { candidate in
            assigned.contains { $0.key != candidate.key && contains($0.key, in: candidate.key) }
        }
    }
}

enum OrganizationError: LocalizedError {
    case note(String)

    var errorDescription: String? {
        switch self { case .note(let message): return message }
    }
}

struct EntrySnapshot: Codable, Equatable {
    let title: String
    let kind: EntryKind
    let day: Date?
    let priorityDay: Int?
    let time: Int?
    let deadline: Date?
    let tags: [UUID]
    let note: String
    let category: Category
    let completed: Bool
    let completedAt: Date?
    let archivedAt: Date?
    let repeatRule: String?
    let seriesKey: UUID?
    let nextOccurrenceKey: UUID?

    init(_ entry: Entry) {
        title = entry.title
        kind = entry.kind
        day = entry.plannedDay
        priorityDay = entry.priorityDay
        time = entry.minutes
        deadline = entry.deadline
        tags = entry.tagKeys
        note = entry.note
        category = entry.category
        completed = entry.completed
        completedAt = entry.completedAt
        archivedAt = entry.archivedAt
        repeatRule = entry.repeatRule
        seriesKey = entry.seriesKey
        nextOccurrenceKey = entry.nextOccurrenceKey
    }
}

struct OrganizationUndo {
    struct Assignment {
        let key: UUID
        let before: [UUID]
        let after: [UUID]
        let revision: String
        let priorRevisions: [String: String]
    }

    enum Change {
        case saved(batch: UUID, snapshots: [UUID: EntrySnapshot], routines: [UUID: UUID] = [:])
        case assigned([Assignment])
        case parent(tag: UUID, before: UUID?, after: UUID, beforeVersion: UUID?, version: UUID)
        case alias(tag: UUID, name: String)
    }

    let title: String
    let change: Change
}

struct OrganizationReceipt {
    let title: String
    let keys: [UUID]
    let undo: OrganizationUndo?
    var filter: UUID? = nil
    var note: String? = nil
    var committedReview: ReviewState? = nil
}

@MainActor
struct TagStore {
    let context: ModelContext

    func index() throws -> TagIndex {
        TagIndex(tags: try context.fetch(FetchDescriptor<WeekTag>(sortBy: [SortDescriptor(\.name)])))
    }

    private func entries() throws -> [Entry] { try context.fetch(FetchDescriptor<Entry>()) }
    private func batches() throws -> [CaptureBatch] {
        try context.fetch(FetchDescriptor<CaptureBatch>(sortBy: [SortDescriptor(\.capturedAt, order: .reverse)]))
    }

    func transaction<T>(_ work: () throws -> T) throws -> T {
        do {
            let value = try work()
            try context.save()
            return value
        } catch {
            context.rollback()
            throw error
        }
    }

    func resolve(_ names: [String], create: Bool = true) throws -> [WeekTag] {
        var tags = try index().tags
        var result: [WeekTag] = []
        for raw in names {
            let name = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !name.isEmpty, name.count <= 50 else { continue }
            let tag: WeekTag
            if let existing = TagIndex(tags: tags).resolve(name) {
                tag = existing
            } else if create {
                let ordinary = ["work", "family", "personal", "school", "errands", "calls", "shopping"]
                let display = ordinary.contains(tagKey(name)) ? name.capitalized : name
                tag = WeekTag(display)
                tags.append(tag)
                context.insert(tag)
            } else {
                throw OrganizationError.note("There’s no tag named “\(name)”.")
            }
            if !result.contains(where: { $0.key == tag.key }) { result.append(tag) }
        }
        return result
    }

    /// The common case (including a 30-item capture) needs one transaction. If that
    /// transaction rolls back, isolate the bad draft without losing its siblings.
    func saveReviewed(_ drafts: [CaptureDraft], batch: UUID, source: Entry?, demo: Bool,
                      review: ReviewState, calendar: Calendar, routineNow: Date)
        -> (state: ReviewState, issue: String?) {
        var state = review
        var issue: String?
        var seen = state.approved.union(state.discarded)
        let candidates = drafts.filter { seen.insert($0.id).inserted }
        guard !candidates.isEmpty else { return (state, nil) }
        func commit(_ items: [CaptureDraft]) throws {
            let result = try save(items, batch: batch, source: source, demo: demo,
                                  linkedNote: state.sourceNote, sourceKey: state.sourceIdea,
                                  review: state, calendar: calendar, routineNow: routineNow)
            if let committed = result.committedReview { state = committed }
        }
        do {
            try commit(candidates)
        } catch {
            if candidates.count == 1 {
                state.failed.insert(candidates[0].id)
            } else {
                for draft in candidates {
                    do { try commit([draft]) }
                    catch { state.failed.insert(draft.id) }
                }
            }
            do { try storeReview(state, key: batch) }
            catch { issue = "Couldn’t preserve the review. Keep it open and try again." }
        }
        return (state, issue)
    }

    func save(_ drafts: [CaptureDraft], batch: UUID, source: Entry?, demo: Bool,
              linkedNote: String? = nil, sourceKey: UUID? = nil, review: ReviewState? = nil,
              calendar: Calendar = .current, routineNow: Date = .now) throws -> OrganizationReceipt {
        try transaction {
            let stored = try entries()
            let record = try batches().first { $0.key == batch }
            var keys = record?.itemKeys ?? []
            var made: [Entry] = []
            var committedReview = review
            var routineRevisions = review?.routineApprovalRevisions ?? [:]
            let routineStore = RoutineStore(context: context, calendar: calendar)
            for draft in drafts {
                if keys.contains(draft.id) {
                    if draft.routine != nil, routineRevisions[draft.id] == nil,
                       let existing = try routineStore.definition(draft.id) {
                        routineRevisions[draft.id] = existing.revisionMarker
                    }
                    continue
                }
                let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
                guard draft.canApprove else { throw OrganizationError.note("Resolve the title or timing before saving this draft.") }
                let tags = try resolve(draft.tagNames)
                if var spec = draft.routine {
                    spec.title = title
                    spec.tagKeys = tags.map(\.key)
                    spec.tagLabels = Dictionary(uniqueKeysWithValues: tags.map { ($0.key, $0.name) })
                    let definition = try routineStore.stageCreation(spec, key: draft.id, now: routineNow)
                    routineRevisions[definition.key] = definition.revisionMarker
                    keys.append(definition.key)
                    continue
                }
                let day = draft.kind == .plan ? draft.day : nil
                let note = source?.note ?? linkedNote ?? (demo && draft.kind == .idea ? "From what you just said." : "")
                let entry = Entry(title, kind: draft.kind, day: day, minutes: day == nil ? nil : draft.minutes,
                                  note: note, category: draft.category, sourceIdea: source?.key ?? sourceKey)
                entry.key = draft.id
                entry.deadline = draft.kind == .plan ? draft.deadline : nil
                entry.tagKeys = tags.map(\.key)
                context.insert(entry)
                keys.append(entry.key)
                made.append(entry)
            }
            if let record { record.itemKeys = keys } else { context.insert(CaptureBatch(key: batch, itemKeys: keys)) }
            let list = keys.compactMap { key in (stored + made).first { $0.key == key } }
            let snapshots = Dictionary(uniqueKeysWithValues: list.map { ($0.key, EntrySnapshot($0)) })
            let routineKeys = keys.filter { routineRevisions[$0] != nil }
            let committedKeys = Set(list.map(\.key) + routineKeys)
            if var state = committedReview {
                state.approved.formUnion(committedKeys)
                state.flagged.subtract(committedKeys)
                state.failed.subtract(committedKeys)
                for entry in made { state.approvalSnapshots[entry.key] = EntrySnapshot(entry) }
                state.routineApprovalRevisions = routineRevisions
                try stageReview(state, key: batch)
                committedReview = state
            }
            let undo = OrganizationUndo(title: "Undo capture", change: .saved(batch: batch, snapshots: snapshots,
                                                                            routines: routineRevisions))
            var result = try receipt(for: list, undo: undo, routineKeys: routineKeys, order: keys)
            result.committedReview = committedReview
            return result
        }
    }

    func receipt(for entries: [Entry], undo: OrganizationUndo?, routineKeys: [UUID] = [],
                 order: [UUID]? = nil) throws -> OrganizationReceipt {
        let tasks = entries.filter { $0.kind == .plan }.count
        let ideas = entries.count - tasks
        let routines = routineKeys.count
        let kinds = [tasks == 0 ? nil : "\(tasks) \(tasks == 1 ? "task" : "tasks")",
                     ideas == 0 ? nil : "\(ideas) \(ideas == 1 ? "idea" : "ideas")",
                     routines == 0 ? nil : "\(routines) \(routines == 1 ? "routine" : "routines")"].compactMap { $0 }
        let all = try index()
        let totals = all.tags.map { tag in (tag.name, entries.filter { $0.tagKeys.contains(tag.key) }.count) }
        let ranked = totals.filter { $0.1 > 0 }.sorted { first, second in
            first.1 == second.1 ? first.0.localizedStandardCompare(second.0) == .orderedAscending : first.1 > second.1
        }
        let counts = ranked.map { name, count in
            count == entries.count ? name : "\(count) \(name)"
        }
        let keys = entries.map(\.key) + routineKeys
        let allKeys = Set(keys)
        return OrganizationReceipt(title: (["Added " + kinds.joined(separator: " and ")] + counts).joined(separator: " · "),
                                   keys: order?.filter(allKeys.contains) ?? keys, undo: undo)
    }

    func apply(_ command: OrganizationCommand) throws -> OrganizationReceipt {
        switch command {
        case .clarification(let message):
            throw OrganizationError.note(message)
        case .show(let name, let advice):
            guard let tag = try index().resolve(name) else {
                throw OrganizationError.note("There’s no tag named “\(name)”. Which tag did you mean?")
            }
            return OrganizationReceipt(title: "Showing \(tag.name)", keys: [], undo: nil, filter: tag.key, note: advice)
        case .tags(let names, let change, let target):
            return try assign(names, change: change, to: find(target))
        case .relationship(let child, let parent):
            return try relate(child: child, parent: parent)
        case .alias(let name, let tagName):
            return try transaction {
                let all = try index()
                guard let tag = all.resolve(tagName) else {
                    throw OrganizationError.note("Create the \(tagName) tag before adding an alias.")
                }
                let alias = name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !alias.isEmpty, alias.count <= 50 else { throw OrganizationError.note("Use an alias between 1 and 50 characters.") }
                if let existing = all.resolve(alias) {
                    guard existing.key == tag.key else { throw OrganizationError.note("“\(alias)” already refers to \(existing.name).") }
                    return OrganizationReceipt(title: "“\(alias)” already means \(tag.name)", keys: [], undo: nil)
                }
                tag.aliases.append(alias)
                let undo = OrganizationUndo(title: "Undo alias", change: .alias(tag: tag.key, name: alias))
                return OrganizationReceipt(title: "“\(alias)” now means \(tag.name)", keys: [], undo: undo)
            }
        }
    }

    func assign(_ names: [String], change: OrganizationCommand.Change, to keys: [UUID]) throws -> OrganizationReceipt {
        try transaction {
            let target = try entries().filter { keys.contains($0.key) }
            guard !target.isEmpty else { throw OrganizationError.note("Those items are no longer in Weekplan.") }
            let tags = try resolve(names, create: change != .remove)
            guard !tags.isEmpty || change == .replace else { throw OrganizationError.note("Which tag should I use?") }
            let tagKeys = tags.map(\.key)
            let changes = target.compactMap { entry -> OrganizationUndo.Assignment? in
                let before = entry.tagKeys
                let after: [UUID]
                switch change {
                case .add: after = before + tagKeys.filter { !before.contains($0) }
                case .remove: after = before.filter { !tagKeys.contains($0) }
                case .replace: after = tagKeys
                }
                guard after != before else { return nil }
                let revision = UUID().uuidString
                let changed = Set(before).symmetricDifference(after).map(\.uuidString)
                let previous = entry.tagEdits.filter { changed.contains($0.key) }
                entry.updateTags(after, revision: revision)
                return .init(key: entry.key, before: before, after: after, revision: revision, priorRevisions: previous)
            }
            let tagLabel = tags.map(\.name).joined(separator: ", ")
            let count = changes.count
            let title = count == 0 ? "Tags are already up to date" : tags.isEmpty ? "Cleared tags on \(count) items" :
                (change == .remove ? "Removed \(tagLabel) from \(count) \(count == 1 ? "item" : "items")"
                                   : "Tagged \(count) \(count == 1 ? "item" : "items") · \(tagLabel)")
            let undo = count == 0 ? nil : OrganizationUndo(title: "Undo tag change", change: .assigned(changes))
            return OrganizationReceipt(title: title, keys: target.map(\.key), undo: undo)
        }
    }

    private func find(_ target: OrganizationCommand.Target) throws -> [UUID] {
        let all = try entries()
        if case .named(let text) = target {
            let reference = referenceWords(text)
            let exact = all.filter { referenceWords($0.title) == reference }
            let matches = exact.isEmpty ? all.filter { candidate in
                let words = referenceWords(candidate.title)
                return !reference.isEmpty && (reference.isSubset(of: words) || words.isSubset(of: reference))
            } : exact
            guard matches.count == 1 else {
                throw OrganizationError.note("Which item did you mean by “\(text)”? Use its full title.")
            }
            return matches.map(\.key)
        }
        guard let recent = try batches().first(where: { batch in all.contains { batch.itemKeys.contains($0.key) } }) else {
            throw OrganizationError.note("Which item do you mean? I don’t have a recent capture to use.")
        }
        let keys = recent.itemKeys.filter { key in all.contains { $0.key == key } }
        switch target {
        case .single:
            guard keys.count == 1 else { throw OrganizationError.note("Which item from the last capture did you mean? Use its title.") }
            return keys
        case .recent(let count, let kind):
            let matching = keys.filter { key in
                kind == nil || all.first(where: { $0.key == key })?.kind == kind
            }
            guard let count, count > 0 else { return matching }
            guard matching.count >= count else {
                throw OrganizationError.note("The last capture has \(matching.count) matching items. Which items should I tag?")
            }
            return Array(matching.suffix(count))
        case .named: return []
        }
    }

    private func referenceWords(_ text: String) -> Set<String> {
        let skip = ["the", "a", "an", "booking", "task", "idea", "book", "buy"]
        return Set(tagKey(text).components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && !skip.contains($0) })
    }

    private func relate(child name: String, parent parentName: String) throws -> OrganizationReceipt {
        try transaction {
            guard let child = try resolve([name]).first, let parent = try resolve([parentName]).first else {
                throw OrganizationError.note("Name both tags to group them.")
            }
            guard !(try index().contains(parent.key, in: child.key)) else {
                throw OrganizationError.note("That relationship would create a loop.")
            }
            let previous = child.parentKey
            let previousVersion = child.relationshipVersion
            child.parentKey = parent.key
            let version = UUID()
            child.relationshipVersion = version
            let all = try index()
            let matches = try entries().filter { all.matches($0.tagKeys, filter: child.key) }
            let undo = OrganizationUndo(title: "Undo relationship",
                                        change: .parent(tag: child.key, before: previous, after: parent.key,
                                                        beforeVersion: previousVersion, version: version))
            return OrganizationReceipt(title: "\(child.name) belongs to \(parent.name) · \(matches.count) existing items appear in both filters",
                                       keys: matches.map(\.key), undo: undo)
        }
    }

    func undo(_ action: OrganizationUndo) throws -> String {
        try transaction {
            switch action.change {
            case .saved(let batch, let snapshots, let routines):
                var deleted = 0
                var kept = 0
                for entry in try entries() {
                    guard let original = snapshots[entry.key] else { continue }
                    if EntrySnapshot(entry) == original {
                        context.delete(entry)
                        deleted += 1
                    } else { kept += 1 }
                }
                for (key, revision) in routines {
                    do {
                        try RoutineStore(context: context).stageUndoCreation(key, expectedRevision: revision)
                        deleted += 1
                    } catch RoutineError.changed { kept += 1 }
                }
                if let record = try batches().first(where: { $0.key == batch }), kept == 0 { context.delete(record) }
                return kept == 0 ? "Undid \(deleted) captured items" : "Undid \(deleted) items · kept \(kept) edited items"
            case .assigned(let assignments):
                var preservedLaterEdits = false
                let all = try index()
                let stored = try entries()
                for change in assignments {
                    guard let entry = stored.first(where: { $0.key == change.key }) else {
                        preservedLaterEdits = true
                        continue
                    }
                    let mutated = Set(change.before).symmetricDifference(change.after)
                    var restored = entry.tagKeys
                    for key in mutated {
                        let id = key.uuidString
                        guard entry.tagEdits[id] == change.revision else {
                            preservedLaterEdits = true
                            continue
                        }
                        if change.before.contains(key), all.tag(key) != nil {
                            let position = change.before.firstIndex(of: key) ?? restored.count
                            restored.insert(key, at: min(position, restored.count))
                        } else {
                            restored.removeAll { $0 == key }
                        }
                        entry.tagEdits[id] = change.priorRevisions[id]
                    }
                    entry.tagKeys = restored
                }
                return preservedLaterEdits ? "Undid tag change where possible · kept later edits" : "Undid tag change"
            case .parent(let key, let previous, let applied, let previousVersion, let version):
                let all = try index()
                guard let tag = all.tag(key), tag.parentKey == applied, tag.relationshipVersion == version else {
                    return "Kept the current tag relationship"
                }
                if let previous, all.tag(previous) != nil {
                    guard !all.contains(previous, in: tag.key) else {
                        throw OrganizationError.note("Undo would create a loop with the current relationships.")
                    }
                    tag.parentKey = previous
                } else { tag.parentKey = nil }
                tag.relationshipVersion = previousVersion
                return "Undid tag relationship"
            case .alias(let key, let name):
                if let tag = try index().tag(key) { tag.aliases.removeAll { $0 == name } }
                return "Removed alias"
            }
        }
    }
}
