import Combine
import SwiftData
import SwiftUI

struct WeekplanScreen: View {
    private enum Tab { case plan, ideas }

    private enum EarlierFocus: Hashable {
        case time(UUID), proposal(UUID)
    }

    private enum Sheet: Identifiable {
        case edit(Entry), search, inbox, settings, tags, reviewQueue
        case routineLibrary, routineFocus(Date), routineOccurrence(RoutineOccurrence)
        case moveTasks(MoveTaskPreview)

        var id: String {
            switch self {
            case .edit(let entry): return entry.key.uuidString
            case .search: return "search"
            case .inbox: return "inbox"
            case .settings: return "settings"
            case .tags: return "tags"
            case .reviewQueue: return "review-queue"
            case .routineLibrary: return "routine-library"
            case .routineFocus(let date): return "routine-focus-\(date.timeIntervalSinceReferenceDate)"
            case .routineOccurrence(let occurrence): return "routine-\(occurrence.id)"
            case .moveTasks(let preview): return preview.id.uuidString
            }
        }
    }

    let demo: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .largeTitle) private var pageTitleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var dateNumberSize: CGFloat = 18
    @ScaledMetric(relativeTo: .body) private var taskTitleSize: CGFloat = 16
    @ScaledMetric(relativeTo: .body) private var dayShellBlendDepth: CGFloat = 225
    @Namespace private var dockSelection
    @Query(sort: \Entry.created) private var entries: [Entry]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \ReviewSession.changedAt, order: .reverse) private var sessions: [ReviewSession]
    @AppStorage("weekStartsOn") private var firstWeekday = 2
    @State private var tab: Tab = .plan
    @State private var showingHistory = false
    @State private var historyRoutineRefresh = 0
    @State private var filter: UUID?
    @State private var category: Category?
    @State private var selected: Date?
    @State private var sheet: Sheet?
    @State private var capture: CaptureLaunch?
    @State private var pendingCapture: CaptureLaunch?
    @State private var feedback: EntryFeedback?
    @State private var earlierTimeProposal: EarlierTimeProposal?
    @AccessibilityFocusState(for: .voiceOver) private var earlierFocus: EarlierFocus?
    @State private var completionPulse = 0
    @State private var completionDay = Date.now
    @State private var showingCompletedTasks = false
    @State private var showingCompletedIdeas = false
    @State private var seeded = false
    @State private var saveError = false
    @State private var scrollReset = 0
    private let leadingColumnWidth: CGFloat = 44
    private let planStackInset: CGFloat = 12
    private let dayPanelInset: CGFloat = 10
    private let daySheetInset: CGFloat = 6
    private let dateRailSurface = Color(red: 25 / 255, green: 29 / 255, blue: 35 / 255)
    private let selectedDateSurface = Color(red: 48 / 255, green: 66 / 255, blue: 83 / 255)
    private let dayTaskSurface = Color(red: 23 / 255, green: 27 / 255, blue: 34 / 255)
    private let dayHeaderStart = Color(red: 7 / 255, green: 85 / 255, blue: 129 / 255)
    private let dayHeaderEnd = Color(red: 6 / 255, green: 107 / 255, blue: 152 / 255)
    private let dayHeaderHighContrast = Color(red: 6 / 255, green: 73 / 255, blue: 109 / 255)
    private let dayShellMid = Color(red: 33 / 255, green: 80 / 255, blue: 107 / 255)
    private let dayShellBase = Color(red: 35 / 255, green: 46 / 255, blue: 58 / 255)
    private let dayPanelAccent = Color(red: 0, green: 180 / 255, blue: 237 / 255)
    private let foldedDaysSurface = Color(red: 22 / 255, green: 26 / 255, blue: 32 / 255)
    private let foldedDaysOutline = Color(red: 37 / 255, green: 44 / 255, blue: 53 / 255)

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
    private var routineStore: RoutineStore { RoutineStore(context: context, calendar: calendar) }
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
                              open: { sheet = .edit($0) }, restore: { _ = reopen($0) },
                              routineHistory: { source in
                                  switch source {
                                  case .recorded(let window):
                                      try routineStore.recordedOccurrences(from: window?.lowerBound, through: window?.upperBound)
                                  case .projected(let window):
                                      try routineStore.occurrences(from: window.lowerBound, through: window.upperBound)
                                  }
                              }, routineRefresh: historyRoutineRefresh,
                              openRoutineOccurrence: { sheet = .routineOccurrence($0) })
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
            if showingHistory { historyRoutineRefresh += 1 }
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
            case .routineLibrary:
                RoutineFocusView(store: routineStore, date: openDay, calendar: calendar, filter: nil,
                                 startInLibrary: true, addRoutine: addRoutine, referenceToday: today)
            case .routineFocus(let day):
                RoutineFocusView(store: routineStore, date: day, calendar: calendar, filter: activeTag?.key,
                                 addRoutine: addRoutine, referenceToday: today)
            case .routineOccurrence(let occurrence):
                let day = occurrence.scheduledDay.date(in: calendar) ?? openDay
                RoutineFocusView(store: routineStore, date: day, calendar: calendar, filter: nil,
                                 initialOccurrence: occurrence, addRoutine: addRoutine, referenceToday: today)
            case .moveTasks(let preview):
                MoveTasksSheet(preview: preview) { applyMove(preview, selected: $0) }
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
                .tint(.white)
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
                        NavigationLink("Planning preferences") { PlanningPreferencesScreen() }
                        Button("History") {
                            earlierTimeProposal = nil
                            showingHistory = true
                            sheet = nil
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Theme.background)
                    .navigationTitle("Settings")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { sheet = nil } } }
                }
                .tint(.white)
            }
        }
        .fullScreenCover(item: $capture) { launch in
            CaptureScreen(
                launch: launch,
                entries: entries,
                finish: { day, _, tag in
                    if let tag {
                        tab = .plan
                        showingHistory = false
                        selectTag(tag)
                    } else if let day {
                        tab = .plan
                        showingHistory = false
                        select(day)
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
            } else if arguments.contains("--preview-routines") || arguments.contains("--preview-routine-history") {
                do {
                    try seedRoutinePreview()
                    showingHistory = arguments.contains("--preview-routine-history")
                } catch {
                    saveError = true
                }
            } else if (arguments.contains("--preview-tag-receipt") || arguments.contains("--preview-routine-review")), capture == nil {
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
                plannerScrollEdge {
                    ScrollView {
                        VStack(spacing: tab == .plan ? 0 : nil) {
                            Color.clear.frame(height: 0).id("top")
                            if tab == .plan { weekStack } else { ideaList }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: scrollReset) { _, _ in proxy.scrollTo("top", anchor: .top) }
                .onChange(of: earlierTimeProposal?.entryKey) { _, key in
                    if let key { proxy.scrollTo(EarlierFocus.proposal(key)) }
                }
            }
        }
    }

    @ViewBuilder
    private func plannerScrollEdge<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *), !reduceTransparency, contrast == .standard {
            content().scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            content()
        }
        #else
        content()
        #endif
    }

    private func entryEditor(_ entry: Entry) -> some View {
        let lifecycle = EntryLifecycle(entry)
        let activeIdea = lifecycle.isActive && entry.kind == .idea
        return EntryEditor(entry: entry, plans: plans, calendar: calendar,
                           planIdea: activeIdea ? { makeTask(from: entry) } : nil,
                           links: linkedEntries(for: entry, in: entries), openLinked: openEntry,
                           lifecycleAction: lifecycle.isActive ? { markDone(entry) } : { reopen(entry) },
                           archiveIdea: activeIdea ? { archive(entry) } : nil,
                           deleteTask: entry.kind == .plan ? { remove(entry, reportError: false) } : nil)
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
                .foregroundStyle(.white)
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
                filterButton("All tags", key: nil)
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
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tags")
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
        earlierTimeProposal = nil
        filter = key
        scrollReset += 1
    }

    private var header: some View {
        WeekplanGlassGroup(spacing: 8) {
            ZStack {
                Text("Weekplan")
                    .font(.system(.body, weight: .bold))
                    .tracking(-0.3)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityAddTraits(.isHeader)
                    .allowsHitTesting(false)

                HStack(spacing: 0) {
                    if tab == .plan {
                        toolbarGroup {
                            icon("chevron.left", label: "Previous week") { moveWeek(-1) }
                            icon("chevron.right", label: "Next week") { moveWeek(1) }
                        }
                    }
                    Spacer()
                    toolbarGroup {
                        icon("magnifyingglass", label: "Search tasks") { sheet = .search }
                        icon("gearshape", label: "Settings") { sheet = .settings }
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
    }

    private func toolbarGroup<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 0, content: content)
            .weekplanGlass(in: Capsule(), interactive: false)
    }

    private var dateStrip: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    weekRange.fixedSize()
                    Spacer(minLength: 2)
                    weekActions.fixedSize(horizontal: true, vertical: false)
                }
                HStack(spacing: 8) {
                    weekRange.fixedSize()
                    Spacer(minLength: 2)
                    historyButton
                    planTools(compact: true)
                }
                VStack(alignment: .leading, spacing: 0) {
                    weekRange
                    HStack(spacing: 8) {
                        historyButton
                        planTools(compact: true)
                    }
                }
            }
            .font(Theme.rowMetadata)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            ViewThatFits(in: .horizontal) {
                dateCells
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        dateCells.fixedSize(horizontal: true, vertical: false)
                    }
                    .scrollIndicators(.hidden)
                    .onChange(of: openDay, initial: true) {
                        let date = calendar.startOfDay(for: openDay)
                        proxy.scrollTo(date, anchor: .center)
                    }
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 3)
            .frame(maxWidth: .infinity)
            .background(dateRailSurface, in: RoundedRectangle(cornerRadius: 17))
            .padding(.horizontal, planStackInset)
        }
    }

    private var weekRange: some View {
        Text(weekLabel)
            .fontWeight(.semibold)
            .foregroundStyle(.white.opacity(0.84))
    }

    private var weekActions: some View {
        let inboxTitle = activeTag == nil ? "Inbox" : "Unscheduled"
        return HStack(spacing: 10) {
            if !calendar.isDate(openDay, inSameDayAs: today) {
                Button { select(today) } label: {
                    Text("Today")
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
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
            planTools(compact: false)
        }
    }

    private func planTools(compact: Bool) -> some View {
        let inboxTitle = activeTag == nil ? "Inbox" : "Unscheduled"
        let currentDay = calendar.isDate(openDay, inSameDayAs: today)
        let canPreviewMove = currentDay && !tasks(on: openDay).isEmpty
        return Menu {
            if compact {
                if !currentDay {
                    Button("Today", systemImage: "calendar") { select(today) }
                }
                Button(inbox.isEmpty ? inboxTitle : "\(inboxTitle) · \(inbox.count)", systemImage: "tray") {
                    sheet = .inbox
                }
            }
            Button(currentDay ? "Today’s routines" : "Routines for this day", systemImage: "repeat") {
                sheet = .routineFocus(openDay)
            }
            Button("Manage routines", systemImage: "slider.horizontal.3") { sheet = .routineLibrary }
            Button("Add a routine", systemImage: "plus") { addRoutine() }
            if canPreviewMove {
                Button("Move tasks to tomorrow…", systemImage: "calendar.badge.clock") {
                    prepareMove()
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Plan options")
    }

    private var historyButton: some View {
        Button {
            earlierTimeProposal = nil
            showingHistory = true
        } label: {
            Text("History")
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.muted)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private var dateCells: some View {
        HStack(spacing: 2) {
            ForEach(week.days, id: \.self) { day in
                let isSelected = calendar.isDate(day, inSameDayAs: openDay)
                let isToday = calendar.isDate(day, inSameDayAs: today)
                let spokenDate = day.formatted(date: .complete, time: .omitted)
                Button { select(day) } label: {
                    dateLabel(day, selected: isSelected, isToday: isToday)
                }
                .accessibilityLabel(isToday ? "Today, \(spokenDate)" : spokenDate)
                .accessibilityIdentifier("plan.date.\(calendar.component(.weekday, from: day))")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .id(day)
            }
        }
    }

    private func dateLabel(_ day: Date, selected: Bool, isToday: Bool) -> some View {
        VStack(spacing: 3) {
            Text(day, format: .dateTime.day())
                .font(.system(size: dateNumberSize, weight: selected ? .semibold : .regular))
                .monospacedDigit()
                .foregroundStyle(.white)
            Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.45)
                .foregroundStyle(selected ? .white : Theme.muted)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 3)
        .padding(.bottom, 6)
        .frame(minWidth: 44, maxWidth: .infinity, minHeight: 48)
        .background {
            if selected {
                let shape = RoundedRectangle(cornerRadius: 14)
                shape.fill(selectedDateSurface)
                    .overlay {
                        shape.strokeBorder(.white.opacity(contrast == .increased ? 0.55 : 0.10))
                    }
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottom) {
            ZStack {
                if selected {
                    Capsule().fill(dayPanelAccent).frame(width: 14, height: 2)
                }
                if isToday {
                    Circle().fill(.white).frame(width: 3, height: 3)
                        .offset(x: selected ? 12 : 0)
                }
            }
            .frame(height: 4)
            .padding(.bottom, 3)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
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
            openDayPanel(tasks)
                .padding(.horizontal, planStackInset)
                .padding(.top, 7)

            VStack(alignment: .leading, spacing: 0) {
                RoutineDaySection(store: routineStore, date: openDay, calendar: calendar, filter: activeTag?.key,
                                  referenceToday: today) {
                    sheet = .routineFocus(openDay)
                }
                completedToday(for: .plan, expanded: $showingCompletedTasks)
            }
            .padding(.horizontal, 20)

            closedDays
                .padding(.horizontal, planStackInset)
                .padding(.top, 7)
        }
    }

    private func openDayPanel(_ tasks: [Entry]) -> some View {
        let shell = RoundedRectangle(cornerRadius: 22)
        let sheet = RoundedRectangle(cornerRadius: 15)
        return VStack(alignment: .leading, spacing: 0) {
            openDayHeader(count: tasks.count)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(tasks, id: \.key) { entry in
                    if entry.key != tasks.first?.key { Line().padding(.leading, dayPanelInset) }
                    taskRow(entry)
                }
                if tasks.isEmpty, let activeTag {
                    Text("No \(activeTag.name) tasks on this day.")
                        .font(Theme.rowMetadata)
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, dayPanelInset)
                        .padding(.vertical, 6)
                }
                addLine("Add a task", iconInset: dayPanelInset) { capture = launch(voice: false) }
            }
            .padding(.top, 2)
            .padding(.bottom, 1)
            .padding(.trailing, dayPanelInset)
            .background(dayTaskSurface)
            .clipShape(sheet)
            .overlay {
                sheet.strokeBorder(.white.opacity(contrast == .increased ? 0.30 : 0.08))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, daySheetInset)
            .padding(.bottom, daySheetInset)
        }
        .background {
            GeometryReader { geometry in
                let fraction = min(1, dayShellBlendDepth / max(geometry.size.height, 1))
                let start = contrast == .increased ? dayHeaderHighContrast : dayHeaderStart
                let bright = contrast == .increased ? dayHeaderHighContrast : dayHeaderEnd
                shell.fill(LinearGradient(stops: [
                    .init(color: start, location: 0),
                    .init(color: bright, location: fraction * 0.37),
                    .init(color: dayShellMid, location: fraction * 0.56),
                    .init(color: dayShellBase, location: fraction)
                ], startPoint: .top, endPoint: .bottom))
            }
            .accessibilityHidden(true)
        }
        .overlay {
            shell.strokeBorder(.white.opacity(contrast == .increased ? 0.55 : 0.13))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func openDayHeader(count: Int) -> some View {
        let date = openDay.formatted(.dateTime.month(.abbreviated).day())
        let showingToday = calendar.isDate(openDay, inSameDayAs: today)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))

        return VStack(alignment: .leading, spacing: 4) {
            pageTitle(openDay.formatted(.dateTime.weekday(.wide)))
            layout {
                Text(showingToday ? "Today · \(date)" : date)
                    .fixedSize(horizontal: false, vertical: true)
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Text(count == 1 ? "1 active task" : "\(count) active tasks")
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(Theme.rowMetadata)
            .foregroundStyle(.white.opacity(contrast == .increased ? 1 : 0.92))
        }
        .padding(.horizontal, dayPanelInset + daySheetInset + 1)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
    }

    private var closedDays: some View {
        let days = week.days.filter { !calendar.isDate($0, inSameDayAs: openDay) }
        let surface = RoundedRectangle(cornerRadius: 16)
        return VStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                if day != days.first { Line().padding(.horizontal, 9) }
                let count = self.tasks(on: day).count
                Button { select(day) } label: {
                    HStack(spacing: 12) {
                        Text(day.formatted(.dateTime.weekday(.wide)))
                            .font(Theme.rowTitle)
                            .foregroundStyle(.white.opacity(0.88))
                        Spacer(minLength: 0)
                        if count > 0 {
                            Text(count, format: .number)
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .foregroundStyle(Theme.muted)
                                .fixedSize()
                        }
                    }
                    .padding(.horizontal, 9)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
                .accessibilityValue(count == 1 ? "1 task" : "\(count) tasks")
                .accessibilityIdentifier("plan.foldedDay.\(calendar.component(.weekday, from: day))")
            }
        }
        .background(foldedDaysSurface, in: surface)
        .overlay {
            surface.strokeBorder(contrast == .increased ? .white.opacity(0.35) : foldedDaysOutline)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func taskRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return VStack(alignment: .leading, spacing: 0) {
            SwipeRow(leading: "Done", toggle: { _ = markDone(entry) }, delete: { _ = remove(entry) },
                     rowBackground: dayTaskSurface) {
                HStack(alignment: .top, spacing: 0) {
                    completionButton(entry)
                    layout {
                        Button {
                            earlierTimeProposal = nil
                            sheet = .edit(entry)
                        } label: {
                            taskDetails(entry)
                        }
                        .accessibilityHint("Edit task")
                        .accessibilityAction(named: Text("Delete")) { _ = remove(entry) }

                        if let minutes = entry.minutes {
                            taskTime(entry, minutes: minutes)
                        }
                    }
                }
            }
            if let proposal = earlierTimeProposal, proposal.entryKey == entry.key {
                earlierTimePanel(proposal)
                    .id(EarlierFocus.proposal(entry.key))
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func taskTime(_ entry: Entry, minutes: Int) -> some View {
        let time = clockLabel(minutes, on: entry.plannedDay ?? openDay, calendar: calendar)
        let expanded = earlierTimeProposal?.entryKey == entry.key
        if RoutineAvailability.canSuggestEarlierStart(for: entry) {
            Button { toggleEarlierTime(for: entry) } label: {
                HStack(spacing: 5) {
                    Text(time)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 10)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(expanded ? .white : .white.opacity(0.88))
                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Suggest earlier time for \(entry.title)")
            .accessibilityValue(time)
            .accessibilityHint(expanded ? "Close the earlier time options" : "Check for an earlier time in Weekplan")
            .accessibilityIdentifier("plan.task.time.\(entry.key.uuidString)")
            .accessibilityFocused($earlierFocus, equals: .time(entry.key))
            .font(.footnote.weight(.semibold).monospacedDigit())
            .fixedSize()
        } else {
            Text(time)
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white.opacity(0.84))
                .padding(.trailing, 15)
                .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 30 : 44)
                .fixedSize()
        }
    }

    private func earlierTimePanel(_ proposal: EarlierTimeProposal) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(proposal.heading)
                .font(Theme.rowTitle)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("plan.earlier.proposal")
                .accessibilityFocused($earlierFocus, equals: .proposal(proposal.entryKey))
            Text(proposal.detail)
                .font(Theme.rowMetadata)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { earlierTimeActions(proposal) }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 0) { earlierTimeActions(proposal) }
            }
        }
        .padding(.leading, 10)
        .padding(.top, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) {
            Rectangle().fill(.white.opacity(0.20)).frame(width: 1).accessibilityHidden(true)
        }
        .padding(.leading, leadingColumnWidth)
        .padding(.bottom, 5)
        .accessibilityElement(children: .contain)
        .task(id: proposal.entryKey) { earlierFocus = .proposal(proposal.entryKey) }
    }

    @ViewBuilder
    private func earlierTimeActions(_ proposal: EarlierTimeProposal) -> some View {
        if case .offered(let option) = proposal.result {
            Button { moveEarlier(proposal, to: option.minutes) } label: {
                Text("Move to \(clockLabel(option.minutes, on: proposal.day, calendar: calendar))")
                    .font(Theme.rowMetadata.weight(.semibold))
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(.white, in: Capsule())
                    .contentShape(Capsule())
            }
            .accessibilityIdentifier("plan.earlier.accept")
        }
        Button { closeEarlierTime(for: proposal.entryKey) } label: {
            Text("Keep current time")
                .font(Theme.rowMetadata.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("plan.earlier.keep")
    }

    private func completionButton(_ entry: Entry) -> some View {
        Button { _ = markDone(entry) } label: {
            Circle()
                .strokeBorder(Theme.muted, lineWidth: 1.75)
                .frame(width: 20, height: 20)
                .padding(.leading, dayPanelInset)
                .frame(width: leadingColumnWidth, height: 44, alignment: .leading)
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
                        .foregroundStyle(Theme.muted)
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
            .tint(.white)
        }
    }

    private func completedRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return HStack(alignment: .top, spacing: 0) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 21))
                .foregroundStyle(.white.opacity(0.84))
                .frame(width: leadingColumnWidth, height: 44, alignment: .leading)
                .accessibilityHidden(true)
            layout {
                Button { openEntry(entry) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.title).font(Theme.rowTitle).foregroundStyle(.white)
                        if let date = entry.completedAt {
                            Text(date, format: .dateTime.hour().minute())
                                .font(Theme.rowMetadata)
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
                        .foregroundStyle(.white)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Reopen \(entry.title)")
            }
        }
    }

    private func taskDetails(_ entry: Entry) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.title)
                .font(.system(size: taskTitleSize, weight: .medium))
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
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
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
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Idea category")
    }

    private func categoryButton(_ value: Category?) -> some View {
        Button {
            category = value
            scrollReset += 1
        } label: {
            Text(value?.rawValue ?? "All categories")
                .font(.footnote.weight(value == category ? .semibold : .medium))
                .foregroundStyle(value == category ? .white : Theme.muted)
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) {
                    if value == category { Capsule().fill(.white).frame(height: 2) }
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
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 20)
            .padding(.top, 17)
            .padding(.bottom, 10)

            categoryStrip
                .padding(.bottom, 5)

            VStack(spacing: 0) {
                if ideas.isEmpty, activeTag != nil || category != nil {
                    Text("No ideas match these filters.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(ideas, id: \.key) { entry in
                    ideaRow(entry)
                    Line()
                }
                addLine("Add an idea", iconWidth: 24) { capture = launch(voice: false, kind: .idea) }
                completedToday(for: .idea, expanded: $showingCompletedIdeas)
            }
            .padding(.horizontal, 20)
        }
    }

    private func ideaRow(_ entry: Entry) -> some View {
        let hasLinkedTask = !linkedEntries(for: entry, in: entries).isEmpty
        return SwipeRow(leading: "Done", toggle: { _ = markDone(entry) }, delete: { _ = archive(entry) },
                        trailing: "Archive", trailingColor: Theme.surface) {
            HStack(alignment: .top, spacing: 0) {
                ideaDetails(entry, hasLinkedTask: hasLinkedTask)
                Menu {
                    Button("Make a task", systemImage: "plus.circle") { makeTask(from: entry) }
                    Button("Mark done", systemImage: "checkmark.circle") { _ = markDone(entry) }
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
        let direct = index.direct(entry)
        let tags = direct.first.map { direct.count > 1 ? "\($0.name) +\(direct.count - 1)" : $0.name }
        let categoryName = category == nil ? entry.category.rawValue : nil
        let planned = hasLinkedTask ? "Planned" : nil
        let metadata = [categoryName, tags, planned].compactMap { $0 }.joined(separator: " · ")
        let spokenMetadata = ([categoryName, planned].compactMap { $0 } + direct.map(\.name)).joined(separator: ", ")
        return Button { sheet = .edit(entry) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(Theme.rowTitle)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(Theme.rowMetadata)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !metadata.isEmpty {
                    Text(metadata)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(spokenMetadata)
                }
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityHint("Edit idea")
        .accessibilityAction(named: Text("Make a task")) { makeTask(from: entry) }
        .accessibilityAction(named: Text("Mark done")) { _ = markDone(entry) }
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
        dockControls
            .weekplanGlass(in: Capsule(), interactive: false)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Weekplan navigation")
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 5)
            .frame(maxWidth: .infinity)
    }

    private var dockControls: some View {
        HStack(spacing: dynamicTypeSize.isAccessibilitySize ? 6 : 12) {
            tabButton(.plan, title: "Plan", icon: "calendar")
            Button {
                earlierTimeProposal = nil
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
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    private func tabButton(_ target: Tab, title: String, icon: String) -> some View {
        let isSelected = tab == target && !showingHistory
        return Button {
            let returningFromHistory = showingHistory
            let switchingTab = tab != target
            if switchingTab { earlierTimeProposal = nil }
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.22)) { tab = target }
            showingHistory = false
            if !returningFromHistory || switchingTab { scrollReset += 1 }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.medium))
                    .symbolVariant(isSelected ? .fill : .none)
                Text(title).font(.caption2.weight(isSelected ? .semibold : .medium))
            }
            .foregroundStyle(isSelected ? .white : Theme.muted)
            .padding(.horizontal, dynamicTypeSize.isAccessibilitySize ? 8 : 12)
            .frame(minWidth: dynamicTypeSize.isAccessibilitySize ? 56 : 78, minHeight: 49)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.white.opacity(contrast == .increased ? 0.24 : 0.14))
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
                .foregroundStyle(Theme.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private func addLine(_ title: String, iconWidth: CGFloat? = nil, iconInset: CGFloat = 0,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 0) {
                Image(systemName: "plus")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.84))
                    .padding(.leading, iconInset)
                    .frame(width: iconWidth ?? leadingColumnWidth, alignment: .leading)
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

    private var earlierTimeNow: Date {
        if demo, let baseline = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: today) {
            return baseline
        }
        return .now
    }

    private func routinesAround(_ day: Date) throws -> [RoutineOccurrence] {
        let civilDay = RoutineDay(day, calendar: calendar)
        let previousDay = civilDay.adding(days: -1) ?? civilDay
        return try routineStore.occurrences(from: previousDay, through: civilDay)
    }

    private func toggleEarlierTime(for entry: Entry) {
        if earlierTimeProposal?.entryKey == entry.key {
            closeEarlierTime(for: entry.key)
            return
        }
        guard RoutineAvailability.canSuggestEarlierStart(for: entry), let day = entry.plannedDay,
              let scheduledMinute = entry.minutes else { return }
        let result: EarlierTimeProposal.Result
        do {
            let routines = try routinesAround(day)
            let option = RoutineAvailability.earlierStart(for: entry, among: plans, routines: routines,
                                                         calendar: calendar, now: earlierTimeNow)
            result = option.map { .offered($0) } ?? .noEarlierTime
        } catch {
            result = .scheduleUnavailable
        }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
            earlierTimeProposal = EarlierTimeProposal(entryKey: entry.key, day: day, original: scheduledMinute, result: result)
        }
    }

    private func closeEarlierTime(for key: UUID) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) { earlierTimeProposal = nil }
        earlierFocus = .time(key)
    }

    private func moveEarlier(_ proposal: EarlierTimeProposal, to minutes: Int) {
        guard let current = earlierTimeProposal, current.entryKey == proposal.entryKey,
              current.day == proposal.day, current.original == proposal.original,
              case .offered(let option) = current.result, option.minutes == minutes else { return }
        guard let entry = plans.first(where: { $0.key == proposal.entryKey }),
              entry.plannedDay == proposal.day, entry.minutes == proposal.original,
              RoutineAvailability.canSuggestEarlierStart(for: entry) else {
            earlierTimeProposal?.result = .taskChanged
            return
        }
        do {
            let routines = try routinesAround(proposal.day)
            guard RoutineAvailability.isEarlierStartAvailable(minutes, for: entry, among: plans, routines: routines,
                                                              calendar: calendar, now: earlierTimeNow) else {
                earlierTimeProposal?.result = .conflict
                return
            }
        } catch {
            earlierTimeProposal?.result = .scheduleUnavailable
            return
        }

        entry.minutes = minutes
        guard commit(reportError: false) else {
            earlierTimeProposal?.result = .saveFailed
            return
        }
        feedback = .retimed(key: entry.key, day: proposal.day, prior: proposal.original, updated: minutes,
                            message: "Moved to \(clockLabel(minutes, on: proposal.day, calendar: calendar))")
        closeEarlierTime(for: entry.key)
    }

    private func canMove(_ entry: Entry) -> Bool {
        // Only one-off tasks participate. An individual repeat can be moved in its editor.
        entry.repeatRule == nil && entry.seriesKey == nil && entry.nextOccurrenceKey == nil
    }

    private func prepareMove() {
        let origin = calendar.startOfDay(for: openDay)
        guard calendar.isDate(origin, inSameDayAs: today),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: origin) else { return }
        let visible = tasks(on: origin)
        let rows = visible.filter(canMove).map { entry in
            MoveTaskPreview.Row(id: entry.key, title: entry.title,
                                time: entry.minutes.map { clockLabel($0, calendar: calendar) })
        }
        sheet = .moveTasks(MoveTaskPreview(origin: origin, destination: tomorrow,
                                           tagKey: activeTag?.key, tagName: activeTag?.name,
                                           rows: rows, repeatsCount: visible.count - rows.count))
    }

    private func applyMove(_ preview: MoveTaskPreview, selected: Set<UUID>) -> Bool {
        let permitted = selected.intersection(preview.rows.map(\.id))
        let matching = plans.filter { entry in
            permitted.contains(entry.key) && canMove(entry) &&
                index.matches(entry.tagKeys, filter: preview.tagKey) &&
                entry.plannedDay.map { calendar.isDate($0, inSameDayAs: preview.origin) } == true
        }
        guard !matching.isEmpty, matching.count == permitted.count else { return false }
        var previous: [UUID: Date] = [:]
        for entry in matching {
            previous[entry.key] = entry.plannedDay
            entry.plannedDay = preview.destination
        }
        guard commit(reportError: false) else { return false }
        feedback = .rescheduled(from: previous, into: preview.destination)
        sheet = nil
        select(preview.destination)
        return true
    }

    private func select(_ day: Date) {
        earlierTimeProposal = nil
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
            if earlierTimeProposal?.entryKey == entry.key { earlierTimeProposal = nil }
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
            var returnDay: Date?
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
            case .rescheduled(let previous, let destination):
                for entry in plans where entry.plannedDay == destination {
                    guard let prior = previous[entry.key] else { continue }
                    entry.plannedDay = prior
                    if calendar.isDate(openDay, inSameDayAs: destination) { returnDay = prior }
                }
            case .retimed(let key, let day, let prior, let updated, _):
                guard let entry = plans.first(where: { $0.key == key }),
                      entry.plannedDay == day, entry.minutes == updated,
                      RoutineAvailability.canSuggestEarlierStart(for: entry) else {
                    self.feedback = nil
                    return
                }
                entry.minutes = prior
                if earlierTimeProposal?.entryKey == key { earlierTimeProposal = nil }
            }
            if commit() {
                self.feedback = nil
                if let returnDay { select(returnDay) }
            }
        }
    }

    @discardableResult
    private func remove(_ entry: Entry, reportError: Bool = true) -> Bool {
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
        guard commit(reportError: reportError) else { return false }
        if earlierTimeProposal?.entryKey == copy.key { earlierTimeProposal = nil }
        feedback = .deleted(copy)
        return true
    }

    private func commit(reportError: Bool = true) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            if reportError { saveError = true }
            return false
        }
    }

    private func addRoutine() {
        let next = launch(voice: false, startRoutine: true)
        if sheet != nil {
            pendingCapture = next
            sheet = nil
        } else {
            capture = next
        }
    }

    private func launch(voice: Bool, kind: EntryKind = .plan, source: Entry? = nil,
                        resuming: ReviewSession? = nil, startRoutine: Bool = false) -> CaptureLaunch {
        let defaultTags = source.map { index.direct($0).map(\.name) } ?? [activeTag?.name].compactMap { $0 }
        let names = tags.flatMap { [$0.name] + $0.aliases }
        let selectedCategory = kind == .idea ? category ?? .projects : .projects
        return CaptureLaunch(
            parser: CaptureParser(calendar: calendar, today: today, week: week, defaultDay: nil,
                                  defaultKind: kind, category: source?.category ?? selectedCategory,
                                  defaultTags: defaultTags, knownTags: names),
            mode: voice ? (demo ? .demo : .voice) : .type,
            sourceTitle: source?.title,
            sourceIdea: source?.key,
            resuming: resuming,
            startRoutine: startRoutine
        )
    }

    #if DEBUG
    private func seedRoutinePreview() throws {
        let day = RoutineDay(today, calendar: calendar)
        guard try routineStore.summaries(asOf: day).isEmpty else { return }
        let start = day.adding(days: -1) ?? day
        let sections: [(RoutineDaypart, [String])] = [
            (.morning, ["Make the bed", "Brush my teeth", "Morning skincare", "Take the dog out", "Feed the cat", "Make coffee", "Stretch", "Open the blinds"]),
            (.afternoon, ["Take a walk", "Read", "Fill my water bottle", "Prep lunch", "Tidy desk", "Water the plants", "Review errands"]),
            (.evening, ["Evening skincare", "Tidy the kitchen", "Brush my teeth", "Set out clothes", "Feed the dog", "Pack lunch", "Journal", "Read", "Review tomorrow"])
        ]
        for (part, titles) in sections {
            for title in titles {
                let steps = title.contains("skincare") ? [RoutineStep(title: "Cleanse"), RoutineStep(title: "Moisturize")] : []
                let spec = RoutineSpec(title: title, slots: [RoutineSlot(daypart: part)], steps: steps, startDay: start)
                _ = try routineStore.stageCreation(spec, key: UUID(), now: today)
            }
        }
        let titles = ["Pick up groceries": "Review the Huddle homepage", "Take kids to the park": "Email the designer",
                      "Call the dentist": "Send the Bruut brief"]
        for entry in try context.fetch(FetchDescriptor<Entry>()) {
            if let title = titles[entry.title] { entry.title = title }
        }
        try context.save()
        for (part, count) in [(RoutineDaypart.morning, 4), (.afternoon, 2), (.evening, 2)] {
            let rows = try routineStore.occurrences(on: day).filter { $0.slot.daypart == part }
            for row in rows.prefix(count) { _ = try routineStore.markAllDone(row, now: today) }
        }
    }
    #endif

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

    private struct EarlierTimeProposal {
        enum Result {
            case offered(RoutineAvailability.EarlierStart)
            case noEarlierTime, conflict, taskChanged, scheduleUnavailable, saveFailed
        }

        let entryKey: UUID
        let day: Date
        let original: Int
        var result: Result

        var heading: String {
            switch result {
            case .offered: return "Earlier time"
            case .noEarlierTime: return "No earlier time found"
            case .conflict: return "That time is no longer available"
            case .taskChanged: return "This task’s schedule changed"
            case .scheduleUnavailable: return "Couldn’t check this day’s schedule"
            case .saveFailed: return "Couldn’t move this task"
            }
        }

        var detail: String {
            switch result {
            case .offered(let option): return option.scope
            case .noEarlierTime: return "Weekplan found no earlier start on this day."
            case .conflict: return "Your task still has its original time."
            case .taskChanged: return "Tap the task’s time again to check its updated schedule."
            case .scheduleUnavailable: return "Your task still has its original time."
            case .saveFailed: return "Your task still has its original time."
            }
        }
    }

    private struct MoveTaskPreview: Identifiable {
        struct Row: Identifiable {
            let id: UUID
            let title: String
            let time: String?
        }

        let id = UUID()
        let origin: Date
        let destination: Date
        let tagKey: UUID?
        let tagName: String?
        let rows: [Row]
        let repeatsCount: Int
    }

    private struct MoveTasksSheet: View {
        let preview: MoveTaskPreview
        let apply: (Set<UUID>) -> Bool
        @Environment(\.dismiss) private var dismiss
        @State private var selection: Set<UUID>
        @State private var moveFailed = false

        init(preview: MoveTaskPreview, apply: @escaping (Set<UUID>) -> Bool) {
            self.preview = preview
            self.apply = apply
            _selection = State(initialValue: Set(preview.rows.map(\.id)))
        }

        var body: some View {
            NavigationStack {
                List {
                    Section {
                        LabeledContent("From") {
                            Text(preview.origin, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        }
                        LabeledContent("To") {
                            Text(preview.destination, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                        }
                        LabeledContent("Scope", value: preview.tagName ?? "All tags")
                    }
                    if !preview.rows.isEmpty {
                        Section("Tasks to move") {
                            ForEach(preview.rows) { row in
                                Toggle(isOn: Binding(
                                    get: { selection.contains(row.id) },
                                    set: { included in
                                        if included { selection.insert(row.id) }
                                        else { selection.remove(row.id) }
                                    }
                                )) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(row.title).font(Theme.rowTitle)
                                        if let time = row.time {
                                            Text(time).font(Theme.rowMetadata).foregroundStyle(Theme.muted)
                                        }
                                    }
                                    .frame(minHeight: 44, alignment: .leading)
                                }
                            }
                        }
                    }
                    if preview.repeatsCount > 0 {
                        Section {
                            Text(preview.repeatsCount == 1
                                 ? "1 repeating task stays on its original day."
                                 : "\(preview.repeatsCount) repeating tasks stay on their original day.")
                                .font(Theme.rowMetadata)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Theme.background)
                .navigationTitle("Move tasks")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Move \(selection.count)") {
                            if !apply(selection) { moveFailed = true }
                        }
                        .disabled(selection.isEmpty)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !preview.rows.isEmpty {
                        Text("Times and deadlines stay the same.")
                            .font(Theme.rowMetadata)
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Theme.background)
                    }
                }
                .alert("Couldn’t move these tasks", isPresented: $moveFailed) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Close this preview and choose the tasks again.")
                }
            }
            .tint(.white)
        }
    }
}

struct SwipeRow<Content: View>: View {
    let leading: String?
    let toggle: (() -> Void)?
    let delete: () -> Void
    var trailing: String = "Delete"
    var trailingColor = Color(red: 0.69, green: 0.12, blue: 0.12)
    var trailingForeground: Color = .white
    var rowBackground = Theme.background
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
                    .background(offset > 0 ? .white : trailingColor)
                    .accessibilityHidden(true)
            }
            content
                .background(rowBackground)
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
