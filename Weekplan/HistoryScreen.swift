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
    let backTitle: String
    let back: () -> Void
    let open: (Entry) -> Void
    let restore: (Entry) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 32
    @FocusState private var searchFocused: Bool
    @State private var status: Status = .completed
    @State private var kind: Kind = .all
    @State private var range: Range = .all
    @State private var first: Date
    @State private var last: Date
    @State private var tagKey: UUID?
    @State private var query = ""
    @State private var panel: Panel?

    init(entries: [Entry], tags: [WeekTag], calendar: Calendar, initialTag: UUID?,
         backTitle: String = "Plan", back: @escaping () -> Void, open: @escaping (Entry) -> Void,
         restore: @escaping (Entry) -> Void) {
        self.entries = entries
        self.tags = tags
        self.calendar = calendar
        self.backTitle = backTitle
        self.back = back
        self.open = open
        self.restore = restore
        _tagKey = State(initialValue: initialTag)
        let today = calendar.startOfDay(for: .now)
        _first = State(initialValue: today)
        _last = State(initialValue: today)
    }

    private enum Panel { case search, filters }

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
    private var filterSummary: String {
        [kind == .all ? nil : kind.rawValue, selectedTag?.name, range == .all ? nil : range.rawValue]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        VStack(spacing: 0) {
            backBar
                .padding(.horizontal, 20)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    if panel == .search { searchField }
                    if panel == .filters { filters }
                    statusSelector
                    if panel != .filters, !filterSummary.isEmpty { appliedFilters }
                    if panel != .search, !query.isEmpty { appliedSearch }
                    timeline
                }
                .padding(.horizontal, 20)
                .padding(.top, 9)
                .padding(.bottom, 14)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background)
        .buttonStyle(.plain)
        .tint(Theme.time)
    }

    private var backBar: some View {
        ZStack(alignment: .leading) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: 6) {
                    Pebble()
                    Text("weekplan")
                        .font(.body.weight(.bold))
                        .tracking(-0.3)
                }
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            }
            Button {
                searchFocused = false
                back()
            } label: {
                Label(backTitle, systemImage: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.time)
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Back to \(backTitle)")
        }
    }

    private var heading: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("History")
                .font(.system(size: titleSize, weight: .bold))
                .tracking(-1)
                .accessibilityAddTraits(.isHeader)
                .layoutPriority(1)
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                panelButton(.search, icon: "magnifyingglass", label: "Search history")
                panelButton(.filters, icon: "slider.horizontal.3", label: "History filters")
            }
        }
        .padding(.bottom, 10)
    }

    private func panelButton(_ target: Panel, icon: String, label: String) -> some View {
        Button {
            let wasOpen = panel == target
            if wasOpen, target == .search {
                query = ""
            }
            searchFocused = false
            panel = wasOpen ? nil : target
        } label: {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(panel == target ? Theme.time : Theme.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .accessibilityAddTraits(panel == target ? .isSelected : [])
        .accessibilityHint(
            target == .search && panel == .search ? "Closes search and clears your query" : ""
        )
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.muted)
                .accessibilityHidden(true)
            TextField("Search titles, notes, or tags", text: $query)
                .textInputAutocapitalization(.never)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Clear search")
            }
        }
        .font(.subheadline)
        .padding(.leading, 12)
        .padding(.trailing, query.isEmpty ? 12 : 0)
        .frame(minHeight: 44)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 11))
        .padding(.bottom, 9)
        .task {
            await Task.yield()
            guard !Task.isCancelled else { return }
            searchFocused = true
        }
    }

    private var statusSelector: some View {
        HStack(spacing: 18) {
            ForEach(Status.allCases) { option in
                let selected = status == option
                Button { status = option } label: {
                    Text(option.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? Color.white : Theme.muted)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if selected {
                                Capsule().fill(Theme.time)
                                    .frame(height: 2)
                                    .accessibilityHidden(true)
                            }
                        }
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .background(alignment: .bottom) { Line() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("History status")
    }

    private var appliedFilters: some View {
        Button { panel = .filters } label: {
            Label(filterSummary, systemImage: "line.3.horizontal.decrease")
                .font(.footnote)
                .foregroundStyle(Theme.time)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Active filters: \(filterSummary)")
        .accessibilityHint("Opens History filters")
    }

    private var appliedSearch: some View {
        Button { panel = .search } label: {
            Label(query, systemImage: "magnifyingglass")
                .font(.footnote)
                .foregroundStyle(Theme.time)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Search query: \(query)")
    }

    private var timeline: some View {
        let now = Date.now
        let items = results(now: now)
        return LazyVStack(alignment: .leading, spacing: 19) {
            if items.isEmpty {
                Text(status == .completed ? "No completed items match these filters." : "No archived items match these filters.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            ForEach(Group.allCases) { group in
                if let rows = items[group], !rows.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        dateHeader(group, now: now)
                        ForEach(rows, id: \.key) { entry in
                            historyRow(entry, group: group)
                            Line()
                        }
                    }
                }
            }
        }
        .padding(.top, 17)
    }

    private func dateHeader(_ group: Group, now: Date) -> some View {
        HStack(spacing: 8) {
            Text(group.rawValue)
                .font(.subheadline.weight(.semibold))
            if group == .today || group == .yesterday,
               let date = calendar.date(byAdding: .day, value: group == .today ? 0 : -1, to: now) {
                Text(date, format: .dateTime.month(.abbreviated).day())
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 5) {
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
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 11))
        .padding(.bottom, 9)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("History filters")
    }

    private func historyRow(_ entry: Entry, group: Group) -> some View {
        let related = linkedEntries(for: entry, in: entries)
        return HStack(alignment: .top, spacing: 11) {
            Image(systemName: status == .completed ? "checkmark.circle" : "archivebox")
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(Theme.muted)
                .frame(width: 24, height: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 6) {
                    recordButton(entry, group: group)
                    if !dynamicTypeSize.isAccessibilitySize {
                        rowActions(entry, related: related)
                    }
                }
                if dynamicTypeSize.isAccessibilitySize {
                    rowActions(entry, related: related)
                }
            }
        }
        .padding(.vertical, 7)
    }

    private func recordButton(_ entry: Entry, group: Group) -> some View {
        Button { open(entry) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(detail(for: entry, group: group))
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityHint("Open details")
    }

    private func rowActions(_ entry: Entry, related: [Entry]) -> some View {
        HStack(spacing: 0) {
            Button { restore(entry) } label: {
                Text(status.action)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.time)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(status.action) \(entry.title)")
            if !related.isEmpty {
                Menu {
                    ForEach(related, id: \.key) { item in
                        Button(item.title) { open(item) }
                    }
                } label: {
                    Image(systemName: "link")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(entry.kind == .plan ? "Source idea" : "Linked tasks")
            }
        }
    }

    private func date(for entry: Entry) -> Date? {
        status == .completed ? entry.completedAt : entry.archivedAt
    }

    private func detail(for entry: Entry, group: Group) -> String {
        let kind = entry.kind == .plan ? "Task" : "Idea"
        guard let date = date(for: entry) else {
            return "\(kind) · Completion date unavailable"
        }
        let stamp = date.formatted(
            date: group == .today || group == .yesterday ? .omitted : .abbreviated,
            time: .shortened
        )
        return "\(kind) · \(stamp)"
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
