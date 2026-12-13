import SwiftData
import SwiftUI

struct EntryEditor: View {
    let entry: Entry
    let plans: [Entry]
    let calendar: Calendar
    let planIdea: (() -> Void)?
    let isNewTask: Bool
    let links: [Entry]
    let openLinked: ((Entry) -> Void)?
    let lifecycleAction: (() -> Bool)?
    let archiveIdea: (() -> Bool)?
    let deleteTask: (() -> Bool)?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(filter: #Predicate<Entry> { $0.priorityDay != nil }, sort: \Entry.created)
    private var chosenPriorities: [Entry]
    @State private var tagNames: [String] = []
    @State private var showTags = false
    @State private var showReschedule = false
    var referenceDay: Date = .now
    @State private var title: String
    @State private var note: String
    @State private var category: Category
    @State private var hasDay: Bool
    @State private var day: Date
    @State private var priorityChoice: Bool?
    @State private var replacingPriority: UUID?
    @State private var choosingReplacement = false
    @State private var prioritySaveConflict = false
    @State private var hasTime: Bool
    @State private var time: Date
    @State private var repeatRule: TaskRepeatRule?
    @State private var hasDeadline: Bool
    @State private var deadline: Date
    @State private var saveError = false
    @State private var confirmingDeletion = false
    @State private var deleteError = false
    @FocusState private var titleFocused: Bool

    init(entry: Entry, plans: [Entry], calendar: Calendar, planIdea: (() -> Void)?,
         links: [Entry] = [], openLinked: ((Entry) -> Void)? = nil,
         lifecycleAction: (() -> Bool)? = nil, archiveIdea: (() -> Bool)? = nil,
         deleteTask: (() -> Bool)? = nil, isNewTask: Bool = false, referenceDay: Date = .now) {
        self.referenceDay = referenceDay
        self.entry = entry
        self.plans = plans
        self.calendar = calendar
        self.planIdea = planIdea
        self.isNewTask = isNewTask
        self.links = links
        self.openLinked = openLinked
        self.lifecycleAction = lifecycleAction
        self.archiveIdea = archiveIdea
        self.deleteTask = deleteTask
        let initialDay = entry.plannedDay ?? .now
        _title = State(initialValue: entry.title)
        _note = State(initialValue: entry.note)
        _category = State(initialValue: entry.category)
        _hasDay = State(initialValue: entry.plannedDay != nil)
        _day = State(initialValue: initialDay)
        _hasTime = State(initialValue: entry.minutes != nil)
        _time = State(initialValue: clockDate(entry.minutes ?? 540, on: initialDay, calendar: calendar))
        _repeatRule = State(initialValue: entry.repeatRule.flatMap(TaskRepeatRule.init(rawValue:)))
        _hasDeadline = State(initialValue: entry.deadline != nil)
        _deadline = State(initialValue: entry.deadline ?? .now)
    }

    private var minutes: Int {
        calendar.component(.hour, from: time) * 60 + calendar.component(.minute, from: time)
    }

    private var lifecycle: EntryLifecycle { EntryLifecycle(entry) }

    private var lifecycleTitle: String {
        if lifecycle.archivedAt != nil { return "Restore" }
        return lifecycle.isComplete ? "Reopen" : "Mark done"
    }

    private var hasTitle: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack { editorWithPriorityActions }
            .tint(.white)
    }

