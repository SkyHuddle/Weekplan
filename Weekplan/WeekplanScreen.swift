import Combine
import SwiftData
import SwiftUI

struct WeekplanScreen: View {
    private enum Tab { case plan, ideas }

    private enum Sheet: Identifiable {
        case edit(Entry), search, inbox, settings, tags, reviewQueue

        var id: String {
            switch self {
            case .edit(let entry): return entry.key.uuidString
            case .search: return "search"
            case .inbox: return "inbox"
            case .settings: return "settings"
            case .tags: return "tags"
            case .reviewQueue: return "review-queue"
            }
        }
    }

    let demo: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .largeTitle) private var pageTitleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var dateNumberSize: CGFloat = 18
    @Namespace private var dateGlass
    @Namespace private var dockSelection
    @Query(sort: \Entry.created) private var entries: [Entry]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \ReviewSession.changedAt, order: .reverse) private var sessions: [ReviewSession]
    @AppStorage("weekStartsOn") private var firstWeekday = 2
    @State private var tab: Tab = .plan
    @State private var showingHistory = false
    @State private var filter: UUID?
    @State private var category: Category?
    @State private var selected: Date?
    @State private var sheet: Sheet?
    @State private var capture: CaptureLaunch?
    @State private var pendingCapture: CaptureLaunch?
    @State private var feedback: EntryFeedback?
    @State private var completionPulse = 0
    @State private var completionDay = Date.now
    @State private var showingCompletedTasks = false
    @State private var showingCompletedIdeas = false
    @State private var seeded = false
    @State private var saveError = false
    @State private var scrollReset = 0

    private var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.firstWeekday = demo ? 2 : firstWeekday
        return result
    }

    private var today: Date {
        if demo {
            return calendar.date(from: DateComponents(year: 2026, month: 12, day: 6)) ?? .now
        }
        return calendar.startOfDay(for: .now)
    }

    private var openDay: Date { selected ?? today }
    private var week: PlanningWeek { PlanningWeek(calendar: calendar, selected: openDay) }
    private var index: TagIndex { TagIndex(tags: tags) }
    private var activeTag: WeekTag? { filter.flatMap(index.tag) }
    private var activeEntries: [Entry] { entries.filter { EntryLifecycle($0).isActive } }
    private var plans: [Entry] { activeEntries.filter { $0.kind == .plan } }
    private var filteredPlans: [Entry] { plans.filter { index.matches($0.tagKeys, filter: activeTag?.key) } }
    private var inbox: [Entry] { filteredPlans.filter { $0.plannedDay == nil } }
    private var ideas: [Entry] {
        activeEntries.filter {
            $0.kind == .idea && (category == nil || $0.category == category) &&
                index.matches($0.tagKeys, filter: activeTag?.key)
        }
    }

    var body: some View {
        ZStack {
            plannerPage
                .opacity(showingHistory ? 0 : 1)
                .allowsHitTesting(!showingHistory)
                .accessibilityHidden(showingHistory)
            if showingHistory {
                HistoryScreen(entries: entries, tags: tags, calendar: calendar, initialTag: activeTag?.key,
                              backTitle: tab == .plan ? "Plan" : "Ideas", back: { showingHistory = false },
                              open: { sheet = .edit($0) }, restore: { _ = reopen($0) })
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 6) {
                if let feedback {
                    EntryFeedbackBar(feedback: feedback, undo: undoLastAction, dismiss: { self.feedback = nil })
                        .clipShape(.rect(cornerRadius: 14))
                        .frame(maxWidth: 420)
                        .padding(.horizontal, 20)
                }
                bottomBar
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .buttonStyle(.plain)
        .sheet(item: $sheet, onDismiss: {
            if let pendingCapture {
                capture = pendingCapture
                self.pendingCapture = nil
            }
        }) { destination in
            switch destination {
            case .edit(let entry):
                entryEditor(entry)
            case .search:
                EntryDirectory(title: activeTag.map { "Search · \($0.name)" } ?? "Search", entries: filteredPlans, searchable: true, select: openEntry)
            case .inbox:
                EntryDirectory(title: activeTag.map { "Unscheduled · \($0.name)" } ?? "Inbox",
                               entries: inbox, searchable: false, select: openEntry)
            case .tags:
                TagManager(select: selectTag)
            case .reviewQueue:
                NavigationStack {
                    List(waitingReviews, id: \.key) { session in
                        Button {
                            pendingCapture = launch(voice: false, resuming: session)
                            sheet = nil
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("\(session.review?.waitingCount ?? 0) waiting for review")
                                    .font(.headline)
                                if let source = session.review?.source, !source.isEmpty {
                                    Text(source).font(.footnote).foregroundStyle(Theme.muted).lineLimit(2)
                                }
                                Text(session.changedAt, format: .dateTime.month().day().hour().minute())
                                    .font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Theme.background)
                    .navigationTitle("Capture drafts")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } }
                }
                .tint(Theme.time)
            case .settings:
                NavigationStack {
                    Form {
                        Picker("Week starts on", selection: $firstWeekday) {
                            Text("Monday").tag(2)
                            Text("Sunday").tag(1)
                            Text("Saturday").tag(7)
                        }
                        .disabled(demo)
                        Button("Tags") { sheet = .tags }
                        Button("History") {
                            showingHistory = true
                            sheet = nil
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Theme.background)
                    .navigationTitle("Settings")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } }
                }
                .tint(Theme.blue)
            }
        }
        .fullScreenCover(item: $capture) { launch in
            CaptureScreen(
                launch: launch,
                entries: entries,
                finish: { day, savedIdea, tag in
                    if let tag {
                        tab = .plan
                        showingHistory = false
                        selectTag(tag)
                    } else if let day {
                        tab = .plan
                        showingHistory = false
                        select(day)
                    } else if savedIdea, tab == .ideas {
                        category = nil
                    }
                }
            )
        }
        .alert("Couldn’t save the change", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        }
        .sensoryFeedback(.selection, trigger: completionPulse)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            completionDay = .now
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { completionDay = .now }
        }
        .task {
            seedDemo()
            #if DEBUG
            guard demo else { return }
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--preview-ideas") {
                tab = .ideas
            } else if arguments.contains("--preview-tag-receipt"), capture == nil {
                capture = launch(voice: false)
            } else if arguments.contains("--preview-tag-filter"), filter == nil {
                let store = TagStore(context: context)
                if let result = try? store.save(
                    [CaptureDraft(kind: .plan, title: "Fix signup", day: today, tagNames: ["Huddle"]),
                     CaptureDraft(kind: .plan, title: "Review the logo", day: nil, tagNames: ["Huddle"]),
                     CaptureDraft(kind: .plan, title: "Email the designer", day: nil, tagNames: ["Huddle"])],
                    batch: UUID(), source: nil, demo: false
                ), !result.keys.isEmpty {
                    filter = try? store.index().resolve("Huddle")?.key
                }
            } else if arguments.contains("--preview-history"), !showingHistory {
                let now = Date.now
                if let saved = try? context.fetch(FetchDescriptor<Entry>()) {
                    for (title, hour, minute) in [("Pick up groceries", 11, 24), ("Call the dentist", 9, 12)] {
                        if let item = saved.first(where: { $0.title == title }) {
                            let completedAt = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now)
                            EntryLifecycle(completed: true, completedAt: completedAt ?? now).apply(to: item)
                        }
                    }
                }
                let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
                let past = Entry("Review the logo")
                let completedAt = calendar.date(bySettingHour: 16, minute: 42, second: 0, of: yesterday)
                EntryLifecycle(completed: true, completedAt: completedAt ?? yesterday).apply(to: past)
                context.insert(past)
                _ = commit()
                showingHistory = true
            } else if arguments.contains("--preview-review") || arguments.contains("--preview-review-clean") {
                capture = launch(voice: true)
            }
            #endif
        }
    }

    private var plannerPage: some View {
        VStack(spacing: 0) {
            header
            if !tags.isEmpty { tagFilters }
            if tab == .plan { dateStrip }
            if !waitingReviews.isEmpty { waitingReviewButton }
            ScrollViewReader { proxy in
                ScrollView {
                    Color.clear.frame(height: 0).id("top")
                    if tab == .plan { weekStack } else { ideaList }
                }
                .scrollIndicators(.hidden)
                .onChange(of: scrollReset) { _, _ in proxy.scrollTo("top", anchor: .top) }
            }
        }
    }

    private func entryEditor(_ entry: Entry) -> some View {
        let lifecycle = EntryLifecycle(entry)
        let activeIdea = lifecycle.isActive && entry.kind == .idea
        return EntryEditor(entry: entry, plans: plans, calendar: calendar,
                           planIdea: activeIdea ? { makeTask(from: entry) } : nil,
                           links: linkedEntries(for: entry, in: entries), openLinked: openEntry,
                           lifecycleAction: lifecycle.isActive ? { markDone(entry) } : { reopen(entry) },
                           archiveIdea: activeIdea ? { archive(entry) } : nil)
    }

    private var waitingReviews: [ReviewSession] {
        sessions.filter { ($0.review?.waitingCount ?? 0) > 0 }
    }

    private var waitingReviewButton: some View {
        let total = waitingReviews.reduce(0) { $0 + ($1.review?.waitingCount ?? 0) }
        return Button {
            if waitingReviews.count == 1, let session = waitingReviews.first {
                capture = launch(voice: false, resuming: session)
            } else {
                sheet = .reviewQueue
            }
        } label: {
            Label("\(total) waiting for review", systemImage: "tray")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.time)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(.horizontal, 20)
                .contentShape(Rectangle())
        }
    }

    private var tagFilters: some View {
        let pinned = Array(tags.filter(\.pinned).prefix(4))
        let defaults = pinned.isEmpty ? Array(tags.prefix(3)) : pinned
        let visible = defaults + [activeTag].compactMap { $0 }.filter { tag in !defaults.contains { $0.key == tag.key } }
        return ScrollView(.horizontal) {
            HStack(spacing: 7) {
                filterButton("All", key: nil)
                ForEach(visible, id: \.key) { tag in filterButton(tag.name, key: tag.key) }
                Button { sheet = .tags } label: {
                    Label("Tags", systemImage: "ellipsis")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44)
                        .padding(.horizontal, 8)
                        .contentShape(Rectangle())
                }
                .accessibilityHint("Browse and manage tags")
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
    }

    private func filterButton(_ name: String, key: UUID?) -> some View {
        let selected = key == activeTag?.key
        return Button { selectTag(key) } label: {
            TagChip(title: name, selected: selected)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selectTag(_ key: UUID?) {
        filter = key
        category = nil
        scrollReset += 1
    }

    private var header: some View {
        ZStack {
            HStack(spacing: 6) {
                Pebble()
                Text("weekplan")
                    .font(.system(.body, weight: .bold))
                    .tracking(-0.3)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .allowsHitTesting(false)

            HStack(spacing: 0) {
                if tab == .plan {
                    icon("chevron.left", label: "Previous week") { moveWeek(-1) }
                    icon("chevron.right", label: "Next week") { moveWeek(1) }
                }
                Spacer()
                icon("magnifyingglass", label: "Search tasks") { sheet = .search }
                icon("gearshape", label: "Settings") { sheet = .settings }
            }
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 44)
    }

    private var dateStrip: some View {
        let metadata = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 8))
        return VStack(spacing: 0) {
            metadata {
                Text(weekLabel)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white.opacity(0.84))
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                weekActions
            }
            .font(.footnote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            ViewThatFits(in: .horizontal) {
                dateCells
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) { dateCells }
                        .scrollIndicators(.hidden)
                        .onChange(of: openDay, initial: true) {
                            let date = calendar.startOfDay(for: openDay)
                            proxy.scrollTo(date, anchor: .center)
                        }
                }
            }
        }
    }

    private var weekActions: some View {
        let inboxTitle = activeTag == nil ? "Inbox" : "Unscheduled"
        return HStack(spacing: 10) {
            if !calendar.isDate(openDay, inSameDayAs: today) {
                Button { select(today) } label: {
                    Text("Today")
                        .foregroundStyle(Theme.time)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
            Button {
                sheet = .inbox
            } label: {
                Text(inbox.isEmpty ? inboxTitle : "\(inboxTitle) · \(inbox.count)")
                    .foregroundStyle(Theme.muted)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            historyButton
        }
    }

    private var historyButton: some View {
        Button { showingHistory = true } label: {
            Text("History")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.muted)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private var dateCells: some View {
        WeekplanGlassGroup(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(week.days, id: \.self) { day in
                    let current = calendar.isDate(day, inSameDayAs: openDay)
                    Button { select(day) } label: {
                        if current {
                            selectedDate(day)
                        } else {
                            dateLabel(day, selected: false)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                    .accessibilityAddTraits(current ? .isSelected : [])
                    .id(day)
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private func dateLabel(_ day: Date, selected: Bool) -> some View {
        VStack(spacing: 3) {
            Text(day, format: .dateTime.day())
                .font(.system(size: dateNumberSize, weight: selected ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(selected ? Theme.time : .white)
            Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.45)
                .foregroundStyle(selected ? Theme.time : Theme.muted)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 3)
        .frame(minWidth: 44, minHeight: 48)
        .contentShape(Capsule())
    }

    @ViewBuilder
    private func selectedDate(_ day: Date) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            dateLabel(day, selected: true)
                .glassEffect(.regular.tint(Theme.blue.opacity(0.23)).interactive(), in: .capsule)
                .glassEffectID("selected-date", in: dateGlass)
        } else {
            dateLabel(day, selected: true)
                .background(Theme.surface, in: Capsule())
        }
        #else
        dateLabel(day, selected: true)
            .background(Theme.surface, in: Capsule())
        #endif
    }

    private var weekLabel: String {
        guard let start = week.days.first, let end = week.days.last else { return "" }
        let first = start.formatted(.dateTime.month(.abbreviated).day())
        let last = calendar.isDate(start, equalTo: end, toGranularity: .month)
            ? end.formatted(.dateTime.day()) : end.formatted(.dateTime.month(.abbreviated).day())
        let year = calendar.isDate(end, equalTo: today, toGranularity: .year)
            ? "" : ", \(end.formatted(.dateTime.year()))"
        return "\(first)–\(last)\(year)"
    }

    private var weekStack: some View {
        let tasks = self.tasks(on: openDay)
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                pageTitle(openDay.formatted(.dateTime.weekday(.wide)))
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(openDay, format: .dateTime.month(.abbreviated).day())
                    Spacer(minLength: 0)
                    Text(tasks.count == 1 ? "1 active task" : "\(tasks.count) active tasks")
                        .monospacedDigit()
                }
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            }
            .padding(.top, 18)
            .padding(.bottom, 10)

            ForEach(tasks, id: \.key) { entry in taskRow(entry) }
            if tasks.isEmpty, let activeTag {
                Text("No \(activeTag.name) tasks on this day.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                    .padding(.vertical, 6)
            }
            addLine("Add a task") { capture = launch(voice: false) }
            if !demo, calendar.isDate(openDay, inSameDayAs: today), !tasks.isEmpty {
                Button(activeTag == nil ? "Move unfinished tasks to tomorrow" : "Move visible unfinished tasks to tomorrow") {
                    guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return }
                    for entry in tasks { entry.plannedDay = tomorrow }
                    if commit() { select(tomorrow) }
                }
                .font(.footnote).foregroundStyle(Theme.muted)
                .frame(minHeight: 44)
            }
            completedToday(for: .plan, expanded: $showingCompletedTasks)
            closedDays
        }
        .padding(.horizontal, 20)
    }

    private var closedDays: some View {
        let days = week.days.filter { !calendar.isDate($0, inSameDayAs: openDay) }
        return VStack(spacing: 0) {
            Rectangle()
                .fill(.white.opacity(0.20))
                .frame(height: 1)
                .accessibilityHidden(true)
            ForEach(days, id: \.self) { day in
                if day != days.first { Line() }
                let count = self.tasks(on: day).count
                Button { select(day) } label: {
                    HStack(spacing: 12) {
                        Text(day.formatted(.dateTime.weekday(.wide)))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.88))
                        Spacer(minLength: 0)
                        if count > 0 {
                            HStack(spacing: 7) {
                                Circle().fill(Theme.muted).frame(width: 4, height: 4)
                                Text(count, format: .number)
                                    .font(.footnote.weight(.semibold).monospacedDigit())
                            }
                            .foregroundStyle(Theme.muted)
                            .fixedSize()
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                .accessibilityValue(count == 1 ? "1 task" : "\(count) tasks")
            }
        }
        .padding(.top, 6)
    }

    private func taskRow(_ entry: Entry) -> some View {
        SwipeRow(leading: "Done", toggle: { _ = markDone(entry) }, delete: { remove(entry) }) {
            HStack(spacing: 0) {
                completionButton(entry)
                Button { sheet = .edit(entry) } label: {
                    taskDetails(entry)
                }
                .accessibilityHint("Edit task")
                .accessibilityAction(named: Text("Delete")) { remove(entry) }
            }
        }
    }

    private func completionButton(_ entry: Entry) -> some View {
        Button { _ = markDone(entry) } label: {
            Circle()
                .strokeBorder(Theme.muted, lineWidth: 1.75)
                .frame(width: 22, height: 22)
                .frame(width: 44, height: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Mark \(entry.title) done")
    }

    @ViewBuilder
    private func completedToday(for kind: EntryKind, expanded: Binding<Bool>) -> some View {
        let completed = entries.filter { entry in
            entry.kind == kind && entry.archivedAt == nil &&
                index.matches(entry.tagKeys, filter: activeTag?.key) &&
                (kind == .plan || category == nil || category == entry.category) &&
                entry.completedAt.map { calendar.isDate($0, inSameDayAs: completionDay) } == true
        }
        .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        if !completed.isEmpty {
            Line()
            DisclosureGroup(isExpanded: expanded) {
                ForEach(completed, id: \.key) { entry in
                    completedRow(entry)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .foregroundStyle(Theme.time)
                        .accessibilityHidden(true)
                    Text("Completed today")
                    Spacer(minLength: 4)
                    Text(completed.count, format: .number)
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .tint(Theme.time)
        }
    }

    private func completedRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            Button { openEntry(entry) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title).foregroundStyle(.white)
                    if let date = entry.completedAt {
                        Text(date, format: .dateTime.hour().minute())
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Open details")
            Button { _ = reopen(entry) } label: {
                Text("Reopen")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.time)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Reopen \(entry.title)")
        }
    }

    private func taskDetails(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .font(.body)
                    .tracking(-0.2)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                let direct = index.direct(entry)
                if let first = direct.first {
                    TagChip(title: direct.count > 1 ? "\(first.name) +\(direct.count - 1)" : first.name)
                        .accessibilityLabel(direct.map(\.name).joined(separator: ", "))
                }
                if let rule = entry.repeatRule.flatMap(TaskRepeatRule.init(rawValue:)) {
                    Label(rule.title, systemImage: "repeat")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                }
            }
            if let minutes = entry.minutes {
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(clockLabel(minutes, calendar: calendar))
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.time)
                    .fixedSize()
            }
        }
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 6 : 0)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                categoryButton(nil)
                ForEach(Category.allCases) { categoryButton($0) }
            }
            .padding(.horizontal, 20)
        }
        .scrollIndicators(.hidden)
    }

    private func categoryButton(_ value: Category?) -> some View {
        Button {
            category = value
            scrollReset += 1
        } label: {
            Text(value?.rawValue ?? "All")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(value == category ? Theme.time : Theme.muted)
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) {
                    if value == category { Capsule().fill(Theme.blue).frame(height: 2) }
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityAddTraits(value == category ? .isSelected : [])
    }

    private var ideaList: some View {
        let ideas = self.ideas
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    pageTitle("Ideas")
                    Spacer(minLength: 0)
                    historyButton
                }
                Text(ideas.count == 1 ? "1 idea · No reminders" : "\(ideas.count) ideas · No reminders")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 20)
            .padding(.top, 17)
            .padding(.bottom, 10)

            categoryStrip
                .padding(.bottom, 5)

            VStack(spacing: 0) {
                if ideas.isEmpty, let activeTag {
                    Text("No ideas tagged \(activeTag.name) yet.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(ideas, id: \.key) { entry in
                    ideaRow(entry)
                    Line()
                }
                addLine("Add an idea") { capture = launch(voice: false, kind: .idea) }
                completedToday(for: .idea, expanded: $showingCompletedIdeas)
            }
            .padding(.horizontal, 20)
        }
    }

    private func ideaRow(_ entry: Entry) -> some View {
        let hasLinkedTask = !linkedEntries(for: entry, in: entries).isEmpty
        return SwipeRow(leading: "Done", toggle: { _ = markDone(entry) }, delete: { _ = archive(entry) },
                        trailing: "Archive", trailingColor: Theme.surface, trailingForeground: .white) {
            HStack(spacing: 0) {
                completionButton(entry)
                ideaDetails(entry, hasLinkedTask: hasLinkedTask)
                Menu {
                    Button("Make a task", systemImage: "plus.circle") { makeTask(from: entry) }
                    Button("Archive", systemImage: "archivebox") { _ = archive(entry) }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Actions for \(entry.title)")
            }
        }
    }

    private func ideaDetails(_ entry: Entry, hasLinkedTask: Bool) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return Button { sheet = .edit(entry) } label: {
            VStack(alignment: .leading, spacing: 5) {
                layout {
                    Text(entry.title).font(.body.weight(.semibold))
                    if category == nil {
                        if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                        Text(entry.category.rawValue)
                            .font(.caption)
                            .foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                let direct = index.direct(entry)
                if let first = direct.first {
                    TagChip(title: direct.count > 1 ? "\(first.name) +\(direct.count - 1)" : first.name)
                        .accessibilityLabel(direct.map(\.name).joined(separator: ", "))
                }
                if hasLinkedTask {
                    Label("Planned", systemImage: "link")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.time)
                }
            }
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityHint("Edit idea")
        .accessibilityAction(named: Text("Make a task")) { makeTask(from: entry) }
        .accessibilityAction(named: Text("Archive")) { _ = archive(entry) }
    }

    private func pageTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: pageTitleSize, weight: .bold))
            .tracking(-1)
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            tabButton(.plan, title: "Plan", icon: "calendar")
            Button {
                capture = launch(voice: true)
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Pebble(width: 40)
                        .frame(width: 49, height: 49)
                    Image(systemName: "mic.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 17, height: 17)
                        .background(.white, in: Circle())
                        .overlay { Circle().strokeBorder(Theme.background, lineWidth: 1) }
                        .accessibilityHidden(true)
                }
                .contentShape(Circle())
            }
            .accessibilityLabel("Start voice capture")
            .accessibilityHint("You can switch to typing in capture")
            tabButton(.ideas, title: "Ideas", icon: "lightbulb")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .weekplanGlass(in: Capsule(), interactive: false)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Weekplan navigation")
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity)
    }

    private func tabButton(_ target: Tab, title: String, icon: String) -> some View {
        let isSelected = tab == target
        return Button {
            let returningFromHistory = showingHistory
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.22)) { tab = target }
            showingHistory = false
            if !returningFromHistory || !isSelected { scrollReset += 1 }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.medium))
                Text(title).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(isSelected ? .white : Theme.muted)
            .padding(.horizontal, 12)
            .frame(minWidth: 78, minHeight: 49)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.white.opacity(0.14))
                        .matchedGeometryEffect(id: "dock-selection", in: dockSelection)
                }
            }
            .contentShape(Capsule())
        }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func icon(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.blue)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private func addLine(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.time)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
    }

    private func tasks(on day: Date) -> [Entry] {
        filteredPlans.filter { entry in
            entry.plannedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        }
        .sorted { ($0.minutes ?? 1440, $0.created) < ($1.minutes ?? 1440, $1.created) }
    }

    private func select(_ day: Date) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.17)) { selected = day }
        scrollReset += 1
    }

    private func moveWeek(_ amount: Int) {
        guard let date = calendar.date(byAdding: .day, value: 7 * amount, to: openDay) else { return }
        select(date)
    }

    private func openEntry(_ entry: Entry) {
        if let day = entry.plannedDay {
            tab = .plan
            select(day)
        }
        sheet = .edit(entry)
    }

    private func makeTask(from idea: Entry) {
        let next = launch(voice: false, source: idea)
        if sheet != nil {
            pendingCapture = next
            sheet = nil
        } else {
            capture = next
        }
    }

    private func markDone(_ entry: Entry) -> Bool {
        guard EntryLifecycle(entry).isActive else { return false }
        let now = Date.now
        let changed = changeLifecycle(entry, to: EntryLifecycle(completed: true, completedAt: now),
                                      message: entry.kind == .plan ? "Task completed" : "Idea marked done") {
            insertNextOccurrence(after: entry)
        }
        if changed {
            completionDay = now
            completionPulse += 1
        }
        return changed
    }

    private func archive(_ entry: Entry) -> Bool {
        guard entry.kind == .idea, EntryLifecycle(entry).isActive else { return false }
        return changeLifecycle(entry, to: EntryLifecycle(archivedAt: .now), message: "Idea archived")
    }

    private func reopen(_ entry: Entry) -> Bool {
        let lifecycle = EntryLifecycle(entry)
        guard !lifecycle.isActive else { return false }
        if lifecycle.archivedAt != nil {
            var restored = lifecycle
            restored.archivedAt = nil
            return changeLifecycle(entry, to: restored, message: entry.kind == .idea ? "Idea restored" : "Task restored")
        }
        return changeLifecycle(entry, to: EntryLifecycle(),
                               message: entry.kind == .plan ? "Task reopened" : "Idea reopened")
    }

    private func changeLifecycle(_ entry: Entry, to next: EntryLifecycle, message: String,
                                 alongside: () -> Void = {}) -> Bool {
        let before = EntryLifecycle(entry)
        guard before != next else { return false }
        return withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
            next.apply(to: entry)
            alongside()
            guard commit() else { return false }
            feedback = .lifecycle(key: entry.key, before: before, after: next, message: message)
            return true
        }
    }

    private func insertNextOccurrence(after entry: Entry) {
        if let next = TaskRepeatRule.successor(after: entry, calendar: calendar) {
            context.insert(next)
        }
    }

    private func undoLastAction() {
        guard let feedback else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
            switch feedback {
            case .deleted(let entry):
                guard !entries.contains(where: { $0.key == entry.key }) else {
                    self.feedback = nil
                    return
                }
                context.insert(entry)
            case .lifecycle(let key, let before, let after, _):
                guard let entry = entries.first(where: { $0.key == key }), EntryLifecycle(entry) == after else {
                    self.feedback = nil
                    return
                }
                before.apply(to: entry)
            }
            if commit() { self.feedback = nil }
        }
    }

    private func remove(_ entry: Entry) {
        let copy = Entry(entry.title, kind: entry.kind, day: entry.plannedDay, minutes: entry.minutes,
                         note: entry.note, category: entry.category, sourceIdea: entry.sourceIdea)
        copy.key = entry.key
        copy.deadline = entry.deadline
        copy.completed = entry.completed
        copy.completedAt = entry.completedAt
        copy.archivedAt = entry.archivedAt
        copy.created = entry.created
        copy.tagKeys = entry.tagKeys
        copy.tagEdits = entry.tagEdits
        copy.repeatRule = entry.repeatRule
        copy.seriesKey = entry.seriesKey
        copy.nextOccurrenceKey = entry.nextOccurrenceKey
        context.delete(entry)
        if commit() { feedback = .deleted(copy) }
    }

    private func commit() -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            saveError = true
            return false
        }
    }

    private func launch(voice: Bool, kind: EntryKind = .plan, source: Entry? = nil,
                        resuming: ReviewSession? = nil) -> CaptureLaunch {
        let defaultTags = source.map { index.direct($0).map(\.name) } ?? [activeTag?.name].compactMap { $0 }
        let names = tags.flatMap { [$0.name] + $0.aliases }
        return CaptureLaunch(
            parser: CaptureParser(calendar: calendar, today: today, week: week, defaultDay: nil,
                                  defaultKind: kind, category: category ?? .projects,
                                  defaultTags: defaultTags, knownTags: names),
            mode: voice ? (demo ? .demo : .voice) : .type,
            sourceTitle: source?.title,
            sourceIdea: source?.key,
            resuming: resuming
        )
    }

    private func seedDemo() {
        guard demo, !seeded else { return }
        seeded = true
        func day(_ offset: Int) -> Date? { calendar.date(byAdding: .day, value: offset, to: today) }
        let fixtures = [
            Entry("Pick up groceries", day: today, minutes: 660),
            Entry("Take kids to the park", day: today, minutes: 900),
            Entry("Call the dentist", day: today),
            Entry("Soccer practice", day: day(-4), minutes: 960),
            Entry("Dentist", day: day(-3), minutes: 660),
            Entry("Bins", day: day(-3), minutes: 1140),
            Entry("Order a birthday gift"),
            Entry("Weekend at the lake", kind: .idea, note: "Cabin near the water, no set weekend yet.", category: .places),
            Entry("Family recipe app", kind: .idea, note: "Grandma’s cards, one photo each.", category: .projects),
            Entry("Pottery class", kind: .idea, note: "Evening, after soccer season.", category: .learn),
            Entry("New reading chair", kind: .idea, note: "Something that fits the corner.", category: .home)
        ]
        #if DEBUG
        let cleanReview = ProcessInfo.processInfo.arguments.contains("--preview-review-clean")
        #else
        let cleanReview = false
        #endif
        for (index, entry) in fixtures.enumerated() {
            if cleanReview && ["Dentist", "Family recipe app"].contains(entry.title) { continue }
            entry.created = today.addingTimeInterval(Double(index))
            context.insert(entry)
        }
        _ = commit()
    }
}

