import Foundation
import SwiftData

/// One type correction the person made, kept on the iPhone only.
/// key is "name:morning pill" or "word:cream".
@Model
final class TypeMemory {
    var key: String
    var typeName: String?
    var notTypeName: String?
    var updatedAt: Date

    init(key: String, typeName: String?, notTypeName: String?, updatedAt: Date) {
        self.key = key
        self.typeName = typeName
        self.notTypeName = notTypeName
        self.updatedAt = updatedAt
    }

    var entry: TypeMemoryEntry {
        TypeMemoryEntry(key: key, type: typeName.flatMap(ItemType.init(rawValue:)),
                        notType: notTypeName.flatMap(ItemType.init(rawValue:)))
    }
}

/// What a set of remembered corrections replaced, so Undo can put it back.
struct TypeMemoryUndo {
    fileprivate struct Value: Equatable {
        let typeName: String?
        let notTypeName: String?
        let updatedAt: Date
    }

    fileprivate let previous: [String: Value]
    fileprivate let expected: [String: Value]

    fileprivate static func snapshot(_ stored: [TypeMemory]) -> [String: Value] {
        var result: [String: Value] = [:]
        for row in stored {
            result[row.key] = Value(typeName: row.typeName, notTypeName: row.notTypeName, updatedAt: row.updatedAt)
        }
        return result
    }
}

@MainActor
struct TypeMemoryStore {
    let context: ModelContext
    /// At most this many corrections are kept; the oldest go first.
    static let limit = 500

    func memory() throws -> ItemTypeMemory {
        let stored = try context.fetch(FetchDescriptor<TypeMemory>())
        return ItemTypeMemory(entries: stored.map(\.entry))
    }

    /// Remembers corrections from TypeRecognizer.corrections(...). A later entry for the same key replaces an earlier one.
    @discardableResult
    func remember(_ entries: [TypeMemoryEntry], now: Date = .now) throws -> TypeMemoryUndo {
        try TagStore(context: context).transaction {
            try stageRemember(entries, now: now)
        }
    }

    /// Also used by type changes inside an existing transaction.
    func stageRemember(_ entries: [TypeMemoryEntry], now: Date = .now) throws -> TypeMemoryUndo {
        var stored = try context.fetch(FetchDescriptor<TypeMemory>())
        let previous = TypeMemoryUndo.snapshot(stored)
        for entry in entries {
            if let existing = stored.first(where: { $0.key == entry.key }) {
                existing.typeName = entry.type?.rawValue
                existing.notTypeName = entry.notType?.rawValue
                existing.updatedAt = now
            } else {
                let memory = TypeMemory(key: entry.key, typeName: entry.type?.rawValue,
                                        notTypeName: entry.notType?.rawValue, updatedAt: now)
                context.insert(memory)
                stored.append(memory)
            }
        }
        if stored.count > Self.limit {
            stored.sort { $0.updatedAt < $1.updatedAt }
            let overflow = stored.count - Self.limit
            for memory in stored.prefix(overflow) { context.delete(memory) }
            stored.removeFirst(overflow)
        }
        return TypeMemoryUndo(previous: previous, expected: TypeMemoryUndo.snapshot(stored))
    }

    /// Restore evictions and original ages as well as values. Never overwrite later corrections.
    func undo(_ receipt: TypeMemoryUndo, now _: Date = .now) throws {
        try TagStore(context: context).transaction {
            try stageUndo(receipt)
        }
    }

    func stageUndo(_ receipt: TypeMemoryUndo) throws {
        let stored = try context.fetch(FetchDescriptor<TypeMemory>())
        guard TypeMemoryUndo.snapshot(stored) == receipt.expected else { throw RoutineError.changed }
        for row in stored {
            guard let before = receipt.previous[row.key] else {
                context.delete(row)
                continue
            }
            if before == receipt.expected[row.key] { continue }
            row.typeName = before.typeName
            row.notTypeName = before.notTypeName
            row.updatedAt = before.updatedAt
        }
        for (key, before) in receipt.previous where receipt.expected[key] == nil {
            context.insert(TypeMemory(key: key, typeName: before.typeName,
                                      notTypeName: before.notTypeName, updatedAt: before.updatedAt))
        }
    }

    func removeAll() throws {
        try TagStore(context: context).transaction {
            for memory in try context.fetch(FetchDescriptor<TypeMemory>()) { context.delete(memory) }
        }
    }
}
