import SwiftUI

struct EntryLifecycle: Equatable {
    var completed = false
    var completedAt: Date?
    var archivedAt: Date?

    init(completed: Bool = false, completedAt: Date? = nil, archivedAt: Date? = nil) {
        self.completed = completed
        self.completedAt = completedAt
        self.archivedAt = archivedAt
    }

    init(_ entry: Entry) {
        completed = entry.completed
        completedAt = entry.completedAt
        archivedAt = entry.archivedAt
    }

    var isComplete: Bool { completed || completedAt != nil }
    var isActive: Bool { !isComplete && archivedAt == nil }

    func apply(to entry: Entry) {
        entry.completed = completed
        entry.completedAt = completedAt
        entry.archivedAt = archivedAt
    }
}

enum EntryFeedback {
    case deleted(Entry)
    case lifecycle(key: UUID, before: EntryLifecycle, after: EntryLifecycle, message: String)

    var message: String {
        switch self {
        case .deleted: return "Deleted"
        case .lifecycle(_, _, _, let message): return message
        }
    }
}

struct EntryFeedbackBar: View {
    let feedback: EntryFeedback
    let undo: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(feedback.message)
                .foregroundStyle(Theme.muted)
                .accessibilityAddTraits(.updatesFrequently)
            Spacer(minLength: 0)
            Button(action: undo) {
                Text("Undo")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.time)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Dismiss undo")
        }
        .font(.subheadline)
        .padding(.leading, 20)
        .background(Theme.surface)
        .buttonStyle(.plain)
    }
}

func linkedEntries(for entry: Entry, in entries: [Entry]) -> [Entry] {
    switch entry.kind {
    case .plan: return entries.filter { $0.kind == .idea && $0.key == entry.sourceIdea }
    case .idea: return entries.filter { $0.kind == .plan && $0.sourceIdea == entry.key }
    }
}

struct HistoryScreen: View {
    let entries: [Entry]
    let tags: [WeekTag]
    let calendar: Calendar
    let open: (Entry) -> Void
    let restore: (Entry) -> Void
    @Binding var feedback: EntryFeedback?
    let undo: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var status: Status = .completed
    @State private var kind: Kind = .all
    @State private var range: Range = .all
    @State private var first = Calendar.current.startOfDay(for: .now)
    @State private var last = Calendar.current.startOfDay(for: .now)
    @State private var tagKey: UUID?
    @State private var query = ""

    init(entries: [Entry], tags: [WeekTag], calendar: Calendar, initialTag: UUID?,
         open: @escaping (Entry) -> Void, restore: @escaping (Entry) -> Void,
         feedback: Binding<EntryFeedback?>, undo: @escaping () -> Void) {
        self.entries = entries
        self.tags = tags
        self.calendar = calendar
        self.open = open
        self.restore = restore
        _feedback = feedback
        self.undo = undo
        _tagKey = State(initialValue: initialTag)
    }

    private enum Status: String, CaseIterable, Identifiable {
        case completed = "Completed", archived = "Archived"
        var id: Self { self }
        var action: String { self == .completed ? "Reopen" : "Restore" }
    }

    private enum Kind: String, CaseIterable, Identifiable {
        case all = "Tasks and ideas", tasks = "Tasks", ideas = "Ideas"
        var id: Self { self }

        func includes(_ entry: Entry) -> Bool {
            self == .all || (self == .tasks && entry.kind == .plan) || (self == .ideas && entry.kind == .idea)
        }
    }

    private enum Range: String, CaseIterable, Identifiable {
        case all = "All dates", today = "Today", lastSeven = "Last 7 days", custom = "Custom range"
        var id: Self { self }
    }

    private enum Group: String, CaseIterable, Identifiable {
        case today = "Today", yesterday = "Yesterday", thisWeek = "Earlier this week"
        case older = "Older", unknown = "Date unknown"
        var id: Self { self }
    }

