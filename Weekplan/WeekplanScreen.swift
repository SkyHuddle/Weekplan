import Combine
import SwiftData
import SwiftUI

struct WeekplanScreen: View {
    private enum Tab: String {
        case plan = "Plan", ideas = "Ideas", inbox = "Inbox"
    }

    private enum EarlierFocus: Hashable {
        case time(UUID), proposal(UUID)
    }

    private enum Sheet: Identifiable {
        case edit(Entry), newTask(Entry), search, settings, tags, reviewQueue
        case routineLibrary, routineFocus(Date), routineOccurrence(RoutineOccurrence, resuming: Bool = false)
        case moveTasks(MoveTaskPreview)
        case chooseAfternoon(Entry, TaskPlanPosition, ClosedRange<Date>)

        var id: String {
            switch self {
            case .edit(let entry): return entry.key.uuidString
            case .newTask(let entry): return "add-\(entry.key)"
            case .search: return "search"
            case .settings: return "settings"
            case .tags: return "tags"
            case .reviewQueue: return "review-queue"
            case .routineLibrary: return "routine-library"
            case .routineFocus(let date): return "routine-focus-\(date.timeIntervalSinceReferenceDate)"
            case .routineOccurrence(let occurrence, let resuming): return "routine-\(occurrence.id)-\(resuming)"
            case .moveTasks(let preview): return preview.id.uuidString
            case .chooseAfternoon(let entry, _, _): return "afternoon-\(entry.key)"
            }
        }
    }

