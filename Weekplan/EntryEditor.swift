import SwiftData
import SwiftUI

struct EntryEditor: View {
    let entry: Entry
    let plans: [Entry]
    let calendar: Calendar
    let planIdea: (() -> Void)?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @State private var tagNames: [String] = []
    @State private var showTags = false
    @State private var title: String
    @State private var note: String
    @State private var category: Category
    @State private var hasDay: Bool
    @State private var day: Date
    @State private var hasTime: Bool
    @State private var time: Date
    @State private var hasDeadline: Bool
    @State private var deadline: Date
    @State private var saveError = false

    init(entry: Entry, plans: [Entry], calendar: Calendar, planIdea: (() -> Void)?) {
        self.entry = entry
        self.plans = plans
        self.calendar = calendar
        self.planIdea = planIdea
        let initialDay = entry.plannedDay ?? .now
        _title = State(initialValue: entry.title)
        _note = State(initialValue: entry.note)
        _category = State(initialValue: entry.category)
        _hasDay = State(initialValue: entry.plannedDay != nil)
        _day = State(initialValue: initialDay)
        _hasTime = State(initialValue: entry.minutes != nil)
        _time = State(initialValue: clockDate(entry.minutes ?? 540, on: initialDay, calendar: calendar))
        _hasDeadline = State(initialValue: entry.deadline != nil)
        _deadline = State(initialValue: entry.deadline ?? .now)
    }

    private var minutes: Int {
        calendar.component(.hour, from: time) * 60 + calendar.component(.minute, from: time)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $title, axis: .vertical)
                Section("Organization") {
                    Button { showTags = true } label: {
                        LabeledContent("Tags", value: tagNames.isEmpty ? "Add tags" : tagNames.joined(separator: ", "))
                    }
                    let catalog = TagIndex(tags: tags)
                    let chosen = tagNames.compactMap { catalog.resolve($0)?.key }
                    let inherited = tags.filter { tag in !chosen.contains(tag.key) && catalog.matches(chosen, filter: tag.key) }
                    if !inherited.isEmpty {
                        Text("Also appears under \(inherited.map(\.name).joined(separator: ", "))")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                if entry.kind == .idea {
                    Section {
                        Picker("Category", selection: $category) {
                            ForEach(Category.allCases) { Text($0.rawValue).tag($0) }
                        }
                        TextField("Note", text: $note, axis: .vertical)
                    }
                    if let planIdea {
                        Button("Plan this idea") { if save() { planIdea() } }
                            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } else {
                    Section {
                        Toggle("Planned day", isOn: $hasDay)
                        if hasDay {
                            DatePicker("Day", selection: $day, displayedComponents: .date)
                            Toggle("Time", isOn: $hasTime)
                            if hasTime { DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute) }
                        } else {
                            Text("Undated tasks are kept in Inbox.").font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }
                    if hasDay && hasTime {
                        Section("Timed items on this day") {
                            ForEach(agenda) { line in
                                HStack {
                                    Text(line.title)
                                    Spacer()
                                    Text(clockLabel(line.minutes, calendar: calendar))
                                        .foregroundStyle(Theme.time)
                                }
                            }
                        }
                    }
                    Section {
                        Toggle("Deadline", isOn: $hasDeadline)
                        if hasDeadline { DatePicker("Deadline", selection: $deadline) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(entry.kind == .plan ? "Edit task" : "Edit idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { if save() { dismiss() } }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { tagNames = TagIndex(tags: tags).direct(entry).map(\.name) }
            .sheet(isPresented: $showTags) { TagPicker(names: $tagNames, tags: tags) }
            .alert("Couldn’t save the change", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            }
        }
        .tint(Theme.blue)
    }

    private struct AgendaLine: Identifiable {
        let id: UUID
        let title: String
        let minutes: Int
    }

    private var agenda: [AgendaLine] {
        let lines = plans.compactMap { other -> AgendaLine? in
            guard other.key != entry.key,
                  let date = other.plannedDay, calendar.isDate(date, inSameDayAs: day),
                  let minutes = other.minutes else { return nil }
            return AgendaLine(id: other.key, title: other.title, minutes: minutes)
        }
        return (lines + [AgendaLine(id: entry.key, title: "This", minutes: minutes)])
            .sorted { $0.minutes < $1.minutes }
    }

    private func save() -> Bool {
        entry.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if entry.kind == .plan {
            entry.plannedDay = hasDay ? calendar.startOfDay(for: day) : nil
            entry.minutes = hasDay && hasTime ? minutes : nil
            entry.deadline = hasDeadline ? deadline : nil
        } else {
            entry.categoryName = category.rawValue
            entry.note = note
        }
        do {
            let revisedTags = try TagStore(context: context).resolve(tagNames).map(\.key)
            if Set(revisedTags) != Set(entry.tagKeys) {
                entry.updateTags(revisedTags)
            }
            try context.save()
            return true
        } catch {
            context.rollback()
            saveError = true
            return false
        }
    }
}

struct EntryDirectory: View {
    let title: String
    let entries: [Entry]
    let searchable: Bool
    let select: (Entry) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var results: [Entry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty ? entries : entries.filter { $0.title.localizedCaseInsensitiveContains(term) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if searchable {
                    TextField("Search task titles", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .padding(20)
                }
                if results.isEmpty {
                    ContentUnavailableView(
                        searchable ? "No matching tasks" : "Inbox is empty",
                        systemImage: searchable ? "magnifyingglass" : "tray"
                    )
                } else {
                    List(results, id: \.key) { entry in
                        Button { select(entry) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.title).foregroundStyle(.white)
                                Text(entry.plannedDay?.formatted(date: .abbreviated, time: .omitted) ?? "Inbox")
                                    .font(.footnote).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
        }
        .tint(Theme.blue)
    }
}
