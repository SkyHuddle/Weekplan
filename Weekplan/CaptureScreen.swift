import SwiftData
import SwiftUI

struct CaptureLaunch: Identifiable {
    enum Mode { case voice, type, demo }

    let id = UUID()
    let parser: CaptureParser
    let mode: Mode
    let sourceTitle: String?
    let sourceIdea: UUID?
}

@MainActor
struct CaptureScreen: View {
    private enum Stage { case listening, typing, reading, review, receipt }

    let launch: CaptureLaunch
    let entries: [Entry]
    let finish: (Date?, Bool, UUID?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \Entry.created) private var savedEntries: [Entry]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var fieldFocused: Bool
    @State private var speech = SpeechCapture()
    @State private var stage: Stage
    @State private var transcript: String
    @State private var ignored: Set<NSRange> = []
    @State private var drafts: [CaptureDraft] = []
    @State private var visible = 0
    @State private var saved: Set<UUID> = []
    @State private var lastDay: Date?
    @State private var savedIdea = false
    @State private var showSaveError = false
    @State private var discardPrompt = false
    @State private var motionStart = Date()
    @State private var message: String?
    @State private var activeTagNames: [String]
    @State private var receipt: OrganizationReceipt?
    @State private var undoHistory: [OrganizationUndo] = []
    @State private var pendingCapture: [CaptureDraft]?
    @State private var expandedReceipt = false
    @State private var receiptEntry: Entry?
    @State private var pickedNames: [String] = []
    @State private var tagEdit: TagEdit?
    @State private var batchID = UUID()
    @State private var receiptIssue: String?
    @State private var filterOnClose: UUID?

    private enum TagEdit: Identifiable {
        case context
        case draft(Int)
        case item(UUID)
        case batch
        var id: String {
            switch self {
            case .context: return "context"
            case .draft(let index): return "draft-\(index)"
            case .item(let key): return key.uuidString
            case .batch: return "batch"
            }
        }
    }

    init(launch: CaptureLaunch, entries: [Entry], finish: @escaping (Date?, Bool, UUID?) -> Void) {
        self.launch = launch
        self.entries = entries
        self.finish = finish
        _stage = State(initialValue: launch.mode == .type ? .typing : .listening)
        _transcript = State(initialValue: launch.sourceTitle ?? "")
        _activeTagNames = State(initialValue: launch.parser.defaultTags)
    }

    private var isLinkedTitle: Bool { launch.sourceTitle == transcript }

    private var parser: CaptureParser {
        var parser = launch.parser
        parser.defaultTags = activeTagNames
        return parser
    }