struct SwipeRow<Content: View>: View {
    let leading: String?
    let toggle: (() -> Void)?
    let delete: () -> Void
    var trailing: String = "Delete"
    var trailingColor: Color = Theme.red
    var trailingForeground: Color = .black
    @ViewBuilder var content: Content
    @GestureState private var offset: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: offset >= 0 ? .leading : .trailing) {
            if offset != 0 {
                Text(offset > 0 ? leading ?? "" : trailing)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(offset > 0 ? Theme.ink : trailingForeground)
                    .padding(.horizontal, 8)
                    .frame(width: max(96, abs(offset)))
                    .frame(maxHeight: .infinity)
                    .background(offset > 0 ? Theme.blue : trailingColor)
                    .accessibilityHidden(true)
            }
            content
                .background(Theme.background)
                .offset(x: offset)
        }
        .clipped()
        .simultaneousGesture(
            DragGesture(minimumDistance: 8)
                .updating($offset) { value, state, transaction in
                    guard let distance = horizontal(value.translation) else { return }
                    transaction.animation = reduceMotion ? nil : .interactiveSpring()
                    state = max(-136, min(toggle == nil ? 0 : 136, distance))
                }
                .onEnded { value in
                    guard let distance = horizontal(value.translation) else { return }
                    if distance > 72 { toggle?() }
                    if distance < -72 { delete() }
                }
        )
    }

    private func horizontal(_ translation: CGSize) -> CGFloat? {
        abs(translation.width) > abs(translation.height) * 1.4 ? translation.width : nil
    }
}