    private var editorWithPriorityActions: some View {
        editorWithNavigation
            .confirmationDialog("Replace a priority for this day?", isPresented: $choosingReplacement, titleVisibility: .visible) {
                ForEach(otherPriorities, id: \.key) { choice in
                    Button(choice.title) {
                        replacingPriority = choice.key
                        priorityChoice = true
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Three tasks are already chosen. Select the one to replace when you save.")
            }
            .alert("This day already has three priorities", isPresented: $prioritySaveConflict) {
                Button("Choose a replacement") { choosingReplacement = true }
                Button("Cancel", role: .cancel) { resetPriorityChoice() }
            }
            .alert("Couldn’t save the change", isPresented: $saveError) {
                Button("OK", role: .cancel) {}
            }
            .confirmationDialog("Delete this task?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
                Button("Delete task") {
                    if deleteTask?() == true { dismiss() }
                    else { deleteError = true }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Couldn’t delete the task", isPresented: $deleteError) {
                Button("OK", role: .cancel) {}
            }
    }

    private var editorWithNavigation: some View {
        editorForm
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(isNewTask ? "New task" : entry.kind == .plan ? "Edit task" : "Edit idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNewTask ? "Add task" : "Save") { if save() { dismiss() } }
                        .disabled(!hasTitle)
                        .accessibilityIdentifier(isNewTask ? "plan.quickAdd.save" : "entry.save")
                }
            }
            .onAppear {
                tagNames = TagIndex(tags: tags).direct(entry).map(\.name)
                titleFocused = isNewTask
            }
            .sheet(isPresented: $showReschedule) {
                PlanMoveSheet(title: title, originalDay: hasDay ? day : nil, minutes: hasTime ? minutes : nil,
                              today: referenceDay, calendar: calendar, applyingToDraft: true,
                              allowInbox: repeatRule == nil) { newDay, newMinutes in
                    if let newDay { day = newDay }
                    hasDay = newDay != nil
                    hasTime = newMinutes != nil
                    return true
                }
            }
            .sheet(isPresented: $showTags) { TagPicker(names: $tagNames, tags: tags) }
            .onChange(of: RoutineDay(day, calendar: calendar)) { _, _ in resetPriorityChoice() }
            .onChange(of: hasDay) { _, _ in resetPriorityChoice() }
    }

    private var editorForm: some View {
        Form {
            TextField("Title", text: $title, axis: .vertical)
                .focused($titleFocused)
                .accessibilityIdentifier(isNewTask ? "plan.quickAdd.title" : "entry.title")
            organizationSection
            itemSections
            linkedSection
            actionSection
            deletionSection
        }
    }

    private var organizationSection: some View {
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
    }

    @ViewBuilder
    private var itemSections: some View {
        if entry.kind == .idea {
            Section {
                Picker("Category", selection: $category) {
                    ForEach(Category.allCases) { Text($0.rawValue).tag($0) }
                }
                TextField("Note", text: $note, axis: .vertical)
            }
        } else {
            Section { TextField("Note", text: $note, axis: .vertical) }
            scheduledSection
            if hasDay && hasTime { agendaSection }
            if hasDay { repeatSection }
            deadlineSection
        }
    }

    private var scheduledSection: some View {
        Section {
            if !isNewTask && lifecycle.isActive {
                Button(hasDay ? "Reschedule" : "Pick a day") { showReschedule = true }
                    .accessibilityIdentifier("entry.reschedule")
            }
            Toggle("Planned day", isOn: $hasDay)
                .tint(.gray)
            if hasDay {
                DatePicker("Day", selection: $day, displayedComponents: .date)
                priorityControl
                if let replacingPriority,
                   let replaced = otherPriorities.first(where: { $0.key == replacingPriority }) {
                    Text("Replaces \(replaced.title) when saved.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                Toggle("Time", isOn: $hasTime)
                    .tint(.gray)
                if hasTime { DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute) }
            } else {
                Text("Undated tasks are kept in Inbox.").font(.footnote).foregroundStyle(Theme.muted)
            }
        }
    }

    private var priorityControl: some View {
        HStack(spacing: 0) {
            Button { priorityBinding.wrappedValue.toggle() } label: {
                Label("Top Three", systemImage: "star")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
            Toggle("Top Three", isOn: priorityBinding)
                .labelsHidden()
                .fixedSize()
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Top Three")
                .accessibilityIdentifier("entry.topThree")
                .accessibilityHint("Choose this task as a priority for its planned day.")
        }
    }

    private var agendaSection: some View {
        Section("Timed items on this day") {
            ForEach(agenda) { line in
                HStack {
                    Text(line.title)
                    Spacer()
                    Text(clockLabel(line.minutes, calendar: calendar))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var repeatSection: some View {
        Section {
            Picker("Repeat", selection: $repeatRule) {
                Text("Never").tag(nil as TaskRepeatRule?)
                ForEach(TaskRepeatRule.allCases) { rule in
                    Text(rule.title).tag(Optional(rule))
                }
            }
        } footer: {
            if repeatRule != nil {
                Text(entry.nextOccurrenceKey == nil
                     ? "The next occurrence starts from this planned day when you mark the task done."
                     : "This task has already created its next occurrence.")
            }
        }
    }

    private var deadlineSection: some View {
        Section {
            Toggle("Deadline", isOn: $hasDeadline)
                .tint(.gray)
            if hasDeadline { DatePicker("Deadline", selection: $deadline) }
        }
    }

    @ViewBuilder
    private var linkedSection: some View {
        if let openLinked, !links.isEmpty {
            Section(entry.kind == .plan ? "Source idea" : "Linked tasks") {
                ForEach(links, id: \.key) { linked in
                    Button { openLinked(linked) } label: {
                        Label(linked.title, systemImage: "link")
                            .foregroundStyle(.white)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var actionSection: some View {
        if lifecycleAction != nil || archiveIdea != nil || planIdea != nil {
            Section {
                if let lifecycleAction {
                    Button(lifecycleTitle) {
                        if save(), lifecycleAction() { dismiss() }
                    }
                    .disabled(!hasTitle)
                }
                if let planIdea {
                    Button("Make a task") { if save() { planIdea() } }
                        .disabled(!hasTitle)
                }
                if let archiveIdea {
                    Button("Archive") {
                        if save(), archiveIdea() { dismiss() }
                    }
                    .disabled(!hasTitle)
                }
            }
        }
    }

    @ViewBuilder
    private var deletionSection: some View {
        if entry.kind == .plan, deleteTask != nil {
            Section {
                Button {
                    confirmingDeletion = true
                } label: {
                    Label {
                        Text("Delete task").foregroundStyle(.white)
                    } icon: {
                        Image(systemName: "trash").foregroundStyle(Theme.muted)
                    }
                }
            }
        }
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

    private var otherPriorities: [Entry] {
        DailyPriorities.others(on: day, for: entry, among: chosenPriorities, calendar: calendar)
    }

    private var priorityBinding: Binding<Bool> {
        Binding(get: {
            if let priorityChoice { return priorityChoice }
            guard hasDay, let planned = entry.plannedDay, calendar.isDate(planned, inSameDayAs: day) else { return false }
            return entry.isDailyPriority(calendar: calendar)
        }, set: { selected in
            replacingPriority = nil
            if selected && otherPriorities.count >= DailyPriorities.limit {
                choosingReplacement = true
            } else {
                priorityChoice = selected
            }
        })
    }

    private func resetPriorityChoice() {
        replacingPriority = nil
        priorityChoice = nil
    }

    private func save() -> Bool {
        let updatedDay = hasDay ? calendar.startOfDay(for: day) : nil
        let oldCivilDay = self.entry.plannedDay.map { RoutineDay($0, calendar: calendar) }
        let moved = oldCivilDay != updatedDay.map { RoutineDay($0, calendar: calendar) }
        // Keep the displayed draft detached so Cancel and a failed insertion both preserve the form.
        let entry = isNewTask ? Entry(title) : self.entry
        if isNewTask { entry.key = self.entry.key }
        entry.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.note = note
        if entry.kind == .plan {
            entry.plannedDay = updatedDay
            entry.minutes = hasDay && hasTime ? minutes : nil
            entry.deadline = hasDeadline ? deadline : nil
            entry.repeatRule = hasDay ? repeatRule?.rawValue : nil
            if entry.repeatRule != nil, entry.seriesKey == nil {
                entry.seriesKey = UUID()
            }
        } else {
            entry.categoryName = category.rawValue
        }
        do {
            if isNewTask { context.insert(entry) }
            if entry.kind == .plan && (moved || priorityChoice != nil) {
                try DailyPriorities.assign(priorityChoice ?? false, to: entry, on: entry.plannedDay, replacing: replacingPriority,
                                           context: context, calendar: calendar)
            }
            let revisedTags = try TagStore(context: context).resolve(tagNames).map(\.key)
            if Set(revisedTags) != Set(entry.tagKeys) {
                entry.updateTags(revisedTags)
            }
            try context.save()
            return true
        } catch DailyPriorities.SelectionError.dayIsFull {
            context.rollback()
            prioritySaveConflict = true
            return false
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
    var openInbox: (() -> Void)? = nil
    var openHistory: (() -> Void)? = nil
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
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, query.isEmpty ? 0 : 16)
                    if query.isEmpty {
                        HStack(spacing: 16) {
                            if let openInbox {
                                Button(action: openInbox) { Label("Inbox", systemImage: "tray").frame(minHeight: 44) }
                            }
                            if let openHistory {
                                Button(action: openHistory) { Label("History", systemImage: "clock.arrow.circlepath").frame(minHeight: 44) }
                            }
                        }
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                    }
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
        .tint(.white)
    }
}