    private var preview: [CaptureDraft] {
        if isLinkedTitle {
            return [CaptureDraft(kind: .plan, title: transcript, day: launch.parser.defaultDay,
                                 tagNames: activeTagNames)]
        }
        if OrganizationCommand.parse(transcript) != nil { return [] }
        return parser.drafts(from: transcript, ignoring: ignored)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if (stage == .listening || stage == .typing),
                       !launch.parser.defaultTags.isEmpty || !activeTagNames.isEmpty {
                        Button { openTagEditor(.context, names: activeTagNames) } label: {
                            HStack(spacing: 7) {
                                Text(activeTagNames.isEmpty ? "Choose tags" : "Adding to")
                                    .font(.footnote).foregroundStyle(Theme.muted)
                                if !activeTagNames.isEmpty {
                                    TagChip(title: activeTagNames.joined(separator: " · "), selected: true)
                                }
                                Image(systemName: "chevron.down").font(.caption2).foregroundStyle(Theme.muted)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .accessibilityHint("Change the default tags for this capture")
                    }
                    switch stage {
                    case .listening, .reading: listening
                    case .typing: typing
                    case .review: review
                    case .receipt: receiptView
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .buttonStyle(.plain)
        .tint(Theme.blue)
        .task(id: stage) { await runStage() }
        .onChange(of: transcript) { _, _ in
            ignored = []
            pendingCapture = nil
        }
        .sheet(item: $receiptEntry) { entry in
            EntryEditor(entry: entry, plans: savedEntries.filter { $0.kind == .plan },
                        calendar: launch.parser.calendar, planIdea: nil)
        }
        .sheet(item: $tagEdit, content: receiptTagEditor)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, stage == .listening, launch.mode == .voice {
                showTyping("Listening stopped when Weekplan went into the background.")
            }
        }
        .onDisappear { speech.stop() }
        .alert("Discard unsaved drafts?", isPresented: $discardPrompt) {
            Button("Keep reviewing", role: .cancel) {}
            Button("Discard drafts", role: .destructive) { close() }
        } message: {
            if !saved.isEmpty { Text("Items you already saved will stay in Weekplan.") }
        }
        .alert("Couldn’t save this item", isPresented: $showSaveError) {
            Button("OK", role: .cancel) {}
        }
    }

    private var header: some View {
        WeekplanGlassGroup(spacing: 10) {
            HStack {
                if stage != .receipt && (stage != .review || saved.isEmpty) {
                    headerButton("Cancel", alignment: .leading, action: exit)
                }
                Spacer()
                if stage == .listening {
                    headerButton("Type", alignment: .trailing) { showTyping(nil) }
                }
                if stage == .receipt || (stage == .review && !saved.isEmpty) {
                    headerButton("Done", alignment: .trailing, action: exit)
                        .font(.body.weight(.semibold))
                }
            }
        }
        .foregroundStyle(Theme.blue)
        .padding(.horizontal, 20)
        .frame(minHeight: 44)
        .overlay {
            if stage != .review && stage != .receipt {
                Text("Add").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .allowsHitTesting(false)
            }
        }
    }

    private func headerButton(_ title: String, alignment: Alignment, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(minWidth: 44, minHeight: 44, alignment: alignment)
                .contentShape(Capsule())
                .weekplanGlass(in: Capsule(), fallback: Theme.surface)
        }
    }

    private var listening: some View {
        VStack(spacing: 16) {
            if stage == .listening {
                if !reduceMotion && scenePhase == .active {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                        listeningIndicator(elapsed: timeline.date.timeIntervalSince(motionStart))
                    }
                } else {
                    listeningIndicator(elapsed: nil)
                }
            } else {
                CapturePebbleReaction(width: 132, expression: .reading, animate: !reduceMotion && scenePhase == .active)
                    .frame(height: 154)
                Label {
                    Text("Reading…")
                } icon: {
                    Circle().fill(Theme.time).frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.muted)
                Color.clear.frame(height: 18)
                    .accessibilityHidden(true)
            }
            Text(transcript.isEmpty ? " " : transcript)
                .font(.title3).tracking(-0.2)
                .frame(maxWidth: .infinity, minHeight: 62, alignment: .topLeading)
                .padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line) }
                .accessibilityLabel("Transcript: \(transcript)")
                .accessibilityHidden(transcript.isEmpty)
            if launch.mode == .voice && stage == .listening {
                Button {
                    speech.stop()
                    if preview.isEmpty && OrganizationCommand.parse(transcript) == nil {
                        showTyping("No complete item was heard. You can still type.")
                    } else { stage = .reading }
                } label: {
                    Text("Stop")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(Theme.blue)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 22)
    }