    let demo: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var weekNavigationDirection
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .title2) private var plannerWordmarkSize: CGFloat = 26
    @ScaledMetric(relativeTo: .largeTitle) private var pageTitleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var dateNumberSize: CGFloat = 18
    @ScaledMetric(relativeTo: .body) private var taskTitleSize: CGFloat = 17
    @Query(sort: \Entry.created) private var entries: [Entry]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \ReviewSession.changedAt, order: .reverse) private var sessions: [ReviewSession]
    @AppStorage("weekStartsOn") private var firstWeekday = 2
    @State private var tab: Tab = .plan
    @Namespace private var dockSelection
    @Namespace private var railSelection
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
    @State private var finishingRows: [UUID: Date] = [:]
    @State private var completionDay = Date.now
    @State private var showingCompletedTasks = false
    @State private var showingCompletedIdeas = false
    @State private var seeded = false
    @State private var saveError = false
    @State private var dockHeight: CGFloat = 0
    @State private var isDayHeaderScrolledAway = false
    @State private var scrollReset = 0
    @State private var showingWeekJump = false
    @State private var weekJumpDate = Date.now
    private let leadingColumnWidth: CGFloat = 44
    private let planStackInset: CGFloat = 16
    private let dayPanelInset: CGFloat = 14
    private let planCanvas = Theme.background
    private var dayBlue: Color { contrast == .increased ? Theme.strongDayBlue : Theme.dayBlue }
    @ScaledMetric(relativeTo: .body) private var planGlowHeight: CGFloat = 300

    private let dayPanelAccent = Color(red: 0.30, green: 0.73, blue: 0.98)

    private var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.firstWeekday = demo ? 2 : firstWeekday
        return result
    }

    #if DEBUG
    private var usesBlueHourPreview: Bool {
        demo && ProcessInfo.processInfo.arguments.contains("--preview-blue-hour")
    }

    private var usesPremiumDayPreview: Bool {
        demo && ProcessInfo.processInfo.arguments.contains("--preview-premium-day")
    }
    #endif

    private var today: Date {
        if demo {
            #if DEBUG
            if usesBlueHourPreview {
                return calendar.date(from: DateComponents(year: 2026, month: 12, day: 7)) ?? .now
            }
            if usesPremiumDayPreview {
                // A past Wednesday allows the demo checklist to be edited on today's device.
                return calendar.date(from: DateComponents(year: 2018, month: 10, day: 10)) ?? .now
            }
            #endif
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
                HistoryScreen(entries: entries, tags: tags, calendar: calendar, initialTag: activeTag?.key, dockHeight: dockHeight,
                              backTitle: tab.rawValue, back: { showingHistory = false },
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
        .overlay(alignment: .bottom) {
            VStack(spacing: 6) {
                if let feedback {
                    EntryFeedbackBar(feedback: feedback, undo: undoLastAction, dismiss: { self.feedback = nil })
                        .clipShape(.rect(cornerRadius: 14))
                        .frame(maxWidth: 420)
                        .padding(.horizontal, 20)
                }
                bottomBar
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dockHeight = $0 }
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
            case .newTask(let draft):
                EntryEditor(entry: draft, plans: plans, calendar: calendar, planIdea: nil, isNewTask: true)
            case .search:
                EntryDirectory(title: activeTag.map { "Search · \($0.name)" } ?? "Search", entries: filteredPlans, searchable: true, select: openEntry,
                               openInbox: {
                                   sheet = nil
                                   selectDestination(.inbox)
                               }, openHistory: {
                                   earlierTimeProposal = nil
                                   showingHistory = true
                                   sheet = nil
                               })
            case .tags:
                TagManager(select: selectTag)
            case .routineLibrary:
                RoutineFocusView(store: routineStore, date: openDay, calendar: calendar, filter: nil,
                                 startInLibrary: true, addRoutine: addRoutine, referenceToday: today)
            case .routineFocus(let day):
                RoutineFocusView(store: routineStore, date: day, calendar: calendar, filter: activeTag?.key,
                                 addRoutine: addRoutine, referenceToday: today)
            case .routineOccurrence(let occurrence, let resuming):
                let day = occurrence.scheduledDay.date(in: calendar) ?? openDay
                RoutineFocusView(store: routineStore, date: day, calendar: calendar, filter: resuming ? activeTag?.key : nil,
                                 initialOccurrence: occurrence, isResuming: resuming,
                                 addRoutine: addRoutine, referenceToday: today)
            case .moveTasks(let preview):
                MoveTasksSheet(preview: preview) { applyMove(preview, selected: $0) }
            case .chooseAfternoon(let entry, let original, let window):
                AfternoonTaskSheet(title: entry.title, window: window) { choice in
                    guard TaskPlanPosition(entry) == original, afternoonWindow?.contains(choice) == true
                    else { return false }
                    let minutes = calendar.component(.hour, from: choice) * 60 + calendar.component(.minute, from: choice)
                    return replan(entry, day: today, minutes: minutes,
                                  message: "Moved to \(clockLabel(minutes, on: today, calendar: calendar)) today")
                }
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
                    if tag != nil || day != nil {
                        tab = .plan
                        showingHistory = false
                        if let tag { selectTag(tag) }
                        if let day { select(day) }
                    }
                }
            )
        }
        .alert("Couldn’t save the change", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        }
        .sensoryFeedback(.impact(weight: .light, intensity: 0.65), trigger: completionPulse)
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
            if usesPremiumDayPreview, arguments.contains("--preview-premium-checklist") {
                sheet = .routineFocus(today)
            } else if usesBlueHourPreview, arguments.contains("--preview-blue-light"),
               let tuesday = calendar.date(byAdding: .day, value: 1, to: today) {
                select(tuesday)
            } else if usesBlueHourPreview, arguments.contains("--preview-blue-checklist") {
                sheet = .routineFocus(today)
            } else if arguments.contains("--preview-ideas") {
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
            if tab != .plan, !tags.isEmpty { tagFilters }
            if tab != .plan, !waitingReviews.isEmpty { waitingReviewButton }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: tab == .plan ? 0 : nil) {
                        Color.clear.frame(height: 0).id("top")
                        switch tab {
                        case .plan: weekStack
                        case .ideas: ideaList
                        case .inbox: inboxList
                        }
                    }
                    .padding(.bottom, dockHeight)
                }
                .coordinateSpace(name: "planViewport")
                .scrollIndicators(.hidden)
                .onChange(of: scrollReset) { _, _ in proxy.scrollTo("top", anchor: .top) }
                .onChange(of: earlierTimeProposal?.entryKey) { _, key in
                    if let key { proxy.scrollTo(EarlierFocus.proposal(key)) }
                }
            }
        }
        .background {
            if tab == .plan { planBackdrop }
        }
    }

    private var planBackdrop: some View {
        GeometryReader { geometry in
            let height = isDayHeaderScrolledAway ? geometry.safeAreaInsets.top + 68 : min(planGlowHeight, geometry.size.height * 0.53)
            let radius = min(geometry.size.width * 0.88, height * 1.5)
            ZStack {
                LinearGradient(colors: [Color(red: 0.05, green: 0.09, blue: 0.32), Theme.background],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(stops: [
                    .init(color: dayBlue, location: 0),
                    .init(color: dayBlue.opacity(0.83), location: 0.32),
                    .init(color: .clear, location: 1)
                ], center: UnitPoint(x: 0.58, y: 0.16), startRadius: 0, endRadius: radius)
            }
            .frame(height: height)
            .mask(LinearGradient(stops: [
                .init(color: .white, location: 0),
                .init(color: .white, location: 0.46),
                .init(color: .clear, location: 1)
            ], startPoint: .top, endPoint: .bottom))
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func quickAddTask(on day: Date?) {
        let draft = Entry("", day: day.map { calendar.startOfDay(for: $0) })
        if let activeTag { draft.updateTags([activeTag.key]) }
        sheet = .newTask(draft)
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
        let extra = [activeTag].compactMap { $0 }.filter { tag in !defaults.contains { $0.key == tag.key } }
        let visible = extra + defaults
        let allButtons = HStack(spacing: 4) {
            filterButton("All", key: nil)
            tagButtons(visible)
            moreTagsButton
        }
        let buttons = ViewThatFits(in: .horizontal) {
            allButtons.fixedSize(horizontal: true, vertical: false)
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView(.horizontal) { allButtons }
                    .scrollIndicators(.hidden)
            } else {
                HStack(spacing: 4) {
                    filterButton("All", key: nil)
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal) {
                            HStack(spacing: 4) { tagButtons(visible) }
                        }
                        .scrollIndicators(.hidden)
                        .onChange(of: filter, initial: true) { _, key in
                            if let key { proxy.scrollTo(key, anchor: .center) }
                        }
                    }
                    moreTagsButton
                }
            }
        }
        return buttons
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, tab == .plan ? dayPanelInset : 20)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: filter)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tags")
    }

    private func tagButtons(_ visible: [WeekTag]) -> some View {
        ForEach(visible, id: \.key) { tag in
            filterButton(tag.name, key: tag.key).id(tag.key)
        }
    }

    private var moreTagsButton: some View {
        Button { sheet = .tags } label: {
            Group {
                if tab == .plan || tags.isEmpty {
                    Label("Tags", systemImage: "plus")
                } else {
                    Image(systemName: "ellipsis")
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(.white.opacity(tab == .plan ? 0 : 0.06), in: Capsule())
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("More tags")
        .accessibilityHint("Browse and manage tags")
        .accessibilityIdentifier("\(tab.rawValue.lowercased()).tag.more")
    }

    private func filterButton(_ name: String, key: UUID?) -> some View {
        let selected = key == activeTag?.key
        let context = tab.rawValue.lowercased()
        return Button { selectTag(key) } label: {
            Text(name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? (tab == .plan ? .white : Theme.ink) : Theme.muted)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(selected ? (tab == .plan ? Color(white: 0.24) : .white) : .white.opacity(tab == .plan ? 0 : 0.06), in: Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(key == nil ? "All tags" : name)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("\(context).tag.\(key?.uuidString ?? "all")")
    }

    private func selectTag(_ key: UUID?) {
        earlierTimeProposal = nil
        filter = key
        scrollReset += 1
    }

    private var header: some View {
        let compact = tab == .plan && isDayHeaderScrolledAway
        let sideWidth: CGFloat = compact ? 96 : 48
        return WeekplanGlassGroup(spacing: 3) {
            HStack(spacing: 3) {
                icon("magnifyingglass", label: "Search tasks") { sheet = .search }
                    .frame(width: sideWidth, alignment: .leading)
                Group {
                    if compact {
                        let remaining = tasks(on: openDay).count
                        Button { scrollReset += 1 } label: {
                            VStack(spacing: 1) {
                                Text(openDay, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                                    .font(.subheadline.weight(.semibold))
                                Text("\(remaining) left")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(Theme.muted)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .accessibilityLabel(openDay.formatted(date: .complete, time: .omitted))
                        .accessibilityValue("\(remaining) left")
                        .accessibilityHint("Returns to the calendar")
                        .accessibilityIdentifier("plan.collapsedHeader")
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("Weekplan")
                            Text(".").foregroundStyle(dayPanelAccent).accessibilityHidden(true)
                        }
                        .font(.system(size: plannerWordmarkSize, weight: .semibold))
                        .tracking(-0.7)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                HStack(spacing: 0) {
                    if compact { addDayTask(openDay) }
                    icon("gearshape", label: "Settings") { sheet = .settings }
                }
                .frame(width: sideWidth, alignment: .trailing)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .sheet(isPresented: $showingWeekJump) { weekJumpSheet }
    }

    private func addDayTask(_ date: Date) -> some View {
        icon("plus", label: "Add a task") { quickAddTask(on: date) }
            .accessibilityHint("Adds a task to the selected date")
            .accessibilityIdentifier("plan.addTask")
    }

    private var todayShortcut: some View {
        Button { select(today) } label: {
            Text("Today")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Color(white: 0.17), in: Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Return to today")
        .accessibilityIdentifier("plan.returnToday")
    }

    private func dateStrip(for day: Date, schedule: [Date: [Entry]]) -> some View {
        ViewThatFits(in: .horizontal) {
            railSurface { dateCells(for: day, schedule: schedule, selectionID: "inset").simultaneousGesture(weekPagingGesture) }
                .padding(.horizontal, planStackInset)
            railSurface { dateCells(for: day, schedule: schedule, selectionID: "compact").simultaneousGesture(weekPagingGesture) }
                .padding(.horizontal, 3)
            railSurface {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        dateCells(for: day, schedule: schedule, selectionID: "scrolling").fixedSize(horizontal: true, vertical: false)
                    }
                    .scrollIndicators(.hidden)
                    .onChange(of: day, initial: true) {
                        proxy.scrollTo(calendar.startOfDay(for: day), anchor: .center)
                    }
                }
            }
            .padding(.horizontal, 3)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Week dates")
        .accessibilityIdentifier("plan.dateRail")
        .accessibilityAction(named: Text("Previous week")) { moveWeek(-1) }
        .accessibilityAction(named: Text("Next week")) { moveWeek(1) }
    }

    private func railSurface<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 2)
            .padding(.vertical, 3)
    }

    private var weekPagingGesture: some Gesture {
        DragGesture(minimumDistance: 12).onEnded { value in
            let distance = value.translation.width
            let completion = value.predictedEndTranslation.width
            guard abs(distance) >= 24, abs(distance) > abs(value.translation.height) * 1.4,
                  abs(distance) >= 48 || abs(completion) >= 72 else { return }
            let next = distance < 0 ? 1 : -1
            moveWeek(weekNavigationDirection == .rightToLeft ? -next : next)
        }
    }

    private var weekRange: some View {
        Menu {
            Section {
                Button("Today", systemImage: "calendar") { select(today) }
                Button("Jump to date", systemImage: "calendar.badge.clock") {
                    weekJumpDate = openDay
                    showingWeekJump = true
                }
                Button("Previous week", systemImage: "chevron.backward") { moveWeek(-1) }
                Button("Next week", systemImage: "chevron.forward") { moveWeek(1) }
            }
            weekActions
            planTools
        } label: {
            HStack(spacing: 6) {
                Text(weekLabel)
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.55)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.medium))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Theme.muted)
            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("plan.weekRange")
        .accessibilityHint("Browse weeks and planner shortcuts")
    }

    private var weekJumpSheet: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        DatePicker("Date", selection: $weekJumpDate, displayedComponents: .date)
                            .datePickerStyle(.compact)
                    } else {
                        DatePicker("Date", selection: $weekJumpDate, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .accessibilityIdentifier("plan.jumpDate.picker")
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Jump to date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingWeekJump = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Go") {
                        select(calendar.startOfDay(for: weekJumpDate))
                        showingWeekJump = false
                    }
                    .accessibilityIdentifier("plan.jumpDate.go")
                }
            }
        }
        .tint(.white)
        .environment(\.calendar, calendar)
    }

    private var weekActions: some View {
        let inboxTitle = activeTag == nil ? "Inbox" : "Unscheduled"
        return Section {
            Button(inbox.isEmpty ? inboxTitle : "\(inboxTitle) · \(inbox.count)", systemImage: "tray") {
                selectDestination(.inbox)
            }
            Button("History", systemImage: "clock.arrow.circlepath") {
                earlierTimeProposal = nil
                showingHistory = true
            }
        }
    }

    private var planTools: some View {
        let currentDay = calendar.isDate(openDay, inSameDayAs: today)
        let canPreviewMove = currentDay && !tasks(on: openDay).isEmpty
        return Section {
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
        }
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

    private func dateCells(for selectedDay: Date, schedule: [Date: [Entry]], selectionID: String) -> some View {
        return HStack(spacing: 0) {
            ForEach(PlanningWeek(calendar: calendar, selected: selectedDay).days, id: \.self) { day in
                let isSelected = calendar.isDate(day, inSameDayAs: selectedDay)
                let isToday = calendar.isDate(day, inSameDayAs: today)
                let taskCount = schedule[day]?.count ?? 0
                let spokenDate = day.formatted(date: .complete, time: .omitted)
                Button { select(day) } label: {
                    dateLabel(day, selected: isSelected, isToday: isToday, hasTasks: taskCount > 0,
                              selectionID: selectionID)
                }
                .accessibilityLabel(isToday ? "Today, \(spokenDate)" : spokenDate)
                .accessibilityValue(taskCount == 1 ? "1 scheduled task" : "\(taskCount) scheduled tasks")
                .accessibilityIdentifier("plan.date.\(calendar.component(.weekday, from: day))")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .id(day)
            }
        }
    }

    private func dateLabel(_ day: Date, selected: Bool, isToday: Bool, hasTasks: Bool,
                           selectionID: String) -> some View {
        VStack(spacing: 1) {
            Text(day.formatted(.dateTime.weekday(.abbreviated)))
                .font(.caption2.weight(.semibold))
                .tracking(0.45)
                .foregroundStyle(selected ? .white : Theme.muted)
            Text(day, format: .dateTime.day())
                .font(.system(size: dateNumberSize, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 3)
        .padding(.bottom, 6)
        .frame(minWidth: 44, maxWidth: .infinity, minHeight: 48)
        .background {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            Group {
                if selected {
                    shape.fill(Theme.raised)
                        .overlay { shape.strokeBorder(.white.opacity(contrast == .increased ? 0.65 : 0.16)) }
                        .matchedGeometryEffect(id: selectionID, in: railSelection,
                                               isSource: calendar.isDate(day, inSameDayAs: openDay))
                }
            }
            .padding(.horizontal, 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .overlay(alignment: .bottom) {
            Group {
                if isToday {
                    Circle().strokeBorder(.white, lineWidth: 1.2).frame(width: 5, height: 5)
                } else if hasTasks, !selected {
                    Circle().fill(.white.opacity(0.48)).frame(width: 3, height: 3)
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
        if !calendar.isDate(start, equalTo: end, toGranularity: .year) {
            let style = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
            return "\(start.formatted(style)) – \(end.formatted(style))"
        }
        let first = start.formatted(.dateTime.month(.abbreviated).day())
        let last = calendar.isDate(start, equalTo: end, toGranularity: .month)
            ? end.formatted(.dateTime.day()) : end.formatted(.dateTime.month(.abbreviated).day())
        let year = calendar.isDate(end, equalTo: today, toGranularity: .year)
            ? "" : ", \(end.formatted(.dateTime.year()))"
        return "\(first) – \(last)\(year)"
    }

    private var weekSchedule: [Date: [Entry]] {
        let calendar = self.calendar
        let tagIndex = index
        let tag = activeTag?.key
        var days = Set(week.days)
        for delta in [-1, 1] {
            if let adjacent = calendar.date(byAdding: .day, value: delta, to: calendar.startOfDay(for: openDay)) {
                if !days.contains(adjacent) {
                    days.formUnion(PlanningWeek(calendar: calendar, selected: adjacent).days)
                }
            }
        }
        var schedule: [Date: [Entry]] = [:]
        for entry in entries where entry.kind == .plan && entry.archivedAt == nil {
            guard let date = entry.plannedDay else { continue }
            let day = calendar.startOfDay(for: date)
            guard days.contains(day) else { continue }
            if tagIndex.matches(entry.tagKeys, filter: tag) {
                schedule[day, default: []].append(entry)
            }
        }
        return schedule
    }

    private var weekStack: some View {
        let schedule = weekSchedule
        return VStack(alignment: .leading, spacing: 0) {
            BlueHourPager(day: calendar.startOfDay(for: openDay), calendar: calendar, select: select) { date in
                let planned = schedule[date, default: []]
                let completed = planned.filter { EntryLifecycle($0).isComplete }.count
                openDayHeader(for: date, completed: completed, total: planned.count)
            } agenda: { date in
                VStack(spacing: 0) {
                    dateStrip(for: date, schedule: schedule)
                    if !waitingReviews.isEmpty { waitingReviewButton }
                    openDayBody(for: date, entries: schedule[date, default: []])
                        .padding(.horizontal, planStackInset)
                        .padding(.top, 6)
                }
            }
            if calendar.isDate(openDay, inSameDayAs: today) {
                completedToday(for: .plan, expanded: $showingCompletedTasks)
                    .padding(.horizontal, 20)
            }
        }
    }

    private func openDayBody(for date: Date, entries: [Entry]) -> some View {
        let tasks = entries.sorted { ($0.minutes ?? 1440, $0.created) < ($1.minutes ?? 1440, $1.created) }
        let grouped = Dictionary(grouping: tasks) { entry in
            guard let minutes = entry.minutes else { return "Anytime" }
            if minutes < 12 * 60 { return "Morning" }
            if minutes < 17 * 60 { return "Afternoon" }
            return "Evening"
        }
        return VStack(alignment: .leading, spacing: 0) {
            tagFilters
            RoutineDaySection(store: routineStore, date: date, calendar: calendar, filter: activeTag?.key,
                              referenceToday: today, resume: { sheet = .routineOccurrence($0, resuming: true) }) {
                sheet = .routineFocus(date)
            }
            .padding(.horizontal, dayPanelInset)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(["Morning", "Afternoon", "Evening", "Anytime"], id: \.self) { label in
                    if let items = grouped[label] {
                        daypart(label, items: items, on: date)
                        .padding(.trailing, dayPanelInset)
                    }
                }
            }
            .id(AgendaScope(day: date, tag: activeTag?.key))
            if tasks.isEmpty {
                Text(activeTag.map { "No \($0.name) tasks scheduled." } ?? "No tasks scheduled.")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, dayPanelInset)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("plan.openDay.empty")
            }
        }
        .padding(.bottom, 4)
    }

    private func daypart(_ label: String, items: [Entry], on date: Date) -> some View {
        let active = items.filter { EntryLifecycle($0).isActive }
        // A just-saved task keeps its original place until the check has settled.
        let isFinishing: (Entry) -> Bool = { entry in
            guard let stamp = finishingRows[entry.key] else { return false }
            return entry.completedAt == stamp
        }
        let visible = items.filter { EntryLifecycle($0).isActive || isFinishing($0) }
        let completed = items.filter { EntryLifecycle($0).isComplete && !isFinishing($0) }
        return AgendaSection(label: label, count: active.count, hasCompleted: active.count < items.count,
                             scheduledMinutes: active.compactMap(\.minutes), day: date, calendar: calendar,
                             previewTime: demo ? earlierTimeNow : nil, panelInset: dayPanelInset) {
            ForEach(visible, id: \.key) { entry in
                if entry.key != visible.first?.key { Line().padding(.leading, leadingColumnWidth) }
                taskRow(entry)
                    .allowsHitTesting(EntryLifecycle(entry).isActive)
                    .accessibilityHidden(!EntryLifecycle(entry).isActive)
                    .transition(.opacity)
            }
            if !completed.isEmpty {
                AgendaCompletedDisclosure(section: label, count: completed.count, inset: dayPanelInset) {
                    ForEach(completed, id: \.key) { entry in
                        Line().padding(.leading, leadingColumnWidth)
                        completedAgendaRow(entry)
                    }
                }
            }
        }
    }

    private func openDayHeader(for date: Date, completed: Int, total: Int) -> some View {
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let fullDate = date.formatted(date: .complete, time: .omitted)
        let remaining = total - completed
        let summary = remaining == 1 ? String(localized: "1 task left") : String(localized: "\(remaining) tasks left")

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                weekRange
                if !isToday { todayShortcut }
                Spacer(minLength: 0)
                if !isDayHeaderScrolledAway { addDayTask(date) }
            }
            Text(date, format: .dateTime.weekday(.abbreviated).month(.wide).day())
                .font(.system(size: pageTitleSize, weight: .semibold))
                .tracking(-1.1)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue(isToday ? "Today, \(fullDate)" : fullDate)
                .accessibilityIdentifier("plan.openDay.title")
                .onGeometryChange(for: Bool.self) { geometry in
                    geometry.frame(in: .named("planViewport")).maxY < 0
                } action: { scrolledAway in
                    guard calendar.isDate(date, inSameDayAs: openDay) else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                        isDayHeaderScrolledAway = scrolledAway
                    }
                }
            if total > 0 {
                Group {
                    if isToday {
                        Text("Today · \(summary) · \(completed) done")
                    } else {
                        Text("\(summary) · \(completed) done")
                    }
                }
                .font(.subheadline.weight(.medium).monospacedDigit())
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(reduceMotion ? .identity : .numericText(value: Double(completed)))
                .accessibilityLabel("Task progress")
                .accessibilityValue(total == 1 ? "\(completed) of 1 task completed" : "\(completed) of \(total) tasks completed")
                .accessibilityIdentifier("plan.openDay.progress")
            } else if isToday {
                Text("Today").font(.subheadline.weight(.medium))
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.openDay.header")
    }

    private func taskRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return VStack(alignment: .leading, spacing: 0) {
            SwipeRow(leading: "Done", toggle: { finishTaskRow(entry) }, delete: { _ = remove(entry) },
                     rowBackground: tab == .plan ? planCanvas : Theme.surface) {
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
                        .contextMenu { missedTaskActions(entry) }
                        .accessibilityActions { missedTaskActions(entry) }
                        .accessibilityAction(named: Text("Delete")) { _ = remove(entry) }

                        if let minutes = entry.minutes {
                            taskTime(entry, minutes: minutes)
                        } else if isMissedTask(entry) {
                            missedTaskTime(entry, label: "Replan")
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
        if isMissedTask(entry) {
            missedTaskTime(entry, label: time)
        } else if RoutineAvailability.canSuggestEarlierStart(for: entry) {
            Button { toggleEarlierTime(for: entry) } label: {
                timeActionLabel(time, expanded: expanded)
            }
            .accessibilityLabel("Suggest earlier time for \(entry.title)")
            .accessibilityValue(time)
            .accessibilityHint(expanded ? "Close the earlier time options" : "Check for an earlier time in Weekplan")
            .accessibilityIdentifier("plan.task.time.\(entry.key.uuidString)")
            .accessibilityFocused($earlierFocus, equals: .time(entry.key))
            .fixedSize()
        } else {
            agendaTimeText(time)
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

    private func agendaTimeText(_ label: String) -> some View {
        // Widen existing locale separators while preserving 24-hour times and day-period order.
        Text(verbatim: label.split(whereSeparator: \.isWhitespace).joined(separator: "\u{2002}"))
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.white)
    }

    private func timeActionLabel(_ label: String, expanded: Bool = false) -> some View {
        HStack(spacing: 5) {
            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: 10)
                .accessibilityHidden(true)
            agendaTimeText(label)
        }
        .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
        .contentShape(Rectangle())
    }

    private func missedTaskTime(_ entry: Entry, label: String) -> some View {
        Menu {
            missedTaskActions(entry)
        } label: {
            timeActionLabel(label)
        }
        .accessibilityLabel("Replan \(entry.title)")
        .accessibilityValue(entry.minutes == nil ? "No start time" : label)
        .accessibilityHint("Choose a new start time or move this task to Inbox")
        .accessibilityIdentifier("plan.task.replan.\(entry.key.uuidString)")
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
        Button { finishTaskRow(entry) } label: {
            CompletionMark(completed: EntryLifecycle(entry).isComplete)
                .padding(.leading, dayPanelInset)
                .frame(width: leadingColumnWidth, height: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Mark \(entry.title) done")
    }

    private func finishTaskRow(_ entry: Entry) {
        guard markDone(entry), tab == .plan, let day = entry.plannedDay,
              calendar.isDate(day, inSameDayAs: openDay), let stamp = entry.completedAt else { return }

        // Keep the saved row in place just long enough to see the check. Each tap
        // owns its own timestamp so rapid completions and reopens stay independent.
        let key = entry.key
        finishingRows[key] = stamp
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard finishingRows[key] == stamp else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                _ = finishingRows.removeValue(forKey: key)
            }
        }
    }

    @ViewBuilder
    private func completedToday(for kind: EntryKind, expanded: Binding<Bool>) -> some View {
        let completed = entries.filter { entry in
            // Scheduled completions on the displayed date already live inside their daypart.
            let inAgenda = kind == .plan && entry.plannedDay.map { calendar.isDate($0, inSameDayAs: openDay) } == true
            return !inAgenda && entry.kind == kind && entry.archivedAt == nil &&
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

    private func completedAgendaRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return HStack(alignment: .top, spacing: 0) {
            Button { _ = reopen(entry) } label: {
                CompletionMark(completed: true)
                    .padding(.leading, dayPanelInset)
                    .frame(width: leadingColumnWidth, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Reopen \(entry.title)")
            layout {
                Button { openEntry(entry) } label: { taskDetails(entry) }
                    .accessibilityHint("Open completed task")
                if let minutes = entry.minutes {
                    agendaTimeText(clockLabel(minutes, on: entry.plannedDay ?? openDay, calendar: calendar))
                        .fixedSize()
                }
            }
        }
    }

    private func completedRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return HStack(alignment: .top, spacing: 0) {
            CompletionMark(completed: true)
                .frame(width: leadingColumnWidth, height: 44, alignment: .leading)
            layout {
                Button { openEntry(entry) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.title)
                            .font(entry.kind == .plan ? .body : Theme.rowTitle)
                            .foregroundStyle(entry.kind == .plan ? Theme.muted : Color.white)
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
        let priority = entry.isDailyPriority(calendar: calendar)
        let title = HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(entry.title)
                .font(.system(size: taskTitleSize, weight: priority ? .bold : .semibold))
                .tracking(-0.2)
                .fixedSize(horizontal: false, vertical: true)
            if priority {
                Image(systemName: "star.fill")
                    .font(.caption2)
                    .accessibilityLabel("Priority")
            }
        }
        .foregroundStyle(EntryLifecycle(entry).isComplete ? Theme.muted : Color.white)
        let direct = index.direct(entry)
        let tags = Group {
            if let first = direct.first {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Circle().fill(tagDot(for: first.key))
                        .frame(width: 5, height: 5)
                        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 3 }
                        .accessibilityHidden(true)
                    Text(first.name)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    if direct.count > 1 {
                        Text("+\(direct.count - 1)").fixedSize()
                    }
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.78))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(direct.map(\.name).joined(separator: ", "))
            }
        }
        return VStack(alignment: .leading, spacing: 3) {
            title
            tags
            if let rule = entry.repeatRule.flatMap(TaskRepeatRule.init(rawValue:)) {
                Label(rule.title, systemImage: "repeat")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func tagDot(for key: UUID) -> Color {
        // Stable across launches and tag renames; names convey the same information.
        let swatches = [Color(red: 0.60, green: 0.77, blue: 0.87), Color(red: 0.80, green: 0.68, blue: 0.84),
                        Color(red: 0.64, green: 0.79, blue: 0.70), Color(red: 0.87, green: 0.74, blue: 0.62),
                        Color(red: 0.70, green: 0.74, blue: 0.90)]
        return swatches[Int(key.uuid.0) % swatches.count]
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

    private var inboxList: some View {
        let items = inbox
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                pageTitle("Inbox")
                Spacer(minLength: 0)
                historyButton
            }
            .padding(.horizontal, 20)
            .padding(.top, 17)

            Text(items.isEmpty
                 ? (activeTag == nil ? "No unscheduled tasks." : "No unscheduled tasks with this tag.")
                 : (items.count == 1 ? "1 unscheduled task" : "\(items.count) unscheduled tasks"))
                .font(Theme.rowMetadata)
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(items, id: \.key) { entry in
                    taskRow(entry)
                    Line().padding(.leading, leadingColumnWidth)
                }
                addLine("Add a task") { quickAddTask(on: nil) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal, 16)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                tabButton(.plan, icon: "calendar", selectedIcon: "calendar.circle.fill")
                tabButton(.ideas, icon: "lightbulb", selectedIcon: "lightbulb.fill")
                tabButton(.inbox, icon: "tray", selectedIcon: "tray.fill")
            }
            .padding(4)
            .weekplanGlass(in: Capsule(), interactive: false)
            .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: tab)

            Button { openDockCapture(voice: true) } label: {
                dockPebble
                    .frame(width: 56, height: 56)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DockCaptureButtonStyle(reduceMotion: reduceMotion))
            .contextMenu {
                Button("Type a capture", systemImage: "keyboard") { openDockCapture(voice: false) }
            }
            .accessibilityLabel("Start voice capture")
            .accessibilityHint("You can switch to typing in capture")
            .accessibilityAction(named: Text("Type a capture")) { openDockCapture(voice: false) }
        }
        .frame(maxWidth: 400)
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Weekplan navigation")
    }

    @ViewBuilder
    private var dockPebble: some View {
        if reduceMotion || scenePhase != .active || capture != nil || sheet != nil {
            Pebble(width: 49)
        } else {
            Pebble(width: 49)
                .phaseAnimator([false, true]) { pebble, lifted in
                    pebble
                        .scaleEffect(x: lifted ? 0.99 : 1.01, y: lifted ? 1.02 : 0.99, anchor: .bottom)
                        .offset(y: lifted ? -1 : 0.5)
                } animation: { _ in .easeInOut(duration: 2.6) }
        }
    }

    private struct DockCaptureButtonStyle: ButtonStyle {
        let reduceMotion: Bool

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .opacity(configuration.isPressed ? 0.86 : 1)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.95 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
        }
    }

    private func selectDestination(_ target: Tab) {
        let switchingTab = target != tab
        if switchingTab { earlierTimeProposal = nil }
        if !showingHistory || switchingTab { scrollReset += 1 }
        tab = target
        showingHistory = false
    }

    private func openDockCapture(voice: Bool) {
        earlierTimeProposal = nil
        capture = launch(voice: voice, useActiveTag: !showingHistory)
    }

    private func tabButton(_ target: Tab, icon: String, selectedIcon: String) -> some View {
        let isSelected = tab == target && !showingHistory
        let glyph = isSelected ? selectedIcon : icon
        return Button { selectDestination(target) } label: {
            VStack(spacing: 2) {
                Image(systemName: glyph)
                    .symbolRenderingMode(.monochrome)
                    .font(.body.weight(isSelected ? .semibold : .regular))
                Text(target.rawValue)
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(isSelected ? .white : Theme.muted)
            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44)
            .padding(.vertical, 2)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.white.opacity(contrast == .increased ? 0.22 : 0.13))
                        .matchedGeometryEffect(id: "tabSelection", in: dockSelection)
                }
            }
            .contentShape(Capsule())
        }
        .accessibilityLabel(target.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("dock.\(target.rawValue.lowercased())")
        .accessibilityShowsLargeContentViewer {
            Label(target.rawValue, systemImage: glyph)
        }
    }

    private func icon(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .contentShape(RoundedRectangle(cornerRadius: 16))
                .weekplanGlass(in: RoundedRectangle(cornerRadius: 16))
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

    private var afternoonWindow: ClosedRange<Date>? {
        let now = earlierTimeNow
        guard let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now),
              let last = calendar.date(bySettingHour: 16, minute: 59, second: 0, of: now),
              let nextMinute = calendar.dateInterval(of: .minute, for: now)?.end else { return nil }
        let first = max(noon, nextMinute)
        return first <= last ? first...last : nil
    }

    private func isMissedTask(_ entry: Entry) -> Bool {
        guard entry.kindName == EntryKind.plan.rawValue, EntryLifecycle(entry).isActive, canMove(entry),
              let planned = entry.plannedDay else { return false }
        let now = earlierTimeNow
        let dayOrder = calendar.compare(planned, to: now, toGranularity: .day)
        if dayOrder == .orderedAscending { return true }
        guard dayOrder == .orderedSame, let minutes = entry.minutes,
              let start = RoutineDay(planned, calendar: calendar).instant(at: minutes, in: calendar)
        else { return false }
        return start < now
    }

    @ViewBuilder
    private func missedTaskActions(_ entry: Entry) -> some View {
        if isMissedTask(entry) {
            if let window = afternoonWindow {
                Button("Choose a time this afternoon", systemImage: "sun.max") {
                    sheet = .chooseAfternoon(entry, TaskPlanPosition(entry), window)
                }
            }
            Button("Move to tomorrow", systemImage: "arrow.right") {
                guard let next = calendar.date(byAdding: .day, value: 1, to: today) else { return }
                _ = replan(entry, day: next, minutes: entry.minutes, message: "Moved to tomorrow")
            }
            Button("Move to Inbox", systemImage: "tray") {
                _ = replan(entry, day: nil, minutes: nil, message: "Moved to Inbox")
            }
        }
    }

    private func replan(_ entry: Entry, day: Date?, minutes: Int?, message: String) -> Bool {
        guard plans.contains(where: { $0.key == entry.key }), isMissedTask(entry) else { return false }
        let original = TaskPlanPosition(entry)
        if let oldDay = entry.plannedDay, let day, calendar.isDate(oldDay, inSameDayAs: day) {
            entry.minutes = minutes
        } else {
            entry.plannedDay = day
            entry.minutes = minutes
            entry.priorityDay = nil
        }
        guard commit(reportError: sheet == nil) else { return false }
        earlierTimeProposal = nil
        feedback = .replanned(key: entry.key, before: original, after: TaskPlanPosition(entry), message: message)
        return true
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
        var priorityDays: [UUID: Int] = [:]
        for entry in matching {
            previous[entry.key] = entry.plannedDay
            priorityDays[entry.key] = entry.priorityDay
            entry.priorityDay = nil
            entry.plannedDay = preview.destination
        }
        guard commit(reportError: false) else { return false }
        feedback = .rescheduled(from: previous, into: preview.destination, priorityDays: priorityDays)
        sheet = nil
        select(preview.destination)
        return true
    }

    private func select(_ day: Date) {
        earlierTimeProposal = nil
        let staysInWeek = week.days.contains(calendar.startOfDay(for: day))
        withAnimation(staysInWeek && !reduceMotion ? .smooth(duration: 0.20) : nil) { selected = day }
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
                DailyPriorities.restore(entry.priorityDay, to: entry, among: entries, calendar: calendar)
                context.insert(entry)
            case .lifecycle(let key, let before, let after, _):
                guard let entry = entries.first(where: { $0.key == key }), EntryLifecycle(entry) == after else {
                    self.feedback = nil
                    return
                }
                before.apply(to: entry)
            case .rescheduled(let previous, let destination, let priorityDays):
                for entry in plans where entry.plannedDay == destination {
                    guard let prior = previous[entry.key], entry.priorityDay == nil else { continue }
                    entry.plannedDay = prior
                    DailyPriorities.restore(priorityDays[entry.key], to: entry, among: entries, calendar: calendar)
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
            case .replanned(let key, let before, let after, _):
                guard let entry = plans.first(where: { $0.key == key }),
                      canMove(entry), TaskPlanPosition(entry) == after else {
                    self.feedback = nil
                    return
                }
                entry.plannedDay = before.day
                entry.minutes = before.minutes
                if before.priorityDay != after.priorityDay {
                    DailyPriorities.restore(before.priorityDay, to: entry, among: entries, calendar: calendar)
                }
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
        copy.priorityDay = entry.priorityDay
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
                        resuming: ReviewSession? = nil, startRoutine: Bool = false, defaultDay: Date? = nil,
                        useActiveTag: Bool = true) -> CaptureLaunch {
        let defaultTags = source.map { index.direct($0).map(\.name) } ?? (useActiveTag ? [activeTag?.name].compactMap { $0 } : [])
        let names = tags.flatMap { [$0.name] + $0.aliases }
        let selectedCategory = kind == .idea ? category ?? .projects : .projects
        return CaptureLaunch(
            parser: CaptureParser(calendar: calendar, today: today, week: week, defaultDay: defaultDay,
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
    private func seedBlueHourPreview() throws {
        let tags = TagStore(context: context)
        let names = ["Work", "Family", "Huddle", "Personal"]
        let catalog = try tags.resolve(names)
        let keys = Dictionary(uniqueKeysWithValues: catalog.map { ($0.name, $0.key) })
        for tag in catalog {
            tag.pinned = ["Work", "Family"].contains(tag.name)
            if tag.name == "Huddle" { tag.parentKey = keys["Work"] }
        }

        let rows: [(String, [String], Int?, Int?)] = [
            ("Review the homepage", ["Huddle"], 540, 0),
            ("Call the printer", ["Work"], 615, 0),
            ("Email the designer", ["Huddle", "Work"], 690, 0),
            ("Pick up the prescription", ["Personal"], 780, 0),
            ("School pickup", ["Family"], 915, 0),
            ("Order birthday candles", ["Family"], nil, 0),
            ("Send the revised estimate", ["Work"], nil, 0),
            ("Return the library books", ["Personal"], nil, 0),
            ("Pick up groceries", ["Family"], nil, 0),
            ("Book the car service", ["Personal"], nil, 0),
            ("Review the new logo", ["Huddle"], 600, 1),
            ("Piano lesson", ["Family"], 960, 1),
            ("Post the birthday card", ["Family"], nil, 1),
            ("Send the invoice", ["Work"], nil, 2),
            ("Put out the bins", ["Family"], 1140, 3),
            ("Order a birthday gift", ["Family"], nil, nil)
        ]
        let chosen: Set<String> = ["Email the designer", "School pickup", "Send the revised estimate"]
        let monday = RoutineDay(today, calendar: calendar)
        for (position, row) in rows.enumerated() {
            let (title, tagNames, minutes, offset) = row
            let date = offset.flatMap { calendar.date(byAdding: .day, value: $0, to: today) }
            let entry = Entry(title, day: date, minutes: minutes)
            entry.created = today.addingTimeInterval(Double(position))
            entry.updateTags(tagNames.compactMap { keys[$0] })
            if chosen.contains(title) { entry.priorityDay = monday.rawValue }
            context.insert(entry)
        }
        try seedMorningResetPreview(day: monday, tag: keys["Personal"])
        try context.save()
    }

    private func seedMorningResetPreview(day: RoutineDay, tag: UUID?) throws {
        let steps = ["Drink a glass of water", "Stretch for five minutes", "Make the bed",
                     "Review today’s schedule"].map { RoutineStep(title: $0) }
        let spec = RoutineSpec(title: "Morning reset", symbol: "sunrise", tagKeys: tag.map { [$0] } ?? [],
                               slots: [RoutineSlot(daypart: .morning)], steps: steps, startDay: day)
        _ = try routineStore.stageCreation(spec, key: UUID(), now: today)
        for step in steps.prefix(2) {
            if let occurrence = try routineStore.occurrences(on: day).first {
                _ = try routineStore.toggle(occurrence, stepID: step.id, now: today)
            }
        }
    }

    private func seedPremiumDayPreview() throws {
        typealias Sample = (title: String, tag: String, minutes: Int?, completed: Bool)
        var samples: [Sample] = [
            ("Wake up on time", "Health", 480, true),
            ("Gym / workout", "Health", 540, true),
            ("Review design brief", "Work", 600, false),
            ("Finish game design", "Work", 840, false),
            ("Client call", "Work", 930, false),
            ("Grocery run", "Personal", 1050, true),
            ("Plan weekend trip", "Personal", 1140, false),
            ("Read 20 minutes", "Personal", 1260, false)
        ]
        if ProcessInfo.processInfo.arguments.contains("--preview-premium-busy") {
            samples += [
                ("Book the studio", "Work", 675, false),
                ("Review the accessibility notes and share the changes with the design team",
                 "Community events and creative partnerships", 750, false),
                ("Send the revised estimate", "Work", 810, false),
                ("Collect the posters", "Personal", 975, false),
                ("Water the balcony plants", "Personal", 1110, false),
                ("Choose a book for next week", "Personal", nil, false)
            ]
        }
        let catalog = try TagStore(context: context).resolve(samples.map(\.tag))
        let keys = Dictionary(uniqueKeysWithValues: catalog.map { ($0.name, $0.key) })
        for tag in catalog { tag.pinned = ["Work", "Health", "Personal"].contains(tag.name) }
        for (position, sample) in samples.enumerated() {
            let entry = Entry(sample.title, day: today, minutes: sample.minutes)
            entry.created = today.addingTimeInterval(Double(position))
            entry.updateTags(keys[sample.tag].map { [$0] } ?? [])
            if sample.completed, let minutes = sample.minutes {
                EntryLifecycle(completed: true, completedAt: clockDate(minutes, on: today, calendar: calendar)).apply(to: entry)
            }
            context.insert(entry)
        }
        try seedMorningResetPreview(day: RoutineDay(today, calendar: calendar), tag: keys["Health"])
        try context.save()
    }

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
        #if DEBUG
        if usesBlueHourPreview {
            do { try seedBlueHourPreview() } catch { saveError = true; return }
        } else if usesPremiumDayPreview {
            do { try seedPremiumDayPreview() } catch { saveError = true; return }
        }
        #endif
        for (index, entry) in fixtures.enumerated() {
            #if DEBUG
            if usesBlueHourPreview && entry.kind == .plan { continue }
            if usesPremiumDayPreview && entry.plannedDay != nil { continue }
            #endif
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

    private struct AfternoonTaskSheet: View {
        let title: String
        let window: ClosedRange<Date>
        let move: (Date) -> Bool
        @Environment(\.dismiss) private var dismiss
        @State private var choice: Date
        @State private var moveFailed = false

        init(title: String, window: ClosedRange<Date>, move: @escaping (Date) -> Bool) {
            self.title = title
            self.window = window
            self.move = move
            _choice = State(initialValue: window.lowerBound)
        }

        var body: some View {
            NavigationStack {
                Form {
                    Section {
                        Text(title).font(.headline)
                        DatePicker("Start time", selection: $choice, in: window, displayedComponents: .hourAndMinute)
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Theme.background)
                .navigationTitle("This afternoon")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Move task") {
                            if move(choice) { dismiss() } else { moveFailed = true }
                        }
                    }
                }
                .alert("Couldn’t move this task", isPresented: $moveFailed) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Check the task’s current schedule and choose a future time.")
                }
            }
            .presentationDetents([.medium, .large])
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

/// Changing the day or tag gives the agenda its own disclosure state.
private struct AgendaScope: Hashable {
    let day: Date
    let tag: UUID?
}

private struct AgendaSection<Rows: View>: View {
    let label: String
    let count: Int
    let hasCompleted: Bool
    let scheduledMinutes: [Int]
    let day: Date
    let calendar: Calendar
    let previewTime: Date?
    let panelInset: CGFloat
    @ViewBuilder var rows: () -> Rows

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var folded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if folded, !scheduledMinutes.isEmpty {
                if let previewTime {
                    heading(next: nextTime(after: previewTime))
                } else {
                    TimelineView(.everyMinute) { context in
                        heading(next: nextTime(after: context.date))
                    }
                }
            } else {
                heading(next: nil)
            }
            if !folded { rows() }
        }
    }

    private func nextTime(after now: Date) -> String? {
        guard let next = scheduledMinutes.first(where: { minutes in
            guard let time = RoutineDay(day, calendar: calendar).instant(at: minutes, in: calendar) else { return false }
            return time > now
        }) else { return nil }
        return clockLabel(next, on: day, calendar: calendar)
    }

    private func heading(next: String?) -> some View {
        let summary = hasCompleted ? "\(count) left" : (count == 1 ? "1 task" : "\(count) tasks")
        return Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.18)) { folded.toggle() }
        } label: {
            HStack(spacing: 6) {
                Text(LocalizedStringKey(label))
                    .font(.headline)
                Text(hasCompleted ? "\(count) left" : "\(count)")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(Theme.muted)
                    .accessibilityIdentifier("plan.agenda.count.\(label.lowercased())")
                Spacer(minLength: 4)
                if let next {
                    Text("Next \(next)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.muted)
                }
                Image(systemName: folded ? "chevron.forward" : "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            .foregroundStyle(.white)
            .padding(.leading, panelInset)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(LocalizedStringKey(label)))
        .accessibilityValue(folded ? "Collapsed, \(summary)\(next.map { ", next " + $0 } ?? "")" : "Expanded, \(summary)")
        .accessibilityHint(folded ? Text("Shows the tasks in this group") : Text("Hides the tasks in this group"))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("plan.agenda.group.\(label.lowercased())")
    }
}

private struct AgendaCompletedDisclosure<Rows: View>: View {
    let section: String
    let count: Int
    let inset: CGFloat
    @ViewBuilder var rows: () -> Rows
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                    Text("\(count) completed")
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption2).accessibilityHidden(true)
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.muted)
                .padding(.leading, inset)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(count) completed in \(section)")
            .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("plan.agenda.completed.\(section.lowercased())")
            if expanded { rows() }
        }
    }
}

/// The header owns horizontal paging. Task gestures and the enclosing vertical scroll remain independent.
private struct BlueHourPager<Header: View, Agenda: View>: View {
    let day: Date
    let calendar: Calendar
    let select: (Date) -> Void
    @ViewBuilder var header: (Date) -> Header
    @ViewBuilder var agenda: (Date) -> Agenda

    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: CGFloat = 0
    @State private var width: CGFloat = 0
    @State private var landing: CGFloat?
    @State private var landingSide: CGFloat?
    @State private var animationID: UUID?

    private var stride: CGFloat { width + 8 }

    var body: some View {
        let offset = reduceMotion ? 0 : landing ?? drag
        let side: CGFloat = landingSide ?? (offset < 0 ? 1 : -1)
        return panel(for: day, active: true)
            .offset(x: offset)
            .overlay(alignment: .topLeading) {
                if !reduceMotion, width > 0, (offset != 0 || landingSide != nil),
                   let adjacent = adjacentDay(on: side) {
                    panel(for: adjacent, active: false)
                        .fixedSize(horizontal: false, vertical: true)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .offset(x: offset + side * stride)
                }
            }
            .clipped()
            .allowsHitTesting(animationID == nil)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onChange(of: proxy.size.width, initial: true) { _, newWidth in
                            width = newWidth
                        }
                }
            }
            .onChange(of: day) { clearLanding() }
            .onDisappear { clearLanding() }
    }

    private func panel(for date: Date, active: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(date)
                .contentShape(Rectangle())
                .simultaneousGesture(paging, including: active ? .all : .none)
                .accessibilityAction(named: Text("Previous day")) { moveDay(-1) }
                .accessibilityAction(named: Text("Next day")) { moveDay(1) }
            agenda(date)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var paging: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($drag) { value, state, _ in
                let delta = value.translation.width
                guard animationID == nil, !reduceMotion, width > 0,
                      abs(delta) > abs(value.translation.height) * 1.4 else { return }
                state = min(stride, max(-stride, delta))
            }
            .onEnded { value in
                let delta = value.translation.width
                guard animationID == nil, width > 0, abs(delta) >= 12,
                      abs(delta) > abs(value.translation.height) * 1.4 else { return }
                let side: CGFloat = delta < 0 ? 1 : -1
                let projected = -side * value.predictedEndTranslation.width
                let commit = abs(delta) >= width * 0.32 || (abs(delta) >= 23 && projected > width * 0.5)
                guard let adjacent = adjacentDay(on: side) else { return }
                if reduceMotion {
                    if commit { select(adjacent) }
                    return
                }
                let id = UUID()
                animationID = id
                landingSide = side
                landing = min(stride, max(-stride, delta))
                withAnimation(.smooth(duration: commit ? 0.23 : 0.17), completionCriteria: .logicallyComplete) {
                    landing = commit ? -side * stride : 0
                } completion: {
                    guard animationID == id else { return }
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        clearLanding()
                        if commit { select(adjacent) }
                    }
                }
            }
    }

    private func adjacentDay(on side: CGFloat) -> Date? {
        let increment = side > 0 ? 1 : -1
        return calendar.date(byAdding: .day, value: direction == .rightToLeft ? -increment : increment, to: day)
    }

    private func moveDay(_ increment: Int) {
        if let date = calendar.date(byAdding: .day, value: increment, to: day) { select(date) }
    }

    private func clearLanding() {
        landing = nil
        landingSide = nil
        animationID = nil
    }
}