    private var index: TagIndex { TagIndex(tags: tags) }
    private var selectedTag: WeekTag? { tagKey.flatMap(index.tag) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                historyList
                if let feedback {
                    EntryFeedbackBar(feedback: feedback, undo: undo, dismiss: { self.feedback = nil })
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Search titles, notes, or tags")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Theme.time)
    }

    private var historyList: some View {
        let items = results(now: .now)
        return List {
            Section {
                filters
                    .listRowBackground(Theme.background)
            }
            if items.isEmpty {
                Text(status == .completed ? "No completed items match these filters." : "No archived items match these filters.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .listRowBackground(Theme.background)
            }
            ForEach(Group.allCases) { group in
                if let rows = items[group], !rows.isEmpty {
                    Section(group.rawValue) {
                        ForEach(rows, id: \.key) { entry in
                            historyRow(entry)
                                .listRowBackground(Theme.surface)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("Status", selection: $status) {
                ForEach(Status.allCases) { value in Text(value.rawValue).tag(value) }
            }
            .pickerStyle(.segmented)
            Picker("Kind", selection: $kind) {
                ForEach(Kind.allCases) { value in Text(value.rawValue).tag(value) }
            }
            .pickerStyle(.menu)
            Picker("Tag", selection: $tagKey) {
                Text("All tags").tag(nil as UUID?)
                ForEach(tags, id: \.key) { tag in Text(tag.name).tag(Optional(tag.key)) }
            }
            .pickerStyle(.menu)
            Picker("Date range", selection: $range) {
                ForEach(Range.allCases) { value in Text(value.rawValue).tag(value) }
            }
            .pickerStyle(.menu)
            if range == .custom {
                DatePicker("From", selection: $first, in: ...last, displayedComponents: .date)
                DatePicker("Through", selection: $last, in: first..., displayedComponents: .date)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("History filters")
    }

    private func historyRow(_ entry: Entry) -> some View {
        let related = linkedEntries(for: entry, in: entries)
        let direct = index.direct(entry)
        let actions = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 14))
        return VStack(alignment: .leading, spacing: 7) {
            Button { open(entry) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(detail(for: entry))
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                    if let day = entry.plannedDay {
                        Text(schedule(entry, on: day))
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                    if let deadline = entry.deadline {
                        Text("Deadline \(deadline.formatted(date: .abbreviated, time: .shortened))")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                    if !entry.note.isEmpty {
                        Text(entry.note)
                            .font(.subheadline)
                            .foregroundStyle(Theme.muted)
                    }
                    if !direct.isEmpty {
                        Text(direct.map(\.name).joined(separator: " · "))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.time)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Open details")
            actions {
                Button { restore(entry) } label: {
                    Text(status.action)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.time)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("\(status.action) \(entry.title)")
                if !related.isEmpty {
                    Menu {
                        ForEach(related, id: \.key) { item in
                            Button(item.title) { open(item) }
                        }
                    } label: {
                        Label(entry.kind == .plan ? "Source idea" : "Linked tasks", systemImage: "link")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.muted)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                }
            }
        }
        .buttonStyle(.borderless)
    }

    private func date(for entry: Entry) -> Date? {
        status == .completed ? entry.completedAt : entry.archivedAt
    }

    private func detail(for entry: Entry) -> String {
        let kind = entry.kind == .plan ? "Task" : "Idea"
        guard let date = date(for: entry) else {
            return "\(kind) · Completion date unavailable"
        }
        return "\(kind) · \(status.rawValue) \(date.formatted(date: .abbreviated, time: .shortened))"
    }

    private func schedule(_ entry: Entry, on day: Date) -> String {
        let date = day.formatted(date: .abbreviated, time: .omitted)
        if let minutes = entry.minutes {
            return "Planned for \(date) · \(clockLabel(minutes, calendar: calendar))"
        }
        return "Planned for \(date)"
    }

    private func results(now: Date) -> [Group: [Entry]] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let catalog = index
        let filter = selectedTag?.key
        let matching = entries.filter { entry in
            let lifecycle = EntryLifecycle(entry)
            let includesStatus = status == .completed
                ? lifecycle.isComplete && lifecycle.archivedAt == nil
                : lifecycle.archivedAt != nil
            guard includesStatus, kind.includes(entry), catalog.matches(entry.tagKeys, filter: filter),
                  includesDate(date(for: entry), now: now) else { return false }
            return term.isEmpty || matchesText(entry, term: term, catalog: catalog)
        }
        .sorted {
            (date(for: $0) ?? .distantPast, $0.created) > (date(for: $1) ?? .distantPast, $1.created)
        }

        return Dictionary(grouping: matching) { group(for: date(for: $0), now: now) }
    }

    private func matchesText(_ entry: Entry, term: String, catalog: TagIndex) -> Bool {
        if [entry.title, entry.note].contains(where: { $0.localizedCaseInsensitiveContains(term) }) {
            return true
        }
        return tags.contains { tag in
            catalog.matches(entry.tagKeys, filter: tag.key) &&
                ([tag.name] + tag.aliases).contains { $0.localizedCaseInsensitiveContains(term) }
        }
    }

    private func includesDate(_ date: Date?, now: Date) -> Bool {
        if range == .all { return true }
        guard let date else { return false }
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        switch range {
        case .all: return true
        case .today: return day == today
        case .lastSeven:
            guard let start = calendar.date(byAdding: .day, value: -6, to: today) else { return false }
            return start...today ~= day
        case .custom:
            let start = calendar.startOfDay(for: first)
            let end = calendar.startOfDay(for: last)
            return start...end ~= day
        }
    }

    private func group(for date: Date?, now: Date) -> Group {
        guard let date else { return .unknown }
        if calendar.isDate(date, inSameDayAs: now) { return .today }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return .yesterday }
        if let start = PlanningWeek(calendar: calendar, selected: now).days.first,
           start <= date, date <= now { return .thisWeek }
        return .older
    }
}
