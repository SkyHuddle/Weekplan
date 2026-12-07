// Concatenate after Planning.swift, Entry, and TagStore.swift.
@MainActor
func verifyTagStore() throws {
    let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try ModelContainer(for: Entry.self, WeekTag.self, CaptureBatch.self, configurations: configuration)
    let context = container.mainContext
    let store = TagStore(context: context)
    let draft = CaptureDraft(kind: .plan, title: "Review pricing", day: nil, tagNames: ["Huddle"])
    let idea = CaptureDraft(kind: .idea, title: "Private groups", day: nil, tagNames: ["huddle"])
    let batch = UUID()
    let initial = try store.save([draft, idea], batch: batch, source: nil, demo: false)
    let repeated = try store.save([draft, idea], batch: batch, source: nil, demo: false)
    precondition(initial.keys == repeated.keys && repeated.keys.count == 2)

    var allTags = try store.index()
    precondition(allTags.tags.count == 1)
    let huddle = allTags.resolve("HUDDLE")!
    let stored = try context.fetch(FetchDescriptor<Entry>())
    precondition(stored.count == 2 && stored.allSatisfy { $0.tagKeys == [huddle.key] && $0.plannedDay == nil })

    let relation = try store.apply(.relationship(child: "Huddle", parent: "Work"))
    allTags = try store.index()
    let work = allTags.resolve("Work")!
    precondition(stored.filter { allTags.matches($0.tagKeys, filter: work.key) }.count == 2)
    let direct = try store.assign(["Work"], change: .add, to: [draft.id])
    precondition(stored.first { $0.key == draft.id }?.tagKeys == [huddle.key, work.key])
    precondition(stored.filter { allTags.matches($0.tagKeys, filter: work.key) }.count == 2)

    var cycleRejected = false
    do { _ = try store.apply(.relationship(child: "Work", parent: "Huddle")) }
    catch { cycleRejected = true }
    precondition(cycleRejected)
    _ = try store.undo(relation.undo!)
    allTags = try store.index()
    precondition(stored.filter { allTags.matches($0.tagKeys, filter: work.key) }.count == 1)

    _ = try store.apply(.alias(name: "Huddle Studio", tag: "Huddle"))
    allTags = try store.index()
    precondition(allTags.resolve("Huddle Studio")?.key == huddle.key)
    precondition(allTags.resolve("the Huddle app")?.key == huddle.key)
    let laterAssignment = try store.assign(["Errands"], change: .add, to: [draft.id])
    let errands = try store.index().resolve("Errands")!
    _ = try store.undo(direct.undo!)
    precondition(stored.first { $0.key == draft.id }?.tagKeys == [huddle.key, errands.key])
    _ = try store.undo(laterAssignment.undo!)

    let correction = try store.apply(.tags(["Family"], .replace, .recent(1, .plan)))
    precondition(correction.keys == [draft.id])
    _ = try store.undo(correction.undo!)
    precondition(stored.first { $0.key == draft.id }?.tagKeys == [huddle.key])

    let originalIdea = stored.first { $0.key == idea.id }!
    originalIdea.note = "Keep this edit"
    try context.save()
    _ = try store.undo(initial.undo!)
    let afterUndo = try context.fetch(FetchDescriptor<Entry>())
    let tagsAfterUndo = try store.index().tags
    precondition(afterUndo.map(\.key) == [idea.id] && afterUndo.first?.note == "Keep this edit")
    precondition(tagsAfterUndo.contains { $0.key == huddle.key })

    let conversion = CaptureDraft(kind: .plan, title: originalIdea.title, day: nil, tagNames: ["Huddle"])
    _ = try store.save([conversion], batch: UUID(), source: originalIdea, demo: false)
    let converted = try context.fetch(FetchDescriptor<Entry>()).first { $0.key == conversion.id }
    precondition(converted?.tagKeys == [huddle.key] && converted?.note == "Keep this edit" && converted?.sourceIdea == idea.id)
    print("SwiftData tag, relationship, retry, undo, and idea conversion examples passed.")
}

try await verifyTagStore()
