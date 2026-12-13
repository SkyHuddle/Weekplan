import SwiftData
import SwiftUI

struct RoutineDaySection: View {
    let store: RoutineStore
    let date: Date
    let calendar: Calendar
    let filter: UUID?
    let referenceToday: Date
    let openFocus: () -> Void
    let resume: (RoutineOccurrence) -> Void

    @Query private var definitions: [RoutineDefinition]
    @Query private var revisions: [RoutineRevision]
    @Query private var records: [RoutineOccurrenceRecord]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var undo: RoutineUndo?
    @State private var feedback = ""
    @State private var issue: String?
    @State private var feedbackCount = 0

    init(store: RoutineStore, date: Date, calendar: Calendar, filter: UUID?, referenceToday: Date = .now,
         resume: @escaping (RoutineOccurrence) -> Void, openFocus: @escaping () -> Void) {
        self.store = store
        self.date = date
        self.calendar = calendar
        self.filter = filter
        self.referenceToday = referenceToday
        self.openFocus = openFocus
        self.resume = resume
        _records = routineRecords(on: RoutineDay(date, calendar: calendar))
    }

    private var day: RoutineDay { RoutineDay(date, calendar: calendar) }
    private var today: RoutineDay { RoutineDay(referenceToday, calendar: calendar) }

    private var projected: Result<[RoutineOccurrence], Error> {
        _ = (definitions.count, revisions.count, records.map(\.mutationID))
        return Result {
            let catalog = TagIndex(tags: tags)
            return try store.occurrences(on: day).filter {
                $0.isScheduled && catalog.matches($0.spec.tagKeys, filter: filter)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch projected {
            case .failure:
                Button(action: openFocus) {
                    Label("Couldn’t open routines. Try again.", systemImage: "exclamationmark.circle")
                        .font(.subheadline)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            case .success(let occurrences):
                if !occurrences.isEmpty { summary(occurrences) }
            }
            if let undo {
                RoutineFeedbackLine(message: feedback) {
                    do { try store.undo(undo); self.undo = nil }
                    catch { issue = error.localizedDescription }
                } hide: { self.undo = nil }
            }
        }
        .onChange(of: day) { _, _ in undo = nil }
        .onChange(of: filter) { _, _ in undo = nil }
        .sensoryFeedback(.selection, trigger: feedbackCount)
        .alert("Couldn’t update routine", isPresented: Binding(
            get: { issue != nil }, set: { if !$0 { issue = nil } }
        )) { Button("OK", role: .cancel) {} } message: { Text(issue ?? "") }
    }

    private func summary(_ occurrences: [RoutineOccurrence]) -> some View {
        let single = occurrences.count == 1 ? occurrences.first : nil
        let partial = RoutineOccurrence.resumeCandidate(in: occurrences, today: today)
        let featured = partial ?? single
        let relevant = occurrences.filter { $0.skippedAt == nil }
        let title = featured?.spec.title ?? "Daily routines"
        let quickCheck = single?.steps.isEmpty == true
        let finished = featured.map { $0.completedAt != nil || $0.skippedAt != nil }
            ?? relevant.allSatisfy { $0.completedAt != nil }
        let steps = featured?.steps.count ?? 0
        let count = featured.map { occurrence in
            if occurrence.skippedAt != nil { return "Skipped" }
            if steps == 0 { return occurrence.status(asOf: today).rawValue }
            return "\(occurrence.completedStepCount) of \(steps) steps"
        } ?? progressText(occurrences)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return HStack(spacing: 0) {
            if quickCheck, let single {
                Button {
                    do {
                        undo = try store.toggle(single)
                        feedback = single.completedAt == nil ? "Routine completed" : "Routine reopened"
                        feedbackCount += 1
                    } catch { issue = error.localizedDescription }
                } label: {
                    CompletionMark(completed: single.completedAt != nil)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(day > today || single.skippedAt != nil)
                .accessibilityLabel(single.completedAt == nil ? "Complete \(title)" : "Reopen \(title)")
                .accessibilityValue(count)
            }

            Button {
                if let partial { resume(partial) } else { openFocus() }
            } label: {
                HStack(spacing: 0) {
                    if !quickCheck {
                        Image(systemName: finished ? "checkmark.circle" : featured?.spec.symbol ?? "repeat")
                            .font(.body.weight(.medium))
                            .frame(width: 44)
                            .foregroundStyle(finished ? Theme.muted : .white)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(finished ? Theme.muted : .white)
                        Text(count)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Theme.muted)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !dynamicTypeSize.isAccessibilitySize && !quickCheck {
                        RoutineProgressMeter(completed: featured?.completedStepCount ?? relevant.filter { $0.completedAt != nil }.count,
                                             total: featured == nil ? relevant.count : steps, quiet: finished)
                            .padding(.leading, 8)
                    }
                    Image(systemName: "chevron.forward")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, 10)
                        .accessibilityHidden(true)
                }
                .padding(.trailing, 12)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(partial != nil ? "Resume \(title)" : single != nil ? "\(title), routine" : title)
            .accessibilityValue(count)
            .accessibilityHint(partial != nil ? "Opens the next unchecked step" :
                single == nil ? "Opens routines for the selected day" : "Opens the routine details")
            .accessibilityIdentifier("plan.routines.disclosure")
        }
        .background(Theme.surface, in: shape)
        .overlay { shape.strokeBorder(.white.opacity(contrast == .increased ? 0.55 : 0.11)).allowsHitTesting(false) }
    }
}

/// Small checklists show one segment per step. Longer lists use their exact fraction.
private struct RoutineProgressMeter: View {
    let completed: Int
    let total: Int
    let quiet: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if total > 0 {
            let accent = quiet ? Theme.muted : Color(red: 0.39, green: 0.71, blue: 1)
            Group {
                if total <= 6 {
                    HStack(spacing: 3) {
                        ForEach(0..<total, id: \.self) { index in
                            Capsule().fill(index < completed ? accent : Theme.line)
                        }
                    }
                } else {
                    GeometryReader { geometry in
                        Capsule().fill(Theme.line)
                            .overlay(alignment: .leading) {
                                Capsule().fill(accent)
                                    .frame(width: geometry.size.width * CGFloat(completed) / CGFloat(total))
                            }
                    }
                }
            }
            .frame(width: 52, height: 5)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: completed)
            .accessibilityHidden(true)
        }
    }
}

struct RoutineFocusView: View {
    let store: RoutineStore
    let date: Date
    let calendar: Calendar
    let filter: UUID?
    let startInLibrary: Bool
    let initialOccurrence: RoutineOccurrence?
    let isResuming: Bool
    let addRoutine: (() -> Void)?
    let referenceToday: Date

    @Environment(\.dismiss) private var dismiss
    @Query private var definitions: [RoutineDefinition]
    @Query private var revisions: [RoutineRevision]
    @Query private var records: [RoutineOccurrenceRecord]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @State private var editing: RoutineEditorSelection?
    @State private var browsingDay = false
    @State private var completedHidden = false
    @State private var selectedChecklist: String?
    @AppStorage("routinePlannerDisplay") private var display = RoutinePlannerDisplay.automatic.rawValue
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(store: RoutineStore, date: Date, calendar: Calendar, filter: UUID?, startInLibrary: Bool = false,
         initialOccurrence: RoutineOccurrence? = nil, isResuming: Bool = false,
         addRoutine: (() -> Void)? = nil, referenceToday: Date = .now) {
        self.store = store
        self.date = date
        self.calendar = calendar
        self.filter = filter
        self.startInLibrary = startInLibrary
        self.initialOccurrence = initialOccurrence
        self.isResuming = isResuming
        self.addRoutine = addRoutine
        self.referenceToday = referenceToday
        _records = routineRecords(on: RoutineDay(date, calendar: calendar))
    }

