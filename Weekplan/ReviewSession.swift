import Foundation
import SwiftData

struct ReviewState: Codable {
    var source: String
    var drafts: [CaptureDraft]
    var flagged: Set<UUID> = []
    var discarded: Set<UUID> = []
    var approved: Set<UUID> = []
    var failed: Set<UUID> = []
    var corrections: [String] = []
    var changedFields: [UUID: [String]] = [:]
    var approvalSnapshots: [UUID: EntrySnapshot] = [:]
    var routineApprovalRevisions: [UUID: UUID]? = nil
    var sourceIdea: UUID?
    var sourceNote: String? = nil
    // Optional so older reviews still decode. An interrupted correction isn't a new task.
    var pendingInput: String? = nil
    var pendingCorrection: Bool? = nil
    var inputTags: [String]? = nil
    var inputDay: Date? = nil

    var pending: [CaptureDraft] {
        drafts.filter { !approved.contains($0.id) && !discarded.contains($0.id) }
    }

    var eligible: [CaptureDraft] {
        pending.filter { !flagged.contains($0.id) && $0.canApprove }
    }

    var waitingCount: Int {
        if pendingInput?.isEmpty == false { return max(1, pending.count) }
        return drafts.isEmpty && !source.isEmpty ? 1 : pending.count
    }
}

/// Derive navigation and counts together, in draft order, from surviving approvals.
/// Each routine contributes one definition ID, regardless of its number of times.
struct ApprovalDestination: Identifiable, Equatable {
    enum Target: Hashable {
        case day(Date), ideas, inbox
    }

    let target: Target
    let ids: [UUID]
    var id: Target { target }

    /// Navigation requires a visible occurrence, even when a restored receipt
    /// still records the original approval. Share one projection per start week.
    @MainActor
    static func liveGroups(in review: ReviewState, calendar: Calendar, today: Date,
                           entries: [UUID: EntrySnapshot], store: RoutineStore) -> [Self] {
        let now = RoutineDay(today, calendar: calendar)
        var windows: [RoutineDay: [UUID: RoutineDay]] = [:]
        var dates: [UUID: Date] = [:]
        for draft in review.drafts where review.approved.contains(draft.id) {
            guard let spec = draft.routine else { continue }
            let start = max(now, spec.startDay ?? now)
            guard let end = start.adding(days: 7) else { continue }
            if windows[start] == nil {
                var first: [UUID: RoutineDay] = [:]
                let rows = (try? store.occurrences(from: start, through: end)) ?? []
                for row in rows where row.completedAt == nil && row.skippedAt == nil {
                    first[row.routineID] = min(first[row.routineID] ?? end, row.scheduledDay)
                }
                windows[start] = first
            }
            dates[draft.id] = windows[start]?[draft.id]?.date(in: calendar)
        }
        return groups(in: review, calendar: calendar, today: today, entries: entries, liveRoutineDates: dates)
    }

    static func groups(in review: ReviewState, calendar: Calendar, today: Date,
                       entries: [UUID: EntrySnapshot], liveRoutineDates: [UUID: Date]? = nil) -> [Self] {
        var order: [Target] = []
        var members: [Target: [UUID]] = [:]
        for draft in review.drafts where review.approved.contains(draft.id) {
            let target: Target
            if draft.routine != nil, let liveRoutineDates {
                guard let date = liveRoutineDates[draft.id] else { continue }
                target = .day(calendar.startOfDay(for: date))
            } else if let routine = draft.routine {
                let first = routine.startDay ?? RoutineDay(today, calendar: calendar)
                // Supported schedules are daily or a subset of weekdays.
                guard let date = (0..<7).compactMap({ first.adding(days: $0) })
                    .first(where: { routine.includes($0) })?.date(in: calendar) else { continue }
                target = .day(calendar.startOfDay(for: date))
            } else if let entry = entries[draft.id] {
                if entry.kind == .idea { target = .ideas }
                else if let day = entry.day { target = .day(calendar.startOfDay(for: day)) }
                else { target = .inbox }
            } else {
                continue
            }
            if members[target] == nil { order.append(target) }
            members[target, default: []].append(draft.id)
        }
        return order.map { Self(target: $0, ids: members[$0, default: []]) }
    }

