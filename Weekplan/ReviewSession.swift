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

    var pending: [CaptureDraft] {
        drafts.filter { !approved.contains($0.id) && !discarded.contains($0.id) }
    }

    var eligible: [CaptureDraft] {
        pending.filter { !flagged.contains($0.id) && $0.canApprove }
    }

    var waitingCount: Int { drafts.isEmpty && !source.isEmpty ? 1 : pending.count }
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
