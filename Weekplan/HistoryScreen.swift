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

/// Only the planning fields touched by a single-task move participate in its Undo.
struct TaskPlanPosition: Equatable {
    let day: Date?
    let minutes: Int?
    let priorityDay: Int?

    init(_ entry: Entry) {
        day = entry.plannedDay
        minutes = entry.minutes
        priorityDay = entry.priorityDay
    }
}

enum EntryFeedback {
    case deleted(Entry)
    case lifecycle(key: UUID, before: EntryLifecycle, after: EntryLifecycle, message: String)
    case rescheduled(from: [UUID: Date], into: Date, priorityDays: [UUID: Int])
    case retimed(key: UUID, day: Date, prior: Int, updated: Int, message: String)
    case replanned(key: UUID, before: TaskPlanPosition, after: TaskPlanPosition, message: String)
    case routine(RoutineUndo, message: String)

    var message: String {
        switch self {
        case .deleted(let task): return task.title + " · deleted"
        case .lifecycle(_, _, _, let message): return message
        case .rescheduled(let from, _, _): return from.count == 1 ? "Moved 1 task" : "Moved \(from.count) tasks"
        case .retimed(_, _, _, _, let message): return message
        case .replanned(_, _, _, let message): return message
        case .routine(_, let message): return message
        }
    }
}

struct EntryFeedbackBar: View {
    let feedback: EntryFeedback
    let undo: () -> Void
    let dismiss: () -> Void

    private var completedAt: Date? {
        guard case let .lifecycle(_, before, after, _) = feedback,
              !before.isComplete, after.isComplete else { return nil }
        return after.completedAt
    }