    private func listeningIndicator(elapsed: TimeInterval?) -> some View {
        let time = max(0, elapsed ?? 0)
        let cycle = time * 2 * Double.pi / 1.8
        let drift = elapsed == nil ? 0 : (1 - cos(cycle)) / 2
        let entry = elapsed == nil ? 1 : min(time / 0.52, 1)
        let squash = sin(entry * Double.pi)
        let drop = -16 * (1 - entry) * (1 - entry) + 5 * squash * squash
        let blinkTime = time.truncatingRemainder(dividingBy: 3.8)
        let blink = max(0, 1 - abs(blinkTime - 1.37) / 0.10)
        let gaze = elapsed == nil ? 0 : 3.8 * sin(cycle + 0.65)
        let stillWave = [0.4, 0.65, 1, 0.65, 0.4]

        return VStack(spacing: 16) {
            Pebble(
                width: 132,
                gaze: gaze,
                openness: 1 - blink * 0.86,
                tension: 0.74 + 0.18 * drift - 0.88 * squash,
                lean: 0.65 + 0.25 * drift
            )
                .rotationEffect(.degrees(-7 + 3 * drift))
                .offset(y: drop - 5 * drift)
                .frame(height: 154)
            HStack(spacing: 7) {
                Circle().fill(Color(red: 1, green: 90 / 255, blue: 82 / 255))
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text("Listening").font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(red: 1, green: 141 / 255, blue: 136 / 255))
            }
            HStack(spacing: 4) {
                ForEach(stillWave.indices, id: \.self) { index in
                    let wave = elapsed.map { 0.675 + 0.325 * cos(($0 / 0.8 + Double(index) * 0.13) * 2 * .pi) }
                    Capsule().fill(.white.opacity(0.8)).frame(width: 3, height: 18)
                        .scaleEffect(x: 1, y: wave ?? stillWave[index])
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var typing: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let message { Text(message).font(.footnote).foregroundStyle(Theme.muted) }
            TextField("Thursday at 11, or an idea", text: $transcript, axis: .vertical)
                .font(.title2).tracking(-0.3)
                .lineLimit(3...8)
                .focused($fieldFocused)
                .accessibilityLabel("What would you like to add?")
                .padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line) }
            ForEach(Array(preview.enumerated()), id: \.offset) { _, draft in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(draft.title).font(.subheadline).foregroundStyle(Theme.muted)
                    if !draft.tagNames.isEmpty {
                        TagChip(title: draft.tagNames.joined(separator: " · "))
                    }
                }
            }
            let tokens = isLinkedTitle ? [] : parser.visibleTokens(in: transcript)
            if !tokens.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(tokens) { token in
                            let removed = ignored.contains(token.id)
                            Button {
                                if removed { ignored.remove(token.id) } else { ignored.insert(token.id) }
                            } label: {
                                Label(chipLabel(token), systemImage: removed ? "plus" : "xmark")
                                    .font(.footnote.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 44)
                                    .foregroundStyle(removed ? Theme.muted : Theme.time)
                                    .background(removed ? .white.opacity(0.07) : Theme.blue.opacity(0.18), in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .accessibilityValue(removed ? "Kept in title" : "Used for scheduling")
                            .accessibilityHint(removed ? "Treat as a schedule field" : "Keep these words in the title")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            if launch.parser.hasSlashDate(transcript) {
                Text("Kept the slash date in the title.").font(.footnote).foregroundStyle(Theme.muted)
            }
            if !isLinkedTitle, let warning = launch.parser.dateWarning(in: transcript) {
                Text(warning).font(.footnote).foregroundStyle(Theme.muted)
            }
            if let message = receiptIssue {
                Text(message).font(.footnote).foregroundStyle(Theme.muted)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            Button(submitLabel) {
                fieldFocused = false
                submit()
            }
            .buttonStyle(ActionButtonStyle())
            .disabled(preview.isEmpty && OrganizationCommand.parse(transcript) == nil)
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Review")
                        .font(.largeTitle.weight(.bold))
                        .tracking(-1)
                        .accessibilityAddTraits(.isHeader)
                    Text("Save each item you want to keep.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                if launch.mode != .type {
                    CapturePebbleReaction(width: 48, expression: .ready, animate: !reduceMotion && scenePhase == .active)
                }
            }
            .padding(.bottom, 23)

            ForEach(drafts.indices, id: \.self) { index in
                if index < visible {
                    VStack(alignment: .leading, spacing: 0) {
                        Line()
                        DraftReviewRow(
                            draft: $drafts[index], calendar: launch.parser.calendar,
                            saved: saved.contains(drafts[index].id),
                            duplicate: duplicate(for: drafts[index]),
                            timedEntries: entries,
                            editTags: { openTagEditor(.draft(index), names: drafts[index].tagNames) },
                            save: { confirm(drafts[index]) }
                        )
                    }
                    .transition(reduceMotion ? .identity : .offset(y: 10).combined(with: .opacity))
                }
            }
        }
    }

    private func runStage() async {
        switch stage {
        case .listening:
            motionStart = .now
            if launch.mode == .demo {
                let line = "Dentist Thursday at 11, and an idea for a family recipe app."
                if reduceMotion {
                    transcript = line
                } else {
                    for character in line {
                        guard (try? await Task.sleep(for: .milliseconds(38))) != nil else { return }
                        transcript.append(character)
                    }
                }
                stage = .reading
            } else {
                await speech.start(onUpdate: { transcript = $0 }, onFinish: {
                    if preview.isEmpty && OrganizationCommand.parse(transcript) == nil {
                        showTyping("No complete item was heard. You can still type.")
                    } else { stage = .reading }
                }, onError: { showTyping($0) })
            }
        case .typing:
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-tag-receipt"),
               receipt == nil && transcript.isEmpty {
                transcript = "For Huddle, fix signup, review the logo, and email the designer. For family, buy Dad a birthday gift and book a restaurant."
                await Task.yield()
                submit()
                expandedReceipt = true
                return
            }
            #endif
            fieldFocused = true
        case .reading:
            if launch.mode == .demo && !reduceMotion {
                guard (try? await Task.sleep(for: .milliseconds(650))) != nil else { return }
            }
            var results = preview
            if launch.mode == .demo {
                for index in results.indices {
                    results[index].ambiguousTime = false
                    if results[index].kind == .idea {
                        let title = results[index].title.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                        results[index].title = title.prefix(1).uppercased() + String(title.dropFirst())
                    }
                }
            }
            if launch.mode == .demo {
                showReview(results)
            } else {
                submit()
            }
        case .receipt:
            break
        case .review:
            if reduceMotion {
                visible = drafts.count
                return
            }
            for index in drafts.indices {
                if index > 0 {
                    guard (try? await Task.sleep(for: .milliseconds(460))) != nil else { return }
                }
                withAnimation(.easeOut(duration: 0.36)) { visible = index + 1 }
            }
        }
    }

    private func showTyping(_ status: String?) {
        speech.stop()
        message = status
        stage = .typing
    }

    private func showReview(_ results: [CaptureDraft]) {
        visible = 0
        drafts = results
        stage = .review
    }

    private func confirm(_ draft: CaptureDraft) {
        guard !saved.contains(draft.id), draft.kind != .plan || draft.day == nil || !draft.ambiguousTime else { return }
        var clean = draft
        clean.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.title.isEmpty else { return }
        if clean.kind != .plan || clean.day == nil { clean.minutes = nil }
        do {
            let result = try store.save([clean], batch: batchID, source: linkedSource, demo: launch.mode == .demo)
            receipt = result
            saved.insert(draft.id)
            if clean.kind == .plan, let day = clean.day { lastDay = day }
            if clean.kind == .idea { savedIdea = true }
            if launch.mode != .demo, saved.count == drafts.count { showReceipt(result) }
        } catch {
            showSaveError = true
        }
    }

    private var store: TagStore { TagStore(context: modelContext) }

    private var linkedSource: Entry? {
        entries.first { $0.kind == .idea && $0.key == launch.sourceIdea }
    }

    private var receiptEntries: [Entry] {
        (receipt?.keys ?? []).compactMap { key in savedEntries.first { $0.key == key } }
    }

    private var submitLabel: String {
        if OrganizationCommand.parse(transcript) != nil { return "Apply" }
        if pendingCapture != nil { return "Retry" }
        return needsReview(preview) ? "Review" : "Add"
    }

    private func needsReview(_ items: [CaptureDraft]) -> Bool {
        if items.contains(where: { $0.ambiguousTime || ($0.kind == .plan && $0.day == nil && $0.minutes != nil) || duplicate(for: $0) }) {
            return true
        }
        let keys = items.map { "\($0.kind.rawValue)|\(tagKey($0.title))|\(String(describing: $0.day))|\(String(describing: $0.minutes))" }
        return Set(keys).count != keys.count
    }

    private func submit() {
        receiptIssue = nil
        if let command = OrganizationCommand.parse(transcript) {
            do { showReceipt(try store.apply(command)) }
            catch {
                showTyping(nil)
                receiptIssue = error.localizedDescription
            }
            return
        }
        let items = pendingCapture ?? preview
        guard !items.isEmpty else { showTyping("Add a title before saving."); return }
        if pendingCapture == nil, needsReview(items) { showReview(items); return }
        pendingCapture = items
        do {
            let result = try store.save(items, batch: batchID, source: linkedSource, demo: false)
            lastDay = items.reversed().first(where: { $0.kind == .plan && $0.day != nil })?.day
            savedIdea = items.contains { $0.kind == .idea }
            pendingCapture = nil
            showReceipt(result)
        } catch {
            showTyping(nil)
            receiptIssue = "This capture couldn’t be saved. Your text is still here. Tap Retry to try again."
        }
    }

    private func showReceipt(_ result: OrganizationReceipt) {
        if let undo = result.undo { undoHistory.append(undo) }
        receipt = result
        receiptIssue = nil
        expandedReceipt = false
        if let filter = result.filter { filterOnClose = filter }
        stage = .receipt
    }

    private var receiptView: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(receipt?.title ?? "")
                .font(.title2.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            if let note = receipt?.note {
                Text(note).font(.subheadline).foregroundStyle(Theme.muted)
            }
            if !receiptEntries.isEmpty {
                DisclosureGroup(isExpanded: $expandedReceipt) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(receiptEntries, id: \.key) { entry in
                            VStack(alignment: .leading, spacing: 7) {
                                Button { receiptEntry = entry } label: {
                                    Label(entry.title, systemImage: entry.kind == .idea ? "lightbulb" : "checkmark.circle")
                                        .frame(minHeight: 44, alignment: .leading)
                                }
                                let direct = TagIndex(tags: tags).direct(entry)
                                Button {
                                    openTagEditor(.item(entry.key), names: direct.map(\.name))
                                } label: {
                                    TagChip(title: direct.isEmpty ? "Add tags" : direct.map(\.name).joined(separator: " · "),
                                            selected: !direct.isEmpty)
                                        .frame(minHeight: 44, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityHint("Edit tags for \(entry.title)")
                            }
                            Line()
                        }
                    }
                } label: {
                    Text("Inspect \(receiptEntries.count) items")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44, alignment: .leading)
                }
                if receiptEntries.count > 1 {
                    Button("Add tags to these items") { openTagEditor(.batch, names: []) }
                        .foregroundStyle(Theme.time)
                        .frame(minHeight: 44, alignment: .leading)
                }
            }
            if let latest = undoHistory.last {
                Button(latest.title) {
                    do {
                        let title = try store.undo(latest)
                        undoHistory.removeLast()
                        receipt = OrganizationReceipt(title: title, keys: receipt?.keys ?? [], undo: nil)
                        receiptIssue = nil
                        if case .saved = latest.change {
                            lastDay = nil
                            savedIdea = false
                        }
                    } catch { receiptIssue = error.localizedDescription }
                }
                .foregroundStyle(Theme.time)
                .frame(minHeight: 44, alignment: .leading)
            }
            if let receiptIssue {
                Text(receiptIssue).font(.footnote).foregroundStyle(Theme.muted)
            }
            Button("Correct with words") {
                transcript = ""
                batchID = UUID()
                showTyping("Name a tag or the item you want to change.")
            }
            .foregroundStyle(Theme.muted)
            .frame(minHeight: 44, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func openTagEditor(_ edit: TagEdit, names: [String]) {
        pickedNames = names
        tagEdit = edit
    }

    private func receiptTagEditor(_ edit: TagEdit) -> some View {
        TagPicker(names: $pickedNames, tags: tags) {
            do {
                switch edit {
                case .context:
                    activeTagNames = pickedNames
                    pendingCapture = nil
                case .draft(let index):
                    drafts[index].tagNames = pickedNames
                case .item(let id):
                    let result = try store.assign(pickedNames, change: .replace, to: [id])
                    if let undo = result.undo { undoHistory.append(undo) }
                case .batch:
                    let result = try store.assign(pickedNames, change: .add, to: receiptEntries.map(\.key))
                    if let undo = result.undo { undoHistory.append(undo) }
                }
                receiptIssue = nil
            } catch { receiptIssue = error.localizedDescription }
        }
    }

    private func duplicate(for draft: CaptureDraft) -> Bool {
        entries.contains { entry in
            guard entry.kind == draft.kind,
                  entry.title.compare(draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                                      options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            else { return false }
            if draft.kind == .idea { return true }
            guard let date = entry.plannedDay, let day = draft.day else {
                return entry.plannedDay == nil && draft.day == nil
            }
            return launch.parser.calendar.isDate(date, inSameDayAs: day) && entry.minutes == draft.minutes
        }
    }

    private func chipLabel(_ token: CaptureToken) -> String {
        switch token.value {
        case .day(let day): return day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        case .time(let minutes, let ambiguous):
            if ambiguous { return "\(minutes / 60):\(String(format: "%02d", minutes % 60)) · AM or PM" }
            return clockLabel(minutes)
        }
    }

    private func exit() {
        if stage == .review, saved.count < drafts.count { discardPrompt = true }
        else { close() }
    }

    private func close() {
        speech.stop()
        finish(lastDay, savedIdea, filterOnClose)
        dismiss()
    }
}

private struct CapturePebbleReaction: View {
    let width: CGFloat
    let expression: Pebble.Expression
    let animate: Bool
    @State private var settled = false

    var body: some View {
        let resting = !animate || settled
        let reading = expression == .reading
        let tension: CGFloat = reading ? (resting ? -0.92 : 0.74) : (resting ? 0 : -0.92)
        let lean: CGFloat = resting ? (reading ? -0.34 : 0) : (reading ? 0.65 : -0.34)
        return Pebble(width: width, expression: resting ? expression : .resting, tension: tension, lean: lean)
            .rotationEffect(.degrees(resting ? (reading ? 4 : -7) : -7))
            .offset(y: resting ? 0 : 4)
            .onAppear {
                guard animate else { return }
                withAnimation(.spring(response: 0.32, dampingFraction: 0.64)) { settled = true }
            }
    }
}

private struct DraftReviewRow: View {
    @Binding var draft: CaptureDraft
    let calendar: Calendar
    let saved: Bool
    let duplicate: Bool
    let timedEntries: [Entry]
    let editTags: () -> Void
    let save: () -> Void
    @State private var editing = false

    private var detail: Text {
        guard draft.kind == .plan else { return Text("\(draft.category.rawValue) · No reminders") }
        guard let day = draft.day else { return Text("Inbox") }
        let date = day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        if draft.ambiguousTime { return Text("\(date) · Choose AM or PM") }
        guard let time = draft.minutes else { return Text(date) }
        let timeLabel = Text(clockLabel(time, calendar: calendar)).foregroundColor(Theme.time)
        return Text("\(date) · \(timeLabel)")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(draft.kind.rawValue.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.time)
                Spacer()
                if !saved {
                    Button { editing.toggle() } label: {
                        Text(editing ? "Done editing" : "Edit")
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                    .accessibilityLabel(editing ? "Done editing \(draft.title)" : "Edit \(draft.title)")
                }
            }
            .frame(minHeight: 44)

            VStack(alignment: .leading, spacing: 5) {
                if editing && !saved {
                    fields
                } else {
                    Text(draft.title)
                        .font(.title2.weight(.semibold))
                        .tracking(-0.45)
                        .accessibilityAddTraits(.isHeader)
                }
                detail
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                if saved {
                    if !draft.tagNames.isEmpty { TagChip(title: draft.tagNames.joined(separator: " · ")) }
                } else {
                    Button(action: editTags) {
                        TagChip(title: draft.tagNames.isEmpty ? "Add tags" : draft.tagNames.joined(separator: " · "),
                                selected: !draft.tagNames.isEmpty)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityHint("Edit tags for \(draft.title)")
                }
            }

            if !saved && draft.kind == .plan && draft.ambiguousTime, let minutes = draft.minutes {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 9) {
                        timeOptions(for: minutes)
                    }
                    VStack(alignment: .leading, spacing: 9) {
                        timeOptions(for: minutes)
                    }
                }
                .padding(.top, 10)
            }
            if saved {
                Label(savedTitle, systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.time)
                    .padding(.top, 12)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if draft.kind == .plan, draft.day == nil, draft.minutes != nil {
                        Text("Choose a day to keep the time, or save the title to Inbox.")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                    if duplicate {
                        Text(duplicateMessage)
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                    Button(action: save) {
                        Label {
                            Text(actionTitle)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "plus")
                                .imageScale(.small)
                        }
                    }
                    .buttonStyle(ReviewSaveButtonStyle())
                    .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              (draft.kind == .plan && draft.day != nil && draft.ambiguousTime))
                }
                .padding(.top, 12)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 22)
    }

    private var plannedWeekday: String? {
        draft.day?.formatted(.dateTime.weekday(.wide))
    }

    private var actionTitle: String {
        if draft.kind == .idea { return duplicate ? "Save another idea" : "Save idea" }
        if let day = plannedWeekday { return duplicate ? "Add another task to \(day)" : "Add to \(day)" }
        return duplicate ? "Save another task to Inbox" : "Save to Inbox"
    }

    private var duplicateMessage: String {
        if draft.kind == .idea { return "A matching idea is already in Ideas." }
        if let day = plannedWeekday { return "A matching task is already on \(day)." }
        return "A matching task is already in Inbox."
    }

    private var savedTitle: String {
        if draft.kind == .idea { return "Saved to Ideas" }
        if let day = plannedWeekday { return "Added to \(day)" }
        return "Saved to Inbox"
    }

    private func timeOptions(for minutes: Int) -> some View {
        ForEach([minutes % 720, minutes % 720 + 720], id: \.self) { option in
            Button(clockLabel(option, calendar: calendar)) {
                draft.minutes = option
                draft.ambiguousTime = false
            }
            .buttonStyle(ReviewSaveButtonStyle())
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Title", text: $draft.title, axis: .vertical)
                .textFieldStyle(.roundedBorder)
            Picker("Kind", selection: $draft.kind) {
                ForEach(EntryKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            if draft.kind == .idea {
                Picker("Category", selection: $draft.category) {
                    ForEach(Category.allCases) { Text($0.rawValue).tag($0) }
                }
            } else {
                Toggle("Planned day", isOn: Binding(
                    get: { draft.day != nil },
                    set: { draft.day = $0 ? calendar.startOfDay(for: .now) : nil }
                ))
                if let date = draft.day {
                    DatePicker("Day", selection: Binding(
                        get: { draft.day ?? date },
                        set: { draft.day = calendar.startOfDay(for: $0) }
                    ), displayedComponents: .date)
                    Toggle("Time", isOn: Binding(
                        get: { draft.minutes != nil },
                        set: { draft.minutes = $0 ? 540 : nil; draft.ambiguousTime = false }
                    ))
                    if let minutes = draft.minutes, !draft.ambiguousTime {
                        DatePicker("Time", selection: Binding(
                            get: { clockDate(draft.minutes ?? minutes, on: date, calendar: calendar) },
                            set: {
                                draft.minutes = calendar.component(.hour, from: $0) * 60 + calendar.component(.minute, from: $0)
                            }
                        ), displayedComponents: .hourAndMinute)
                        timeContext(on: date, minutes: minutes)
                    }
                }
            }
        }
    }

    private func timeContext(on day: Date, minutes: Int) -> some View {
        let existing = timedEntries.compactMap { entry -> (String, Int)? in
            guard let date = entry.plannedDay, calendar.isDate(date, inSameDayAs: day),
                  let time = entry.minutes else { return nil }
            return (entry.title, time)
        }
        let lines = (existing + [("This", minutes)]).sorted { $0.1 < $1.1 }
        return VStack(alignment: .leading, spacing: 7) {
            ForEach(lines.indices, id: \.self) { index in
                HStack {
                    Text(lines[index].0)
                    Spacer()
                    Text(clockLabel(lines[index].1, calendar: calendar)).foregroundStyle(Theme.time)
                }
                .font(.footnote)
            }
        }
    }
}

private struct ReviewSaveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(enabled ? Theme.time : Theme.muted)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(minWidth: 44, minHeight: 44)
            .background(enabled
                        ? Theme.blue.opacity(configuration.isPressed ? 0.23 : 0.12)
                        : .white.opacity(0.05), in: shape)
            .overlay { shape.strokeBorder(Theme.blue.opacity(enabled ? 0.28 : 0.09), lineWidth: 1) }
            .contentShape(shape)
    }
}
