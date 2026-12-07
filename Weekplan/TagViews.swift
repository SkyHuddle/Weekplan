import SwiftData
import SwiftUI

struct TagChip: View {
    let title: String
    var selected = false

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(selected ? Color.white : Theme.muted)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(selected ? Color.white.opacity(0.12) : Theme.surface, in: Capsule())
    }
}

struct TagPicker: View {
    @Binding var names: [String]
    let tags: [WeekTag]
    var done: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    private var choices: [String] {
        tags.map(\.name) + names.filter { name in !tags.contains { tagKey($0.name) == tagKey(name) } }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("New tag", text: $draft)
                            .onSubmit(add)
                        Button("Add", action: add)
                            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.count > 50)
                    }
                }
                if !choices.isEmpty {
                    Section("Tags") {
                        ForEach(choices, id: \.self) { name in
                            let selected = names.contains { tagKey($0) == tagKey(name) }
                            Button {
                                if selected { names.removeAll { tagKey($0) == tagKey(name) } }
                                else { names.append(name) }
                            } label: {
                                HStack {
                                    Text(name).foregroundStyle(.white)
                                    Spacer()
                                    if selected { Image(systemName: "checkmark").foregroundStyle(.white) }
                                }
                            }
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Tags")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { done?(); dismiss() }
                }
            }
        }
        .tint(.white)
    }

    private func add() {
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 50 else { return }
        let display = TagIndex(tags: tags).resolve(name)?.name ?? name
        if !names.contains(where: { tagKey($0) == tagKey(display) }) { names.append(display) }
        draft = ""
    }
}

struct TagManager: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @State private var draft = ""
    @State private var issue: String?
    let select: (UUID?) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Show in Plan and Ideas") {
                    Button("All items") { select(nil); dismiss() }
                    ForEach(tags, id: \.key) { tag in
                        Button(tag.name) { select(tag.key); dismiss() }
                    }
                }
                Section("Manage tags") {
                    HStack {
                        TextField("New tag", text: $draft)
                            .onSubmit(add)
                        Button("Add", action: add).disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    ForEach(tags, id: \.key) { tag in
                        NavigationLink {
                            TagSettings(tag: tag)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tag.name)
                                    if let parent = tag.parentKey.flatMap(TagIndex(tags: tags).tag) {
                                        Text("Under \(parent.name)").font(.footnote).foregroundStyle(Theme.muted)
                                    }
                                }
                                Spacer()
                                if tag.pinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(Theme.muted) }
                            }
                        }
                    }
                }
                if let issue { Text(issue).font(.footnote).foregroundStyle(Theme.muted) }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Tags")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(.white)
    }

    private func add() {
        do {
            let store = TagStore(context: context)
            let created = try store.transaction { try store.resolve([draft]) }
            guard !created.isEmpty else { issue = "Use a tag name between 1 and 50 characters."; return }
            draft = ""
            issue = nil
        } catch { issue = error.localizedDescription }
    }
}

private struct TagSettings: View {
    let tag: WeekTag
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query private var entries: [Entry]
    @State private var name = ""
    @State private var aliases = ""
    @State private var parent: UUID?
    @State private var pinned = false
    @State private var issue: String?
    @State private var confirmRemoval = false

    private var index: TagIndex { TagIndex(tags: tags) }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name)
                TextField("Aliases, separated by commas", text: $aliases)
                Toggle("Pin to filter bar", isOn: $pinned)
                    .tint(.gray)
            }
            Section {
                Picker("Belongs under", selection: $parent) {
                    Text("No parent tag").tag(UUID?.none)
                    ForEach(tags.filter { !index.contains($0.key, in: tag.key) }, id: \.key) { candidate in
                        Text(candidate.name).tag(Optional(candidate.key))
                    }
                }
                Text("Items in this tag also appear in its parent’s filter. Their direct tags stay the same.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            if let issue { Text(issue).font(.footnote).foregroundStyle(Theme.muted) }
            Button(role: .destructive) {
                confirmRemoval = true
            } label: {
                Label {
                    Text("Delete tag").foregroundStyle(.white)
                } icon: {
                    Image(systemName: "trash").foregroundStyle(Theme.red)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(tag.name)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) } }
        .onAppear {
            name = tag.name
            aliases = tag.aliases.joined(separator: ", ")
            parent = tag.parentKey
            pinned = tag.pinned
        }
        .confirmationDialog("Delete \(tag.name)?", isPresented: $confirmRemoval, titleVisibility: .visible) {
            Button("Delete tag", role: .destructive, action: remove)
        } message: {
            Text("This removes the tag from tasks and ideas. The items stay in Weekplan.")
        }
    }

    private func save() {
        let revised = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let names = aliases.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard names.allSatisfy({ $0.count <= 50 }) else { issue = "Keep each alias to 50 characters."; return }
        guard !revised.isEmpty, revised.count <= 50 else { issue = "Use a name between 1 and 50 characters."; return }
        let others = TagIndex(tags: tags.filter { $0.key != tag.key })
        guard others.resolve(revised) == nil, names.allSatisfy({ others.resolve($0) == nil }) else {
            issue = "A name or alias already belongs to another tag."
            return
        }
        if let parent, index.contains(parent, in: tag.key) { issue = "That relationship would create a loop."; return }
        do {
            try TagStore(context: context).transaction {
                tag.name = revised
                tag.aliases = names.filter { tagKey($0) != tagKey(revised) }
                if tag.parentKey != parent { tag.relationshipVersion = UUID() }
                tag.parentKey = parent
                tag.pinned = pinned
            }
            dismiss()
        } catch { issue = error.localizedDescription }
    }

    private func remove() {
        do {
            try TagStore(context: context).transaction {
                for entry in entries where entry.tagKeys.contains(tag.key) {
                    entry.updateTags(entry.tagKeys.filter { $0 != tag.key })
                }
                for child in tags where child.parentKey == tag.key {
                    child.parentKey = nil
                    child.relationshipVersion = UUID()
                }
                context.delete(tag)
            }
            dismiss()
        } catch { issue = error.localizedDescription }
    }
}
