import Combine
import SwiftData
import SwiftUI
import UIKit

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
        case reschedule(Entry, TaskPlanPosition)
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
            case .reschedule(let entry, _): return "reschedule-\(entry.key)"
            case .moveTasks(let preview): return preview.id.uuidString
            case .chooseAfternoon(let entry, _, _): return "afternoon-\(entry.key)"
            }
        }
    }

    let demo: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.dayseraReduceMotion) private var reduceMotion
    @Environment(\.dayseraContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.layoutDirection) private var weekNavigationDirection
    @Environment(\.scenePhase) private var scenePhase
    @ScaledMetric(relativeTo: .title2) private var plannerWordmarkSize: CGFloat = 26
    @ScaledMetric(relativeTo: .largeTitle) private var pageTitleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var taskTitleSize: CGFloat = 17
    @ScaledMetric(relativeTo: .body) private var tabIconSize: CGFloat = 22
    @ScaledMetric(relativeTo: .title2) private var greetingSize: CGFloat = 22.5
    @Query(sort: \Entry.created) private var entries: [Entry]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \ReviewSession.changedAt, order: .reverse) private var sessions: [ReviewSession]
    // Routine rows on Today read through RoutineStore; these queries only make the view refresh when routines change.
    @Query private var routineDefinitions: [RoutineDefinition]
    @Query private var routineRevisions: [RoutineRevision]
    @Query private var routineRecords: [RoutineOccurrenceRecord]
    @AppStorage("weekStartsOn") private var firstWeekday = 2
    @State private var tab: Tab = .plan
    @Namespace private var dockSelection
    @State private var showingHistory = false
    @State private var historyRoutineRefresh = 0
    @State private var filter: UUID?
    @State private var category: Category?
    @State private var selected: Date?
    @State private var sheet: Sheet?
    @State private var capture: CaptureLaunch?
    @State private var captureTileFrame: CGRect?
    @State private var tileLanding: UUID?
    @State private var hiddenDestination: ApprovalDestination?
    @State private var savedLanding: SavedRowLanding?
    @State private var wash: SavedRowLanding?
    @AccessibilityFocusState(for: .voiceOver) private var rowFocus: UUID?
    @State private var returnFocus: UUID?
    @State private var deleteCandidate: Entry?
    private struct RetryCheck { let action: () -> Void }
    @State private var retryCheck: RetryCheck?
    @State private var completionIntent: DayseraFeedback = .light
    @State private var completionPresses = CompletionPresses()
    @State private var taskTimers: [UUID: Task<Void, Never>] = [:]
    @State private var routineTimers: [String: Task<Void, Never>] = [:]
    @State private var pebbleTimer: Task<Void, Never>?
    @State private var pendingEditorDeletion: Entry?
    @State private var pendingCapture: CaptureLaunch?
    @State private var feedback: EntryFeedback?
    @State private var earlierTimeProposal: EarlierTimeProposal?
    @AccessibilityFocusState(for: .voiceOver) private var earlierFocus: EarlierFocus?
    @State private var completionPulse = 0
    @State private var savingTask: UUID?
    @State private var finishingRows: [UUID: Date] = [:]
    @State private var completionDay = Date.now
    @State private var showingDone = false
    @State private var foldedParts: Set<String> = []
    @State private var routineIssue: String?
    @State private var previewScroll: String?
    @State private var tickingRoutines: [String: RoutineMark] = [:]
    @State private var savingRoutine: RoutineOccurrence?
    /// 0 at the top of Today, 1 once the list has scrolled under the pinned band.
    @State private var bandProgress = 0.0
    /// The greeting rises and its counts roll up from zero on the first open of each day.
    @AppStorage("todayGreetingRevealDay") private var greetingRevealDay = 0
    @AppStorage("pebbleProudDay") private var pebbleProudDay = 0
    @State private var pebbleReaction: PebbleMood?
    @State private var lastPebbleReaction = Date.distantPast
    @State private var greetingRevealed = true
    @State private var showingCompletedIdeas = false
    @State private var seeded = false
    @State private var saveError = false
    @State private var dockHeight: CGFloat = 0
    @State private var isDayHeaderScrolledAway = false
    @State private var scrollReset = 0
    @State private var showingWeekJump = false
    @State private var weekJumpDate = Date.now
    private let leadingColumnWidth: CGFloat = 44
    private let dayPanelInset: CGFloat = 14
    private let planCanvas = Theme.background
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

    /// The Today design's sample week: Monday, December 7, 2026.
    private var usesTodayPreview: Bool {
        demo && ProcessInfo.processInfo.arguments.contains("--preview-today")
    }

    private func previewArgument(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard demo, let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    /// `--preview-clock 08:42` fixes the demo's clock for screenshots.
    private var previewClockMinutes: Int? {
        guard let value = previewArgument("--preview-clock") else { return nil }
        let parts = value.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        return parts[0] * 60 + parts[1]
    }
    #endif

    private var today: Date {
        if demo {
            #if DEBUG
            if usesBlueHourPreview || usesTodayPreview {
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
    private var displayedTasks: [Entry] {
        entries.filter { $0.kind == .plan && (EntryLifecycle($0).isActive || keepsTaskInPlace($0)) &&
            index.matches($0.tagKeys, filter: activeTag?.key) }
    }

    private var inbox: [Entry] { filteredPlans.filter { $0.plannedDay == nil } }
    private var ideas: [Entry] {
        activeEntries.filter {
            $0.kind == .idea && (category == nil || $0.category == category) &&
                index.matches($0.tagKeys, filter: activeTag?.key)
        }
    }

    private var plannerWithDock: some View {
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
            GeometryReader { proxy in
                VStack(spacing: 6) {
                    if tab == .plan, !showingHistory, !calendar.isDate(openDay, inSameDayAs: today) {
                        backToTodayPill
                            .padding(.bottom, 4)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 8)))
                    }
                    if let feedback {
                        EntryFeedbackBar(feedback: feedback, undo: undoLastAction, dismiss: { self.feedback = nil })
                            .task(id: deletedReceiptID) { await expireDeletion(feedback) }
                            .clipShape(.rect(cornerRadius: 14))
                            .frame(maxWidth: 420)
                            .padding(.horizontal, 20)
                    }
                    bottomBar
                }
                // The dock sits a fixed distance above the bottom edge of the screen, so on a phone with a home
                // indicator it reaches a few points into the bottom safe area.
                .padding(.bottom, TodayMetrics.dockBottomInset - proxy.safeAreaInsets.bottom)
                // The height the dock covers above the bottom safe area, which the lists leave room for.
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dockHeight = $0 }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .buttonStyle(.plain)
    }

    private var presentedPlanner: some View {
        plannerWithDock
        .sheet(item: $sheet, onDismiss: {
            if let pendingEditorDeletion {
                feedback = .deleted(pendingEditorDeletion)
                self.pendingEditorDeletion = nil
            }
            if showingHistory { historyRoutineRefresh += 1 }
            if let returnFocus {
                rowFocus = returnFocus
                self.returnFocus = nil
            }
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
            case .reschedule(let entry, let position):
                PlanMoveSheet(title: entry.title, originalDay: position.day, minutes: position.minutes,
                              today: today, calendar: calendar, allowInbox: canMove(entry)) { day, minutes in
                    guard TaskPlanPosition(entry) == position else { return false }
                    return moveTask(entry, to: day, minutes: minutes)
                }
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
        .sheet(isPresented: $showingWeekJump) { weekJumpSheet }
    }

    private var plannerWithCapture: some View {
        presentedPlanner
        .accessibilityHidden(capture != nil)
        .allowsHitTesting(capture == nil)
        .overlay {
            if let launch = capture {
                CaptureScreen(launch: launch, entries: entries, finish: finishCapture)
                    .environment(\.captureTileFrame, captureTileFrame)
                    .id(launch.id)
                    .transition(.identity)
            }
        }
        .alert("A filter hides saved items", isPresented: Binding(
            get: { hiddenDestination != nil }, set: { if !$0 { hiddenDestination = nil } }
        ), presenting: hiddenDestination) { value in
            Button("Show without filter") { showSaved(value, removeFilters: true) }
                .accessibilityIdentifier("approval.clearFilter")
            Button("Keep filter", role: .cancel) {}
        }
        .confirmationDialog("Delete this task?", isPresented: Binding(
            get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } }
        ), titleVisibility: .visible, presenting: deleteCandidate) { entry in
            Button("Delete task") { _ = remove(entry) }
            Button("Cancel", role: .cancel) {}
        } message: { entry in Text(verbatim: entry.title) }
        .alert("Couldn’t save this check", isPresented: Binding(
            get: { retryCheck != nil }, set: { if !$0 { retryCheck = nil } }
        ), presenting: retryCheck) { retry in
            Button("Retry") { Task { @MainActor in retry.action() } }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn’t save the change", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        }
        .alert("Couldn’t update routine", isPresented: Binding(
            get: { routineIssue != nil }, set: { if !$0 { routineIssue = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(routineIssue ?? "") }
    }

    var body: some View {
        plannerWithCapture
        .dayseraFeedback(completionIntent, trigger: completionPulse)
        .onChange(of: tab) { _, _ in clearHolds() }
        .onChange(of: showingHistory) { _, active in clearHolds(); if active { savedLanding = nil; wash = nil } }
        .onChange(of: capture?.id) { _, id in clearHolds(); if id != nil { savedLanding = nil; wash = nil } }
        .onChange(of: sheet?.id) { _, id in if id != nil { clearHolds() } }
        .onDisappear { clearHolds() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            completionDay = .now
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { completionDay = .now } else { clearHolds(); savedLanding = nil; wash = nil }
        }
        // Each day and filter opens with every part of the day unfolded.
        .onChange(of: selected) { _, _ in foldedParts = []; clearHolds() }
        .onChange(of: filter) { _, _ in foldedParts = []; clearHolds() }
        .task {
            seedDemo()
            #if DEBUG
            guard demo else { return }
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("--preview-type") {
                capture = launch(voice: false)
            } else if arguments.contains(where: { $0.hasPrefix("--preview-speech-") }) {
                capture = launch(voice: true, simulateSpeech: true)
            } else if usesTodayPreview {
                if let mood = previewArgument("--preview-pebble") {
                    pebbleReaction = ["happy": .happy, "proud": .proud, "asleep": .asleep, "glance": .glance][mood]
                }
                if let name = previewArgument("--preview-filter") {
                    filter = try? TagStore(context: context).index().resolve(name)?.key
                }
                if let text = previewArgument("--preview-day") {
                    let parts = text.split(separator: "-").compactMap { Int($0) }
                    if parts.count == 3,
                       let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) {
                        select(date)
                    }
                }
                if let target = previewArgument("--preview-scroll") {
                    try? await Task.sleep(for: .milliseconds(700))
                    previewScroll = target
                }
            } else if usesPremiumDayPreview, arguments.contains("--preview-premium-checklist") {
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

    @ViewBuilder
    private var plannerPage: some View {
        if tab == .plan {
            todayPage
        } else {
            VStack(spacing: 0) {
                header
                if !tags.isEmpty { tagFilters }
                if !waitingReviews.isEmpty { waitingReviewButton }
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack {
                            Color.clear.frame(height: 0).id("top")
                            if tab == .ideas { ideaList } else { inboxList }
                        }
                        .padding(.bottom, dockHeight)
                    }
                    .scrollIndicators(.hidden)
                    .task(id: savedLanding?.token) { await revealSaved(proxy) }
                    .onChange(of: scrollReset) { _, _ in proxy.scrollTo("top", anchor: .top) }
                    .onChange(of: earlierTimeProposal?.entryKey) { _, key in
                        if let key { proxy.scrollTo(EarlierFocus.proposal(key)) }
                    }
                }
            }
        }
    }

    private func finishCapture(_ destination: ApprovalDestination?, _ tag: UUID?) {
        guard capture != nil else { return }
        capture = nil
        if !reduceMotion, captureTileFrame != nil { tileLanding = UUID() }
        if let tag {
            selectDestination(.plan)
            selectTag(tag)
        } else if let destination {
            showSaved(destination, removeFilters: false)
        }
    }

    private func showSaved(_ value: ApprovalDestination, removeFilters: Bool) {
        var targets: [(id: UUID, tags: [UUID], category: Category?, part: String?, occurrence: String?)] = []
        for id in value.ids {
            if let entry = entries.first(where: { $0.key == id && EntryLifecycle($0).isActive }) {
                switch value.target {
                case .day(let date):
                    guard entry.kind == .plan, let day = entry.plannedDay,
                          calendar.isDate(date, inSameDayAs: day) else { continue }
                case .inbox: guard entry.kind == .plan, entry.plannedDay == nil else { continue }
                case .ideas: guard entry.kind == .idea else { continue }
                }
                targets.append((id, entry.tagKeys, entry.kind == .idea ? entry.category : nil,
                                daypartLabel(minutes: entry.minutes), nil))
            } else if case .day(let date) = value.target,
                      let rows = try? routineStore.occurrences(on: RoutineDay(date, calendar: calendar)),
                      let row = rows.first(where: { $0.routineID == id && $0.completedAt == nil && $0.skippedAt == nil }) {
                targets.append((id, row.spec.tagKeys, nil, daypartLabel(row), row.id))
            }
        }
        guard let first = targets.first else { return }
        let hiddenTag = targets.contains { !index.matches($0.tags, filter: activeTag?.key) }
        let hiddenCategory = category != nil && targets.contains { $0.category != nil && $0.category != category }
        if !removeFilters && (hiddenTag || hiddenCategory) {
            hiddenDestination = value
            return
        }
        if hiddenTag { filter = nil }
        if hiddenCategory { category = nil }
        showingHistory = false
        earlierTimeProposal = nil
        switch value.target {
        case .day(let date):
            tab = .plan
            selected = calendar.startOfDay(for: date)
            if let part = first.part { foldedParts.remove(foldKey(part, on: date)) }
        case .ideas: tab = .ideas
        case .inbox: tab = .inbox
        }
        savedLanding = SavedRowLanding(id: first.id, occurrenceID: first.occurrence)
    }

    @MainActor
    private func revealSaved(_ proxy: ScrollViewProxy) async {
        guard let request = savedLanding else { return }
        await Task.yield()
        guard !Task.isCancelled, request == savedLanding, scenePhase == .active else { return }
        proxy.scrollTo(request.id, anchor: .center)
        await Task.yield()
        guard !Task.isCancelled, request == savedLanding else { return }
        if request.occurrenceID == nil { rowFocus = request.id }
        wash = request
        do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
        if wash == request { wash = nil }
        if savedLanding == request { savedLanding = nil }
    }

    private func quickAddTask(on day: Date?, minutes: Int? = nil) {
        let draft = Entry("", day: day.map { calendar.startOfDay(for: $0) }, minutes: day == nil ? nil : minutes)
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
                           deleteTask: entry.kind == .plan ? { remove(entry, fromEditor: true) } : nil, referenceDay: today)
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
        savedLanding = nil
        wash = nil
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
    }

    private func addDayTask(_ date: Date) -> some View {
        icon("plus", label: "Add a task") { quickAddTask(on: date) }
            .accessibilityHint("Adds a task to the selected date")
            .accessibilityIdentifier("plan.addTask")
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

    /// The date line opens the planner's week, filter and routine shortcuts.
    @ViewBuilder
    private var dateMenuItems: some View {
        Section {
            if !calendar.isDate(openDay, inSameDayAs: today) {
                Button("Today", systemImage: "arrow.uturn.backward") { select(today) }
            }
            Button("Jump to date", systemImage: "calendar.badge.clock") {
                weekJumpDate = openDay
                showingWeekJump = true
            }
            Button("Previous week", systemImage: "chevron.backward") { moveWeek(-1) }
            Button("Next week", systemImage: "chevron.forward") { moveWeek(1) }
        }
        if !tags.isEmpty {
            Section("Filter") {
                tagMenuButton(nil)
                ForEach(tags, id: \.key) { tagMenuButton($0) }
                Button("Manage tags", systemImage: "tag") { sheet = .tags }
            }
        }
        weekActions
        planTools
    }

    private func tagMenuButton(_ tag: WeekTag?) -> some View {
        let selected = tag?.key == activeTag?.key
        let name = tag?.name ?? "All tags"
        return Button { selectTag(tag?.key) } label: {
            if selected { Label(name, systemImage: "checkmark") } else { Text(name) }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("plan.tag.\(tag?.key.uuidString ?? "all")")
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

    // MARK: - Today

    private struct TodayDaypart {
        static let order = ["Morning", "Afternoon", "Evening", "Anytime"]

        // Keep the next card above the outgoing one even when its list index changes.
        var layer: Double { Double((Self.order.firstIndex(of: label) ?? 0) + 1) }

        let label: String
        var tasks: [Entry] = []
        /// Routines still open in this part of the day.
        var routines: [RoutineOccurrence] = []
        var routineTotal = 0
        var routineDone = 0
    }

    private enum DoneItem: Identifiable {
        case task(Entry)
        case routine(RoutineOccurrence)

        var id: String {
            switch self {
            case .task(let entry): return "task-\(entry.key.uuidString)"
            case .routine(let occurrence): return "routine-\(occurrence.id)"
            }
        }
    }

    private typealias NextStart = (key: UUID, minutes: Int)

    // The scroll viewport begins below the controls. Only the last eight points
    // of the pinned band overlap its content, regardless of the safe area.
    private var viewportTopInset: CGFloat { TodayMetrics.controlSize - TodayMetrics.topBarLift }
    private var bandOverlap: CGFloat { 8 }

    private var todayPage: some View {
        let schedule = weekSchedule
        return GeometryReader { geometry in
            let safeTop = geometry.safeAreaInsets.top
            ZStack(alignment: .top) {
                Theme.todayCanvas.ignoresSafeArea()
                // The tall bleed at rest gives way to the solid band as the list scrolls, so no blue is left beside the cards.
                TodayBleed()
                    .opacity(1 - bandProgress)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .ignoresSafeArea()
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            Color.clear.frame(height: 0).id("top")
                                .onGeometryChange(for: Int.self) { geometry in
                                    // Twenty steps over the first 80 pt of scrolling keep the band in step with the finger
                                    // without re-rendering the screen on every frame.
                                    let offset = min(max(-geometry.frame(in: .named("planViewport")).minY, 0), 80)
                                    return Int((offset / 80 * 20).rounded())
                                } action: { step in
                                    withAnimation(.linear(duration: 0.08)) { bandProgress = Double(step) / 20 }
                                }
                            BlueHourPager(day: calendar.startOfDay(for: openDay), calendar: calendar, select: select) { date in
                                todayHeader(for: date, schedule: schedule)
                            } agenda: { date in
                                todayAgenda(for: date, schedule: schedule)
                            }
                        }
                        // Room for the last row to clear the dock, its fade and the Back to today pill.
                        .padding(.bottom, dockHeight + 64)
                    }
                    .coordinateSpace(name: "planViewport")
                    // Keep the scroll view's drawing and hit region below the fixed controls.
                    .clipped()
                    .padding(.top, viewportTopInset)
                    .scrollIndicators(.hidden)
                    .task(id: savedLanding?.token) { await revealSaved(proxy) }
                    .onChange(of: scrollReset) { _, _ in proxy.scrollTo("top", anchor: .top) }
                    .onChange(of: earlierTimeProposal?.entryKey) { _, key in
                        if let key { proxy.scrollTo(EarlierFocus.proposal(key)) }
                    }
                    .onChange(of: previewScroll) { _, target in
                        // "Afternoon" puts that card's top just under the pinned band; "Morning@0.35" places it
                        // 35% down the viewport, for a mid-scroll screenshot.
                        guard let target else { return }
                        let parts = target.split(separator: "@")
                        let anchor = parts.count > 1 ? Double(parts[1]) ?? 0.076 : 0.076
                        proxy.scrollTo("daypart.\(parts[0])", anchor: UnitPoint(x: 0.5, y: anchor))
                    }
                }
                // The scrim runs to the bottom edge of the screen, through the home indicator's safe area.
                TodayDockScrim(height: 162 + geometry.safeAreaInsets.bottom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea()
                TodayCompactBand(height: safeTop + viewportTopInset + bandOverlap)
                    .opacity(bandProgress)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .ignoresSafeArea()
                todayTopBar(compact: isDayHeaderScrolledAway)
                    .padding(.top, -TodayMetrics.topBarLift)
                    .accessibilitySortPriority(1)
            }
        }
        .task(id: RoutineDay(today, calendar: calendar).rawValue) {
            // Once per day: the greeting rises about 20 pt and its counts roll up from zero.
            let day = RoutineDay(today, calendar: calendar).rawValue
            guard greetingRevealDay != day else { return }
            greetingRevealDay = day
            greetingRevealed = false
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .timingCurve(0.16, 1, 0.3, 1, duration: 1.0)) {
                greetingRevealed = true
            }
        }
    }

    private func todayTopBar(compact: Bool) -> some View {
        WeekplanGlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                TodayGlassButton(systemImage: "magnifyingglass", label: "Search tasks") { sheet = .search }
                titleBlock(compact: compact)
                    .frame(maxWidth: .infinity)
                TodayGlassButton(systemImage: "gearshape", label: "Settings") { sheet = .settings }
            }
        }
        .frame(height: TodayMetrics.controlSize)
        .padding(.horizontal, TodayMetrics.sideInset)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// The centred title: the weekday small above the month and day in the display face. It looks the same on
    /// every day; on another day, tapping it returns to today, as the floating Back to today pill does.
    /// Touch and hold it for the planner shortcuts.
    private func titleBlock(compact: Bool) -> some View {
        let onToday = calendar.isDate(openDay, inSameDayAs: today)
        let weekday = openDay.formatted(.dateTime.weekday(.wide))
        let shortWeekday = openDay.formatted(.dateTime.weekday(.abbreviated))
        let monthDay = openDay.formatted(.dateTime.month(.wide).day())
        let remaining = tasks(on: openDay).count
        let left = remaining == 1 ? "1 task left" : "\(remaining) tasks left"
        let spoken = "\(weekday), \(monthDay)"
        return VStack(spacing: 1.25) {
            ViewThatFits(in: .horizontal) {
                Text(verbatim: compact ? "\(weekday) · \(left)" : weekday)
                Text(verbatim: compact ? "\(shortWeekday) · \(left)" : shortWeekday)
            }
            .font(.system(size: 13.75, weight: .semibold))
            // Muted, but kept at 4.5:1 on the solid cobalt band.
            .foregroundStyle(.white.opacity(0.92))
            .monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText())
            .lineLimit(1)
            Text(verbatim: monthDay)
                .font(Theme.dateTitle(size: 21.25))
                .tracking(-0.25)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.9)
        }
        .frame(minHeight: TodayMetrics.controlSize)
        .contentShape(Rectangle())
        .onTapGesture {
            if !onToday { select(today) } else if compact { scrollReset += 1 }
        }
        .contextMenu { dateMenuItems }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityValue(compact ? left : "")
        .accessibilityAddTraits(.isHeader)
        .accessibilityHint(onToday ? "Touch and hold for week, filter and routine shortcuts" : "Returns to today")
        .accessibilityAction { if !onToday { select(today) } else if compact { scrollReset += 1 } }
        .accessibilityActions { titleActions }
        .accessibilityIdentifier(compact ? "plan.collapsedHeader" : "plan.openDay.title")
        .accessibilityShowsLargeContentViewer { Text(spoken) }
    }

    /// While another day is open, a floating glass pill above the tab bar returns to today.
    private var backToTodayPill: some View {
        Button { select(today) } label: {
            HStack(spacing: 7.5) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 15, weight: .semibold))
                Text("Back to today")
                    .font(.system(size: 16.25, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.leading, 16)
            .padding(.trailing, 20)
            .frame(height: 44)
            .contentShape(Capsule())
            .weekplanGlass(in: Capsule(), fallback: Theme.todaySolidControl,
                           tint: Color(red: 16 / 255, green: 16 / 255, blue: 22 / 255).opacity(0.5))
        }
        .buttonStyle(TodayPressStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel("Back to today")
        .accessibilityIdentifier("plan.returnToday")
        .accessibilityShowsLargeContentViewer { Label("Back to today", systemImage: "arrow.uturn.backward") }
    }

    /// VoiceOver actions on the title, matching the main items of its context menu.
    @ViewBuilder
    private var titleActions: some View {
        Button("Jump to date") {
            weekJumpDate = openDay
            showingWeekJump = true
        }
        Button("Previous week") { moveWeek(-1) }
        Button("Next week") { moveWeek(1) }
        Button(calendar.isDate(openDay, inSameDayAs: today) ? "Today’s routines" : "Routines for this day") {
            sheet = .routineFocus(openDay)
        }
        Button("Tags") { sheet = .tags }
        Button("History") {
            earlierTimeProposal = nil
            showingHistory = true
        }
    }
    private func todayStrip(for date: Date, schedule: [Date: [Entry]], slim: Bool) -> some View {
        TodayWeekStrip(days: weekDays(for: date, schedule: schedule), slim: slim, select: select)
            .simultaneousGesture(weekPagingGesture)
            .accessibilityLabel("Week dates")
            .accessibilityIdentifier("plan.dateRail")
            .accessibilityAction(named: Text("Previous week")) { moveWeek(-1) }
            .accessibilityAction(named: Text("Next week")) { moveWeek(1) }
    }

    private func weekDays(for date: Date, schedule: [Date: [Entry]]) -> [TodayWeekDay] {
        PlanningWeek(calendar: calendar, selected: date).days.map { day in
            TodayWeekDay(date: day, planned: schedule[day]?.count ?? 0,
                         isToday: calendar.isDate(day, inSameDayAs: today),
                         isSelected: calendar.isDate(day, inSameDayAs: date))
        }
    }

    private func filterChip(_ tag: WeekTag) -> some View {
        Button { selectTag(nil) } label: {
            HStack(spacing: 10) {
                Text(tag.name)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .foregroundStyle(.white)
            .padding(.leading, 19)
            .padding(.trailing, 14)
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .weekplanGlass(in: Capsule(), fallback: Theme.todaySolidControl)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel("Filtered by \(tag.name)")
        .accessibilityHint("Removes the filter")
        .accessibilityIdentifier("plan.tag.clear")
    }

    private func todayHeader(for date: Date, schedule: [Date: [Entry]]) -> some View {
        TimelineView(.everyMinute) { context in
            greeting(for: date, planned: schedule[date, default: []], now: todayNow(context.date))
                .visualEffect { [line = bandOverlap] content, geometry in
                    // A one-line greeting needs a shorter fade to stay fully visible at rest.
                    let bottom = geometry.frame(in: .scrollView(axis: .vertical)).maxY
                    let fade = min(40, max(1, geometry.size.height))
                    return content.opacity(min(max((bottom - line) / fade, 0), 1))
                }
                .padding(.top, 17.5)
                .padding(.horizontal, TodayMetrics.sideInset)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.openDay.header")
    }
    private func greeting(for date: Date, planned: [Entry], now: Date) -> some View {
        let occurrences = (try? routineResult(on: date).get()) ?? []
        let pieces = greetingPieces(for: date, planned: planned, routines: occurrences, now: now)
        let done = planned.filter { EntryLifecycle($0).isComplete }.count
        let total = planned.count
        let progress = total == 0 ? "No tasks"
            : total == 1 ? "\(done) of 1 task completed" : "\(done) of \(total) tasks completed"
        // Before the first-open reveal, the counts read zero so they roll up to their values.
        let shown = greetingRevealed ? pieces : pieces.map { piece -> GreetingPiece in
            guard case .strong(let words, let symbol?) = piece else { return piece }
            let digits = words.prefix { $0.isNumber }
            return .strong("0" + words.dropFirst(digits.count), symbol: symbol)
        }
        return TodayText.greeting(shown, wraps: dynamicTypeSize.isAccessibilitySize)
            .font(.system(size: greetingSize, weight: .semibold))
            .tracking(-0.5)
            .lineSpacing(1)
            .contentTransition(reduceMotion ? .opacity : .numericText())
            // Centred under the centred title; the cards below stay left-aligned.
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .center)
            .offset(y: greetingRevealed || reduceMotion ? 0 : 20)
            .opacity(greetingRevealed ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(TodayText.plain(pieces))
            .accessibilityValue(progress)
            .accessibilityIdentifier("plan.openDay.progress")
    }

    private func greetingPieces(for date: Date, planned: [Entry], routines: [RoutineOccurrence],
                                now: Date) -> [GreetingPiece] {
        let start = calendar.startOfDay(for: today)
        let offset = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        let openTasks = planned.filter { EntryLifecycle($0).isActive }.count
        let doneTasks = planned.count - openTasks
        let openRoutines = routines.filter { $0.completedAt == nil && $0.skippedAt == nil }.count
        let doneRoutines = routines.filter { $0.completedAt != nil }.count
        let overdue = offset == 0 ? overdueTasks.filter { EntryLifecycle($0).isActive }.count : 0
        let anyDone = doneTasks + doneRoutines > 0
        let past = offset < 0

        var items: [GreetingPiece] = []
        if openTasks > 0 {
            let noun = openTasks == 1 ? "task" : "tasks"
            items.append(.strong(activeTag.map { "\(openTasks) \($0.name) \(noun)" } ?? "\(openTasks) \(noun)", symbol: "circle"))
        }
        if openRoutines > 0 {
            items.append(.strong(openRoutines == 1 ? "1 routine" : "\(openRoutines) routines", symbol: "repeat"))
        }

        let lead: String
        switch offset {
        case 0:
            let hour = calendar.component(.hour, from: now)
            lead = hour < 12 ? "Good morning." : hour < 17 ? "Good afternoon." : "Good evening."
        case 1: lead = "Tomorrow."
        case -1: lead = "Yesterday."
        case 2...: lead = "In \(TodayText.spelled(offset)) days."
        default:
            let words = TodayText.spelled(-offset)
            lead = words.prefix(1).uppercased() + words.dropFirst() + " days ago."
        }

        if items.isEmpty && overdue == 0 {
            if anyDone {
                return [.quiet(lead), .lineBreak, .strong(past ? "Everything was done." : "Everything is done.")]
            }
            return [.quiet(lead + " "), .strong(past ? "Nothing was planned." : "Nothing planned yet.")]
        }
        var pieces: [GreetingPiece] = [.quiet(lead + (past ? " You had" : " You have")), .lineBreak]
        if overdue > 0 {
            for (position, item) in items.enumerated() {
                if position > 0 { pieces.append(.quiet(", ")) }
                pieces.append(item)
            }
            if !items.isEmpty { pieces += [.lineBreak, .quiet("and ")] }
            pieces += [.overdue("\(overdue) overdue"), .quiet(".")]
            return pieces
        }
        for (position, item) in items.enumerated() {
            if position > 0 { pieces.append(.quiet(" and ")) }
            pieces.append(item)
        }
        let suffix: String
        if past {
            suffix = " left."
        } else if offset > 0 {
            suffix = " planned."
        } else if anyDone {
            suffix = openRoutines > 0 ? " left." : " left today."
        } else {
            suffix = " today."
        }
        pieces.append(.quiet(suffix))
        return pieces
    }

    private var agendaTransition: AnyTransition {
        .asymmetric(insertion: .opacity, removal: .identity)
    }

    private func todayAgenda(for date: Date, schedule: [Date: [Entry]]) -> some View {
        let pinLine = bandOverlap
        return VStack(alignment: .leading, spacing: 0) {
            todayStrip(for: date, schedule: schedule, slim: false)
                .onGeometryChange(for: Bool.self) { geometry in
                    geometry.frame(in: .named("planViewport")).minY < pinLine
                } action: { scrolledAway in
                    guard calendar.isDate(date, inSameDayAs: openDay) else { return }
                    withAnimation(TodayMotion.header(reduceMotion)) { isDayHeaderScrolledAway = scrolledAway }
                }
                // The strip fades out as it reaches the band, so it never shows half covered.
                .visualEffect { content, geometry in
                    let top = geometry.frame(in: .scrollView(axis: .vertical)).minY
                    return content.opacity(min(max((top - pinLine) / 28, 0), 1))
                }
                .padding(.horizontal, TodayMetrics.sideInset)
                .padding(.top, 17)
            if let activeTag {
                filterChip(activeTag)
                    .visualEffect { content, geometry in
                        let top = geometry.frame(in: .scrollView(axis: .vertical)).minY
                        return content.opacity(min(max((top - pinLine) / 28, 0), 1))
                    }
                    .padding(.horizontal, TodayMetrics.sideInset)
                    .padding(.top, 14)
            }
            TimelineView(.everyMinute) { context in
                todayList(for: date, planned: schedule[date, default: []], now: todayNow(context.date))
            }
            .padding(.horizontal, TodayMetrics.sideInset)
            .padding(.top, activeTag == nil ? 20 : 16)
        }
    }
    @ViewBuilder
    private func todayList(for date: Date, planned: [Entry], now: Date) -> some View {
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let routines = routineResult(on: date)
        let occurrences = (try? routines.get()) ?? []
        let routinesFailed = (try? routines.get()) == nil
        let parts = dayparts(on: date, planned: planned, routines: occurrences)
        let overdue = isToday ? overdueTasks : []
        let done = doneItems(on: date, planned: planned, routines: occurrences)
        let next = nextStart(in: planned, on: date, now: now)
        let lastMinutes = (parts.flatMap(\.tasks).filter { EntryLifecycle($0).isActive }.compactMap(\.minutes)
            + parts.flatMap(\.routines).compactMap(\.slot.minutes)).max()
        // The dashed row speaks for the whole day, so it stays hidden while a filter leaves tasks out.
        let dayEnd = activeTag == nil && date >= calendar.startOfDay(for: today) ? lastMinutes : nil
        VStack(alignment: .leading, spacing: TodayMetrics.cardSpacing) {
            if !waitingReviews.isEmpty {
                TodayCard { waitingReviewButton }
            }
            if routinesFailed {
                TodayCard { routineErrorRow(on: date) }
            }
            if !overdue.isEmpty {
                fromEarlierCard(overdue, on: date)
            }
            // Once the check has held, remove the old card in place. The remaining
            // cards still animate their layout without passing through its labels.
            ForEach(Array(parts.enumerated()), id: \.element.label) { position, part in
                daypartCard(part, on: date, next: next, now: now, addsTask: position == 0,
                            dayEnd: dayEnd.flatMap { daypartLabel(minutes: $0) == part.label ? $0 : nil })
                    .zIndex(part.layer)
                    .transition(agendaTransition)
            }
            if parts.isEmpty {
                TodayCard { todayAddRow(on: date) }
                    .zIndex(Double(TodayDaypart.order.count + 1))
                    .transition(agendaTransition)
            }
            if planned.isEmpty && occurrences.isEmpty && overdue.isEmpty {
                emptyHint
            }
            if !done.isEmpty {
                doneCard(done, on: date)
                    .zIndex(Double(TodayDaypart.order.count + 2))
                    .transition(agendaTransition)
            }
        }
    }

    private var emptyHint: some View {
        Text(activeTag.map { "No \($0.name) tasks on this day." } ?? "Or tell \(PebbleCharacter.displayName) what’s coming up.")
            .font(.subheadline)
            .foregroundStyle(Theme.todayDim)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, TodayMetrics.leadingColumn)
            .padding(.trailing, TodayMetrics.rowInset)
            .padding(.top, 2)
            .accessibilityIdentifier("plan.openDay.empty")
    }

    private func routineResult(on date: Date) -> Result<[RoutineOccurrence], Error> {
        // Reading each record's mutation marker makes routine edits refresh Today.
        _ = (routineDefinitions.count, routineRevisions.map(\.key), routineRecords.map(\.mutationID))
        let catalog = index
        let filterKey = activeTag?.key
        return Result {
            try routineStore.occurrences(on: RoutineDay(date, calendar: calendar)).filter {
                $0.isScheduled && catalog.matches($0.spec.tagKeys, filter: filterKey)
            }
        }
    }

    private var overdueTasks: [Entry] {
        let start = calendar.startOfDay(for: today)
        return displayedTasks
            .filter { entry in entry.plannedDay.map { calendar.startOfDay(for: $0) < start } ?? false }
            .sorted { first, second in
                let a = calendar.startOfDay(for: first.plannedDay ?? start)
                let b = calendar.startOfDay(for: second.plannedDay ?? start)
                if a != b { return a > b }
                return (first.minutes ?? 1440, first.created) < (second.minutes ?? 1440, second.created)
            }
    }

    private func keepsTaskInPlace(_ entry: Entry) -> Bool {
        savingTask == entry.key || isFinishing(entry)
    }

    private func isFinishing(_ entry: Entry) -> Bool {
        guard let stamp = finishingRows[entry.key] else { return false }
        return entry.completedAt == stamp
    }

    private func daypartLabel(minutes: Int?) -> String {
        guard let minutes else { return "Anytime" }
        if minutes < 12 * 60 { return "Morning" }
        if minutes < 17 * 60 { return "Afternoon" }
        return "Evening"
    }

    private func daypartLabel(_ occurrence: RoutineOccurrence) -> String {
        if let minutes = occurrence.slot.minutes { return daypartLabel(minutes: minutes) }
        switch occurrence.slot.daypart {
        case .morning: return "Morning"
        case .afternoon: return "Afternoon"
        case .evening, .beforeBed: return "Evening"
        case .anytime: return "Anytime"
        }
    }

    private func dayparts(on date: Date, planned: [Entry], routines: [RoutineOccurrence]) -> [TodayDaypart] {
        let order = TodayDaypart.order
        var parts = Dictionary(uniqueKeysWithValues: order.map { ($0, TodayDaypart(label: $0)) })
        // A task that was just checked keeps its place until the check has settled.
        let visible = planned
            .filter { EntryLifecycle($0).isActive || keepsTaskInPlace($0) }
            .sorted { ($0.minutes ?? 1440, $0.created) < ($1.minutes ?? 1440, $1.created) }
        for entry in visible { parts[daypartLabel(minutes: entry.minutes)]?.tasks.append(entry) }
        for current in routines where current.skippedAt == nil {
            // SwiftData can publish the new next step before toggle returns its receipt.
            // Keep the previous row intact until the check and the receipt are ready together.
            let occurrence = savingRoutine.flatMap { $0.id == current.id ? $0 : nil } ?? current
            let label = daypartLabel(occurrence)
            parts[label]?.routineTotal += 1
            if occurrence.completedAt == nil || heldMark(occurrence) != nil {
                parts[label]?.routines.append(occurrence)
            }
            if occurrence.completedAt != nil { parts[label]?.routineDone += 1 }
        }
        // A part of the day with nothing left disappears.
        return order.compactMap { parts[$0] }.filter { !$0.tasks.isEmpty || !$0.routines.isEmpty }
    }

    private func doneItems(on date: Date, planned: [Entry], routines: [RoutineOccurrence]) -> [DoneItem] {
        var tasks = planned.filter { EntryLifecycle($0).isComplete && !keepsTaskInPlace($0) }
        if calendar.isDate(date, inSameDayAs: today) {
            // Tasks from other days that were finished today join Done today.
            tasks += entries.filter { entry in
                entry.kind == .plan && entry.archivedAt == nil && !keepsTaskInPlace(entry) &&
                    entry.plannedDay.map { calendar.isDate($0, inSameDayAs: date) } != true &&
                    index.matches(entry.tagKeys, filter: activeTag?.key) &&
                    entry.completedAt.map { calendar.isDate($0, inSameDayAs: completionDay) } == true
            }
        }
        tasks.sort { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        return tasks.map(DoneItem.task) + routines.filter { $0.completedAt != nil && heldMark($0) == nil }.map(DoneItem.routine)
    }

    /// The next timed task on today, and how many minutes until it starts.
    private func nextStart(in planned: [Entry], on date: Date, now: Date) -> NextStart? {
        guard calendar.isDate(date, inSameDayAs: today) else { return nil }
        let day = RoutineDay(date, calendar: calendar)
        return planned.compactMap { entry -> (UUID, Date)? in
            guard EntryLifecycle(entry).isActive, let minutes = entry.minutes,
                  let start = day.instant(at: minutes, in: calendar), start > now else { return nil }
            return (entry.key, start)
        }
        .min { $0.1 < $1.1 }
        .map { (key: $0.0, minutes: Int(($0.1.timeIntervalSince(now) / 60).rounded(.up))) }
    }

    private func foldKey(_ label: String, on date: Date) -> String {
        "\(RoutineDay(date, calendar: calendar).rawValue)|\(activeTag?.key.uuidString ?? "all")|\(label)"
    }

    /// Lets a screenshot scroll a card to just below the pinned header.
    private func scrollMarker(_ id: String) -> some View {
        Color.clear
            .frame(height: 1)
            .id(id)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// A folded card's short summary: "2 tasks and 1 routine, from 1:00 PM". Numbers and time white, joining words grey.
    private func foldSummary(tasks: Int, routines: Int, from minutes: Int?, on date: Date) -> (text: Text, spoken: String) {
        var parts: [(Int, String)] = []
        if tasks > 0 || routines == 0 { parts.append((tasks, tasks == 1 ? "task" : "tasks")) }
        if routines > 0 { parts.append((routines, routines == 1 ? "routine" : "routines")) }
        let strong = { (words: String) in Text(verbatim: words).fontWeight(.medium).foregroundStyle(.white.opacity(0.9)) }
        let quiet = { (words: String) in Text(verbatim: words).foregroundStyle(Theme.todayDim) }
        var text = Text(verbatim: "")
        var spoken: [String] = []
        for (position, part) in parts.enumerated() {
            if position > 0 { text = text + quiet(" and ") }
            text = text + strong("\(part.0)") + quiet(" \(part.1)")
            spoken.append("\(part.0) \(part.1)")
        }
        var sentence = spoken.joined(separator: " and ")
        if let minutes {
            let time = clockLabel(minutes, on: date, calendar: calendar)
            text = text + quiet(", from ") + strong(time)
            sentence += ", from \(time)"
        }
        return (text, sentence)
    }

    private func cardHeader(_ label: String, key: String, tasks: Int, routines: Int, from: Int? = nil,
                            on date: Date) -> some View {
        let folded = foldedParts.contains(key)
        let summary = foldSummary(tasks: tasks, routines: routines, from: from, on: date)
        return Button {
            withAnimation(TodayMotion.settle(reduceMotion)) {
                if folded { foldedParts.remove(key) } else { foldedParts.insert(key) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(LocalizedStringKey(label))
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.92))
                    .layoutPriority(1)
                Spacer(minLength: 8)
                if folded {
                    summary.text
                        .font(.subheadline)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(x: 10)))
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.todayDim)
                    .rotationEffect(.degrees(folded ? -90 : 0))
            }
            .padding(.horizontal, TodayMetrics.rowInset)
            .frame(minHeight: TodayMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(TodayPressStyle(scale: 0.98))
        .accessibilityLabel(Text(LocalizedStringKey(label)))
        .accessibilityValue(folded ? "Collapsed, \(summary.spoken)" : "Expanded, \(summary.spoken)")
        .accessibilityHint(folded ? Text("Shows this part of the day") : Text("Hides this part of the day"))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("plan.agenda.group.\(label.lowercased().replacingOccurrences(of: " ", with: "."))")
    }

    private func daypartCard(_ part: TodayDaypart, on date: Date, next: NextStart?, now: Date, addsTask: Bool,
                             dayEnd: Int?) -> some View {
        let key = foldKey(part.label, on: date)
        let folded = foldedParts.contains(key)
        let aggregate = part.routineTotal > 3 && !part.routines.isEmpty
        let leadsWithRoutines = aggregate || !part.routines.isEmpty
        let open = part.tasks.filter { EntryLifecycle($0).isActive }
        let from = (open.compactMap(\.minutes) + part.routines.compactMap(\.slot.minutes)).min()
        return TodayCard {
            cardHeader(part.label, key: key, tasks: open.count, routines: part.routineTotal - part.routineDone, from: from, on: date)
            if !folded {
                Group {
                    if aggregate {
                        let target = part.routines.first { $0.id == savedLanding?.occurrenceID }?.routineID
                        routineSummaryRow(part, on: date)
                            .background { if let target { Color.clear.id(target) } }
                            .modifier(SavedRowWash(landing: wash, id: target))
                    } else {
                        ForEach(Array(part.routines.enumerated()), id: \.element.id) { position, occurrence in
                            routineRow(occurrence, on: date, separated: position > 0)
                                .background {
                                    if savedLanding?.occurrenceID == occurrence.id { Color.clear.id(occurrence.routineID) }
                                }
                                .modifier(SavedRowWash(landing: wash, id: wash?.occurrenceID == occurrence.id ? occurrence.routineID : nil))
                        }
                    }
                    ForEach(Array(part.tasks.enumerated()), id: \.element.key) { position, entry in
                        todayTaskRow(entry, next: next, now: now, separated: position > 0 || leadsWithRoutines)
                            .id(entry.key)
                            .modifier(SavedRowWash(landing: wash, id: entry.key))
                            .transition(.opacity)
                    }
                    // Keep a local slot in each card so Add is revealed below
                    // the tasks as the card grows, never over a moving task title.
                    VStack(spacing: 0) {
                        if addsTask {
                            VStack(spacing: 0) {
                                Line().padding(.leading, TodayMetrics.leadingColumn)
                                todayAddRow(on: date)
                            }
                            .transition(agendaTransition)
                        }
                    }
                    .clipped()
                    .contentShape(.interaction, Rectangle())
                    if let dayEnd {
                        TodayDayEndRow(time: clockLabel(dayEnd, on: date, calendar: calendar)) {
                            // Suggest the next half hour after the day's last time, no earlier than 6:00 PM.
                            let next = min(max(18 * 60, (dayEnd / 30 + 1) * 30), 23 * 60 + 30)
                            quickAddTask(on: date, minutes: next)
                        }
                    }
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -10)))
            }
        }
        .background(alignment: .top) { scrollMarker("daypart.\(part.label)") }
    }

    private func leadingCircle(completed: Bool) -> some View {
        let size: CGFloat = dynamicTypeSize.isAccessibilitySize ? 30 : 25
        return TodayCircle(completed: completed, size: size)
            .frame(width: max(27.5, size))
            .padding(.leading, TodayMetrics.rowInset)
            .frame(width: TodayMetrics.leadingColumn, alignment: .leading)
            .frame(minHeight: TodayMetrics.rowHeight)
            .contentShape(Rectangle())
    }

    private func todayCompletionButton(_ entry: Entry) -> some View {
        CompletionButton(key: entry.key.uuidString, presses: completionPresses) {
            finishTaskRow(entry)
        } label: {
            leadingCircle(completed: isFinishing(entry))
        }
        .accessibilityLabel(isFinishing(entry) ? "Reopen \(entry.title)" : "Mark \(entry.title) done")
        .accessibilityValue(isFinishing(entry) ? "Done" : "Not done")
        .accessibilityIdentifier("plan.task.toggle.\(entry.key.uuidString)")
    }

    /// An undone task whose start has passed stays in place, dimmed. It never turns red.
    private func hasPassed(_ entry: Entry, now: Date) -> Bool {
        guard EntryLifecycle(entry).isActive, let minutes = entry.minutes, let day = entry.plannedDay,
              let start = RoutineDay(day, calendar: calendar).instant(at: minutes, in: calendar) else { return false }
        return start < now
    }

    private func todayTaskRow(_ entry: Entry, next: NextStart?, now: Date, separated: Bool) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let startsIn = next?.key == entry.key ? next?.minutes : nil
        let past = hasPassed(entry, now: now)
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        return VStack(alignment: .leading, spacing: 0) {
            if separated { Line().padding(.leading, TodayMetrics.leadingColumn) }
            SwipeRow(leading: isFinishing(entry) ? "Reopen" : "Done", toggle: { finishTaskRow(entry) },
                     delete: { confirmDelete(entry) }, trailing: "Reschedule", rowBackground: Theme.todayCard,
                     dayAction: { offerMove(entry) }) {
                HStack(alignment: large ? .top : .center, spacing: 0) {
                    todayCompletionButton(entry)
                    layout {
                        Button {
                            earlierTimeProposal = nil
                            sheet = .edit(entry)
                        } label: {
                            todayTaskDetails(entry, startsIn: startsIn, past: past)
                        }
                        .accessibilityLabel(entry.title)
                        .accessibilityValue(spokenDetails(entry, startsIn: startsIn))
                        .accessibilityHint("Edit task")
                        .accessibilityFocused($rowFocus, equals: entry.key)
                        .contextMenu { taskActions(entry) }
                        .accessibilityActions { taskActions(entry) }

                        if let minutes = entry.minutes {
                            todayTaskTime(entry, minutes: minutes, isNext: startsIn != nil, past: past)
                        } else if isMissedTask(entry) {
                            todayMissedTime(entry, label: "Replan", isNext: false)
                        }
                    }
                    .padding(.trailing, TodayMetrics.rowInset)
                }
            }
            if let proposal = earlierTimeProposal, proposal.entryKey == entry.key {
                earlierTimePanel(proposal, leading: TodayMetrics.leadingColumn)
                    .padding(.trailing, TodayMetrics.rowInset)
                    .id(EarlierFocus.proposal(entry.key))
                    .transition(.opacity)
            }
        }
    }

    private func todayTaskDetails(_ entry: Entry, startsIn: Int?, past: Bool = false) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let complete = isFinishing(entry)
        return VStack(alignment: .leading, spacing: 1.5) {
            Text(entry.title)
                .font(.body)
                .tracking(-0.2)
                // A ticked task shows a strikethrough while it holds its place.
                .modifier(CompletionTitle(checked: complete))
                .foregroundStyle(complete ? Theme.todayDim : past ? Color.white.opacity(0.6) : Color.white)
                .lineLimit(large ? nil : 1)
                .fixedSize(horizontal: false, vertical: large)
            if let meta = taskMeta(entry, startsIn: startsIn, quiet: past ? .white.opacity(0.48) : Theme.todayDim) {
                meta
                    .font(.footnote)
                    .lineLimit(large ? nil : 1)
                    .fixedSize(horizontal: false, vertical: large)
            }
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// Tag word, repeat and, for the next task, "in N min". Tags the active filter already states are left out.
    private func taskMeta(_ entry: Entry, startsIn: Int?, quiet: Color = Theme.todayDim) -> Text? {
        var words: [Text] = []
        let shown = index.direct(entry).filter { $0.key != activeTag?.key }
        if let first = shown.first {
            let name = shown.count > 1 ? "\(first.name) +\(shown.count - 1)" : first.name
            words.append(Text(verbatim: name).foregroundStyle(quiet))
        }
        if let rule = entry.repeatRule.flatMap(TaskRepeatRule.init(rawValue:)) {
            words.append(Text(verbatim: rule.title).foregroundStyle(quiet))
        }
        if let startsIn {
            words.append(Text(verbatim: TodayText.startsIn(startsIn)).fontWeight(.semibold)
                .foregroundStyle(.white.opacity(0.92)))
        }
        guard let first = words.first else { return nil }
        return words.dropFirst().reduce(first) { $0 + Text(verbatim: " · ").foregroundStyle(quiet) + $1 }
    }

    private func spokenDetails(_ entry: Entry, startsIn: Int?) -> String {
        var parts: [String] = []
        if let minutes = entry.minutes {
            parts.append(clockLabel(minutes, on: entry.plannedDay ?? openDay, calendar: calendar))
        }
        if let startsIn { parts.append(TodayText.spokenStartsIn(startsIn) + ", next") }
        let names = index.direct(entry).map(\.name)
        if !names.isEmpty { parts.append(names.joined(separator: ", ")) }
        if let rule = entry.repeatRule.flatMap(TaskRepeatRule.init(rawValue:)) { parts.append("Repeats \(rule.title)") }
        if entry.isDailyPriority(calendar: calendar) { parts.append("Priority") }
        return parts.joined(separator: ". ")
    }

    @ViewBuilder
    private func todayTaskTime(_ entry: Entry, minutes: Int, isNext: Bool, past: Bool = false) -> some View {
        let time = clockLabel(minutes, on: entry.plannedDay ?? openDay, calendar: calendar)
        let expanded = earlierTimeProposal?.entryKey == entry.key
        if isMissedTask(entry) {
            todayMissedTime(entry, label: time, isNext: isNext, past: past)
        } else if RoutineAvailability.canSuggestEarlierStart(for: entry) {
            Button { toggleEarlierTime(for: entry) } label: {
                todayTimeLabel(time, isNext: isNext, past: past)
            }
            .accessibilityLabel("Suggest earlier time for \(entry.title)")
            .accessibilityValue(time)
            .accessibilityHint(expanded ? "Close the earlier time options" : "Check for an earlier time in Weekplan")
            .accessibilityIdentifier("plan.task.time.\(entry.key.uuidString)")
            .accessibilityFocused($earlierFocus, equals: .time(entry.key))
            .fixedSize()
        } else {
            todayTimeLabel(time, isNext: isNext, past: past)
                .fixedSize()
                .accessibilityHidden(true)
        }
    }

    private func todayTimeLabel(_ time: String, isNext: Bool, past: Bool = false) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        return Text(verbatim: time)
            .font(isNext ? .subheadline.weight(.semibold) : .subheadline)
            .monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: true))
            .foregroundStyle(isNext ? Theme.nextBlue : past ? Color.white.opacity(0.48) : Theme.todayDim)
            .lineLimit(1)
            .frame(minWidth: 44, minHeight: large ? 30 : 44, alignment: large ? .leading : .trailing)
            .contentShape(Rectangle())
    }

    private func todayMissedTime(_ entry: Entry, label: String, isNext: Bool, past: Bool = false) -> some View {
        Menu {
            missedTaskActions(entry)
        } label: {
            todayTimeLabel(label, isNext: isNext, past: past)
        }
        .fixedSize()
        .accessibilityLabel("Replan \(entry.title)")
        .accessibilityValue(entry.minutes == nil ? "No start time" : label)
        .accessibilityHint("Choose a new start time or move this task to Inbox")
        .accessibilityIdentifier("plan.task.replan.\(entry.key.uuidString)")
    }

    private func todayAddRow(on date: Date) -> some View {
        Button { quickAddTask(on: date) } label: {
            HStack(spacing: 0) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .regular))
                    .frame(width: 27.5)
                    .padding(.leading, TodayMetrics.rowInset)
                    .frame(width: TodayMetrics.leadingColumn, alignment: .leading)
                    .accessibilityHidden(true)
                Text("Add task")
                    .font(.callout.weight(.medium))
            }
            .foregroundStyle(.white.opacity(0.66))
            .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(TodayPressStyle())
        .accessibilityLabel("Add a task")
        .accessibilityHint("Adds a task to \(date.formatted(.dateTime.weekday(.wide).month(.wide).day()))")
    }

    private func routineErrorRow(on date: Date) -> some View {
        Button { sheet = .routineFocus(date) } label: {
            Label("Couldn’t load routines. Try again.", systemImage: "exclamationmark.circle")
                .font(.subheadline)
                .foregroundStyle(.white)
                .padding(.horizontal, TodayMetrics.rowInset)
                .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
    }

    // MARK: From earlier

    private func fromEarlierCard(_ tasks: [Entry], on date: Date) -> some View {
        let key = foldKey("From earlier", on: date)
        return TodayCard {
            cardHeader("From earlier", key: key, tasks: tasks.filter { EntryLifecycle($0).isActive }.count, routines: 0, on: date)
            if !foldedParts.contains(key) {
                ForEach(Array(tasks.enumerated()), id: \.element.key) { position, entry in
                    overdueRow(entry, separated: position > 0)
                }
            }
        }
    }

    private func overdueRow(_ entry: Entry, separated: Bool) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
        let due = entry.plannedDay.map(overdueDayLabel) ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            if separated { Line().padding(.leading, TodayMetrics.leadingColumn) }
            SwipeRow(leading: isFinishing(entry) ? "Reopen" : "Done", toggle: { finishTaskRow(entry) },
                     delete: { confirmDelete(entry) }, trailing: "Reschedule", rowBackground: Theme.todayCard,
                     dayAction: { offerMove(entry) }) {
                HStack(alignment: large ? .top : .center, spacing: 0) {
                    todayCompletionButton(entry)
                    layout {
                        Button {
                            earlierTimeProposal = nil
                            sheet = .edit(entry)
                        } label: {
                            overdueDetails(entry, due: due)
                        }
                        .accessibilityLabel(entry.title)
                        .accessibilityValue(([index.direct(entry).map(\.name).joined(separator: ", "), "From \(due)"]
                            .filter { !$0.isEmpty }).joined(separator: ". "))
                        .accessibilityHint("Edit task")
                        .accessibilityFocused($rowFocus, equals: entry.key)
                        .contextMenu { taskActions(entry) }
                        .accessibilityActions { taskActions(entry) }
                        rescheduleControl(entry)
                    }
                    .padding(.trailing, 10)
                }
            }
        }
    }

    private func overdueDetails(_ entry: Entry, due: String) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let shown = index.direct(entry).filter { $0.key != activeTag?.key }
        let dueText = Text(verbatim: due).foregroundStyle(Theme.overdueRed)
        let meta = shown.first.map { first in
            Text(verbatim: shown.count > 1 ? "\(first.name) +\(shown.count - 1)" : first.name).foregroundStyle(Theme.todayDim)
                + Text(verbatim: " · ").foregroundStyle(Theme.todayDim) + dueText
        } ?? dueText
        return VStack(alignment: .leading, spacing: 1.5) {
            Text(entry.title)
                .font(.body)
                .tracking(-0.2)
                .foregroundStyle(.white)
                .lineLimit(large ? nil : 1)
                .fixedSize(horizontal: false, vertical: large)
                .modifier(CompletionTitle(checked: isFinishing(entry)))
            meta
                .font(.footnote)
                .lineLimit(large ? nil : 1)
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func overdueDayLabel(_ day: Date) -> String {
        let start = calendar.startOfDay(for: today)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: start).day ?? 0
        if days == 1 { return "Yesterday" }
        if days < 7 { return day.formatted(.dateTime.weekday(.wide)) }
        if calendar.isDate(day, equalTo: today, toGranularity: .year) {
            return day.formatted(.dateTime.month(.abbreviated).day())
        }
        return day.formatted(.dateTime.month(.abbreviated).day().year())
    }

    @ViewBuilder
    private func rescheduleControl(_ entry: Entry) -> some View {
        let label = Text("Reschedule")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.92))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minHeight: 35)
            .modifier(TodayControlSurface(shape: Capsule()))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        Group {
            if isMissedTask(entry) {
                Menu {
                    Button("Today", systemImage: "sun.max") {
                        _ = replan(entry, day: today, minutes: nil, message: "Moved to today")
                    }
                    missedTaskActions(entry)
                    Button("Pick a date…", systemImage: "calendar") { offerMove(entry) }
                } label: { label }
            } else {
                // Repeating tasks move in their editor.
                Button { sheet = .edit(entry) } label: { label }
            }
        }
        .fixedSize()
        .accessibilityLabel("Reschedule \(entry.title)")
        .accessibilityIdentifier("plan.earlier.reschedule.\(entry.key.uuidString)")
    }

    // MARK: Routines

    /// The words after a routine's progress bar: the next step, the first step, or its repeat.
    private func routineMeta(_ occurrence: RoutineOccurrence) -> String {
        let steps = occurrence.spec.steps
        if let next = occurrence.nextUncheckedStep, occurrence.completedStepCount > 0 {
            return "Next: \(next.title)"
        }
        if let first = steps.first {
            return "Starts with \(first.title)"
        }
        if let minutes = occurrence.slot.minutes {
            return "\(occurrence.spec.rule.title) · \(clockLabel(minutes, calendar: calendar))"
        }
        return occurrence.spec.rule.title
    }

    private func routineRow(_ occurrence: RoutineOccurrence, on date: Date, separated: Bool) -> some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let title = occurrence.spec.title
        let steps = occurrence.spec.steps
        let mark = heldMark(occurrence)
        let next = occurrence.nextUncheckedStep
        let partial = occurrence.completedStepCount > 0 && next != nil
        let meta = mark.map { "Checked: " + ($0.step?.title ?? title) } ?? routineMeta(occurrence)
        let canRecord = RoutineDay(date, calendar: calendar) <= RoutineDay(today, calendar: calendar)
        let progress = steps.isEmpty
            ? occurrence.status(asOf: RoutineDay(today, calendar: calendar)).rawValue
            : "\(occurrence.completedStepCount) of \(steps.count) steps done"
        let open = { sheet = .routineOccurrence(occurrence, resuming: partial) }
        let metaLayout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8.75))
        return VStack(alignment: .leading, spacing: 0) {
            if separated { Line().padding(.leading, TodayMetrics.leadingColumn) }
            HStack(alignment: large ? .top : .center, spacing: 0) {
                CompletionButton(key: occurrence.id, presses: completionPresses) {
                    // Never turn a delayed release of Undo into a check of the next step.
                    if let mark, tickingRoutines[occurrence.id]?.token != mark.token { return }
                    tickRoutine(occurrence)
                } label: {
                    // A step tick fills the circle, then it empties again for the next step.
                    leadingCircle(completed: mark != nil)
                }
                .disabled(!canRecord)
                .accessibilityLabel(mark.map { "Undo " + ($0.step?.title ?? title) } ??
                    (steps.isEmpty || next == nil ? "Complete \(title)" : "Check off \(next?.title ?? title)"))
                .accessibilityValue(progress)
                .accessibilityHint(mark != nil ? "Reverses the last check" : "Check off one step")
                .accessibilityIdentifier("plan.routine.toggle.\(occurrence.id)")
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(verbatim: title)
                            .font(.body)
                            .tracking(-0.2)
                            .foregroundStyle(.white)
                            .lineLimit(large ? nil : 1)
                        Image(systemName: "repeat")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    metaLayout {
                        if !steps.isEmpty {
                            TodayStepSegments(done: occurrence.completedStepCount, total: steps.count)
                        }
                        Text(verbatim: meta)
                            .contentTransition(.identity)
                            .transaction { $0.animation = nil }
                            .font(.footnote)
                            .foregroundStyle(Theme.todayDim)
                            .lineLimit(large ? nil : 1)
                            .fixedSize(horizontal: false, vertical: large)
                    }
                }
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: open)
                .accessibilityHidden(true)
                routineArrow(action: open)
                    .accessibilityLabel(partial ? "Resume \(title)" : "Open \(title)")
                    .accessibilityValue(progress)
                    .accessibilityHint(meta)
                    .accessibilityIdentifier("plan.routine.open")
                    .padding(.trailing, 10)
            }
        }
    }

    private func routineArrow(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "chevron.forward")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 35, height: 35)
                .modifier(TodayControlSurface(shape: Circle()))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(TodayPressStyle(scale: 0.92))
    }

    /// Several routines in one part of the day share a single row that opens the checklist sheet.
    private func routineSummaryRow(_ part: TodayDaypart, on date: Date) -> some View {
        let value = "\(part.routineDone) of \(part.routineTotal) done"
        return Button { sheet = .routineFocus(date) } label: {
            HStack(spacing: 0) {
                Image(systemName: "repeat")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 27.5)
                    .padding(.leading, TodayMetrics.rowInset)
                    .frame(width: TodayMetrics.leadingColumn, alignment: .leading)
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(part.routineTotal) routines")
                        .font(.body)
                        .foregroundStyle(.white)
                    HStack(spacing: 8.75) {
                        TodayStepSegments(done: part.routineDone, total: part.routineTotal)
                        Text(value)
                            .font(.footnote)
                            .foregroundStyle(Theme.todayDim)
                    }
                }
                .padding(.vertical, 7)
                Spacer(minLength: 8)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 35, height: 35)
                    .modifier(TodayControlSurface(shape: Circle()))
                    .padding(.trailing, 14.5)
            }
            .frame(minHeight: TodayMetrics.rowHeight)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(part.label) routines")
        .accessibilityValue(value)
        .accessibilityHint("Opens routines for this day")
        .accessibilityIdentifier("plan.routines.\(part.label.lowercased())")
    }

    private func heldMark(_ occurrence: RoutineOccurrence) -> RoutineMark? {
        guard let mark = tickingRoutines[occurrence.id], mark.matches(occurrence) else { return nil }
        return mark
    }

    private func cancelRoutineMark(_ id: String) {
        routineTimers.removeValue(forKey: id)?.cancel()
        tickingRoutines[id] = nil
    }

    private func tickRoutine(_ occurrence: RoutineOccurrence) {
        let id = occurrence.id
        do {
            // A second activation of a filled mark can only reverse this occurrence's exact write.
            if let mark = tickingRoutines[id] {
                try routineStore.undo(mark.receipt)
                cancelRoutineMark(id)
                if case .routine(let previous, _) = feedback, previous.sameMutation(as: mark.receipt) {
                    feedback = nil
                }
                confirmedPulse(.soft)
                return
            }
            guard occurrence.completedAt == nil, occurrence.skippedAt == nil else { return }
            let step = occurrence.nextUncheckedStep
            guard step != nil || occurrence.spec.steps.isEmpty else { return }
            savingRoutine = occurrence
            let mark = try withAnimation(TodayMotion.check(reduceMotion)) {
                defer { savingRoutine = nil }
                let receipt = try routineStore.toggle(occurrence, stepID: step?.id)
                let mark = RoutineMark(step: step, receipt: receipt)
                let message = step.map { "Checked off " + $0.title } ?? occurrence.spec.title + " completed"
                tickingRoutines[id] = mark
                feedback = .routine(receipt, message: message)
                return mark
            }
            confirmedPulse(.light)
            routineTimers[id] = Task { @MainActor in
                do {
                    try await completionPresses.hold(id, animation: .milliseconds(reduceMotion ? 250 : 150),
                                                     duration: TodayMotion.routineTickHold)
                } catch { return }
                guard !Task.isCancelled, tickingRoutines[id]?.token == mark.token else { return }
                routineTimers[id] = nil
                withAnimation(reduceMotion ? nil : TodayMotion.relocate(false)) { tickingRoutines[id] = nil }
            }
        } catch RoutineError.changed {
            cancelRoutineMark(id)
            routineIssue = RoutineError.changed.localizedDescription
        } catch {
            if tickingRoutines[id] != nil { routineIssue = error.localizedDescription }
            else { retryCheck = RetryCheck { tickRoutine(occurrence) } }
        }
    }

    private func reopenRoutine(_ occurrence: RoutineOccurrence) {
        do {
            let receipt = try routineStore.reopen(occurrence)
            confirmedPulse(.soft)
            withAnimation(TodayMotion.standard(reduceMotion)) {
                feedback = .routine(receipt, message: "\(occurrence.spec.title) reopened")
            }
        } catch {
            routineIssue = error.localizedDescription
        }
    }

    // MARK: Done

    private func doneCard(_ items: [DoneItem], on date: Date) -> some View {
        let title = calendar.isDate(date, inSameDayAs: today) ? "Done today" : "Done"
        return TodayCard {
            Button {
                withAnimation(TodayMotion.standard(reduceMotion)) { showingDone.toggle() }
            } label: {
                HStack(spacing: 0) {
                    leadingCircle(completed: true)
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.white.opacity(0.92))
                    Spacer(minLength: 8)
                    Text("\(items.count)")
                        .font(.subheadline.weight(.medium))
                        .monospacedDigit()
                        .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(items.count)))
                        .foregroundStyle(Theme.todayDim)
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.todayDim)
                        .rotationEffect(.degrees(showingDone ? 90 : 0))
                        .padding(.leading, 9)
                }
                .padding(.trailing, TodayMetrics.rowInset + 2)
                .frame(minHeight: TodayMetrics.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(TodayPressStyle(scale: 0.98))
            .accessibilityLabel(title)
            .accessibilityValue("\(items.count), \(showingDone ? "expanded" : "collapsed")")
            .accessibilityHint(showingDone ? "Hides finished items" : "Shows finished items")
            .accessibilityIdentifier("plan.done")
            if showingDone {
                ForEach(items) { item in
                    Line().padding(.leading, TodayMetrics.leadingColumn)
                    doneRow(item)
                }
            }
        }
    }

    @ViewBuilder
    private func doneRow(_ item: DoneItem) -> some View {
        switch item {
        case .task(let entry):
            HStack(spacing: 0) {
                Button { _ = reopen(entry) } label: { leadingCircle(completed: true) }
                    .accessibilityLabel("Reopen \(entry.title)")
                Button { openEntry(entry) } label: {
                    doneDetails(entry.title, detail: entry.completedAt.map {
                        "Done at \($0.formatted(date: .omitted, time: .shortened))"
                    })
                }
                .accessibilityHint("Open completed task")
            }
            .padding(.trailing, TodayMetrics.rowInset)
        case .routine(let occurrence):
            HStack(spacing: 0) {
                Button { reopenRoutine(occurrence) } label: { leadingCircle(completed: true) }
                    .accessibilityLabel("Reopen \(occurrence.spec.title)")
                Button { sheet = .routineOccurrence(occurrence) } label: {
                    doneDetails(occurrence.spec.title, detail: "Routine")
                }
                .accessibilityHint("Opens the routine")
            }
            .padding(.trailing, TodayMetrics.rowInset)
        }
    }

    private func doneDetails(_ title: String, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 1.5) {
            Text(verbatim: title)
                .font(.body)
                .foregroundStyle(Theme.todayDim)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(verbatim: detail)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func taskRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return VStack(alignment: .leading, spacing: 0) {
            SwipeRow(leading: "Today", toggle: { _ = moveTask(entry, to: today, minutes: entry.minutes) },
                     delete: { confirmDelete(entry) }, trailing: "Pick a day", rowBackground: Theme.surface,
                     dayAction: { offerMove(entry) }) {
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
                        .accessibilityFocused($rowFocus, equals: entry.key)
                        .contextMenu { taskActions(entry) }
                        .accessibilityActions { taskActions(entry) }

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

    private func earlierTimePanel(_ proposal: EarlierTimeProposal, leading: CGFloat? = nil) -> some View {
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
        .padding(.leading, leading ?? leadingColumnWidth)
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
        CompletionButton(key: entry.key.uuidString, presses: completionPresses) {
            finishTaskRow(entry)
        } label: {
            CompletionMark(completed: isFinishing(entry))
                .padding(.leading, dayPanelInset)
                .frame(width: leadingColumnWidth, height: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(isFinishing(entry) ? "Reopen \(entry.title)" : "Mark \(entry.title) done")
        .accessibilityValue(isFinishing(entry) ? "Done" : "Not done")
        .accessibilityIdentifier("plan.task.toggle.\(entry.key.uuidString)")
    }

    private func clearHolds() {
        completionPresses.reset()
        for timer in taskTimers.values { timer.cancel() }
        for timer in routineTimers.values { timer.cancel() }
        taskTimers.removeAll()
        routineTimers.removeAll()
        finishingRows.removeAll()
        tickingRoutines.removeAll()
        stopReaction()
    }

    private func stopReaction() {
        pebbleTimer?.cancel()
        pebbleTimer = nil
        pebbleReaction = nil
    }

    private func confirmedPulse(_ intent: DayseraFeedback) {
        completionIntent = intent
        completionPulse += 1
    }

    private func cancelHold(_ key: UUID) {
        taskTimers.removeValue(forKey: key)?.cancel()
        finishingRows[key] = nil
    }

    private func finishTaskRow(_ entry: Entry) {
        let key = entry.key
        if isFinishing(entry) {
            _ = reopen(entry)
            return
        }
        // A SwiftData refresh during save must not remove and recreate the touch
        // surface between two releases. Only a committed write starts a visible hold.
        guard savingTask == nil else { return }
        savingTask = key
        defer { savingTask = nil }
        guard markDone(entry, allowRetry: true), let stamp = entry.completedAt else { return }
        taskTimers[key]?.cancel()
        finishingRows[key] = stamp
        if tab == .plan, let day = entry.plannedDay, calendar.isDate(day, inSameDayAs: today) { reactToTick() }
        taskTimers[key] = Task { @MainActor in
            do {
                try await completionPresses.hold(key.uuidString, animation: .milliseconds(reduceMotion ? 250 : 200),
                                                 duration: TodayMotion.hold)
            } catch { return }
            guard !Task.isCancelled, finishingRows[key] == stamp else { return }
            taskTimers[key] = nil
            withAnimation(reduceMotion ? nil : TodayMotion.relocate(false)) {
                finishingRows[key] = nil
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
                .modifier(CompletionTitle(checked: isFinishing(entry)))
            if priority {
                Image(systemName: "star.fill")
                    .font(.caption2)
                    .accessibilityLabel("Priority")
            }
        }
        .foregroundStyle(isFinishing(entry) ? Theme.muted : Color.white)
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
                        .id(entry.key)
                        .modifier(SavedRowWash(landing: wash, id: entry.key))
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
        .accessibilityFocused($rowFocus, equals: entry.key)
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
        let items = displayedTasks.filter { $0.plannedDay == nil }
        let count = inbox.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                pageTitle("Inbox")
                Spacer(minLength: 0)
                historyButton
            }
            .padding(.horizontal, 20)
            .padding(.top, 17)

            Text(count == 0
                 ? (activeTag == nil ? "No unscheduled tasks." : "No unscheduled tasks with this tag.")
                 : (count == 1 ? "1 unscheduled task" : "\(count) unscheduled tasks"))
                .font(Theme.rowMetadata)
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)

            VStack(alignment: .leading, spacing: 0) {
                ForEach(items, id: \.key) { entry in
                    taskRow(entry)
                        .id(entry.key)
                        .modifier(SavedRowWash(landing: wash, id: entry.key))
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
        HStack(spacing: TodayMetrics.cardSpacing) {
            HStack(spacing: 0) {
                tabButton(.plan, icon: "TabPlan", selectedIcon: "TabPlanFill")
                tabButton(.ideas, icon: "TabIdeas", selectedIcon: "TabIdeasFill")
                tabButton(.inbox, icon: "TabInbox", selectedIcon: "TabInboxFill")
            }
            .padding(4)
            .frame(height: TodayMetrics.dockBarHeight)
            .weekplanGlass(in: Capsule(), interactive: false, fallback: Theme.todaySolidControl)
            .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: tab)

            Button { openDockCapture(voice: true) } label: {
                dockPebble
                    .frame(width: usesPebbleCharacter ? 65 : 56, height: usesPebbleCharacter ? 65 : 56)
                    .opacity(capture == nil ? 1 : 0)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                        if capture == nil { captureTileFrame = frame }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(DockCaptureButtonStyle(reduceMotion: reduceMotion))
            .contextMenu {
                Button("Type a capture", systemImage: "keyboard") { openDockCapture(voice: false) }
            }
            .accessibilityLabel(PebbleCharacter.displayName)
            .accessibilityHint("Speak or type tasks to add")
            .accessibilityAction(named: Text("Type a capture")) { openDockCapture(voice: false) }
            .accessibilityIdentifier("dock.capture")
        }
        .frame(maxWidth: 400)
        // The bar and Slate line up with the cards' edges.
        .padding(.horizontal, TodayMetrics.sideInset)
        .padding(.top, 4)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Weekplan navigation")
    }

    /// The dock uses the redesigned Pebble character. Set to false to bring back the glass Pebble.
    private let usesPebbleCharacter = true

    /// Pebble rests, sleeps late at night, and reacts briefly when something is ticked.
    private var pebbleMood: PebbleMood {
        if let pebbleReaction { return pebbleReaction }
        let hour = calendar.component(.hour, from: todayNow(.now))
        return hour >= 23 || hour < 5 ? .asleep : .neutral
    }

    /// A tick: a glance toward the row, then a happy nod, at most once every 12 seconds.
    /// The tick that empties today makes Pebble proud, once a day.
    private func reactToTick() {
        let day = RoutineDay(today, calendar: calendar).rawValue
        let openRoutines = ((try? routineResult(on: today).get()) ?? []).filter { $0.completedAt == nil && $0.skippedAt == nil }
        if activeTag == nil, tasks(on: today).isEmpty, openRoutines.isEmpty, pebbleProudDay != day {
            pebbleProudDay = day
            playPebble([(.proud, 1.2), (.happy, 0.9)])
            return
        }
        let now = Date.now
        guard now.timeIntervalSince(lastPebbleReaction) >= 12 else {
            playPebble([(.glance, 0.38)])
            return
        }
        lastPebbleReaction = now
        playPebble([(.glance, 0.38), (.happy, 0.9)])
    }

    private func playPebble(_ steps: [(PebbleMood, Double)]) {
        pebbleTimer?.cancel()
        pebbleTimer = Task { @MainActor in
            for (mood, seconds) in steps {
                guard !Task.isCancelled else { return }
                pebbleReaction = mood
                do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            }
            pebbleReaction = nil
        }
    }

    @ViewBuilder
    private var dockPebble: some View {
        let covered = scenePhase != .active || capture != nil || sheet != nil
        if usesPebbleCharacter {
            PebbleCharacterView(mood: pebbleMood, size: 65, isActive: !covered, landing: tileLanding)
        } else if reduceMotion || covered {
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
        savedLanding = nil
        wash = nil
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
                // The X3 tab icons: template images from the asset catalog, outlined when not selected
                // and filled with the details cut out when selected.
                Image(glyph)
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(tabIconSize, 30), height: min(tabIconSize, 30))
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
                    .id(glyph)
                    .accessibilityHidden(true)
                Text(target.rawValue)
                    .font(.caption2.weight(isSelected ? .semibold : .medium))
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(isSelected ? .white : Theme.muted)
            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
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
            Label(target.rawValue, image: glyph)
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
        var minutes = 8 * 60
        #if DEBUG
        if let clock = previewClockMinutes { minutes = clock }
        #endif
        if demo, let baseline = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: today) {
            return baseline
        }
        return .now
    }

    /// The clock Today reads for greetings and "in N min". The demo keeps a fixed clock.
    private func todayNow(_ date: Date) -> Date {
        demo ? earlierTimeNow : date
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

    @ViewBuilder
    private func taskActions(_ entry: Entry) -> some View {
        if EntryLifecycle(entry).isActive {
            Button(entry.plannedDay == nil ? "Pick a day" : "Reschedule", systemImage: "calendar") { offerMove(entry) }
            if entry.plannedDay == nil {
                Button("Move to today", systemImage: "sun.max") { _ = moveTask(entry, to: today, minutes: entry.minutes) }
            }
            missedTaskActions(entry)
            Divider()
            Button("Delete", systemImage: "trash") { confirmDelete(entry) }
        }
    }

    private func confirmDelete(_ entry: Entry) {
        guard sheet == nil, deleteCandidate == nil, EntryLifecycle(entry).isActive else { return }
        deleteCandidate = entry
    }

    private func offerMove(_ entry: Entry) {
        guard sheet == nil, deleteCandidate == nil, EntryLifecycle(entry).isActive else { return }
        returnFocus = entry.key
        sheet = .reschedule(entry, TaskPlanPosition(entry))
    }

    private func moveTask(_ entry: Entry, to day: Date?, minutes: Int?) -> Bool {
        guard plans.contains(where: { $0.key == entry.key }), day != nil || canMove(entry) else { return false }
        guard day != entry.plannedDay || minutes != entry.minutes else { return true }
        let when = day.map { date in
            let label = calendar.isDate(date, inSameDayAs: today) ? "Today" :
                date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            return label + (minutes.map { " · " + clockLabel($0, on: date, calendar: calendar) } ?? "")
        } ?? "Inbox"
        let message = entry.title + " · " + when
        let moved = withAnimation(reduceMotion ? nil : TodayMotion.relocate(false)) {
            replan(entry, day: day, minutes: minutes, message: message, fromChooser: true)
        }
        if moved {
            returnFocus = nil
            confirmedPulse(.light)
            UIAccessibility.post(notification: .announcement, argument: message)
        }
        return moved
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

    private func replan(_ entry: Entry, day: Date?, minutes: Int?, message: String, fromChooser: Bool = false) -> Bool {
        guard plans.contains(where: { $0.key == entry.key }), fromChooser || isMissedTask(entry) else { return false }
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
        savedLanding = nil
        wash = nil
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

    private func markDone(_ entry: Entry, allowRetry: Bool = false) -> Bool {
        guard EntryLifecycle(entry).isActive else { return false }
        let now = Date.now
        let changed = changeLifecycle(entry, to: EntryLifecycle(completed: true, completedAt: now),
                                      message: entry.kind == .plan ? "Task completed" : "Idea marked done", reportError: !allowRetry) {
            insertNextOccurrence(after: entry)
        }
        if changed {
            if earlierTimeProposal?.entryKey == entry.key { earlierTimeProposal = nil }
            completionDay = now
            confirmedPulse(.light)
        } else if allowRetry {
            let key = entry.key
            retryCheck = RetryCheck {
                guard let current = plans.first(where: { $0.key == key }) else { return }
                finishTaskRow(current)
            }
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
        let changed = changeLifecycle(entry, to: EntryLifecycle(),
                                      message: entry.kind == .plan ? "Task reopened" : "Idea reopened")
        if changed {
            cancelHold(entry.key)
            stopReaction()
            confirmedPulse(.soft)
        }
        return changed
    }

    private func changeLifecycle(_ entry: Entry, to next: EntryLifecycle, message: String,
                                 reportError: Bool = true, alongside: () -> Void = {}) -> Bool {
        let before = EntryLifecycle(entry)
        guard before != next else { return false }
        return withAnimation(reduceMotion ? nil : TodayMotion.check(false)) {
            next.apply(to: entry)
            alongside()
            guard commit(reportError: reportError) else { return false }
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
                      TaskPlanPosition(entry) == after else {
                    self.feedback = nil
                    return
                }
                entry.plannedDay = before.day
                entry.minutes = before.minutes
                if before.priorityDay != after.priorityDay {
                    DailyPriorities.restore(before.priorityDay, to: entry, among: entries, calendar: calendar)
                }
            case .routine(let receipt, _):
                do {
                    try routineStore.undo(receipt)
                } catch {
                    self.feedback = nil
                    routineIssue = error.localizedDescription
                    return
                }
            }
            if commit() {
                switch feedback {
                case .lifecycle(let key, _, _, _):
                    cancelHold(key)
                    stopReaction()
                case .routine(let receipt, _):
                    if let id = tickingRoutines.first(where: { $0.value.receipt.sameMutation(as: receipt) })?.key {
                        cancelRoutineMark(id)
                    }
                default: break
                }
                confirmedPulse(.soft)
                self.feedback = nil
                if let returnDay { select(returnDay) }
            }
        }
    }

    @discardableResult
    private func remove(_ entry: Entry, fromEditor: Bool = false) -> Bool {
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
        guard commit(reportError: !fromEditor) else { return false }
        if earlierTimeProposal?.entryKey == copy.key { earlierTimeProposal = nil }
        // The editor calls dismiss only after a successful save. Give the receipt
        // its full lifetime once that sheet has actually left the screen.
        if fromEditor { pendingEditorDeletion = copy }
        else { feedback = .deleted(copy) }
        return true
    }

    private var deletedReceiptID: ObjectIdentifier? {
        guard case .deleted(let copy) = feedback else { return nil }
        return ObjectIdentifier(copy)
    }

    private func expireDeletion(_ receipt: EntryFeedback) async {
        guard case .deleted(let copy) = receipt, !UIAccessibility.isVoiceOverRunning else { return }
        var lifetime: Duration = .seconds(4)
        #if DEBUG
        // Leave time for accessibility snapshots on loaded UI-test simulators.
        if demo && ProcessInfo.processInfo.arguments.contains("--preview-extended-delete-undo") {
            lifetime = .seconds(60)
        }
        #endif
        do { try await Task.sleep(for: lifetime) } catch { return }
        if case .deleted(let current) = feedback, current === copy, !UIAccessibility.isVoiceOverRunning {
            feedback = nil
        }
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
                        useActiveTag: Bool = true, simulateSpeech: Bool = false) -> CaptureLaunch {
        let defaultTags = source.map { index.direct($0).map(\.name) } ?? (useActiveTag ? [activeTag?.name].compactMap { $0 } : [])
        let names = tags.flatMap { [$0.name] + $0.aliases }
        let selectedCategory = kind == .idea ? category ?? .projects : .projects
        return CaptureLaunch(
            parser: CaptureParser(calendar: calendar, today: today, week: week, defaultDay: defaultDay,
                                  defaultKind: kind, category: source?.category ?? selectedCategory,
                                  defaultTags: defaultTags, knownTags: names),
            mode: voice ? (demo && !simulateSpeech ? .demo : .voice) : .type,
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

    /// The Today design's sample week, so screenshots can be compared with the mock frames.
    /// Variants: `--preview-afternoon`, `--preview-all-done` and `--preview-overdue`.
    private func seedTodayPreview() throws {
        let arguments = ProcessInfo.processInfo.arguments
        let catalog = try TagStore(context: context).resolve(["Work", "Huddle", "Personal", "Home"])
        let keys = Dictionary(uniqueKeysWithValues: catalog.map { ($0.name, $0.key) })
        for tag in catalog { tag.pinned = ["Work", "Home"].contains(tag.name) }

        typealias Row = (title: String, tag: String, minutes: Int?, offset: Int)
        var rows: [Row] = [
            ("Review the homepage", "Huddle", 540, 0), ("Call the printer", "Work", 615, 0),
            ("Email the designer", "Huddle", 690, 0), ("Pick up the prescription", "Personal", 780, 0),
            ("School pickup", "Home", 915, 0), ("Plan weekend trip", "Personal", 1140, 0),
            ("Order birthday candles", "Home", nil, 0), ("Send the revised estimate", "Work", nil, 0),
            ("Renew the library books", "Personal", nil, 0), ("Book the dentist", "Home", nil, 0),
            ("Sort the garage shelf", "Personal", nil, 0),
            ("Draft the newsletter", "Personal", 540, 1), ("Review the new logo", "Huddle", 600, 1),
            ("Send the contract", "Work", 690, 1), ("Dentist check-up", "Home", 840, 1),
            ("Collect the dry cleaning", "Personal", 1020, 1), ("Call grandma", "Home", nil, 1),
            ("Send the invoice", "Work", 570, 2), ("Get a haircut", "Personal", 870, 2),
            ("Piano lesson", "Home", 1080, 2),
            ("Quarterly planning", "Work", 540, 3), ("Budget review", "Work", 660, 3),
            ("Lunch with Sam", "Personal", 750, 3), ("Ship the release notes", "Work", 900, 3),
            ("Yoga class", "Personal", 1110, 3), ("Book the vet", "Home", nil, 3),
            ("Water the plants", "Home", nil, 3), ("Order printer ink", "Huddle", nil, 3),
            ("Pick up the parcel", "Personal", 600, 4), ("Call the bank", "Personal", 660, 4),
            ("Movie night", "Home", 1200, 4), ("Clean the fridge", "Home", nil, 4),
            ("Plan the menu", "Home", nil, 4),
            ("Brunch with friends", "Personal", 660, 6), ("Laundry", "Home", nil, 6)
        ]
        let overdue = arguments.contains("--preview-overdue")
        if overdue {
            rows += [("Pay the water bill", "Home", nil, -1), ("Return the parcel", "Personal", nil, -3)]
        }
        let afternoon = arguments.contains("--preview-afternoon")
        let allDone = arguments.contains("--preview-all-done")
        let finishedByAfternoon: Set<String> = ["Review the homepage", "Call the printer", "Email the designer",
                                                "Pick up the prescription"]
        for (position, row) in rows.enumerated() {
            guard let day = calendar.date(byAdding: .day, value: row.offset, to: today) else { continue }
            let entry = Entry(row.title, day: day, minutes: row.minutes)
            entry.created = today.addingTimeInterval(Double(position))
            entry.updateTags(keys[row.tag].map { [$0] } ?? [])
            if row.offset == 0, allDone || (afternoon && finishedByAfternoon.contains(row.title)) {
                let finished = clockDate(row.minutes ?? 12 * 60, on: today, calendar: calendar)
                EntryLifecycle(completed: true, completedAt: finished).apply(to: entry)
            }
            context.insert(entry)
        }

        let monday = RoutineDay(today, calendar: calendar)
        let personal = keys["Personal"].map { [$0] } ?? []
        let reset = ["Open the blinds", "Drink a glass of water", "Make the bed", "Stretch"].map { RoutineStep(title: $0) }
        _ = try routineStore.stageCreation(RoutineSpec(title: "Morning reset", tagKeys: personal, rule: .weekdays(Set(2...6)),
                                                       slots: [RoutineSlot(daypart: .morning)], steps: reset,
                                                       startDay: monday), key: UUID(), now: today)
        if overdue {
            let steps = ["Pack lunch", "Check the bag", "Charge the phone"].map { RoutineStep(title: $0) }
            _ = try routineStore.stageCreation(RoutineSpec(title: "Before work", tagKeys: personal, rule: .weekdays(Set(2...6)),
                                                           slots: [RoutineSlot(daypart: .morning)], steps: steps,
                                                           startDay: monday), key: UUID(), now: today)
        }
        func morningReset() throws -> RoutineOccurrence? {
            try routineStore.occurrences(on: monday).first { $0.spec.title == "Morning reset" }
        }
        if afternoon || allDone {
            if let occurrence = try morningReset() { _ = try routineStore.markAllDone(occurrence, now: today) }
        } else {
            for step in reset.prefix(2) {
                if let occurrence = try morningReset() { _ = try routineStore.toggle(occurrence, stepID: step.id, now: today) }
            }
        }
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
        } else if usesTodayPreview {
            do { try seedTodayPreview() } catch { saveError = true; return }
        }
        #endif
        for (index, entry) in fixtures.enumerated() {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-last-task"), index != 0 { continue }
            if (usesBlueHourPreview || usesTodayPreview) && entry.kind == .plan { continue }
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
    var trailingColor = Color(red: 72 / 255, green: 72 / 255, blue: 77 / 255)
    var trailingForeground: Color = .white
    var rowBackground = Theme.background
    var dayAction: (() -> Void)? = nil
    @ViewBuilder var content: Content
    @State private var offset: CGFloat = 0
    @State private var revealed = false
    @State private var handle = SwipeRowHandle()
    @Environment(\.isEnabled) private var enabled
    @Environment(\.dayseraReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize

    private var sign: CGFloat { direction == .rightToLeft ? -1 : 1 }
    private var actionWidth: CGFloat { typeSize.isAccessibilitySize ? 156 : 206 }

    var body: some View {
        content
            .background(rowBackground)
            .offset(x: sign * offset)
            .overlay {
                if revealed {
                    Color.clear.contentShape(Rectangle()).onTapGesture { close() }
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: offset > 0 ? .leading : .trailing) {
                if offset != 0 {
                    actions
                        .frame(width: abs(offset), alignment: offset > 0 ? .leading : .trailing)
                        .clipped()
                        .allowsHitTesting(revealed)
                        .accessibilityHidden(!revealed)
                }
            }
            .clipped()
            .background {
                SwipeRowAnchor(handle: handle, enabled: enabled && scenePhase == .active,
                               changed: change, ended: release)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            .onChange(of: scenePhase) { _, phase in if phase != .active { close() } }
            .onDisappear { handle.reset(); offset = 0; revealed = false }
    }

    @ViewBuilder private var actions: some View {
        if offset > 0 {
            Text(leading ?? "").font(.footnote.weight(.semibold))
                .padding(.horizontal, 12).frame(minWidth: 112, maxHeight: .infinity)
                .background(Theme.dayBlue).foregroundStyle(.white)
        } else if let dayAction {
            HStack(spacing: 0) {
                if revealed {
                    action("Delete", symbol: "trash", id: "swipe.delete",
                           color: Color(red: 46 / 255, green: 46 / 255, blue: 50 / 255), perform: delete)
                }
                action(trailing, symbol: "calendar", id: "swipe.reschedule", color: trailingColor,
                       perform: dayAction)
            }
            .frame(width: revealed ? actionWidth : max(138, abs(offset)))
        } else {
            Text(trailing).font(.footnote.weight(.semibold))
                .padding(.horizontal, 12).frame(minWidth: 136, maxHeight: .infinity)
                .background(trailingColor).foregroundStyle(trailingForeground)
        }
    }

    private func action(_ label: String, symbol: String, id: String, color: Color,
                        perform: @escaping () -> Void) -> some View {
        Button { close(); perform() } label: {
            ViewThatFits(in: .horizontal) {
                Text(label).font(.footnote.weight(.semibold)).fixedSize()
                Image(systemName: symbol)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .foregroundStyle(.white)
            .background(color)
        }
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func change(_ translation: CGFloat) {
        // No interpolation between a finger and its row.
        let raw = sign * translation - (revealed ? actionWidth : 0)
        offset = min(toggle == nil || revealed ? 0 : 112, max(-actionWidth, raw))
    }

    private func close() {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.20)) { offset = 0; revealed = false }
    }

    private func release(_ distance: CGFloat, _ velocity: CGFloat) {
        let displacement = distance * sign
        let speed = velocity * sign
        guard !revealed else { close(); return }
        let intentional = abs(displacement) >= 72 ||
            (abs(displacement) >= 60 && abs(speed) >= 750 && speed * displacement > 0)
        if intentional {
            close()
            if displacement > 0 { toggle?() }
            else if let dayAction { dayAction() }
            else if trailing == "Archive" || trailing == "Needs changes" { delete() }
        } else if dayAction != nil && displacement <= -52 {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.20)) { revealed = true; offset = -actionWidth }
        } else { close() }
    }
}

/// One swipe row as the shared pan sees it: the UIKit view under it and what a sideways swipe does.
final class SwipeRowHandle {
    weak var anchor: UIView?
    var enabled = false
    var changed: (CGFloat) -> Void = { _ in }
    var ended: (CGFloat, CGFloat) -> Void = { _, _ in }

    func reset() {
        enabled = false
        changed = { _ in }
        ended = { _, _ in }
    }
}

/// An empty UIKit view behind a swipe row, so the pan can find the row in UIKit coordinates.
struct SwipeRowAnchor: UIViewRepresentable {
    let handle: SwipeRowHandle
    let enabled: Bool
    let changed: (CGFloat) -> Void
    let ended: (CGFloat, CGFloat) -> Void

    func makeUIView(context: Context) -> SwipeRowAnchorView {
        let view = SwipeRowAnchorView()
        view.handle = handle
        return view
    }

    func updateUIView(_ view: SwipeRowAnchorView, context: Context) {
        // Review eligibility and completion can change without the row disappearing.
        handle.enabled = enabled
        handle.changed = changed
        handle.ended = ended
        if view.handle !== handle { view.handle = handle }
    }

    static func dismantleUIView(_ view: SwipeRowAnchorView, coordinator: ()) {
        if view.handle?.anchor === view {
            view.handle?.reset()
            view.handle?.anchor = nil
        }
        view.handle = nil
    }
}

final class SwipeRowAnchorView: UIView {
    var handle: SwipeRowHandle? {
        didSet {
            handle?.anchor = self
            attach()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        attach()
    }

    private func attach() {
        if window != nil, let handle { SwipeRowPan.attach(handle, from: self) }
    }
}

/// Swipe actions for the rows of one scrolling list, from a single UIKit pan on the list's scroll view. It only
/// begins when a touch that starts on a row moves mostly sideways, so vertical swipes stay with the scroll view.
/// UIKit gives it only touches inside that scroll view, so the dock, the top bar, sheets and hidden screens
/// never reach a row through it, and it sits outside SwiftUI's gestures, so taps and touch-and-hold menus never
/// wait on it.
final class SwipeRowPan: UIPanGestureRecognizer, UIGestureRecognizerDelegate {
    private let rows = NSHashTable<SwipeRowHandle>.weakObjects()
    private weak var active: SwipeRowHandle?
    /// The touch the pan is following, so a sideways swipe can stop the row's own gestures from using it.
    private weak var touch: UITouch?
    private var peak: CGFloat = 0
    private var abandoned = false

    static func attach(_ row: SwipeRowHandle, from anchor: UIView) {
        var container = anchor.superview
        while let view = container, !(view is UIScrollView) { container = view.superview }
        guard let host = container else { return }
        let pan: SwipeRowPan
        if let existing = host.gestureRecognizers?.compactMap({ $0 as? SwipeRowPan }).first {
            pan = existing
        } else {
            pan = SwipeRowPan(target: nil, action: nil)
            pan.addTarget(pan, action: #selector(SwipeRowPan.handlePan(_:)))
            pan.maximumNumberOfTouches = 1
            pan.delegate = pan
            host.addGestureRecognizer(pan)
        }
        pan.rows.add(row)
    }

    /// The innermost row under a point in the pan's view.
    private func row(at point: CGPoint) -> SwipeRowHandle? {
        guard let host = view else { return nil }
        var best: (row: SwipeRowHandle, area: CGFloat)?
        for row in rows.allObjects {
            guard row.enabled, let anchor = row.anchor, anchor.window != nil, anchor.window === host.window,
                  anchor.isDescendant(of: host), !anchor.isHidden else { continue }
            let frame = anchor.convert(anchor.bounds, to: host)
            guard frame.contains(point) else { continue }
            let area = frame.width * frame.height
            if best == nil || area < best!.area { best = (row, area) }
        }
        return best?.row
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let window = touch.window, touch.location(in: window).x > 24,
              touch.location(in: window).x < window.bounds.width - 24,
              row(at: touch.location(in: view)) != nil else { return false }
        self.touch = touch
        return true
    }

    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        let translation = self.translation(in: view)
        let velocity = self.velocity(in: view)
        let movement = translation == .zero ? velocity : translation
        guard abs(movement.x) > abs(movement.y) * 1.4 else { return false }
        let point = location(in: view)
        active = row(at: CGPoint(x: point.x - translation.x, y: point.y - translation.y))
        return active != nil
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        let translation = self.translation(in: view)
        switch state {
        case .began:
            abandoned = false
            peak = translation.x
            releaseTouchFromOtherGestures()
            active?.changed(translation.x)
        case .changed:
            if abs(translation.y) * 1.4 >= abs(translation.x) || peak * translation.x < 0 ||
                abs(peak) - abs(translation.x) > 14 { abandoned = true }
            if abs(translation.x) > abs(peak) { peak = translation.x }
            active?.changed(abandoned ? 0 : translation.x)
        case .ended:
            let speed = velocity(in: view)
            let reversed = translation.x * speed.x < 0 && abs(speed.x) > 160
            let valid = active?.enabled == true && active?.anchor?.window != nil &&
                !abandoned && !reversed && abs(translation.x) > abs(translation.y) * 1.4 &&
                abs(peak) - abs(translation.x) <= 14 && peak * translation.x >= 0
            active?.ended(valid ? translation.x : 0, valid ? speed.x : 0)
            active = nil
        case .cancelled, .failed:
            active?.ended(0, 0)
            active = nil
        default:
            break
        }
    }

    /// Once a sideways swipe begins, the touch belongs to it: the row's buttons must not take it as a tap when
    /// the finger lifts, and its touch-and-hold menu must not open. The pan recognises alongside SwiftUI's
    /// gestures, so it ends theirs for this touch by turning them off and on again. Scroll view gestures are left
    /// alone.
    private func releaseTouchFromOtherGestures() {
        guard let others = touch?.gestureRecognizers else { return }
        for other in others where other !== self && other.isEnabled && !(other.view is UIScrollView) &&
            !(other is UIScreenEdgePanGestureRecognizer) && !(other is UIPanGestureRecognizer) {
            other.isEnabled = false
            other.isEnabled = true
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
    @Environment(\.dayseraReduceMotion) private var reduceMotion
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