    private var day: RoutineDay { RoutineDay(date, calendar: calendar) }
    private var today: RoutineDay { RoutineDay(referenceToday, calendar: calendar) }

    private var focusedOccurrence: RoutineOccurrence? { browsingDay ? nil : initialOccurrence }
    private typealias DayProjection = Result<(rows: [RoutineOccurrence], hasOverlap: Bool, canBrowse: Bool), Error>

    private var projected: DayProjection {
        _ = (definitions.count, revisions.count, records.map(\.mutationID))
        return Result {
            let projected = try store.occurrences(on: day)
            if let focusedOccurrence, !isResuming {
                return (projected.filter { $0.id == focusedOccurrence.id }, false, false)
            }
            let rows = projected.filter(\.isScheduled)
            let catalog = TagIndex(tags: tags)
            let visible = rows.filter { catalog.matches($0.spec.tagKeys, filter: filter) }
            if let focusedOccurrence {
                let focus = visible.filter { $0.id == focusedOccurrence.id }
                return (focus, false, visible.count > focus.count)
            }
            let allTimed = rows.compactMap { RoutineAvailability.interval(for: $0, calendar: calendar) }
            let visibleTimed = visible.compactMap { RoutineAvailability.interval(for: $0, calendar: calendar) }
            let hasOverlap = day >= today && visibleTimed.contains {
                !RoutineAvailability.conflicts(for: $0, among: allTimed).isEmpty
            }
            return (visible, hasOverlap, false)
        }
    }

    var body: some View {
        let result: DayProjection = startInLibrary ? .success(([], false, false)) : projected
        return NavigationStack {
            Group {
                if startInLibrary {
                    RoutineLibraryView(store: store, calendar: calendar)
                } else {
                    dayPage(result)
                }
            }
            .navigationDestination(item: $selectedChecklist) { id in
                ScrollView {
                    switch result {
                    case .failure(let error):
                        Text(error.localizedDescription)
                    case .success(let projection):
                        let rows = projection.rows.filter { $0.id == id }
                        if rows.isEmpty { Text("This occurrence is no longer scheduled for this day.") }
                        RoutineOccurrenceList(store: store, calendar: calendar, occurrences: rows,
                                              grouped: false, startExpanded: true, today: today,
                                              canRecord: day <= today, showsNextStep: day == today, focusedDetail: true,
                                              focusedTags: tagNames(for: rows.first))
                    }
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .navigationTitle("Routine")
                .navigationBarTitleDisplayMode(.inline)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done", action: { dismiss() })
                        .accessibilityIdentifier("routine.done")
                }
                if case .success(let snapshot) = result, snapshot.canBrowse {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("All routines") { browsingDay = true }
                            .accessibilityIdentifier("plan.routines.all")
                    }
                } else if !startInLibrary && focusedOccurrence == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            if let addRoutine { addRoutine() }
                            else { editing = .new(filter: filter) }
                        } label: {
                            Image(systemName: "plus")
                                .accessibilityLabel("Add a routine")
                        }
                    }
                }
            }
        }
        .presentationDetents(startInLibrary || dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(item: $editing) { selection in
            RoutineEditorSheet(store: store, calendar: calendar, selection: selection)
        }
        .tint(.white)
    }

    private func dayPage(_ result: DayProjection) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    dayContents(result)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }
            .task {
                guard isResuming, focusedOccurrence != nil, case .success(let projection) = result,
                      let next = projection.rows.first?.nextUncheckedStep else { return }
                await Task.yield()
                proxy.scrollTo(next.id)
            }
        }
        .navigationTitle("Routines")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var dayHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 10) {
                dayLabel.fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                libraryLink.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 8) {
                dayLabel
                libraryLink
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dayLabel: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            if focusedOccurrence == nil, let filter, let tag = TagIndex(tags: tags).tag(filter) {
                Text("Showing \(tag.name) routines")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private var libraryLink: some View {
        NavigationLink {
            RoutineLibraryView(store: store, calendar: calendar)
        } label: {
            RoutineUtilityLabel(title: "Manage routines", symbol: "slider.horizontal.3")
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func dayContents(_ result: DayProjection) -> some View {
        switch result {
        case .failure(let error):
            Text(error.localizedDescription)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        case .success(let projection):
            let occurrences = projection.rows
            let focused = focusedOccurrence != nil || occurrences.count == 1
            if !focused { dayHeader }
            if occurrences.isEmpty {
                Text(focusedOccurrence == nil ? "No routines scheduled for this day." : "This occurrence is no longer scheduled for this day.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                if focusedOccurrence == nil {
                    Button { editing = .new(filter: filter) } label: {
                        RoutineUtilityLabel(title: "Create a routine", symbol: "plus")
                    }
                    .buttonStyle(.plain)
                }
            } else {
                if !focused { progressHeader(for: occurrences) }
                if projection.hasOverlap {
                    Label("Scheduled routine times overlap", systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
            }
            let customGroups = display != RoutinePlannerDisplay.automatic.rawValue
            let grouped = !focused && (customGroups || occurrences.count > 4)
            if completedHidden && !focused && !grouped && !occurrences.isEmpty && occurrences.allSatisfy({ $0.completedAt != nil }) {
                Text("Completed routines are hidden.")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
            RoutineOccurrenceList(store: store, calendar: calendar, occurrences: occurrences,
                                  grouped: grouped,
                                  startExpanded: focused || display == RoutinePlannerDisplay.expanded.rawValue,
                                  today: today, canRecord: day <= today,
                                  initialGroup: customGroups ? nil : routineDayparts.first { part in
                                      occurrences.contains { $0.slot.daypart == part && $0.completedAt == nil && $0.skippedAt == nil }
                                  }, showsNextStep: (focusedOccurrence == nil || isResuming) && day == today,
                                  hideCompleted: !focused && completedHidden,
                                  focusedDetail: focused, focusedTags: focused ? tagNames(for: occurrences.first) : [],
                                  focusNextOnOpen: isResuming && focusedOccurrence != nil, openChecklist: { selectedChecklist = $0.id })
            if focused && (focusedOccurrence == nil || isResuming) { libraryLink }
        }
    }

    private func tagNames(for occurrence: RoutineOccurrence?) -> [String] {
        guard let occurrence else { return [] }
        let catalog = TagIndex(tags: tags)
        return occurrence.spec.tagKeys.compactMap { catalog.tag($0)?.name ?? occurrence.spec.tagLabels[$0] }
    }

    @ViewBuilder
    private func progressHeader(for occurrences: [RoutineOccurrence]) -> some View {
        if focusedOccurrence == nil {
            let hasCompleted = occurrences.contains { $0.completedAt != nil }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    progressLabel(occurrences).fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    visibilityToggle(enabled: hasCompleted).fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: 0) {
                    progressLabel(occurrences)
                    visibilityToggle(enabled: hasCompleted)
                }
            }
        } else {
            progressLabel(occurrences)
        }
    }

    private func progressLabel(_ occurrences: [RoutineOccurrence]) -> some View {
        Text(progressText(occurrences))
            .font(Theme.rowMetadata.monospacedDigit())
            .foregroundStyle(Theme.muted)
    }

    private func visibilityToggle(enabled: Bool) -> some View {
        Button {
            completedHidden.toggle()
        } label: {
            Label("Hide completed", systemImage: completedHidden ? "checkmark.circle.fill" : "circle")
                .font(Theme.rowMetadata.weight(.medium))
                .foregroundStyle(completedHidden ? .white : Theme.muted)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled && !completedHidden)
        .accessibilityValue(completedHidden ? "On" : "Off")
        .accessibilityAddTraits(completedHidden ? .isSelected : [])
    }
}

private struct RoutineUtilityLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .weekplanGlass(in: Capsule())
    }
}

private func routineRecords(on day: RoutineDay) -> Query<RoutineOccurrenceRecord, [RoutineOccurrenceRecord]> {
    let dayKey = day.rawValue
    return Query(filter: #Predicate<RoutineOccurrenceRecord> {
        $0.scheduledDayKey == dayKey || $0.originalDayKey == dayKey
    })
}

private enum RoutinePlannerDisplay: String, CaseIterable, Identifiable {
    case automatic, collapsed, expanded
    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: return "Automatic"
        case .collapsed: return "Collapsed groups"
        case .expanded: return "Expanded groups"
        }
    }
}

