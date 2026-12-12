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
    fileprivate let previous: [String: TypeMemoryEntry?]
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
            var stored = try context.fetch(FetchDescriptor<TypeMemory>())
            var previous: [String: TypeMemoryEntry?] = [:]
            for entry in entries {
                let existing = stored.first { $0.key == entry.key }
                if previous[entry.key] == nil { previous[entry.key] = .some(existing?.entry) }
                if let existing {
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
                let oldest = stored.sorted { $0.updatedAt < $1.updatedAt }.prefix(stored.count - Self.limit)
                for memory in oldest { context.delete(memory) }
            }
            return TypeMemoryUndo(previous: previous)
        }
    }

    /// Undo of a type change, or of the capture that made it, removes what it remembered.
    func undo(_ receipt: TypeMemoryUndo, now: Date = .now) throws {
        try TagStore(context: context).transaction {
            let stored = try context.fetch(FetchDescriptor<TypeMemory>())
            for (key, before) in receipt.previous {
                let existing = stored.first { $0.key == key }
                if let before {
                    if let existing {
                        existing.typeName = before.type?.rawValue
                        existing.notTypeName = before.notType?.rawValue
                        existing.updatedAt = now
                    } else {
                        context.insert(TypeMemory(key: key, typeName: before.type?.rawValue,
                                                  notTypeName: before.notType?.rawValue, updatedAt: now))
                    }
                } else if let existing {
                    context.delete(existing)
                }
            }
        }
    }

    func removeAll() throws {
        try TagStore(context: context).transaction {
            for memory in try context.fetch(FetchDescriptor<TypeMemory>()) { context.delete(memory) }
        }
    }
}