    func title(today: Date, calendar: Calendar) -> String {
        switch target {
        case .ideas: return "Ideas"
        case .inbox: return "Inbox"
        case .day(let day):
            if calendar.isDate(day, inSameDayAs: today) { return "Today" }
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            let distance = calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: day).day ?? 7
            formatter.setLocalizedDateFormatFromTemplate((1...6).contains(distance) ? "EEEE" : "EEE MMM d")
            return formatter.string(from: day)
        }
    }

    func identifier(calendar: Calendar) -> String {
        switch target {
        case .ideas: return "review.show.ideas"
        case .inbox: return "review.show.inbox"
        case .day(let date): return "review.show.day.\(RoutineDay(date, calendar: calendar).rawValue)"
        }
    }
}

@Model
final class ReviewSession {
    var key: UUID
    var changedAt: Date
    var payload: Data

    init(key: UUID, payload: Data) {
        self.key = key
        self.payload = payload
        changedAt = .now
    }

    var review: ReviewState? { try? JSONDecoder().decode(ReviewState.self, from: payload) }
}

extension TagStore {
    func storeReview(_ review: ReviewState, key: UUID) throws {
        try transaction { try stageReview(review, key: key) }
    }

    func stageReview(_ review: ReviewState, key: UUID) throws {
        let payload = try JSONEncoder().encode(review)
        let descriptor = FetchDescriptor<ReviewSession>(predicate: #Predicate { $0.key == key })
        if let session = try context.fetch(descriptor).first {
            session.payload = payload
            session.changedAt = .now
        } else {
            context.insert(ReviewSession(key: key, payload: payload))
        }
    }

    func approvedKeys(in key: UUID) throws -> [UUID] {
        let descriptor = FetchDescriptor<CaptureBatch>(predicate: #Predicate { $0.key == key })
        return try context.fetch(descriptor).first?.itemKeys ?? []
    }

    func snapshot(_ key: UUID) throws -> EntrySnapshot? {
        let items = FetchDescriptor<Entry>(predicate: #Predicate { $0.key == key })
        return try context.fetch(items).first.map(EntrySnapshot.init)
    }

    func undoApproval(_ key: UUID, batch: UUID, snapshot: EntrySnapshot, review: ReviewState) throws {
        let payload = try JSONEncoder().encode(review)
        try transaction {
            let items = FetchDescriptor<Entry>(predicate: #Predicate { $0.key == key })
            let batches = FetchDescriptor<CaptureBatch>(predicate: #Predicate { $0.key == batch })
            let sessions = FetchDescriptor<ReviewSession>(predicate: #Predicate { $0.key == batch })
            guard let item = try context.fetch(items).first, EntrySnapshot(item) == snapshot,
                  let record = try context.fetch(batches).first, record.itemKeys.contains(key),
                  let session = try context.fetch(sessions).first else {
                throw OrganizationError.note("This item changed after it was added. Open it in Weekplan to keep or edit those changes.")
            }
            context.delete(item)
            record.itemKeys.removeAll { $0 == key }
            session.payload = payload
            session.changedAt = .now
        }
    }

    func undoRoutineApproval(_ key: UUID, batch: UUID, revision: UUID,
                             review: ReviewState, calendar: Calendar) throws {
        try transaction {
            let batches = FetchDescriptor<CaptureBatch>(predicate: #Predicate { $0.key == batch })
            guard let record = try context.fetch(batches).first, record.itemKeys.contains(key) else {
                throw OrganizationError.note("This routine is no longer part of the capture.")
            }
            try RoutineStore(context: context, calendar: calendar).stageUndoCreation(key, expectedRevision: revision)
            record.itemKeys.removeAll { $0 == key }
            try stageReview(review, key: batch)
        }
    }
}