private func progressText(_ rows: [RoutineOccurrence], showsDone: Bool = true) -> String {
    let relevant = rows.filter { $0.skippedAt == nil }
    guard !relevant.isEmpty else { return "All skipped" }
    let done = relevant.filter { $0.completedAt != nil }.count
    return showsDone ? "\(done) of \(relevant.count) done" : "\(done) of \(relevant.count)"
}

private let routineDayparts: [RoutineDaypart] = [.morning, .afternoon, .evening, .beforeBed, .anytime]

private func daypartTitle(_ value: RoutineDaypart) -> String {
    switch value {
    case .morning: return "Morning"
    case .afternoon: return "Afternoon"
    case .evening: return "Evening"
    case .beforeBed: return "Before bed"
    case .anytime: return "Anytime"
    }
}

private func timeText(_ slot: RoutineSlot, calendar: Calendar) -> String {
    if let minutes = slot.minutes {
        return clockLabel(minutes, calendar: calendar)
    }
    if let context = slot.context, !context.isEmpty { return context }
    return daypartTitle(slot.daypart)
}

private struct RoutineOccurrenceList: View {
    private struct MoveSelection: Identifiable {
        let occurrence: RoutineOccurrence
        var id: String { occurrence.id }
    }

    private struct ChangeFeedback {
        let receipt: RoutineUndo
        let message: String
    }

    let store: RoutineStore
    let calendar: Calendar
    let occurrences: [RoutineOccurrence]
    let grouped: Bool
    let startExpanded: Bool
    let today: RoutineDay
    let canRecord: Bool
    var initialGroup: RoutineDaypart? = nil
    var showsNextStep = false
    var hideCompleted = false
    var focusedDetail = false
    var focusedTags: [String] = []
    var focusNextOnOpen = false
    var openChecklist: ((RoutineOccurrence) -> Void)?

