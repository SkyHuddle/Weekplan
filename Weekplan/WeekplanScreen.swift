import SwiftData
import SwiftUI

struct WeekplanScreen: View {
    private enum Tab { case plan, ideas }

    private enum Sheet: Identifiable {
        case edit(Entry), search, inbox, settings, tags

        var id: String {
            switch self {
            case .edit(let entry): return entry.key.uuidString
            case .search: return "search"
            case .inbox: return "inbox"
            case .settings: return "settings"
            case .tags: return "tags"
            }
        }
    }

    let demo: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var pageTitleSize: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var dateNumberSize: CGFloat = 18
    @Namespace private var dateGlass
    @Query(sort: \Entry.created) private var entries: [Entry]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @AppStorage("weekStartsOn") private var firstWeekday = 2
    @State private var tab: Tab = .plan
    @State private var filter: UUID?
    @State private var category: Category?
    @State private var selected: Date?
    @State private var sheet: Sheet?
    @State private var capture: CaptureLaunch?
    @State private var pendingCapture: CaptureLaunch?
    @State private var deleted: Entry?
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
    private var plans: [Entry] { entries.filter { $0.kind == .plan } }
    private var filteredPlans: [Entry] { plans.filter { index.matches($0.tagKeys, filter: activeTag?.key) } }
    private var inbox: [Entry] { filteredPlans.filter { $0.plannedDay == nil } }
    private var ideas: [Entry] {
        entries.filter {
            $0.kind == .idea && (category == nil || $0.category == category) &&
                index.matches($0.tagKeys, filter: activeTag?.key)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if !tags.isEmpty { tagFilters }
            if tab == .plan { dateStrip }
            ScrollViewReader { proxy in
                ScrollView {
                    Color.clear.frame(height: 0).id("top")
                    if tab == .plan { weekStack } else { ideaList }
                }
                .scrollIndicators(.hidden)
                .onChange(of: scrollReset) { _, _ in proxy.scrollTo("top", anchor: .top) }
            }
            if deleted != nil { undoBar }
            bottomBar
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
                EntryEditor(entry: entry, plans: plans, calendar: calendar) {
                    pendingCapture = launch(voice: false, source: entry)
                    sheet = nil
                }
            case .search:
                EntryDirectory(title: activeTag.map { "Search · \($0.name)" } ?? "Search", entries: filteredPlans, searchable: true, select: openEntry)
            case .inbox:
                EntryDirectory(title: activeTag.map { "Unscheduled · \($0.name)" } ?? "Inbox",
                               entries: inbox, searchable: false, select: openEntry)
            case .tags:
                TagManager(select: selectTag)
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
                        selectTag(tag)
                    } else if let day {
                        tab = .plan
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
        .task {
            seedDemo()
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if demo, arguments.contains("--preview-ideas") {
                tab = .ideas
            } else if demo, arguments.contains("--preview-tag-receipt"), capture == nil {
                capture = launch(voice: false)
            } else if demo, arguments.contains("--preview-tag-filter"), filter == nil {
                let store = TagStore(context: context)
                if let result = try? store.save(
                    [CaptureDraft(kind: .plan, title: "Fix signup", day: today, tagNames: ["Huddle"]),
                     CaptureDraft(kind: .plan, title: "Review the logo", day: nil, tagNames: ["Huddle"]),
                     CaptureDraft(kind: .plan, title: "Email the designer", day: nil, tagNames: ["Huddle"])],
                    batch: UUID(), source: nil, demo: false
                ), !result.keys.isEmpty {
                    filter = try? store.index().resolve("Huddle")?.key
                }
            } else if demo, arguments.contains("--preview-review") || arguments.contains("--preview-review-clean"), capture == nil {
                capture = launch(voice: true)
            }
            #endif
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
        HStack(spacing: 14) {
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
                Text(inbox.isEmpty ? "Inbox" : "Inbox · \(inbox.count)")
                    .foregroundStyle(Theme.muted)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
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
        let done = tasks.filter(\.completed).count
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                pageTitle(openDay.formatted(.dateTime.weekday(.wide)))
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(openDay, format: .dateTime.month(.abbreviated).day())
                    Spacer(minLength: 0)
                    Text("\(done) of \(tasks.count)")
                        .monospacedDigit()
                        .accessibilityLabel("\(done) of \(tasks.count) tasks completed")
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
            addLine("Add a task") { capture = launch(voice: false, day: openDay) }
            if !demo, calendar.isDate(openDay, inSameDayAs: today), tasks.contains(where: { !$0.completed }) {
                Button(activeTag == nil ? "Move unfinished tasks to tomorrow" : "Move visible unfinished tasks to tomorrow") {
                    guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else { return }
                    for entry in tasks where !entry.completed { entry.plannedDay = tomorrow }
                    if commit() { select(tomorrow) }
                }
                .font(.footnote).foregroundStyle(Theme.muted)
                .frame(minHeight: 44)
            }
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
        let action = entry.completed ? "Mark incomplete" : "Done"
        return SwipeRow(leading: action, toggle: { toggle(entry) }, delete: { remove(entry) }) {
            HStack(spacing: 0) {
                Button { toggle(entry) } label: {
                    ZStack {
                        if entry.completed {
                            Circle().fill(Theme.blue)
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Theme.ink)
                        } else {
                            Circle().strokeBorder(.white.opacity(0.62), lineWidth: 1.75)
                        }
                    }
                    .frame(width: 22, height: 22)
                    .frame(width: 44, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(entry.completed ? "Mark \(entry.title) incomplete" : "Complete \(entry.title)")
                Button { sheet = .edit(entry) } label: {
                    taskDetails(entry)
                }
                .accessibilityHint("Edit task")
                .accessibilityAction(named: Text("Delete")) { remove(entry) }
            }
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
                    .foregroundStyle(entry.completed ? Theme.muted : .white)
                    .strikethrough(entry.completed)
                    .fixedSize(horizontal: false, vertical: true)
                let direct = index.direct(entry)
                if let first = direct.first {
                    TagChip(title: direct.count > 1 ? "\(first.name) +\(direct.count - 1)" : first.name)
                        .accessibilityLabel(direct.map(\.name).joined(separator: ", "))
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
                pageTitle("Ideas")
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
            }
            .padding(.horizontal, 20)
        }
    }

    private func ideaRow(_ entry: Entry) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return SwipeRow(leading: nil, toggle: nil, delete: { remove(entry) }) {
            Button { sheet = .edit(entry) } label: {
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
                }
                .padding(.vertical, 13)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Edit idea")
            .accessibilityAction(named: Text("Delete")) { remove(entry) }
        }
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
        WeekplanGlassGroup(spacing: 10) {
            HStack(spacing: 12) {
                tabButton(.plan, title: "Plan", icon: "calendar")
                Button {
                    capture = launch(voice: true)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 51, height: 51)
                        .contentShape(Circle())
                        .weekplanGlass(in: Circle(), tint: Theme.blue, fallback: Theme.blue)
                }
                .accessibilityLabel("Add a plan or an idea")
                tabButton(.ideas, title: "Ideas", icon: "lightbulb")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
        .background(Theme.background)
    }

    private var undoBar: some View {
        HStack {
            Text("Deleted").foregroundStyle(Theme.muted)
            Spacer()
            Button("Undo") {
                guard let deleted else { return }
                context.insert(deleted)
                if commit() { self.deleted = nil }
            }
            .foregroundStyle(Theme.blue)
            .frame(minWidth: 44, minHeight: 44)
            icon("xmark", label: "Dismiss undo") { deleted = nil }
        }
        .font(.subheadline)
        .padding(.leading, 20)
    }

    private func tabButton(_ target: Tab, title: String, icon: String) -> some View {
        Button {
            tab = target
            scrollReset += 1
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 19, weight: .medium))
                Text(title).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(tab == target ? Theme.time : .white)
            .padding(.horizontal, 18)
            .frame(minWidth: 84, minHeight: 51)
            .contentShape(Capsule())
            .weekplanGlass(
                in: Capsule(),
                tint: tab == target ? Theme.blue.opacity(0.22) : nil,
                fallback: tab == target ? Theme.blue.opacity(0.14) : Theme.surface
            )
        }
        .accessibilityAddTraits(tab == target ? .isSelected : [])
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

    private func toggle(_ entry: Entry) {
        entry.completed.toggle()
        _ = commit()
    }

    private func remove(_ entry: Entry) {
        let copy = Entry(entry.title, kind: entry.kind, day: entry.plannedDay, minutes: entry.minutes,
                         note: entry.note, category: entry.category, sourceIdea: entry.sourceIdea)
        copy.key = entry.key
        copy.deadline = entry.deadline
        copy.completed = entry.completed
        copy.created = entry.created
        copy.tagKeys = entry.tagKeys
        copy.tagVersion = entry.tagVersion
        context.delete(entry)
        if commit() { deleted = copy }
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

    private func launch(voice: Bool, day: Date? = nil, kind: EntryKind = .plan, source: Entry? = nil) -> CaptureLaunch {
        let defaultTags = source.map { index.direct($0).map(\.name) } ?? [activeTag?.name].compactMap { $0 }
        let names = tags.flatMap { [$0.name] + $0.aliases }
        return CaptureLaunch(
            parser: CaptureParser(calendar: calendar, today: today, week: week, defaultDay: day,
                                  defaultKind: kind, category: category ?? .projects,
                                  defaultTags: defaultTags, knownTags: names),
            mode: voice ? (demo ? .demo : .voice) : .type,
            sourceTitle: source?.title,
            sourceIdea: source?.key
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
    @ViewBuilder var content: Content
    @GestureState private var offset: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: offset >= 0 ? .leading : .trailing) {
            if offset != 0 {
                Text(offset > 0 ? leading ?? "" : "Delete")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(offset > 0 ? Theme.ink : .black)
                    .padding(.horizontal, 8)
                    .frame(width: max(96, abs(offset)))
                    .frame(maxHeight: .infinity)
                    .background(offset > 0 ? Theme.blue : Theme.red)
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