    var body: some View {
        HStack(spacing: 10) {
            if completedAt != nil {
                CompletionMark(completed: true)
            }
            Text(feedback.message)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(Theme.muted)
                .accessibilityAddTraits(.updatesFrequently)
            Spacer(minLength: 0)
            Button(action: undo) {
                Text("Undo")
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("receipt.undo")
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
    let dockHeight: CGFloat
    let back: () -> Void
    let open: (Entry) -> Void
    let restore: (Entry) -> Void
    let routineHistory: ((RoutineSource) throws -> [RoutineOccurrence])?
    let routineRefresh: Int
    let openRoutineOccurrence: (RoutineOccurrence) -> Void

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
    @State private var routineSnapshot: RoutineSnapshot?
    @State private var routineRetry = 0

    init(entries: [Entry], tags: [WeekTag], calendar: Calendar, initialTag: UUID?, dockHeight: CGFloat = 0,
         backTitle: String = "Plan", back: @escaping () -> Void, open: @escaping (Entry) -> Void,
         restore: @escaping (Entry) -> Void,
         routineHistory: ((RoutineSource) throws -> [RoutineOccurrence])? = nil,
         routineRefresh: Int = 0,
         openRoutineOccurrence: @escaping (RoutineOccurrence) -> Void = { _ in }) {
        self.entries = entries
        self.tags = tags
        self.calendar = calendar
        self.dockHeight = dockHeight
        self.backTitle = backTitle
        self.back = back
        self.open = open
        self.restore = restore
        self.routineHistory = routineHistory
        self.routineRefresh = routineRefresh
        self.openRoutineOccurrence = openRoutineOccurrence
        _tagKey = State(initialValue: initialTag)
        let today = calendar.startOfDay(for: .now)
        _first = State(initialValue: today)
        _last = State(initialValue: today)
    }

    private enum Panel { case search, filters }

    private enum Status: String, CaseIterable, Identifiable {
        case completed = "Completed", archived = "Archived", partial = "Partial"
        case skipped = "Skipped", notCheckedOff = "Not checked off"
        var id: Self { self }
    }

    private enum Kind: String, CaseIterable, Identifiable {
        case all = "All items", tasks = "Tasks", ideas = "Ideas", routines = "Routines"
        var id: Self { self }

        func includes(_ entry: Entry) -> Bool {
            self == .all || (self == .tasks && entry.kind == .plan) || (self == .ideas && entry.kind == .idea)
        }
    }

    enum RoutineSource: Equatable {
        case recorded(ClosedRange<RoutineDay>?)
        case projected(ClosedRange<RoutineDay>)
    }

    private struct RoutineRequest: Equatable {
        let source: RoutineSource
        let revision: Int
        let retry: Int
    }

    private struct RoutineSnapshot {
        let request: RoutineRequest
        let occurrences: [RoutineOccurrence]
        let failed: Bool
    }

    private enum Record: Identifiable {
        case entry(Entry, Date?)
        case routine(RoutineOccurrence, Date)

        var id: String {
            switch self {
            case .entry(let entry, _): return "entry:\(entry.key.uuidString)"
            case .routine(let occurrence, _): return "routine:\(occurrence.id)"
            }
        }

        var date: Date? {
            switch self {
            case .entry(_, let date): return date
            case .routine(_, let date): return date
            }
        }

        var sortTime: Date {
            switch self {
            case .entry(let entry, _): return entry.created
            case .routine(_, let date): return date
            }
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
    private var searchTerm: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var hasFilters: Bool { selectedTag != nil || range != .all || !searchTerm.isEmpty }
    private var statusOptions: [Status] {
        kind == .routines ? [.completed, .partial, .skipped, .notCheckedOff] : [.completed, .archived]
    }
    private var usesRecentRoutineWindow: Bool { status == .notCheckedOff && range == .all }
    private var rangeSummary: String? {
        switch range {
        case .all: return usesRecentRoutineWindow ? rangeTitle(range) : nil
        case .today, .lastSeven: return range.rawValue
        case .custom:
            let start = first.formatted(date: .abbreviated, time: .omitted)
            let end = last.formatted(date: .abbreviated, time: .omitted)
            return start == end ? start : "\(start) – \(end)"
        }
    }
    private var filterSummary: String {
        [kind == .all ? nil : kind.rawValue, selectedTag?.name, rangeSummary]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    var body: some View {
        let now = Date.now
        let request = routineRequest(now: now)
        let snapshot = request.flatMap { key in routineSnapshot.flatMap { $0.request == key ? $0 : nil } }
        return VStack(spacing: 0) {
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
                    if panel != .filters, usesRecentRoutineWindow { earlierDatesButton }
                    timeline(now: now, snapshot: snapshot, waitingForRoutines: request != nil && snapshot == nil)
                }
                .padding(.horizontal, 20)
                .padding(.top, 9)
                .padding(.bottom, 14 + dockHeight)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background)
        .buttonStyle(.plain)
        .tint(.white)
        .task(id: request) { loadRoutineHistory(request) }
        .onChange(of: kind) { _, _ in
            if !statusOptions.contains(status) { status = .completed }
        }
    }

    private var backBar: some View {
        ZStack(alignment: .leading) {
            if !dynamicTypeSize.isAccessibilitySize {
                Text("Weekplan")
                    .font(.body.weight(.bold))
                    .tracking(-0.3)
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
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Capsule())
                    .weekplanGlass(in: Capsule())
            }
            .accessibilityLabel("Back to \(backTitle)")
        }
    }

    private var heading: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            Text("History")
                .font(.system(size: titleSize, weight: .bold))
                .tracking(-1)
                .accessibilityAddTraits(.isHeader)
                .layoutPriority(1)
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
            HStack(spacing: 0) {
                panelButton(.search, icon: "magnifyingglass", label: "Search history")
                panelButton(.filters, icon: "slider.horizontal.3", label: "History filters")
            }
            .weekplanGlass(in: Capsule(), interactive: false)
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
                .foregroundStyle(panel == target ? Color.white : Theme.muted)
                .frame(width: 44, height: 44)
                .background {
                    if panel == target { Circle().fill(.white.opacity(0.15)).padding(4) }
                }
                .contentShape(Circle())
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
            TextField("Search history", text: $query)
                .textInputAutocapitalization(.never)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { searchFocused = false }
                .accessibilityHint("Search titles, routine steps, notes, and tags")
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
        ViewThatFits(in: .horizontal) {
            statusButtons
            ScrollView(.horizontal) {
                statusButtons.fixedSize(horizontal: true, vertical: false)
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 6)
        .background(alignment: .bottom) { Line() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("History status")
    }

    private var statusButtons: some View {
        HStack(spacing: 6) {
            ForEach(statusOptions) { option in
                let selected = status == option
                Button { status = option } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.semibold))
                            .opacity(selected ? 1 : 0)
                            .accessibilityHidden(true)
                        Text(option.rawValue)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(selected ? Color.white : Theme.muted)
                    .padding(.horizontal, 12)
                    .frame(minWidth: 44, minHeight: 44)
                    .background {
                        if selected {
                            Capsule().fill(Theme.surface)
                                .overlay { Capsule().strokeBorder(Theme.line) }
                                .padding(.vertical, 4)
                        }
                    }
                    .contentShape(Capsule())
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var appliedFilters: some View {
        Button { panel = .filters } label: {
            Label(filterSummary, systemImage: "line.3.horizontal.decrease")
                .font(.footnote)
                .foregroundStyle(.white)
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
                .foregroundStyle(.white)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Search query: \(query)")
    }

    private var earlierDatesButton: some View {
        Button(action: chooseEarlierRoutineDates) {
            Label("Choose earlier dates", systemImage: "calendar")
                .font(Theme.rowMetadata.weight(.semibold))
                .foregroundStyle(.white)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityHint("Opens the History date filter for the previous window")
    }

    private func timeline(now: Date, snapshot: RoutineSnapshot?, waitingForRoutines: Bool) -> some View {
        let items = results(now: now, routines: snapshot?.occurrences ?? [])
        let today = RoutineDay(now, calendar: calendar)
        let visibleGroups = Group.allCases.filter { items[$0] != nil }
        return LazyVStack(alignment: .leading, spacing: 0) {
            if items.isEmpty {
                if waitingForRoutines {
                    ProgressView().accessibilityLabel("Loading routine history")
                } else if snapshot?.failed != true {
                    emptyState
                }
            }
            ForEach(visibleGroups) { group in
                if let rows = items[group] {
                    Section {
                        ForEach(rows) { record in
                            VStack(alignment: .leading, spacing: 0) {
                                switch record {
                                case .entry(let entry, _): historyRow(entry, group: group)
                                case .routine(let occurrence, let day):
                                    routineRow(occurrence, day: day, group: group, today: today)
                                }
                                Line()
                            }
                        }
                    } header: {
                        dateHeader(group, now: now)
                            .padding(.top, group == visibleGroups.first ? 0 : 19)
                    }
                }
            }
            if snapshot?.failed == true {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Routine history couldn’t be loaded.")
                        .font(Theme.rowMetadata)
                        .foregroundStyle(Theme.muted)
                    Button("Retry") { routineRetry += 1 }
                        .font(Theme.rowMetadata.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .padding(.top, items.isEmpty ? 0 : 19)
            }
        }
        .padding(.top, 17)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(emptyMessage)
                .font(Theme.rowTitle)
                .foregroundStyle(Theme.muted)
                .accessibilityIdentifier("history.empty")
            if hasFilters {
                Button("Clear filters") {
                    query = ""
                    tagKey = nil
                    range = .all
                    searchFocused = false
                    panel = nil
                }
                .font(Theme.rowMetadata.weight(.semibold))
                .foregroundStyle(.white)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
        }
    }

    private var emptyMessage: String {
        if hasFilters {
            switch status {
            case .completed: return "No completed items match these filters."
            case .archived: return "No archived items match these filters."
            default: return "No routines match these filters."
            }
        }
        let items = kind == .all ? "items" : kind.rawValue.lowercased()
        switch status {
        case .completed: return "No completed \(items) yet."
        case .archived: return "No archived \(items) yet."
        case .partial: return "No partially completed routines yet."
        case .skipped: return "No skipped routines yet."
        case .notCheckedOff:
            return usesRecentRoutineWindow
                ? "No routines waiting to be checked off in the previous 30 days."
                : "No past routines waiting to be checked off."
        }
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
                ForEach(Kind.allCases.filter { $0 != .routines || routineHistory != nil }) { value in
                    Text(value.rawValue).tag(value)
                }
            }
            .pickerStyle(.menu)
            Picker("Tag", selection: $tagKey) {
                Text("All tags").tag(nil as UUID?)
                ForEach(tags, id: \.key) { tag in Text(tag.name).tag(Optional(tag.key)) }
            }
            .pickerStyle(.menu)
            Picker("Date range", selection: $range) {
                ForEach(Range.allCases) { value in
                    Text(rangeTitle(value)).tag(value)
                }
            }
            .pickerStyle(.menu)
            if usesRecentRoutineWindow { earlierDatesButton }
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

    private func rangeTitle(_ value: Range) -> String {
        value == .all && status == .notCheckedOff ? "Previous 30 days" : value.rawValue
    }

    private func historyRow(_ entry: Entry, group: Group) -> some View {
        let related = linkedEntries(for: entry, in: entries)
        return HStack(alignment: .top, spacing: 10) {
            marker(status == .completed ? "checkmark.circle" : "archivebox")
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
            recordLabel(entry.title, metadata: detail(for: entry, group: group))
        }
        .accessibilityHint("Open details")
    }

    private func marker(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .regular))
            .foregroundStyle(Theme.muted)
            .frame(width: 34, height: 44, alignment: .leading)
            .accessibilityHidden(true)
    }

    private func recordLabel(_ title: String, metadata: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.rowTitle)
                .foregroundStyle(.white)
            Text(metadata)
                .font(Theme.rowMetadata)
                .monospacedDigit()
                .foregroundStyle(Theme.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func routineRow(_ occurrence: RoutineOccurrence, day: Date, group: Group, today: RoutineDay) -> some View {
        let state = occurrence.status(asOf: today)
        let timing = routineTiming(occurrence)
        let date = day.formatted(date: .complete, time: .omitted)
        let progress = state == .partial ? "\(occurrence.completedStepCount) of \(occurrence.spec.steps.count) steps" : nil
        let summary = [timing, progress].compactMap { $0 }.joined(separator: " · ")
        let metadata = [kind == .all ? "Routine" : nil, summary,
                        group == .thisWeek || group == .older ? day.formatted(date: .abbreviated, time: .omitted) : nil]
            .compactMap { $0 }.joined(separator: " · ")
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
        return HStack(alignment: .top, spacing: 10) {
            marker("repeat")
            layout {
                Button { openRoutineOccurrence(occurrence) } label: {
                    recordLabel(occurrence.spec.title, metadata: metadata)
                }
                .accessibilityLabel("\(occurrence.spec.title), \(timing), \(date)")
                .accessibilityValue([state.rawValue, progress].compactMap { $0 }.joined(separator: ", "))
                .accessibilityHint("Open routine occurrence details")
                if state == .notCheckedOff {
                    Button { openRoutineOccurrence(occurrence) } label: {
                        Text("Log")
                            .font(Theme.rowMetadata.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Log \(occurrence.spec.title), \(timing), \(date)")
                }
            }
        }
        .padding(.vertical, 7)
    }

    private func routineTiming(_ occurrence: RoutineOccurrence) -> String {
        let slot = occurrence.slot
        return slot.daypart == .anytime || slot.title == slot.daypart.rawValue
            ? slot.title
            : "\(slot.daypart.rawValue) · \(slot.title)"
    }

    private func rowActions(_ entry: Entry, related: [Entry]) -> some View {
        let action = status == .completed && entry.kind == .plan ? "Reopen" : "Restore"
        return HStack(spacing: 0) {
            Button { restore(entry) } label: {
                Text(action)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(action) \(entry.title)")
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

    private func routineRequest(now: Date) -> RoutineRequest? {
        guard routineHistory != nil, kind == .all || kind == .routines, status != .archived else { return nil }
        if range == .all, status != .notCheckedOff {
            return RoutineRequest(source: .recorded(nil), revision: routineRefresh, retry: routineRetry)
        }
        let today = RoutineDay(now, calendar: calendar)
        let start: RoutineDay
        let end: RoutineDay
        switch range {
        case .all:
            start = today.adding(days: -30) ?? today
            end = today.adding(days: -1) ?? today
        case .today:
            start = today
            end = today
        case .lastSeven:
            start = today.adding(days: -6) ?? today
            end = today
        case .custom:
            start = RoutineDay(first, calendar: calendar)
            end = min(RoutineDay(last, calendar: calendar), today)
        }
        guard start <= end else { return nil }
        let window = start...end
        let source: RoutineSource = status == .notCheckedOff ? .projected(window) : .recorded(window)
        return RoutineRequest(source: source, revision: routineRefresh, retry: routineRetry)
    }

    private func loadRoutineHistory(_ request: RoutineRequest?) {
        guard let request, let routineHistory else {
            routineSnapshot = nil
            return
        }
        guard routineSnapshot?.request != request, !Task.isCancelled else { return }
        let snapshot: RoutineSnapshot
        do {
            snapshot = RoutineSnapshot(request: request, occurrences: try routineHistory(request.source), failed: false)
        } catch {
            snapshot = RoutineSnapshot(request: request, occurrences: [], failed: true)
        }
        if !Task.isCancelled { routineSnapshot = snapshot }
    }

    private func chooseEarlierRoutineDates() {
        let today = calendar.startOfDay(for: .now)
        first = calendar.date(byAdding: .day, value: -60, to: today) ?? today
        last = calendar.date(byAdding: .day, value: -31, to: today) ?? today
        range = .custom
        panel = .filters
    }

    private func results(now: Date, routines: [RoutineOccurrence]) -> [Group: [Record]] {
        let term = searchTerm
        let catalog = index
        let filter = selectedTag?.key
        let today = RoutineDay(now, calendar: calendar)
        var records: [Record] = entries.compactMap { entry in
            guard kind.includes(entry), status == .completed || status == .archived else { return nil }
            let lifecycle = EntryLifecycle(entry)
            let includesStatus = status == .completed
                ? lifecycle.isComplete && lifecycle.archivedAt == nil
                : lifecycle.archivedAt != nil
            let date = date(for: entry)
            guard includesStatus, catalog.matches(entry.tagKeys, filter: filter), includesDate(date, now: now),
                  matchesText([entry.title, entry.note], tags: entry.tagKeys, term: term, catalog: catalog)
            else { return nil }
            return .entry(entry, date)
        }
        if kind == .all || kind == .routines {
            for occurrence in routines where includesRoutine(occurrence, today: today) {
                let spec = occurrence.spec
                guard catalog.matches(spec.tagKeys, filter: filter),
                      matchesText([spec.title, spec.notes] + spec.steps.map(\.title), tags: spec.tagKeys,
                                  term: term, catalog: catalog),
                      let reference = occurrence.scheduledDay.date(in: calendar), includesDate(reference, now: now)
                else { continue }
                let date = occurrence.scheduledInstant(in: calendar) ?? calendar.startOfDay(for: reference)
                records.append(.routine(occurrence, date))
            }
        }
        records.sort {
            ($0.date ?? .distantPast, $0.sortTime, $0.id) > ($1.date ?? .distantPast, $1.sortTime, $1.id)
        }
        return Dictionary(grouping: records) { group(for: $0.date, now: now) }
    }

    private func includesRoutine(_ occurrence: RoutineOccurrence, today: RoutineDay) -> Bool {
        switch (status, occurrence.status(asOf: today)) {
        case (.completed, .completed), (.partial, .partial), (.skipped, .skipped), (.notCheckedOff, .notCheckedOff):
            return true
        default:
            return false
        }
    }

    private func matchesText(_ text: [String], tags keys: [UUID], term: String, catalog: TagIndex) -> Bool {
        if term.isEmpty || text.contains(where: { $0.localizedCaseInsensitiveContains(term) }) { return true }
        return tags.contains { tag in
            catalog.matches(keys, filter: tag.key) &&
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