    @AppStorage("routinePlannerDisplay") private var display = RoutinePlannerDisplay.automatic.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedGroups: Set<RoutineDaypart> = []
    @State private var moveSelection: MoveSelection?
    @State private var lastChange: ChangeFeedback?
    @State private var issue: String?
    @State private var feedback = 0
    @AccessibilityFocusState(for: .voiceOver) private var focusedStep: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if focusedDetail, let occurrence = occurrences.first {
                focusedOccurrence(occurrence)
            } else if grouped {
                ForEach(routineDayparts, id: \.self) { part in
                    let rows = occurrences.filter { $0.slot.daypart == part }
                    if !rows.isEmpty {
                        daypartGroup(part, rows: rows)
                    }
                }
            } else {
                routineRows(rowsToDisplay(occurrences))
            }
            if let lastChange {
                RoutineFeedbackLine(message: lastChange.message) {
                    undoChange(lastChange.receipt)
                } hide: {
                    self.lastChange = nil
                }
            }
        }
        .task { resetDisclosure() }
        .onChange(of: display) { _, _ in resetDisclosure() }
        .onChange(of: focusedDetail) { _, _ in resetDisclosure() }
        .sensoryFeedback(.selection, trigger: feedback)
        .sheet(item: $moveSelection) { selection in
            RoutineMoveSheet(store: store, calendar: calendar, occurrence: selection.occurrence) { receipt in
                register(receipt, message: "Routine moved")
            }
        }
        .alert("Couldn’t update routine", isPresented: issuePresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(issue ?? "")
        }
    }

    private var issuePresented: Binding<Bool> {
        Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
    }

    private func resetDisclosure() {
        expandedGroups = startExpanded ? Set(routineDayparts) : Set(initialGroup.map { [$0] } ?? [])
    }

    private func daypartGroup(_ part: RoutineDaypart, rows: [RoutineOccurrence]) -> some View {
        let isExpanded = expandedGroups.contains(part)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                    if isExpanded { expandedGroups.remove(part) }
                    else { expandedGroups.insert(part) }
                }
            } label: {
                HStack(spacing: 12) {
                    Text(daypartTitle(part)).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                    Text(progressText(rows))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(Theme.muted)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            if isExpanded {
                let visibleRows = rowsToDisplay(rows)
                if visibleRows.isEmpty {
                    Text("Completed routines are hidden.")
                        .font(Theme.rowMetadata)
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, 12)
                        .padding(.vertical, 8)
                } else {
                    routineRows(visibleRows)
                }
            }
            Line()
        }
    }

    private func rowsToDisplay(_ rows: [RoutineOccurrence]) -> [RoutineOccurrence] {
        hideCompleted ? rows.filter { $0.completedAt == nil } : rows
    }

    private func routineRows(_ rows: [RoutineOccurrence]) -> some View {
        ForEach(rows, id: \.id) { occurrence in
            occurrenceRow(occurrence)
            Line()
        }
    }

    private func focusedOccurrence(_ occurrence: RoutineOccurrence) -> some View {
        let hasSteps = !occurrence.steps.isEmpty
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Text(occurrence.spec.title)
                    .font(.title.weight(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                occurrenceMenu(occurrence, hasSteps: hasSteps)
            }
            HStack(spacing: 12) {
                Text(occurrenceMetadata(occurrence))
                    .font(Theme.rowMetadata.monospacedDigit())
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                RoutineProgressMeter(completed: occurrence.completedStepCount, total: occurrence.steps.count,
                                     quiet: occurrence.completedAt != nil || occurrence.skippedAt != nil)
            }
            if !focusedTags.isEmpty {
                Text(focusedTags.joined(separator: " · "))
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
                    .accessibilityLabel("Tags: \(focusedTags.joined(separator: ", "))")
            }
            if let completed = occurrence.completedAt {
                Text("Recorded \(completed.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
            if occurrence.originalDay != occurrence.scheduledDay, let original = occurrence.originalDay.date(in: calendar) {
                Text("Moved from \(original.formatted(.dateTime.month(.abbreviated).day()))")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
            if !occurrence.spec.notes.isEmpty {
                Text(occurrence.spec.notes).font(.subheadline)
            }
            Line()
            if hasSteps {
                steps(for: occurrence)
            } else if canRecord && occurrence.skippedAt == nil {
                let done = occurrence.completedAt != nil
                Button(done ? "Reopen routine" : "Mark done") {
                    perform(done ? "Routine reopened" : "Routine completed") { try store.toggle(occurrence) }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .padding(.vertical, 8)
    }

    private func occurrenceMetadata(_ occurrence: RoutineOccurrence) -> String {
        var details: [String] = []
        if let date = occurrence.scheduledDay.date(in: calendar) {
            details.append(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
        }
        details.append(timeText(occurrence.slot, calendar: calendar))
        if !occurrence.steps.isEmpty {
            details.append("\(occurrence.completedStepCount) of \(occurrence.steps.count) steps")
        }
        if occurrence.skippedAt != nil { details.append("Skipped") }
        return details.joined(separator: " · ")
    }

    private func occurrenceRow(_ occurrence: RoutineOccurrence) -> some View {
        let hasSteps = !occurrence.steps.isEmpty
        let status = occurrence.status(asOf: today)
        let done = status == .completed
        let skipped = status == .skipped
        let timing = timeText(occurrence.slot, calendar: calendar)
        return HStack(alignment: .center, spacing: 0) {
            if hasSteps {
                checklistDisclosure(occurrence, timing: timing, status: status)
            } else {
                Button {
                    perform(done ? "Routine reopened" : "Routine completed") { try store.toggle(occurrence) }
                } label: {
                    CompletionMark(completed: done)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canRecord || skipped)
                .accessibilityLabel(done ? "Reopen \(occurrence.spec.title)" : "Complete \(occurrence.spec.title)")
                .accessibilityValue("\(timing). \(status.rawValue)")
                Button { openChecklist?(occurrence) } label: {
                    routineTitle(occurrence, details: status == .pending ? timing : "\(timing) · \(status.rawValue)")
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens routine details")
            }
            occurrenceMenu(occurrence, hasSteps: hasSteps)
        }
    }

    private func checklistDisclosure(_ occurrence: RoutineOccurrence, timing: String,
                                     status: RoutineOccurrenceStatus) -> some View {
        let count = "\(occurrence.completedStepCount) of \(occurrence.steps.count) steps"
        let done = status == .completed
        let details = status == .skipped ? "\(timing) · \(count) · Skipped" : "\(timing) · \(count)"
        return Button {
            openChecklist?(occurrence)
        } label: {
            HStack(spacing: 0) {
                Group {
                    if done {
                        CompletionMark(completed: true)
                    } else {
                        Image(systemName: occurrence.spec.symbol)
                            .font(.body)
                            .foregroundStyle(occurrence.spec.color != nil ? RoutineAppearance.accent(occurrence.spec.color) : Theme.muted)
                    }
                }
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
                routineTitle(occurrence, details: details)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                    .padding(.leading, 8)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Show \(occurrence.spec.title) steps")
        .accessibilityValue("\(timing). \(count). \(status.rawValue)")
    }

    private func routineTitle(_ occurrence: RoutineOccurrence, details: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(occurrence.spec.title)
                .font(Theme.rowTitle)
                .foregroundStyle(occurrence.skippedAt == nil ? .white : Theme.muted)
            Text(details)
                .font(Theme.rowMetadata.monospacedDigit())
                .foregroundStyle(Theme.muted)
            if startExpanded, let time = occurrence.completedAt {
                Text("Recorded \(time.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
            if startExpanded, occurrence.originalDay != occurrence.scheduledDay,
               let original = occurrence.originalDay.date(in: calendar) {
                Text("Moved from \(original.formatted(.dateTime.month(.abbreviated).day()))")
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func occurrenceMenu(_ occurrence: RoutineOccurrence, hasSteps: Bool) -> some View {
        Menu {
            if canRecord {
                if occurrence.completedAt != nil || occurrence.skippedAt != nil {
                    Button("Reopen", systemImage: "arrow.uturn.backward") {
                        perform("Routine reopened") { try store.reopen(occurrence) }
                    }
                } else {
                    Button(hasSteps ? "Mark all done" : "Mark done", systemImage: "checkmark") {
                        perform("Routine completed") { try store.markAllDone(occurrence) }
                    }
                }
            }
            if occurrence.completedAt == nil && occurrence.skippedAt == nil {
                Button("Skip this occurrence", systemImage: "forward.end") {
                    perform("Routine skipped") { try store.skip(occurrence) }
                }
                Button("Move to another day", systemImage: "calendar") {
                    moveSelection = MoveSelection(occurrence: occurrence)
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Actions for \(occurrence.spec.title)")
    }

    private func steps(for occurrence: RoutineOccurrence) -> some View {
        let reservesNextCue = showsNextStep && canRecord && occurrence.skippedAt == nil
        let nextID = reservesNextCue && occurrence.completedAt == nil
            ? occurrence.nextUncheckedStep?.id : nil
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(occurrence.steps, id: \.id) { step in
                stepRow(step, in: occurrence, isNext: step.id == nextID, reservesNextCue: reservesNextCue)
                    .id(step.id)
                Line().padding(.leading, 44)
            }
            if canRecord && occurrence.skippedAt == nil {
                checklistActions(for: occurrence)
            }
        }
        .task(id: occurrence.id) {
            guard focusNextOnOpen, let nextID else { return }
            await Task.yield()
            focusedStep = nextID
        }
    }

    private func stepRow(_ step: RoutineStep, in occurrence: RoutineOccurrence,
                         isNext: Bool, reservesNextCue: Bool) -> some View {
        let checked = occurrence.completedSteps[step.id] != nil
        return Button {
            perform(checked ? "Step reopened" : "Step completed") {
                try store.toggle(occurrence, stepID: step.id)
            }
        } label: {
            HStack(spacing: 0) {
                CompletionMark(completed: checked)
                    .frame(width: 44, height: 44)
                Text(step.title)
                    .foregroundStyle(checked ? Theme.muted : .white)
                    .fixedSize(horizontal: false, vertical: true)
                if let amount = step.amount, !amount.isEmpty {
                    Text(amount)
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, 6)
                }
                Spacer(minLength: 8)
                if reservesNextCue {
                    Text("Next")
                        .font(Theme.rowMetadata)
                        .foregroundStyle(Theme.muted)
                        .padding(.trailing, 8)
                        .opacity(isNext ? 1 : 0)
                        .accessibilityHidden(true)
                }
            }
            .font(.subheadline)
            .frame(minHeight: 44)
            .background(isNext ? Theme.surface : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canRecord || occurrence.skippedAt != nil)
        .accessibilityLabel(step.amount.map { "\(step.title), \($0)" } ?? step.title)
        .accessibilityValue(checked ? "Done" : isNext ? "Next. Not checked off" : "Not checked off")
        .accessibilityHint(checked ? "Reopen step" : "Complete step")
        .accessibilityFocused($focusedStep, equals: step.id)
    }

    private func checklistActions(for occurrence: RoutineOccurrence) -> some View {
        let done = occurrence.completedAt != nil
        return Button {
            perform(done ? "Routine reopened" : "Routine completed") {
                if done { return try store.reopen(occurrence) }
                return try store.markAllDone(occurrence)
            }
        } label: {
            Text(done ? "Reopen routine" : "Mark all done")
                .font(.body.weight(.semibold))
                .foregroundStyle(done ? Color.white : Color.black)
                .frame(maxWidth: .infinity, minHeight: 46)
                .padding(.vertical, 2)
                .background(done ? Theme.raised : .white, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
    }

    private func perform(_ message: String, change: () throws -> RoutineUndo) {
        do { register(try change(), message: message) }
        catch { issue = error.localizedDescription }
    }

    private func register(_ receipt: RoutineUndo, message: String) {
        lastChange = ChangeFeedback(receipt: receipt, message: message)
        feedback += 1
    }

    private func undoChange(_ receipt: RoutineUndo) {
        do {
            try store.undo(receipt)
            lastChange = nil
        } catch {
            issue = error.localizedDescription
        }
    }
}

private struct RoutineFeedbackLine: View {
    let message: String
    let undo: () -> Void
    let hide: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .accessibilityAddTraits(.updatesFrequently)
            Spacer(minLength: 0)
            Button("Undo", action: undo)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .frame(minWidth: 44, minHeight: 44)
            Button(action: hide) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Dismiss undo")
        }
        .buttonStyle(.plain)
    }
}

private struct RoutineMoveSheet: View {
    let store: RoutineStore
    let calendar: Calendar
    let occurrence: RoutineOccurrence
    let finished: (RoutineUndo) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var destination: Date
    @State private var collision = false
    @State private var issue: String?

    init(store: RoutineStore, calendar: Calendar, occurrence: RoutineOccurrence,
         finished: @escaping (RoutineUndo) -> Void) {
        self.store = store
        self.calendar = calendar
        self.occurrence = occurrence
        self.finished = finished
        let scheduled = occurrence.scheduledDay.date(in: calendar) ?? .now
        _destination = State(initialValue: calendar.date(byAdding: .day, value: 1, to: scheduled) ?? scheduled)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Move to", selection: $destination, displayedComponents: .date)
                if let issue {
                    Text(issue).font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Move routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Move") { move(keepBoth: false) }
                        .disabled(RoutineDay(destination, calendar: calendar) == occurrence.scheduledDay)
                }
            }
            .confirmationDialog("This routine is already scheduled on that day.", isPresented: $collision,
                                titleVisibility: .visible) {
                Button("Move and keep both") { move(keepBoth: true) }
                Button("Choose another day", role: .cancel) {}
            }
        }
        .tint(.white)
    }

    private func move(keepBoth: Bool) {
        let day = RoutineDay(destination, calendar: calendar)
        do {
            let receipt = try store.move(occurrence, to: day, allowCollision: keepBoth)
            finished(receipt)
            dismiss()
        } catch RoutineError.collision {
            collision = true
        } catch {
            issue = error.localizedDescription
        }
    }
}

private struct RoutineLibraryView: View {
    let store: RoutineStore
    let calendar: Calendar

    @Query private var definitions: [RoutineDefinition]
    @Query private var revisions: [RoutineRevision]
    @AppStorage("routinePlannerDisplay") private var display = RoutinePlannerDisplay.automatic.rawValue
    @State private var editing: RoutineEditorSelection?
    @State private var selectedState: RoutineDefinitionState = .active

    private var summaries: Result<[RoutineSummary], Error> {
        _ = (definitions.count, revisions.count)
        return Result { try store.summaries(asOf: RoutineDay(.now, calendar: calendar)) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                libraryActions.padding(.bottom, 12)
                statusSelector.padding(.bottom, 12)
                selectionRows
                VStack(alignment: .leading, spacing: 2) {
                    Text("Planner")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Picker("Routine groups", selection: $display) {
                        ForEach(RoutinePlannerDisplay.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .frame(minHeight: 44)
                    Text("The day planner shows one summary. Choose how routine groups open in its detail sheet.")
                        .font(Theme.rowMetadata)
                        .foregroundStyle(Theme.muted)
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Manage routines")
        .navigationBarTitleDisplayMode(.inline)
        .tint(.white)
        .sheet(item: $editing) { selection in
            RoutineEditorSheet(store: store, calendar: calendar, selection: selection)
        }
    }

    private var libraryActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                createButton.fixedSize(horizontal: true, vertical: false)
                templateMenu.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 4) {
                createButton
                templateMenu
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var createButton: some View {
        Button { editing = .new(filter: nil) } label: {
            RoutineUtilityLabel(title: "Create a routine", symbol: "plus")
        }
        .buttonStyle(.plain)
    }

    private var templateMenu: some View {
        Menu {
            Button("Weekly Reset", systemImage: "calendar") { editing = .weeklyReset }
        } label: {
            Label("Start from a template", systemImage: "sparkles")
                .font(Theme.rowMetadata.weight(.medium))
                .foregroundStyle(.white)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private var statusSelector: some View {
        WeekplanGlassGroup(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                statusButtons(in: HStackLayout(spacing: 6))
                statusButtons(in: VStackLayout(alignment: .leading, spacing: 2))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Routine status")
    }

    private func statusButtons(in layout: some Layout) -> some View {
        layout {
            ForEach(RoutineDefinitionState.allCases, id: \.self) { state in
                let selected = selectedState == state
                Button { selectedState = state } label: {
                    let title = Text(state.rawValue.capitalized)
                        .font(Theme.rowMetadata.weight(.semibold))
                        .foregroundStyle(selected ? .white : Theme.muted)
                        .padding(.horizontal, 11)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Capsule())
                    if selected {
                        title.weekplanGlass(in: Capsule())
                    } else {
                        title
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var selectionRows: some View {
        switch summaries {
        case .failure(let error):
            Text(error.localizedDescription)
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        case .success(let summaries):
            let visible = summaries.filter { $0.state == selectedState }
            if visible.isEmpty {
                Text("No \(selectedState.rawValue) routines.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            } else {
                ForEach(visible) { summary in
                    NavigationLink {
                        RoutineOverview(store: store, calendar: calendar, id: summary.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: summary.spec.symbol)
                                .foregroundStyle(summary.spec.color == nil ? Theme.muted : RoutineAppearance.accent(summary.spec.color))
                                .frame(width: 32)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(summary.spec.title).font(Theme.rowTitle)
                                    .foregroundStyle(.white)
                                Text(summary.spec.summary)
                                    .font(Theme.rowMetadata)
                                    .foregroundStyle(Theme.muted)
                            }
                            .frame(minHeight: 44, alignment: .leading)
                            Spacer(minLength: 2)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.muted)
                                .accessibilityHidden(true)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Line()
                }
            }
        }
    }
}

private struct RoutineOverview: View {
    let store: RoutineStore
    let calendar: Calendar
    let id: UUID

    @Query private var revisions: [RoutineRevision]
    @Query private var records: [RoutineOccurrenceRecord]
    @Environment(\.dismiss) private var dismiss
    @State private var edit: RoutineEditorSelection?
    @State private var pauseUntil = false
    @State private var resumeDate = Date.now
    @State private var confirmDeletion = false
    @State private var issue: String?
    @State private var undo: RoutineUndo?
    @State private var updateMessage = ""

    init(store: RoutineStore, calendar: Calendar, id: UUID) {
        self.store = store
        self.calendar = calendar
        self.id = id
        let today = RoutineDay(.now, calendar: calendar)
        let start = today.adding(days: -7)?.rawValue ?? today.rawValue
        let end = today.rawValue
        _records = Query(filter: #Predicate<RoutineOccurrenceRecord> {
            $0.routineID == id && (($0.scheduledDayKey >= start && $0.scheduledDayKey < end) ||
                ($0.originalDayKey >= start && $0.originalDayKey < end))
        })
        _resumeDate = State(initialValue: calendar.date(byAdding: .day, value: 7, to: .now) ?? .now)
    }

    private var today: RoutineDay { RoutineDay(.now, calendar: calendar) }
    private var earliestResumeDate: Date { today.adding(days: 1)?.date(in: calendar) ?? .now }

    private var summary: Result<RoutineSummary?, Error> {
        _ = revisions.count
        return Result { try store.summaries(asOf: today).first { $0.id == id } }
    }

    var body: some View {
        Form {
            switch summary {
            case .failure(let error):
                Text(error.localizedDescription)
                    .foregroundStyle(Theme.muted)
            case .success(.none):
                Text("This routine is no longer available.")
                    .foregroundStyle(Theme.muted)
            case .success(.some(let summary)):
                overviewSections(summary)
            }
            if let undo {
                RoutineFeedbackLine(message: updateMessage) { undoChange(undo) } hide: { self.undo = nil }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Routine details")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $edit) { selection in
            RoutineEditorSheet(store: store, calendar: calendar, selection: selection) { receipt in
                register(receipt, "Routine updated")
            }
        }
        .sheet(isPresented: $pauseUntil) { pauseSheet }
        .confirmationDialog("Delete this routine and its history?", isPresented: $confirmDeletion, titleVisibility: .visible) {
            Button("Delete routine and history", role: .destructive) {
                do { try store.delete(id); dismiss() }
                catch { issue = error.localizedDescription }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Archiving keeps scheduled activity and progress you’ve already recorded.")
        }
        .alert("Couldn’t update routine", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(issue ?? "")
        }
        .tint(.white)
    }

    @ViewBuilder
    private func overviewSections(_ summary: RoutineSummary) -> some View {
        Section {
            Text(summary.spec.title).font(.title3.weight(.semibold))
            LabeledContent("Repeats", value: summary.spec.summary)
            LabeledContent("Status", value: summary.state.rawValue.capitalized)
            if let resume = summary.resumeDay?.date(in: calendar), summary.state == .paused {
                LabeledContent("Resumes", value: resume.formatted(.dateTime.month(.abbreviated).day()))
            }
            if !summary.spec.notes.isEmpty {
                Text(summary.spec.notes)
                    .font(Theme.rowMetadata)
                    .foregroundStyle(Theme.muted)
            }
        }
        consistency
        Section {
            Button("Edit future occurrences") { edit = .existing(summary) }
            switch summary.state {
            case .active:
                Button("Pause routine") {
                    change("Routine paused") { try store.pause(id, on: today) }
                }
                Button("Pause until…") { pauseUntil = true }
            case .paused:
                Button("Resume routine") {
                    change("Routine resumed") { try store.resume(id, on: today) }
                }
            case .archived:
                Button("Restore routine") {
                    change("Routine restored") { try store.resume(id, on: today) }
                }
            }
            if summary.state != .archived {
                Button("Archive routine") {
                    change("Routine archived") { try store.archive(id, on: today) }
                }
            }
            Button("Delete routine", role: .destructive) { confirmDeletion = true }
        }
    }

    @ViewBuilder
    private var consistency: some View {
        let _ = records.map(\.mutationID)
        if let from = today.adding(days: -7), let through = today.adding(days: -1),
           let projected = try? store.occurrences(from: from, through: through) {
            let rows = projected.filter { $0.routineID == id }
            let counted = rows.filter { $0.skippedAt == nil }
            if !rows.isEmpty {
                Section {
                    LabeledContent("Completed", value: "\(counted.filter { $0.completedAt != nil }.count) of \(counted.count)")
                    let partial = counted.filter { $0.status(asOf: today) == .partial }.count
                    if partial > 0 { LabeledContent("Partially completed", value: String(partial)) }
                    let skipped = rows.count - counted.count
                    if skipped > 0 { LabeledContent("Skipped", value: String(skipped)) }
                } header: {
                    Text("Last 7 days")
                } footer: {
                    Text("Includes the previous seven days. Skipped occurrences are excluded from the completion total.")
                }
            }
        }
    }

    private var pauseSheet: some View {
        NavigationStack {
            Form {
                DatePicker("Resume on", selection: $resumeDate, in: earliestResumeDate..., displayedComponents: .date)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Pause routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { pauseUntil = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Pause") {
                        pauseUntil = false
                        change("Routine paused") { try store.pause(id, on: today, resumeOn: RoutineDay(resumeDate, calendar: calendar)) }
                    }
                }
            }
        }
        .tint(.white)
    }

    private func change(_ message: String, commit: () throws -> RoutineUndo) {
        do { register(try commit(), message) }
        catch { issue = error.localizedDescription }
    }

    private func register(_ receipt: RoutineUndo, _ message: String) {
        undo = receipt
        updateMessage = message
    }

    private func undoChange(_ receipt: RoutineUndo) {
        do {
            try store.undo(receipt)
            undo = nil
        } catch {
            issue = error.localizedDescription
        }
    }
}

private enum RoutineEditorSelection: Identifiable {
    case new(filter: UUID?)
    case weeklyReset
    case existing(RoutineSummary)

    var id: String {
        switch self {
        case .new: return "new"
        case .weeklyReset: return "weekly-reset"
        case .existing(let routine): return routine.id.uuidString
        }
    }

    var initialSpec: RoutineSpec {
        switch self {
        case .new(let filter):
            return RoutineSpec(title: "", tagKeys: filter.map { [$0] } ?? [])
        case .weeklyReset:
            return RoutineSpec(title: "Weekly Reset", symbol: "repeat", rule: .weekdays([1]),
                               slots: [RoutineSlot(daypart: .evening)], steps: [
                                   RoutineStep(title: "Review unfinished tasks"),
                                   RoutineStep(title: "Look at the week ahead"),
                                   RoutineStep(title: "Choose next week’s priorities"),
                                   RoutineStep(title: "Check for anything missing")
                               ])
        case .existing(let routine):
            return routine.spec
        }
    }

    var existingID: UUID? {
        if case .existing(let routine) = self { return routine.id }
        return nil
    }
}

private struct RoutineEditorSheet: View {
    let store: RoutineStore
    let calendar: Calendar
    let selection: RoutineEditorSelection
    let saved: ((RoutineUndo) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @State private var spec: RoutineSpec
    @State private var tagNames: [String] = []
    @State private var showTags = false
    @State private var effectiveDate: Date
    @State private var issue: String?

    init(store: RoutineStore, calendar: Calendar, selection: RoutineEditorSelection,
         saved: ((RoutineUndo) -> Void)? = nil) {
        self.store = store
        self.calendar = calendar
        self.selection = selection
        self.saved = saved
        _spec = State(initialValue: selection.initialSpec)
        let tomorrow = RoutineDay(.now, calendar: calendar).adding(days: 1)?.date(in: calendar) ?? .now
        _effectiveDate = State(initialValue: tomorrow)
    }

    private var earliestEffectiveDate: Date {
        let tomorrow = RoutineDay(.now, calendar: calendar).adding(days: 1)?.date(in: calendar) ?? .now
        return calendar.startOfDay(for: tomorrow)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if case .weeklyReset = selection {
                        Text("Edit the schedule or steps before adding this routine.")
                            .font(Theme.rowMetadata)
                            .foregroundStyle(Theme.muted)
                    }
                    TextField("Routine name", text: $spec.title, axis: .vertical)
                        .font(.title3.weight(.semibold))
                        .padding(12)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12))
                    Button { showTags = true } label: {
                        LabeledContent("Tags", value: tagNames.isEmpty ? "Add tags" : tagNames.joined(separator: ", "))
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if selection.existingID != nil {
                        DatePicker("Changes begin", selection: $effectiveDate, in: earliestEffectiveDate..., displayedComponents: .date)
                    }
                    RoutineSpecFields(spec: $spec, calendar: calendar)
                    if let issue {
                        Label(issue, systemImage: "exclamationmark.circle")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(selection.existingID == nil ? "New routine" : "Edit future occurrences")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selection.existingID == nil ? "Add" : "Save", action: commit)
                        .disabled(spec.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .onAppear {
            let catalog = TagIndex(tags: tags)
            tagNames = spec.tagKeys.compactMap { catalog.tag($0)?.name }
        }
        .sheet(isPresented: $showTags) { TagPicker(names: $tagNames, tags: tags) }
        .tint(.white)
    }

    private func commit() {
        do {
            var draft = spec
            draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            try draft.validate()
            let resolved = try TagStore(context: context).resolve(tagNames)
            draft.tagKeys = resolved.map(\.key)
            draft.tagLabels = Dictionary(uniqueKeysWithValues: resolved.map { ($0.key, $0.name) })
            let receipt: RoutineUndo
            if let id = selection.existingID {
                receipt = try store.edit(id, spec: draft, effectiveOn: RoutineDay(effectiveDate, calendar: calendar))
            } else {
                receipt = try store.create(draft)
            }
            saved?(receipt)
            dismiss()
        } catch {
            context.rollback()
            issue = error.localizedDescription
        }
    }
}

extension RoutineStep {
    var reviewLabel: String {
        guard let amount, !amount.isEmpty else { return title }
        return "\(title) · \(amount)"
    }
}

private struct RoutineStepNameField: View {
    @Binding var step: RoutineStep
    @FocusState private var focused: Bool
    @State private var original: RoutineStep?
    @State private var input: String?

    var body: some View {
        // Keep the unmodified text under the cursor while updating the saveable
        // model immediately. Add and Save can run before focus leaves the field.
        TextField("Step name", text: Binding(
            get: { input ?? step.title },
            set: { name in
                let initial = original ?? step
                original = initial
                input = name
                var edited = RoutineCapture.editedStep(initial, name: name)
                edited.slotIDs = step.slotIDs
                step = edited
            }
        ), axis: .vertical)
        .focused($focused)
        .onChange(of: focused) { _, active in
            if !active {
                original = nil
                input = nil
            }
        }
    }
}

/// The same routine fields are available to manual entry and the capture review.
struct RoutineSpecFields: View {
    @Binding var spec: RoutineSpec
    let calendar: Calendar
    @State private var pendingRemoval: RoutineSpec?
    @State private var removalMessage = ""
    @State private var showSteps: Bool
    @State private var showDetails = false

    init(spec: Binding<RoutineSpec>, calendar: Calendar) {
        _spec = spec
        self.calendar = calendar
        _showSteps = State(initialValue: !spec.wrappedValue.steps.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            repeatFields
            RoutineSlotFields(slots: $spec.slots, calendar: calendar, remove: removeTime)
            stepsFields
            DisclosureGroup("More options", isExpanded: $showDetails) {
                detailsFields
                    .padding(.top, 6)
            }
            .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.plain)
        .tint(.white)
        .alert("Remove this time?", isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), presenting: pendingRemoval) { updated in
            Button("Remove time") { spec = updated }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text(removalMessage)
        }
    }

    private func removeTime(_ id: UUID) {
        var updated = spec
        updated.slots.removeAll { $0.id == id }
        let moved = updated.keepStepsOnExistingTimes()
        if moved.isEmpty {
            spec = updated
        } else {
            removalMessage = "These steps will now appear at every remaining time: " + moved.joined(separator: ", ")
            pendingRemoval = updated
        }
    }

    private var weekdays: Set<Int> {
        if case .weekdays(let values) = spec.rule { return values }
        return []
    }

    private var customRepeat: Binding<Bool> {
        Binding(get: {
            if case .weekdays = spec.rule { return true }
            return false
        }, set: { spec.rule = $0 ? .weekdays(Set(2...6)) : .daily })
    }

    private var repeatFields: some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("Repeat", selection: customRepeat) {
                Text("Every day").tag(false)
                Text("Selected days").tag(true)
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
            if customRepeat.wrappedValue {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 2)], spacing: 5) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        let selected = weekdays.contains(day)
                        let outline = RoundedRectangle(cornerRadius: 9)
                        Button {
                            var selected = weekdays
                            if !selected.insert(day).inserted { selected.remove(day) }
                            spec.rule = .weekdays(selected)
                        } label: {
                            Text(calendar.shortWeekdaySymbols[day - 1])
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .foregroundStyle(selected ? .white : Theme.muted)
                                .background(selected ? .white.opacity(0.15) : Theme.surface, in: outline)
                                .overlay { outline.strokeBorder(selected ? .white.opacity(0.4) : .clear) }
                        }
                        .accessibilityLabel(calendar.weekdaySymbols[day - 1])
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Repeat days")
            }
        }
    }

    private var stepsFields: some View {
        DisclosureGroup(isExpanded: $showSteps) {
            VStack(alignment: .leading, spacing: 3) {
                ForEach($spec.steps, id: \.id) { $step in
                    let stepID = step.id
                    HStack(spacing: 7) {
                        RoutineStepNameField(step: $step)
                            .font(.subheadline)
                            .frame(minHeight: 44)
                        stepActions(id: stepID, name: step.title)
                    }
                    TextField("Amount (optional)", text: Binding(
                        get: { step.amount ?? "" },
                        set: { step.amount = $0.isEmpty ? nil : $0 }
                    ), axis: .vertical)
                    .accessibilityLabel("Amount for \(step.title)")
                    .font(.subheadline)
                    .frame(minHeight: 44)
                    if (step.amount?.count ?? 0) > 40 {
                        Text("Use 40 characters or fewer for an amount.").font(.footnote)
                    }
                    if spec.slots.count > 1 {
                        stepTimes($step)
                    }
                    Line()
                }
                Button("Add a step", systemImage: "plus") {
                    spec.steps.append(RoutineStep(title: ""))
                }
                .foregroundStyle(.white)
                .frame(minHeight: 44)
            }
            .padding(.top, 7)
        } label: {
            HStack {
                Text("Steps").font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
                Text(spec.steps.isEmpty ? "Optional" : String(spec.steps.count))
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private func stepTimes(_ step: Binding<RoutineStep>) -> some View {
        let chosen = step.wrappedValue.slotIDs ?? []
        let names = spec.slots.filter { chosen.contains($0.id) }.map(\.title)
        return Menu {
            Button {
                step.wrappedValue.slotIDs = nil
            } label: {
                if chosen.isEmpty { Label("All times", systemImage: "checkmark") }
                else { Text("All times") }
            }
            ForEach(spec.slots) { slot in
                Button {
                    var ids = step.wrappedValue.slotIDs ?? []
                    if ids.contains(slot.id) { ids.removeAll { $0 == slot.id } }
                    else { ids.append(slot.id) }
                    step.wrappedValue.slotIDs = ids.isEmpty || ids.count == spec.slots.count ? nil : ids
                } label: {
                    if chosen.contains(slot.id) { Label(slot.title, systemImage: "checkmark") }
                    else { Text(slot.title) }
                }
            }
        } label: {
            LabeledContent("At", value: chosen.isEmpty ? "All times" : names.joined(separator: ", "))
                .frame(minHeight: 44)
        }
        .accessibilityLabel("Times for \(step.wrappedValue.title)")
        .accessibilityValue(chosen.isEmpty ? "All times" : names.joined(separator: ", "))
    }

    private func stepActions(id: UUID, name: String) -> some View {
        Menu {
            if let index = spec.steps.firstIndex(where: { $0.id == id }) {
                if index > 0 {
                    Button("Move earlier", systemImage: "arrow.up") { reorder(id, offset: -1) }
                }
                if index + 1 < spec.steps.count {
                    Button("Move later", systemImage: "arrow.down") { reorder(id, offset: 1) }
                }
            }
            Button("Remove step", systemImage: "trash", role: .destructive) {
                spec.steps.removeAll { $0.id == id }
            }
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(Theme.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(name.isEmpty ? "Step options" : "Options for \(name)")
    }

    private func reorder(_ id: UUID, offset: Int) {
        guard let index = spec.steps.firstIndex(where: { $0.id == id }),
              spec.steps.indices.contains(index + offset) else { return }
        spec.steps.swapAt(index, index + offset)
    }

    private var detailsFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            TextField("Notes", text: $spec.notes, axis: .vertical)
                .frame(minHeight: 44)
            TextField("Estimated minutes", text: Binding(
                get: { spec.durationMinutes.map(String.init) ?? "" },
                set: { spec.durationMinutes = Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            ))
            .keyboardType(.numberPad)
            .frame(minHeight: 44)
            optionalDay("Start date", value: $spec.startDay)
            optionalDay("End date", value: $spec.endDay)
            Picker("Icon", selection: $spec.symbol) {
                ForEach(RoutineAppearance.symbols, id: \.symbol) { choice in
                    Label(choice.title, systemImage: choice.symbol).tag(choice.symbol)
                }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
            Picker("Color", selection: $spec.color) {
                Text("Weekplan").tag(nil as String?)
                ForEach(RoutineAppearance.colors, id: \.self) { color in
                    Text(color).tag(Optional(color))
                }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func optionalDay(_ title: String, value: Binding<RoutineDay?>) -> some View {
        Toggle(title, isOn: Binding(
            get: { value.wrappedValue != nil },
            set: { value.wrappedValue = $0 ? RoutineDay(.now, calendar: calendar) : nil }
        ))
        .frame(minHeight: 44)
        if value.wrappedValue != nil {
            DatePicker(title, selection: Binding(
                get: { value.wrappedValue?.date(in: calendar) ?? .now },
                set: { value.wrappedValue = RoutineDay($0, calendar: calendar) }
            ), displayedComponents: .date)
        }
    }
}

private struct RoutineSlotFields: View {
    @Binding var slots: [RoutineSlot]
    let calendar: Calendar
    let remove: (UUID) -> Void
    @State private var showOptions: Set<UUID> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach($slots, id: \.id) { $slot in
                slotFields($slot)
                Line()
            }
            Button("Add another time", systemImage: "plus") {
                let next = routineDayparts.first(where: { candidate in !slots.contains { $0.daypart == candidate } }) ?? .anytime
                slots.append(RoutineSlot(daypart: next))
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .frame(minHeight: 44)
        }
    }

    private func slotFields(_ slot: Binding<RoutineSlot>) -> some View {
        let key = slot.wrappedValue.id
        let expanded = showOptions.contains(key)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Picker("Time of day", selection: slot.daypart) {
                    ForEach(routineDayparts, id: \.self) { part in
                        Text(daypartTitle(part)).tag(part)
                    }
                }
                .pickerStyle(.menu)
                Spacer(minLength: 0)
                Button {
                    if expanded { showOptions.remove(key) }
                    else { showOptions.insert(key) }
                } label: {
                    Image(systemName: expanded ? "chevron.up" : "clock")
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(expanded ? "Hide timing options" : "Edit exact time or context")
            }
            if expanded {
                timingOptions(slot)
                if slots.count > 1 {
                    Button("Remove occurrence time", role: .destructive) {
                        remove(key)
                        showOptions.remove(key)
                    }
                    .frame(minHeight: 44)
                }
            } else if slot.wrappedValue.minutes != nil || slot.wrappedValue.context?.isEmpty == false {
                Text(slot.wrappedValue.title)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.muted)
                    .padding(.bottom, 6)
            }
        }
        .font(.subheadline)
    }

    @ViewBuilder
    private func timingOptions(_ slot: Binding<RoutineSlot>) -> some View {
        Toggle("Exact time", isOn: Binding(
            get: { slot.wrappedValue.minutes != nil },
            set: { slot.wrappedValue.minutes = $0 ? clockMinutes(.now) : nil }
        ))
        if let minutes = slot.wrappedValue.minutes {
            DatePicker("Time", selection: Binding(
                get: { clockDate(minutes, on: .now, calendar: calendar) },
                set: { slot.wrappedValue.minutes = clockMinutes($0) }
            ), displayedComponents: .hourAndMinute)
        }
        TextField("Timing context, e.g. after dinner", text: Binding(
            get: { slot.wrappedValue.context ?? "" },
            set: { slot.wrappedValue.context = $0.isEmpty ? nil : $0 }
        ))
        .frame(minHeight: 44)
    }

    private func clockMinutes(_ date: Date) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }
}

private enum RoutineAppearance {
    static let symbols: [(symbol: String, title: String)] = [
        ("repeat", "Routine"), ("sun.max", "Sun"), ("moon.stars", "Moon"), ("bed.double", "Bed"),
        ("book", "Book"), ("cup.and.saucer", "Coffee"), ("heart", "Care"), ("pawprint", "Pet"),
        ("drop", "Water"), ("figure.strengthtraining.traditional", "Exercise"), ("house", "Home"),
        ("laptopcomputer", "Work"), ("sparkles", "Skincare")
    ]
    static let colors = ["Mint", "Lavender", "Amber", "Rose"]

    static func accent(_ color: String?) -> Color {
        switch color {
        case "Mint": return Color(red: 0.57, green: 0.87, blue: 0.74)
        case "Lavender": return Color(red: 0.79, green: 0.73, blue: 0.97)
        case "Amber": return Color(red: 0.95, green: 0.81, blue: 0.55)
        case "Rose": return Color(red: 0.97, green: 0.69, blue: 0.75)
        default: return .white
        }
    }
}
