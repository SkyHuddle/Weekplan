import AVFoundation
import SwiftData
import SwiftUI

struct CaptureLaunch: Identifiable {
    enum Mode { case voice, type, demo }

    let id = UUID()
    let parser: CaptureParser
    let mode: Mode
    let sourceTitle: String?
    let sourceIdea: UUID?
    var resuming: ReviewSession? = nil
    var startRoutine = false
}

@MainActor
struct CaptureScreen: View {
    private enum Stage { case listening, typing, reading, ready, review, receipt }
    private enum InputPurpose { case initial, append, correct }

    let launch: CaptureLaunch
    let entries: [Entry]
    let finish: (Date?, Bool, UUID?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \Entry.created) private var savedEntries: [Entry]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var fieldFocused: Bool
    @State private var speech: SpeechCapture?
    @State private var speaker: AVSpeechSynthesizer?
    @State private var purpose: InputPurpose = .initial
    @State private var stage: Stage
    @State private var transcript: String
    @State private var ignored: Set<NSRange> = []
    @State private var drafts: [CaptureDraft] = []
    @State private var saved: Set<UUID> = []
    @State private var lastDay: Date?
    @State private var savedIdea = false
    @State private var motionStart = Date()
    @State private var voicePrefix = ""
    @State private var finalizingSpeech = false
    @State private var message: String?
    @State private var activeTagNames: [String]
    @State private var usePlannerDay = true
    @State private var receipt: OrganizationReceipt?
    @State private var undoHistory: [OrganizationUndo] = []
    @State private var expandedReceipt = false
    @State private var receiptEntry: Entry?
    @State private var pickedNames: [String] = []
    @State private var tagEdit: TagEdit?
    @State private var batchID: UUID
    @State private var sourceText = ""
    @State private var sourceNote: String?
    @State private var sourceKey: UUID?
    @State private var flagged: Set<UUID> = []
    @State private var discarded: Set<UUID> = []
    @State private var failed: Set<UUID> = []
    @State private var corrections: [String] = []
    @State private var changedFields: [UUID: [String]] = [:]
    @State private var approvalUndo: [UUID: EntrySnapshot] = [:]
    @State private var routineApprovalUndo: [UUID: UUID] = [:]
    @State private var approvedAt: Date?
    @State private var fixesOnly = false
    @State private var addedExpanded = false
    @State private var transcriptExpanded = false
    @State private var discardUndo: UUID?
    @State private var splitID: UUID?
    @State private var splitTitle = ""
    @State private var splitSecond = ""
    @State private var splitPresented = false
    @State private var startEditingID: UUID?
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
        let restored = launch.resuming?.review
        let linkedDraft = launch.sourceTitle.map {
            CaptureDraft(kind: .plan, title: $0, day: nil, tagNames: launch.parser.defaultTags)
        }
        let manualRoutine = launch.startRoutine
            ? CaptureDraft(kind: .plan, title: "", tagNames: launch.parser.defaultTags,
                           routine: RoutineSpec(title: "", startDay: RoutineDay(launch.parser.today, calendar: launch.parser.calendar)))
            : nil
        let initialDraft = linkedDraft ?? manualRoutine
        let freshStage: Stage = initialDraft != nil ? .review : launch.mode == .type ? .typing : .listening
        _stage = State(initialValue: restored.map { $0.drafts.isEmpty ? .typing : .review } ?? freshStage)
        _transcript = State(initialValue: restored?.drafts.isEmpty == true ? restored?.source ?? "" : launch.sourceTitle ?? "")
        _activeTagNames = State(initialValue: launch.parser.defaultTags)
        _batchID = State(initialValue: launch.resuming?.key ?? launch.id)
        _sourceText = State(initialValue: restored?.source ?? "")
        _sourceKey = State(initialValue: restored?.sourceIdea ?? launch.sourceIdea)
        _sourceNote = State(initialValue: restored?.sourceNote)
        _drafts = State(initialValue: restored?.drafts ?? [initialDraft].compactMap { $0 })
        _startEditingID = State(initialValue: initialDraft?.id)
        _flagged = State(initialValue: restored?.flagged ?? [])
        _discarded = State(initialValue: restored?.discarded ?? [])
        _saved = State(initialValue: restored?.approved ?? [])
        _failed = State(initialValue: restored?.failed ?? [])
        _corrections = State(initialValue: restored?.corrections ?? [])
        _changedFields = State(initialValue: restored?.changedFields ?? [:])
        _approvalUndo = State(initialValue: restored?.approvalSnapshots ?? [:])
        _routineApprovalUndo = State(initialValue: restored?.routineApprovalRevisions ?? [:])
    }

    private var isLinkedTitle: Bool { purpose == .initial && launch.sourceTitle == transcript }
    private var hasInput: Bool { !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private var parser: CaptureParser {
        var parser = launch.parser
        parser.defaultTags = activeTagNames
        if !usePlannerDay || purpose != .initial { parser.defaultDay = nil }
        return parser
    }

    private var preview: [CaptureDraft] {
        guard hasInput else { return [] }
        if isLinkedTitle {
            return [CaptureDraft(kind: .plan, title: transcript, day: nil,
                                 tagNames: activeTagNames)]
        }
        if purpose == .initial, OrganizationCommand.parse(transcript) != nil { return [] }
        return parser.drafts(from: transcript, ignoring: ignored)
    }

    private var showsVoiceCapture: Bool {
        stage == .listening || stage == .reading || stage == .ready
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if purpose == .initial, (showsVoiceCapture || stage == .typing), let day = launch.parser.defaultDay {
                    Menu {
                        Button(day.formatted(date: .abbreviated, time: .omitted)) { usePlannerDay = true }
                        Button("Unscheduled") { usePlannerDay = false }
                    } label: {
                        Label(usePlannerDay ? day.formatted(.dateTime.weekday(.wide).month().day()) : "Unscheduled",
                              systemImage: "calendar")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .accessibilityHint("Change the default planned day for these tasks")
                }
                if (showsVoiceCapture || stage == .typing),
                   !launch.parser.defaultTags.isEmpty || !activeTagNames.isEmpty {
                    Button { openTagEditor(.context, names: activeTagNames) } label: {
                        HStack(spacing: 7) {
                            Text(activeTagNames.isEmpty ? "Choose tags" : "Adding to")
                                .font(.footnote).foregroundStyle(Theme.muted)
                            if !activeTagNames.isEmpty {
                                CaptureTag(title: activeTagNames.joined(separator: " · "))
                            }
                            Image(systemName: "chevron.down").font(.caption2).foregroundStyle(Theme.muted)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .accessibilityHint("Change the default tags for this capture")
                }
                switch stage {
                case .listening, .reading, .ready: voiceCapture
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
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if stage == .review { reviewFooter }
            if showsVoiceCapture { voiceFooter }
        }
        .background(Theme.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .buttonStyle(.plain)
        .tint(.white)
        .sensoryFeedback(.selection, trigger: approvedAt)
        .task(id: stage) { await runStage() }
        .task(id: finalizingSpeech) {
            guard finalizingSpeech,
                  (try? await Task.sleep(for: .milliseconds(850))) != nil else { return }
            speech?.stop()
            finishTranscript()
        }
        .onChange(of: transcript) { _, _ in ignored = [] }
        .onChange(of: speech?.isListening == true) { _, listening in
            if listening { motionStart = .now }
        }
        .onChange(of: drafts) { _, _ in
            if stage == .review { persist() }
        }
        .sheet(isPresented: $splitPresented) { splitEditor }
        .sheet(item: $receiptEntry) { entry in
            EntryEditor(entry: entry, plans: savedEntries.filter { $0.kind == .plan },
                        calendar: launch.parser.calendar, planIdea: nil)
        }
        .sheet(item: $tagEdit, content: receiptTagEditor)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                if stage == .listening {
                    showTyping("Listening stopped when Weekplan went into the background.")
                }
                preserveReviewIfNeeded()
            }
        }
        .onDisappear {
            speech?.stop()
            speaker?.stopSpeaking(at: .immediate)
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            headerControls.overlay {
                if !dynamicTypeSize.isAccessibilitySize { captureTitle }
            }
            if dynamicTypeSize.isAccessibilitySize { captureTitle }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .frame(minHeight: 44)
    }

    private var headerControls: some View {
        WeekplanGlassGroup(spacing: 10) {
            HStack {
                if stage == .review {
                    headerButton("Close", alignment: .leading, action: exit)
                } else if stage != .receipt {
                    headerButton(purpose == .initial ? "Cancel" : "Back", alignment: .leading, action: exit)
                }
                Spacer()
                if showsVoiceCapture {
                    headerButton("Type", alignment: .trailing) { showTyping(nil) }
                }
                if stage == .review { reviewMenu }
                if stage == .receipt {
                    headerButton("Done", alignment: .trailing, action: exit)
                        .font(.body.weight(.semibold))
                }
            }
        }
    }

    @ViewBuilder
    private var captureTitle: some View {
        if stage != .review && stage != .receipt {
            Text(purpose == .correct ? "Correct drafts" : "Add")
                .font(.headline)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .allowsHitTesting(false)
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

    private var reviewMenu: some View {
        Menu {
            if !sourceText.isEmpty {
                Button(transcriptExpanded ? "Hide transcript" : "Show transcript",
                       systemImage: "text.alignleft") { transcriptExpanded.toggle() }
            }
            if !reviewState.pending.isEmpty {
                Button("Correct with words", systemImage: "pencil") { beginInput(.correct) }
            }
            if !flaggedPending.isEmpty {
                Button("Read these back", systemImage: "speaker.wave.2", action: readFlagged)
            }
            Button("Add more", systemImage: "plus") { beginInput(.append) }
            Button("Add routine", systemImage: "repeat") { startRoutineEntry() }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .weekplanGlass(in: Circle(), fallback: Theme.surface)
        }
        .accessibilityLabel("Review options")
    }

    private var voiceCapture: some View {
        VStack(spacing: 18) {
            if canStopListening {
                if !reduceMotion && scenePhase == .active {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                        listeningIndicator(elapsed: timeline.date.timeIntervalSince(motionStart))
                    }
                } else {
                    listeningIndicator(elapsed: nil)
                }
            } else {
                let expression: Pebble.Expression = preparingMicrophone ? .resting : stage == .ready ? .ready : .reading
                voiceIndicator(
                    CapturePebbleReaction(width: 132, expression: expression,
                                          animate: !preparingMicrophone && !reduceMotion && scenePhase == .active)
                        .id(voiceStatus),
                    status: voiceStatus, active: false
                ) { Color.clear }
            }
            Text(transcript.isEmpty ? "Your words will appear here." : transcript)
                .font(.title3)
                .tracking(-0.2)
                .foregroundStyle(transcript.isEmpty ? Theme.muted : .white)
                .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                .padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityLabel(transcript.isEmpty ? "Your words will appear here." : "Transcript: \(transcript)")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 22)
    }

    private var voiceStatus: String {
        if preparingMicrophone { return "Preparing microphone…" }
        if finalizingSpeech { return "Finishing transcription…" }
        if stage == .ready { return "Ready to review" }
        return "Reading…"
    }

    private var canStopListening: Bool {
        stage == .listening && !finalizingSpeech && !preparingMicrophone
    }

    private var voiceFooter: some View {
        Button {
            if speech?.finish() == true { finalizingSpeech = true }
            else { speech?.stop(); finishTranscript() }
        } label: {
            Label("Stop", systemImage: "stop.fill")
                .frame(minWidth: 134)
        }
        .buttonStyle(ReviewSaveButtonStyle(size: .primary))
        .disabled(!canStopListening)
        .accessibilityHidden(!canStopListening)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Theme.background)
    }

    private func voiceIndicator<Mascot: View, Wave: View>(
        _ mascot: Mascot, status: String, active: Bool, @ViewBuilder wave: () -> Wave
    ) -> some View {
        VStack(spacing: 12) {
            mascot.frame(height: 154).accessibilityHidden(true)
            ZStack {
                // Reserve the longest label so only its content changes between stages.
                Text("Finishing transcription…")
                    .padding(.horizontal, 14)
                    .hidden()
                    .accessibilityHidden(true)
                HStack(spacing: 7) {
                    if active {
                        Circle().fill(Color(red: 1, green: 90 / 255, blue: 82 / 255))
                            .frame(width: 7, height: 7)
                            .accessibilityHidden(true)
                    }
                    Text(status)
                        .foregroundStyle(active ? .white : Theme.muted)
                }
                .accessibilityAddTraits(.updatesFrequently)
            }
            .font(.footnote.weight(.semibold))
            .multilineTextAlignment(.center)
            wave().frame(height: 18).accessibilityHidden(true)
        }
    }

    private var preparingMicrophone: Bool {
        stage == .listening && !finalizingSpeech && !(launch.mode == .demo && purpose == .initial)
            && speech?.isListening != true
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
        let bob = CGFloat(drop - 5 * drift)
        let rotation = Angle.degrees(-7 + 3 * drift)
        let pebble = Pebble(width: 132, expression: .listening, gaze: CGFloat(gaze), openness: CGFloat(1 - blink * 0.86),
                            tension: CGFloat(0.74 + 0.18 * drift - 0.88 * squash),
                            lean: CGFloat(0.65 + 0.25 * drift), surfacePhase: CGFloat(time * 2 * Double.pi / 5))

        return voiceIndicator(pebble.rotationEffect(rotation).offset(y: bob), status: "Listening", active: true) {
            listeningWave(elapsed: elapsed)
        }
    }

    private func listeningWave(elapsed: TimeInterval?) -> some View {
        let stillWave: [CGFloat] = [0.4, 0.65, 1, 0.65, 0.4]
        return HStack(spacing: 4) {
            ForEach(stillWave.indices, id: \.self) { index in
                let phase = (elapsed ?? 0) / 0.8 + Double(index) * 0.13
                let height = elapsed == nil ? stillWave[index] : CGFloat(0.675 + 0.325 * cos(phase * 2 * Double.pi))
                Capsule().fill(.white.opacity(0.8)).frame(width: 3, height: 18)
                    .scaleEffect(x: 1, y: height)
            }
        }
        .accessibilityHidden(true)
    }

    private var typing: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let message { Text(message).font(.footnote).foregroundStyle(Theme.muted) }
            TextField(purpose == .correct ? "Change the designer email to Thursday…" : "What’s on your mind?", text: $transcript, axis: .vertical)
                .font(.title2).tracking(-0.3)
                .lineLimit(3...8)
                .focused($fieldFocused)
                .accessibilityLabel("What would you like to add?")
                .accessibilityIdentifier("capture.input")
                .padding(16)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.line) }
            ForEach(Array((purpose == .correct ? [] : preview).prefix(4).enumerated()), id: \.offset) { _, draft in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(draft.title).font(.subheadline).foregroundStyle(Theme.muted)
                        if !draft.tagNames.isEmpty {
                            CaptureTag(title: draft.tagNames.joined(separator: " · "), emphasized: false)
                        }
                    }
                    if let routine = draft.routine {
                        Label(routine.summary, systemImage: "repeat")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
            }
            let tokens = hasInput && !isLinkedTitle && purpose != .correct ? parser.visibleTokens(in: transcript) : []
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
                                    .foregroundStyle(removed ? Theme.muted : .white)
                                    .background(.white.opacity(removed ? 0.06 : 0.13), in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .accessibilityValue(removed ? "Kept in title" : "Used for scheduling")
                            .accessibilityHint(removed ? "Treat as a schedule field" : "Keep these words in the title")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            if hasInput, launch.parser.hasSlashDate(transcript) {
                Text("Kept the slash date in the title.").font(.footnote).foregroundStyle(Theme.muted)
            }
            if hasInput, !isLinkedTitle, let warning = launch.parser.dateWarning(in: transcript) {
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
            .buttonStyle(ReviewSaveButtonStyle(size: .primary, fillsWidth: true))
            .disabled(!hasInput)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    typingActions
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 0) {
                    typingActions
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white.opacity(0.86))
        }
    }

    @ViewBuilder
    private var typingActions: some View {
        Button(action: startListening) {
            Label(purpose == .correct ? "Speak changes" : "Use voice", systemImage: "waveform")
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        if purpose == .initial {
            Button {
                startManualEntry()
            } label: {
                Text("Enter details manually").frame(minHeight: 44).contentShape(Rectangle())
            }
            Button {
                startRoutineEntry()
            } label: {
                Text("Add routine").frame(minHeight: 44).contentShape(Rectangle())
            }
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: 8) {
            reviewHeading
            reviewUtilities
            reviewNotices
            reviewRows
            if let id = discardUndo {
                Button("Undo discard") {
                    discarded.remove(id)
                    discardUndo = nil
                    persist()
                }
                .foregroundStyle(.white)
                .frame(minHeight: 44)
            }
            if !saved.isEmpty {
                DisclosureGroup(isExpanded: $addedExpanded) {
                    ForEach(drafts.filter { saved.contains($0.id) }) { draft in
                        HStack(spacing: 12) {
                            if draft.routine != nil {
                                Label(draft.title, systemImage: "repeat")
                                    .frame(minHeight: 44, alignment: .leading)
                                    .accessibilityValue("Routine added")
                            } else {
                                Button {
                                    receiptEntry = savedEntries.first { $0.key == draft.id }
                                } label: {
                                    Label(draft.title, systemImage: "checkmark.circle")
                                        .frame(minHeight: 44, alignment: .leading)
                                }
                                .disabled(!savedEntries.contains { $0.key == draft.id })
                            }
                            Spacer(minLength: 0)
                            if approvalUndo[draft.id] != nil || routineApprovalUndo[draft.id] != nil {
                                Button("Undo add") { undoItem(draft.id) }
                                    .foregroundStyle(.white)
                                    .frame(minHeight: 44)
                                    .accessibilityLabel("Undo adding \(draft.reviewKind.lowercased()) \(draft.title)")
                                    .accessibilityHint("Removes the saved item and returns its draft to Review.")
                            }
                        }
                    }
                } label: {
                    Text("Added · \(saved.count)")
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .weekplanSuccessEdge(at: approvedAt, radius: 10)
                }
                .font(.subheadline)
                .tint(.white)
            }
        }
    }

    private var reviewRows: some View {
        let rows = reviewState.pending.filter { !fixesOnly || flagged.contains($0.id) }
        let prominentApproval = batchApprovalDrafts.isEmpty
        return LazyVStack(alignment: .leading, spacing: 0) {
            if !rows.isEmpty { Line() }
            ForEach(rows) { draft in
                if let index = drafts.firstIndex(where: { $0.id == draft.id }) {
                    reviewRow(at: index, prominentApproval: prominentApproval)
                    Line()
                }
            }
        }
    }

    private var reviewHeading: some View {
        VStack(alignment: .leading, spacing: 7) {
            let count = reviewState.waitingCount
            Text(startEditingID != nil && drafts.count == 1 && count == 1
                 ? (drafts.first?.routine != nil ? "New routine" : drafts.first?.kind == .idea ? "New idea" : "New task")
                 : count == 0 ? "Review complete" : count == 1 ? "Review 1 item" : "Review \(count) items")
                .font(.largeTitle.weight(.bold))
                .tracking(-1)
                .accessibilityAddTraits(.isHeader)
            let pending = reviewState.pending
            let routines = pending.filter { $0.routine != nil }.count
            let ideas = pending.filter { $0.kind == .idea }.count
            let tasks = pending.count - routines - ideas
            if count > 0 {
                let labels = [
                    tasks > 0 ? "\(tasks) \(tasks == 1 ? "task" : "tasks")" : nil,
                    ideas > 0 ? "\(ideas) \(ideas == 1 ? "idea" : "ideas")" : nil,
                    routines > 0 ? "\(routines) \(routines == 1 ? "routine" : "routines")" : nil
                ]
                Text(labels.compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(Theme.muted)
            } else if let receipt {
                Text(receipt.title).font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
    }

    private var flaggedPending: [CaptureDraft] { reviewState.pending.filter { flagged.contains($0.id) } }

    @ViewBuilder
    private var reviewUtilities: some View {
        if !sourceText.isEmpty || !reviewState.pending.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    transcriptControl
                    Spacer(minLength: 0)
                    correctionControl
                }
                VStack(alignment: .leading, spacing: 0) {
                    transcriptControl
                    correctionControl
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.muted)
        }
        if transcriptExpanded, !sourceText.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text(sourceText).font(.subheadline)
                ForEach(corrections.indices, id: \.self) { index in
                    Text(corrections[index]).font(.footnote)
                }
            }
            .foregroundStyle(Theme.muted)
            .padding(.leading, 11)
            .padding(.vertical, 4)
            .overlay(alignment: .leading) {
                Rectangle().fill(Theme.line).frame(width: 1)
            }
            .padding(.bottom, 6)
        }
    }

    @ViewBuilder
    private var transcriptControl: some View {
        if !sourceText.isEmpty {
            Button { transcriptExpanded.toggle() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "text.alignleft").accessibilityHidden(true)
                    Text("What you said")
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                        .rotationEffect(.degrees(transcriptExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityValue(transcriptExpanded ? "Expanded" : "Collapsed")
        }
    }

    @ViewBuilder
    private var correctionControl: some View {
        if !reviewState.pending.isEmpty {
            Button { beginInput(.correct) } label: {
                Label("Correct with words", systemImage: "pencil")
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    @ViewBuilder
    private var reviewNotices: some View {
        if !flaggedPending.isEmpty || receiptIssue != nil || !failed.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                if !flaggedPending.isEmpty {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14) { flaggedActions }
                        VStack(alignment: .leading, spacing: 0) { flaggedActions }
                    }
                    .font(.footnote.weight(.semibold))
                    Text("\(flaggedPending.count) \(flaggedPending.count == 1 ? "item needs" : "items need") changes.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                if flaggedPending.count == 2, flaggedPending.allSatisfy({ $0.routine == nil }) {
                    Button("Merge the two flagged drafts", action: mergeFlagged)
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44)
                }
                if let receiptIssue {
                    Text(receiptIssue).font(.footnote).foregroundStyle(Theme.muted)
                }
                if !failed.isEmpty {
                    Text("\(saved.count) added · \(failed.count) couldn’t be saved. Review the affected drafts to try again.")
                        .font(.footnote.weight(.semibold)).foregroundStyle(.white)
                }
            }
        }
    }

    @ViewBuilder
    private var flaggedActions: some View {
        if !flaggedPending.isEmpty {
            let count = flaggedPending.count
            Button(fixesOnly ? "Show all drafts" : "Fix \(count) \(count == 1 ? "item" : "items")") {
                fixesOnly.toggle()
            }
            .frame(minHeight: 44)
            Button("Read these back", action: readFlagged)
                .foregroundStyle(Theme.muted)
                .frame(minHeight: 44)
        }
    }

    private var reviewFooter: some View {
        let eligible = batchApprovalDrafts
        return Group {
            if eligible.isEmpty {
                addMoreButton
                    .weekplanGlass(in: Capsule(), fallback: Theme.surface)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        addMoreButton.fixedSize(horizontal: true, vertical: false)
                        batchApprovalButton(eligible)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        addMoreButton
                        batchApprovalButton(eligible)
                    }
                }
                .padding(7)
                .frame(maxWidth: .infinity)
                .weekplanGlass(in: RoundedRectangle(cornerRadius: 31), interactive: false, fallback: Theme.surface)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity)
    }

    private var addMoreButton: some View {
        Button { beginInput(.append) } label: {
            Label("Add more", systemImage: "plus")
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private func batchApprovalButton(_ eligible: [CaptureDraft]) -> some View {
        let prefix = saved.isEmpty && flaggedPending.isEmpty && discarded.isEmpty && eligible.count == drafts.count
            ? "Add all" : "Add remaining"
        return Button("\(prefix) \(eligible.count)") { approve(eligible) }
            .buttonStyle(ReviewSaveButtonStyle(size: .primary, fillsWidth: true))
    }

    private var batchApprovalDrafts: [CaptureDraft] {
        guard !fixesOnly, drafts.count > 1 else { return [] }
        return reviewState.eligible.filter { duplicate(for: $0) == nil }
    }

    private func reviewRow(at index: Int, prominentApproval: Bool) -> some View {
        let draft = drafts[index]
        let flagged = flagged.contains(draft.id)
        let duplicate = duplicate(for: draft)
        let swipeApproval: (() -> Void)? = flagged || duplicate != nil || !draft.canApprove ? nil : { approve([draft]) }
        return SwipeRow(leading: "Add", toggle: swipeApproval,
                        delete: { flagDraft(draft.id) }, trailing: "Needs changes",
                        trailingColor: Theme.surface, trailingForeground: .white) {
            DraftReviewRow(
                draft: $drafts[index], calendar: launch.parser.calendar,
                duplicate: duplicate, prominentApproval: prominentApproval, timedEntries: savedEntries,
                position: index + 1, flagged: flagged, failed: failed.contains(draft.id),
                changes: changedFields[draft.id] ?? [], initialEdit: draft.id == startEditingID,
                editTags: { openTagEditor(.draft(index), names: drafts[index].tagNames) },
                flag: { flagDraft(draft.id) }, clearFlag: { clearFlag(draft.id) },
                discard: { discard(draft.id) }, split: { startSplit(draft) },
                save: { approve([draft], includingFlagged: true, includingDuplicates: true) }
            )
        }
    }

    private func runStage() async {
        switch stage {
        case .listening:
            motionStart = .now
            if launch.mode == .demo && purpose == .initial {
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
                let recorder = speech ?? SpeechCapture()
                speech = recorder
                await recorder.start(onUpdate: { spoken in
                    transcript = [voicePrefix, spoken].filter { !$0.isEmpty }.joined(separator: " ")
                }, onFinish: finishTranscript, onError: { error in
                    if finalizingSpeech { finishTranscript() } else { showTyping(error) }
                })
            }
        case .typing:
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-routine-review"), drafts.isEmpty && transcript.isEmpty {
                transcript = "For Huddle, fix signup and email the designer. Save an idea about program sharing for Bruut. Also add a daily reading routine."
                submit()
                return
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-tag-receipt"), drafts.isEmpty && transcript.isEmpty {
                transcript = "For Huddle, fix signup and email the designer Friday. For family, buy Dad a birthday gift. Also save an idea for Bruut about program sharing."
                submit()
                return
            }
            #endif
            fieldFocused = true
        case .reading:
            if launch.mode == .demo && purpose == .initial && !reduceMotion {
                guard (try? await Task.sleep(for: .milliseconds(650))) != nil else { return }
            }
            if purpose == .initial, OrganizationCommand.parse(transcript) != nil {
                showTyping("Check the instruction, then tap Apply.")
            } else if purpose != .correct, !preview.isEmpty {
                stage = .ready
            } else {
                submit()
            }
        case .ready:
            if !reduceMotion {
                guard (try? await Task.sleep(for: .milliseconds(220))) != nil else { return }
            }
            if launch.mode == .demo && purpose == .initial {
                var results = preview
                for index in results.indices {
                    results[index].ambiguousTime = false
                    if results[index].kind == .idea {
                        let title = results[index].title.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                        results[index].title = title.prefix(1).uppercased() + String(title.dropFirst())
                    }
                }
                showReview(results)
            } else {
                submit()
            }
        case .receipt:
            break
        case .review:
            if let committed = try? store.approvedKeys(in: batchID) { saved.formUnion(committed) }
            persist()
        }
    }

    private func finishTranscript() {
        finalizingSpeech = false
        if transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            showTyping("Nothing was heard yet. You can try again or type.")
        } else {
            stage = .reading
        }
    }

    private func showTyping(_ status: String?) {
        speech?.stop()
        finalizingSpeech = false
        message = status
        stage = .typing
    }

    private func startListening() {
        fieldFocused = false
        speaker?.stopSpeaking(at: .immediate)
        voicePrefix = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        stage = .listening
    }

    private func beginInput(_ next: InputPurpose) {
        purpose = next
        transcript = ""
        receiptIssue = nil
        showTyping(next == .correct ? "Name a draft and what should change." : "Add anything Weekplan missed.")
    }

    private var store: TagStore { TagStore(context: modelContext) }

    private var linkedSource: Entry? {
        savedEntries.first { $0.kind == .idea && $0.key == sourceKey }
            ?? entries.first { $0.kind == .idea && $0.key == sourceKey }
    }

    private var receiptEntries: [Entry] {
        (receipt?.keys ?? []).compactMap { key in savedEntries.first { $0.key == key } }
    }

    private var reviewState: ReviewState {
        ReviewState(source: sourceText, drafts: drafts, flagged: flagged, discarded: discarded,
                    approved: saved, failed: failed, corrections: corrections, changedFields: changedFields,
                    approvalSnapshots: approvalUndo, routineApprovalRevisions: routineApprovalUndo,
                    sourceIdea: sourceKey, sourceNote: sourceNote ?? linkedSource?.note)
    }

    private func persist() {
        guard !drafts.isEmpty || !sourceText.isEmpty else { return }
        do { try store.storeReview(reviewState, key: batchID) }
        catch { receiptIssue = "Weekplan couldn’t preserve this review. Keep it open and try again." }
    }

    private func showReview(_ results: [CaptureDraft]) {
        sourceText = transcript
        sourceNote = linkedSource?.note
        drafts = results
        stage = .review
        persist()
    }

    private func startManualEntry() {
        let draft = CaptureDraft(kind: launch.parser.defaultKind, title: "", day: nil, tagNames: activeTagNames)
        startEditingID = draft.id
        fieldFocused = false
        showReview([draft])
    }

    private func startRoutineEntry() {
        let spec = RoutineSpec(title: "", startDay: RoutineDay(parser.today, calendar: parser.calendar))
        let draft = CaptureDraft(kind: .plan, title: "", tagNames: activeTagNames, routine: spec)
        startEditingID = draft.id
        fieldFocused = false
        if stage == .review {
            drafts.append(draft)
            fixesOnly = false
            persist()
        } else {
            showReview(preview + [draft])
        }
    }

    private var submitLabel: String {
        switch purpose {
        case .correct: return "Apply changes"
        case .append: return "Add to review"
        case .initial: return hasInput && OrganizationCommand.parse(transcript) != nil ? "Apply" : "Review"
        }
    }

    private func submit() {
        receiptIssue = nil
        let existingRoutine = purpose != .correct && parser.containsExistingRoutineRequest(transcript)
        let existingRoutineMessage = "To change an existing routine, open Manage routines."
        switch purpose {
        case .append:
            let candidates = preview
            guard !candidates.isEmpty else {
                showTyping(existingRoutine ? existingRoutineMessage : "Try a task, idea, or routine title.")
                return
            }
            drafts.append(contentsOf: candidates)
            sourceText = [sourceText, transcript].filter { !$0.isEmpty }.joined(separator: "\n")
            fixesOnly = false
            purpose = .initial
            stage = .review
            if existingRoutine { receiptIssue = existingRoutineMessage }
            persist()
        case .correct:
            applyDraftCorrection()
        case .initial:
            if !existingRoutine, let command = OrganizationCommand.parse(transcript) {
                do { showReceipt(try store.apply(command)) }
                catch {
                    showTyping(nil)
                    receiptIssue = error.localizedDescription
                }
                return
            }
            let candidates = preview
            guard !candidates.isEmpty else {
                showTyping(existingRoutine ? existingRoutineMessage : "Weekplan couldn’t identify an item yet. Your words are still here.")
                return
            }
            showReview(candidates)
            if existingRoutine { receiptIssue = existingRoutineMessage }
        }
    }

    private func applyDraftCorrection() {
        let pending = reviewState.pending
        let target = flaggedPending.count == 1 ? flaggedPending[0].id : pending.count == 1 ? pending[0].id : nil
        switch parser.applyCorrection(transcript, to: pending, selectedID: target, referenceOrder: drafts.map(\.id)) {
        case .unrecognized:
            showTyping(nil)
            receiptIssue = "Name the draft and the change, or start with “You missed” to add another item."
        case .clarification(let message):
            showTyping(nil)
            receiptIssue = message
        case .applied(let updates, let approvedIDs):
            let byID = Dictionary(uniqueKeysWithValues: updates.map { ($0.id, $0) })
            let original = Set(drafts.map(\.id))
            for index in drafts.indices {
                let before = drafts[index]
                guard let after = byID[before.id], before != after else { continue }
                drafts[index] = after
                failed.remove(after.id)
                flagged.remove(after.id)
                changedFields[after.id] = diffFields(before, after)
            }
            drafts.append(contentsOf: updates.filter { !original.contains($0.id) })
            corrections.append(transcript)
            fixesOnly = false
            purpose = .initial
            stage = .review
            persist()
            if !approvedIDs.isEmpty {
                receiptIssue = "Confirm the updated draft in Review to add it."
            }
        }
    }

    private func diffFields(_ before: CaptureDraft, _ after: CaptureDraft) -> [String] {
        var names: [String] = []
        if before.title != after.title { names.append("Title") }
        if before.kind != after.kind { names.append("Type") }
        if before.tagNames != after.tagNames { names.append("Tags") }
        if before.day != after.day || before.minutes != after.minutes { names.append("Planned time") }
        if before.deadline != after.deadline { names.append("Deadline") }
        if before.routine?.rule != after.routine?.rule || before.routine?.slots != after.routine?.slots {
            names.append("Routine schedule")
        }
        if before.routine?.steps != after.routine?.steps { names.append("Routine steps") }
        return names
    }

    private func approve(_ candidates: [CaptureDraft], includingFlagged: Bool = false, includingDuplicates: Bool = false) {
        let eligible = candidates.filter {
            !saved.contains($0.id) && !discarded.contains($0.id)
                && (includingFlagged || !flagged.contains($0.id))
                && (includingDuplicates || duplicate(for: $0) == nil) && $0.canApprove
        }
        guard !eligible.isEmpty else { return }
        do {
            let result = try store.save(eligible, batch: batchID, source: linkedSource, demo: launch.mode == .demo,
                                        linkedNote: sourceNote, sourceKey: sourceKey, review: reviewState,
                                        calendar: parser.calendar,
                                        routineNow: ProcessInfo.processInfo.arguments.contains("--demo") ? parser.today : .now)
            receipt = result
            if let result = result.committedReview {
                if eligible.contains(where: { result.approved.contains($0.id) && !saved.contains($0.id) }) {
                    approvedAt = .now
                }
                saved = result.approved
                failed = result.failed
                flagged = result.flagged
                approvalUndo = result.approvalSnapshots
                routineApprovalUndo = result.routineApprovalRevisions ?? [:]
            }
            for draft in eligible where saved.contains(draft.id) {
                if let routine = draft.routine, let start = routine.startDay, routine.rule.includes(start) {
                    lastDay = start.date(in: parser.calendar)
                } else if draft.kind == .plan, let day = draft.day { lastDay = day }
                if draft.kind == .idea { savedIdea = true }
            }
            addedExpanded = true
            receiptIssue = nil
        } catch {
            failed.formUnion(eligible.map(\.id))
            receiptIssue = error.localizedDescription
            persist()
        }
    }

    private func undoItem(_ key: UUID) {
        guard approvalUndo[key] != nil || routineApprovalUndo[key] != nil else { return }
        var review = reviewState
        review.approved.remove(key)
        review.approvalSnapshots[key] = nil
        review.routineApprovalRevisions?[key] = nil
        do {
            if let revision = routineApprovalUndo[key] {
                try store.undoRoutineApproval(key, batch: batchID, revision: revision, review: review, calendar: parser.calendar)
            } else if let snapshot = approvalUndo[key] {
                try store.undoApproval(key, batch: batchID, snapshot: snapshot, review: review)
            }
            saved.remove(key)
            approvalUndo[key] = nil
            routineApprovalUndo[key] = nil
            if saved.isEmpty { lastDay = nil; savedIdea = false }
            fixesOnly = false
            receiptIssue = "Returned to review."
        } catch { receiptIssue = error.localizedDescription }
    }

    private func flagDraft(_ key: UUID) {
        flagged.insert(key)
        persist()
    }

    private func clearFlag(_ key: UUID) {
        flagged.remove(key)
        if flaggedPending.isEmpty { fixesOnly = false }
        persist()
    }

    private func discard(_ key: UUID) {
        discarded.insert(key)
        failed.remove(key)
        discardUndo = key
        persist()
    }

    private func readFlagged() {
        let titles = flaggedPending.map(\.title).joined(separator: "; ")
        let utterance = AVSpeechUtterance(string: "These items need changes: \(titles). What should change?")
        let synthesizer = speaker ?? AVSpeechSynthesizer()
        speaker = synthesizer
        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.usesApplicationAudioSession = false
        synthesizer.speak(utterance)
    }

    private func startSplit(_ draft: CaptureDraft) {
        guard draft.routine == nil else { return }
        splitID = draft.id
        splitTitle = draft.title
        splitSecond = ""
        splitPresented = true
    }

    private var splitEditor: some View {
        NavigationStack {
            Form {
                TextField("First title", text: $splitTitle)
                TextField("Second title", text: $splitSecond)
                Text("Both drafts keep the original tags and details for you to review.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            .navigationTitle("Split draft")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { splitPresented = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Split", action: splitDraft)
                        .disabled(splitTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                  splitSecond.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .tint(.white)
    }

    private func splitDraft() {
        guard let splitID, let index = drafts.firstIndex(where: { $0.id == splitID }) else { return }
        let original = drafts[index]
        drafts[index].title = splitTitle
        drafts.append(CaptureDraft(kind: original.kind, title: splitSecond, day: original.day,
                                   minutes: original.minutes, ambiguousTime: original.ambiguousTime,
                                   category: original.category, tagNames: original.tagNames, deadline: original.deadline,
                                   requiresTaskRepeatChoice: original.requiresTaskRepeatChoice))
        flagged.remove(splitID)
        fixesOnly = false
        splitPresented = false
        persist()
    }

    private func mergeFlagged() {
        let pair = flaggedPending
        guard pair.count == 2, let left = pair.first, let right = pair.last,
              let index = drafts.firstIndex(where: { $0.id == left.id }) else { return }
        guard left.routine == nil, right.routine == nil,
              left.requiresTaskRepeatChoice == right.requiresTaskRepeatChoice,
              left.kind == right.kind, left.day == right.day, left.minutes == right.minutes, left.deadline == right.deadline else {
            receiptIssue = "Make the type and timing match before merging these drafts."
            return
        }
        if tagKey(left.title) != tagKey(right.title) {
            drafts[index].title = left.title + " and " + right.title
        }
        var seen: Set<String> = []
        drafts[index].tagNames = (left.tagNames + right.tagNames).filter { seen.insert(tagKey($0)).inserted }
        discarded.insert(right.id)
        flagged.remove(left.id)
        fixesOnly = false
        corrections.append("Merged “\(left.title)” and “\(right.title)”.")
        persist()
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
                                    CaptureTag(title: direct.isEmpty ? "Add tags" : direct.map(\.name).joined(separator: " · "),
                                               emphasized: !direct.isEmpty)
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
                        .foregroundStyle(.white)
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
                .foregroundStyle(.white)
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

    private func duplicate(for draft: CaptureDraft) -> DraftDuplicate? {
        if let routine = draft.routine {
            let day = RoutineDay(parser.today, calendar: parser.calendar)
            let existing = try? RoutineStore(context: modelContext, calendar: parser.calendar).summaries(asOf: day)
            if existing?.contains(where: {
                $0.id != draft.id && $0.state != .archived && matchesRoutine($0.spec, routine, title: draft.title)
            }) == true {
                return .stored
            }
            let repeatsDraft = reviewState.pending.prefix { $0.id != draft.id }.contains { earlier in
                guard var spec = earlier.routine else { return false }
                spec.title = earlier.title
                return matchesRoutine(spec, routine, title: draft.title)
            }
            return repeatsDraft ? .earlierDraft : nil
        }
        let matches = (entries + savedEntries).contains { entry in
            guard entry.kind == draft.kind,
                  entry.key != draft.id, EntryLifecycle(entry).isActive,
                  entry.title.compare(draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                                      options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            else { return false }
            if draft.kind == .idea { return true }
            guard let date = entry.plannedDay, let day = draft.day else {
                return entry.plannedDay == nil && draft.day == nil
            }
            return launch.parser.calendar.isDate(date, inSameDayAs: day) && entry.minutes == draft.minutes
        }
        return matches ? .stored : nil
    }

    private func matchesRoutine(_ existing: RoutineSpec, _ proposed: RoutineSpec, title: String) -> Bool {
        tagKey(existing.title) == tagKey(title) && existing.rule == proposed.rule &&
            existing.slots.count == proposed.slots.count && zip(existing.slots, proposed.slots).allSatisfy { pair in
                pair.0.daypart == pair.1.daypart && pair.0.minutes == pair.1.minutes && pair.0.context == pair.1.context
            }
    }

    private func chipLabel(_ token: CaptureToken) -> String {
        switch token.value {
        case .day(let day): return day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        case .deadline(let day): return "Due " + day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        case .time(let minutes, let ambiguous):
            if ambiguous { return "\(minutes / 60):\(String(format: "%02d", minutes % 60)) · AM or PM" }
            return clockLabel(minutes)
        }
    }

    private func exit() {
        if purpose != .initial && (stage == .typing || showsVoiceCapture) {
            speech?.stop()
            finalizingSpeech = false
            purpose = .initial
            stage = .review
        } else {
            close()
        }
    }

    private func preserveReviewIfNeeded() {
        if drafts.isEmpty, stage != .receipt, purpose == .initial,
           OrganizationCommand.parse(transcript) == nil {
            let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                sourceText = transcript
                drafts = preview
            }
        }
        persist()
    }

    private func close() {
        speech?.stop()
        preserveReviewIfNeeded()
        finish(lastDay, savedIdea, filterOnClose)
        dismiss()
    }
}

private struct CaptureTag: View {
    let title: String
    var emphasized = true

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(emphasized ? .white : Theme.muted)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(.white.opacity(emphasized ? 0.12 : 0.06), in: Capsule())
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

private enum DraftDuplicate {
    case stored, earlierDraft
}

private extension CaptureDraft {
    var reviewKind: String {
        if routine != nil { return "Routine" }
        return kind == .idea ? "Idea" : "Task"
    }
}

private struct DraftReviewRow: View {
    @Binding var draft: CaptureDraft
    let calendar: Calendar
    let duplicate: DraftDuplicate?
    let prominentApproval: Bool
    let timedEntries: [Entry]
    let position: Int
    let flagged: Bool
    let failed: Bool
    let changes: [String]
    let initialEdit: Bool
    let editTags: () -> Void
    let flag: () -> Void
    let clearFlag: () -> Void
    let discard: () -> Void
    let split: () -> Void
    let save: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editing = false

    private var detail: Text {
        if let routine = draft.routine { return Text(routine.summary) }
        guard draft.kind == .plan else { return Text("\(draft.category.rawValue) · No reminders") }
        guard let day = draft.day else { return Text("Unscheduled") }
        let date = day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        if draft.ambiguousTime { return Text("\(date) · Choose AM or PM") }
        guard let time = draft.minutes else { return Text(date) }
        let timeLabel = Text(clockLabel(time, calendar: calendar)).monospacedDigit()
        return Text("\(date) · \(timeLabel)")
    }

    private var title: String { draft.title.isEmpty ? "Untitled draft" : draft.title }
    private var kind: String { draft.reviewKind }
    private var symbol: String { draft.routine != nil ? "repeat" : draft.kind == .idea ? "lightbulb" : "circle" }

    private var summary: Text {
        let timing: Text
        if let routine = draft.routine {
            timing = Text(routine.summary)
        } else if draft.kind == .idea {
            timing = Text("Idea")
        } else if let day = draft.day {
            let weekday = dateLabel(day, wide: false)
            if draft.ambiguousTime {
                timing = Text("\(weekday) · Choose AM or PM")
            } else if let minutes = draft.minutes {
                let time = Text(clockLabel(minutes, calendar: calendar)).monospacedDigit()
                timing = Text("\(weekday) · \(time)")
            } else {
                timing = Text(weekday)
            }
        } else {
            timing = Text("Unscheduled")
        }
        let tags = draft.tagNames.joined(separator: " · ")
        return tags.isEmpty ? timing : Text("\(timing) · \(tags)")
    }

    private var accessibilitySummary: Text {
        let tags = draft.tagNames.joined(separator: ", ")
        let context = [tags.isEmpty ? nil : "tags \(tags)", flagged ? "needs changes" : nil,
                       failed ? "previous save failed" : nil].compactMap { $0 }
        if context.isEmpty { return Text("Draft \(position), \(kind), \(detail)") }
        return Text("Draft \(position), \(kind), \(detail), \(context.joined(separator: ", "))")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if editing {
                editor
            } else {
                if dynamicTypeSize.isAccessibilitySize {
                    stackedRow
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            draftSummary
                            compactAction.fixedSize(horizontal: true, vertical: false)
                        }
                        stackedRow
                    }
                }
                if showsFieldNotes {
                    fieldNotes
                        .padding(.leading, 28)
                        .padding(.bottom, 9)
                }
                if draft.kind == .plan && draft.ambiguousTime && draft.day != nil {
                    timeChoices.padding(.leading, 28)
                }
            }
        }
        .onAppear { if initialEdit { editing = true } }
    }

    private var stackedRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            draftSummary
            compactAction.padding(.leading, 28)
        }
    }

    private var draftSummary: some View {
        Button { editing = true } label: {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: symbol)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 18)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    summary
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 61, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(accessibilitySummary)
        .accessibilityHint("Edit title, type, timing, or tags")
        .accessibilityActions {
            Button("Edit tags", action: editTags)
            if !flagged { Button("Needs changes", action: flag) }
            Button("Discard draft", action: discard)
        }
        .contextMenu {
            Button("Edit draft") { editing = true }
            Button("Edit tags", action: editTags)
            draftMenuItems
        }
    }

    @ViewBuilder
    private var compactAction: some View {
        if flagged || !draft.canApprove {
            Button("Fix") { editing = true }
                .buttonStyle(ReviewSaveButtonStyle(appearance: .quiet))
                .accessibilityLabel("Fix now \(title)")
                .accessibilityHint("Opens this draft for editing.")
        } else {
            approveButton
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Label("\(position) · \(kind)", systemImage: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
                Button {
                    editing = false
                    clearFlag()
                } label: {
                    Text("Done editing")
                        .font(.footnote.weight(.semibold))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Done editing \(title)")
            }
            fields
            Button(action: editTags) {
                Label(draft.tagNames.isEmpty ? "Add tags" : draft.tagNames.joined(separator: " · "),
                      systemImage: "tag")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityHint("Edit tags for \(title)")
            if showsFieldNotes { fieldNotes }
            timeChoices
            routineChoices
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    if draft.canApprove { approveButton }
                    Spacer(minLength: 0)
                    editorActions
                }
                VStack(alignment: .leading, spacing: 0) {
                    if draft.canApprove { approveButton }
                    editorActions
                }
            }
        }
        .padding(.bottom, 8)
    }

    private var showsFieldNotes: Bool {
        flagged || failed || !changes.isEmpty || duplicate != nil || !draft.canApprove ||
            draft.requiresTaskRepeatChoice || !draft.routineIssues.isEmpty || draft.routine?.steps.isEmpty == false ||
            (draft.kind == .plan && ((draft.deadline != nil && !editing) || (draft.day == nil && draft.minutes != nil)))
    }

    private var fieldNotes: some View {
        VStack(alignment: .leading, spacing: 4) {
            if draft.kind == .plan, let deadline = draft.deadline, !editing {
                Text("Due \(deadline.formatted(date: .abbreviated, time: .omitted))")
                    .foregroundStyle(.white.opacity(0.82))
            }
            if flagged {
                Label("Needs changes", systemImage: "pencil.circle")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(!editing)
            }
            if failed {
                Label(draft.canApprove && !flagged
                      ? "Couldn’t save this draft. You can retry."
                      : "Couldn’t save this draft. Review it before retrying.", systemImage: "exclamationmark.circle")
                    .accessibilityHidden(!editing)
            }
            if !changes.isEmpty {
                Text("Updated: \(changes.joined(separator: ", "))")
            }
            if draft.kind == .plan, draft.day == nil, draft.minutes != nil {
                Text("Choose a day for this time, or remove the time to use Inbox.")
                if editing {
                    Button("Remove time") {
                        draft.minutes = nil
                        draft.ambiguousTime = false
                    }
                    .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
                }
            }
            if draft.kind == .plan && draft.requiresTaskRepeatChoice {
                Text("Choose a one-time task or set Repeat in the task editor after adding it.")
                if editing {
                    Button("Use one-time task") { draft.requiresTaskRepeatChoice = false }
                        .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
                }
            }
            if let routine = draft.routine, !editing, !routine.steps.isEmpty {
                if routine.steps.contains(where: { $0.slotIDs != nil }) {
                    ForEach(routine.slots) { slot in
                        let steps = routine.steps(for: slot.id)
                        let names = steps.isEmpty ? "No steps" : steps.map(\.reviewLabel).joined(separator: ", ")
                        Text("\(slot.title) · \(names)")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text(verbatim: routine.steps.map(\.reviewLabel).joined(separator: ", "))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !editing, let reason = pendingDetail {
                Label(reason, systemImage: "exclamationmark.circle")
            }
            if let duplicateMessage {
                Label(duplicateMessage, systemImage: "square.on.square")
            }
        }
        .font(.footnote)
        .foregroundStyle(Theme.muted)
    }

    private var pendingDetail: String? {
        if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Enter a title to add this draft." }
        if let issue = draft.routineIssues.first {
            switch issue {
            case .schedule(let message): return message
            case .clock: return "Choose AM or PM, or use a flexible time."
            case .reminder: return "Review the requested reminder."
            }
        }
        if draft.routine != nil && !draft.canApprove { return "Complete the routine details to add it." }
        return nil
    }

    @ViewBuilder
    private var timeChoices: some View {
        if draft.kind == .plan && draft.ambiguousTime, draft.day != nil, let minutes = draft.minutes {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) { timeOptions(for: minutes) }
                VStack(alignment: .leading, spacing: 9) { timeOptions(for: minutes) }
            }
        }
    }

    private var routineChoices: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(draft.routineIssues.enumerated()), id: \.offset) { _, issue in
                switch issue {
                case .schedule(let message):
                    Text(message).font(.footnote).foregroundStyle(Theme.muted)
                    Button("Use edited schedule") { clearIssue(issue) }
                        .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
                case .clock(let slot, let minutes):
                    Text("Choose AM or PM, or use a flexible time.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { routineTimeOptions(slot: slot, minutes: minutes, issue: issue) }
                        VStack(alignment: .leading, spacing: 2) { routineTimeOptions(slot: slot, minutes: minutes, issue: issue) }
                    }
                case .reminder:
                    Text("Reminders for routines are unavailable.").font(.footnote).foregroundStyle(Theme.muted)
                    Button("Continue without reminder") { draft.continueWithoutReminder() }
                        .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
                }
            }
        }
    }

    @ViewBuilder
    private func routineTimeOptions(slot: UUID, minutes: Int, issue: RoutineCaptureIssue) -> some View {
        ForEach([minutes % 720, minutes % 720 + 720], id: \.self) { option in
            Button(clockLabel(option, calendar: calendar)) { resolveRoutineTime(slot, minutes: option, issue: issue) }
                .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
        }
        Button("Flexible") { resolveRoutineTime(slot, minutes: nil, issue: issue) }
            .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
    }

    private func resolveRoutineTime(_ slot: UUID, minutes: Int?, issue: RoutineCaptureIssue) {
        guard var spec = draft.routine, let index = spec.slots.firstIndex(where: { $0.id == slot }) else { return }
        spec.slots[index].minutes = minutes
        draft.routine = spec
        clearIssue(issue)
    }

    private func clearIssue(_ issue: RoutineCaptureIssue) {
        draft.routineIssues.removeAll { $0 == issue }
    }

    private var approveButton: some View {
        Button(action: save) {
            Text(compactActionTitle)
                .multilineTextAlignment(.center)
        }
        .buttonStyle(ReviewSaveButtonStyle(appearance: prominentApproval ? .filled : .quiet))
        .accessibilityLabel(actionTitle)
        .accessibilityHint(approvalHint)
        .disabled(!draft.canApprove || (flagged && !editing))
    }

    @ViewBuilder
    private var editorActions: some View {
        if !flagged {
            Button {
                flag()
                editing = false
            } label: {
                Text("Needs changes")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.muted)
            .accessibilityLabel("Mark \(title) as needing changes")
            .accessibilityHint("Keeps this draft out of batch approval.")
        }
        Menu {
            draftMenuItems
        } label: {
            Text("More")
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
    }

    @ViewBuilder
    private var draftMenuItems: some View {
        if !flagged { Button("Needs changes", action: flag) }
        if draft.routine == nil { Button("Split draft", action: split) }
        Button("Discard draft", role: .destructive, action: discard)
    }

    private var plannedWeekday: String? {
        draft.day.map { dateLabel($0, wide: true) }
    }

    private func dateLabel(_ date: Date, wide: Bool) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate(wide ? "EEEE MMM d" : "EEE MMM d")
        return formatter.string(from: date)
    }

    private var actionTitle: String {
        let verb = draft.kind == .idea ? (failed ? "Retry saving" : "Save") : (failed ? "Retry adding" : "Add")
        let copy = duplicate == nil ? "" : " another"
        let label = "\(verb)\(copy) \(kind.lowercased()) \(title)"
        if draft.routine == nil && draft.kind == .plan { return "\(label) to \(plannedWeekday ?? "Inbox")" }
        return label
    }

    private var approvalHint: String {
        if duplicate != nil { return "Adds a separate copy." }
        if flagged { return "Adds this draft and clears its Needs changes status." }
        return ""
    }

    private var compactActionTitle: String {
        if failed { return "Retry" }
        if duplicate != nil { return draft.kind == .idea ? "Save another" : "Add another" }
        if draft.routine != nil { return "Add routine" }
        return draft.kind == .idea ? "Save idea" : "Add task"
    }

    private var duplicateMessage: String? {
        guard let duplicate else { return nil }
        if duplicate == .earlierDraft { return "A matching routine is earlier in this review." }
        if draft.routine != nil { return "A routine with this name and schedule is already in Routines." }
        if draft.kind == .idea { return "A matching idea is already in Ideas." }
        if let day = plannedWeekday { return "A matching task is already on \(day)." }
        return "A matching task is already in Inbox."
    }

    private func timeOptions(for minutes: Int) -> some View {
        ForEach([minutes % 720, minutes % 720 + 720], id: \.self) { option in
            Button(clockLabel(option, calendar: calendar)) {
                draft.minutes = option
                draft.ambiguousTime = false
            }
            .buttonStyle(ReviewSaveButtonStyle(appearance: .secondary))
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField(draft.routine == nil ? "Title" : "Routine name", text: $draft.title, axis: .vertical)
                .textFieldStyle(.roundedBorder)
            if let routine = draft.routine {
                RoutineSpecFields(spec: Binding(get: { draft.routine ?? routine }, set: updateRoutine), calendar: calendar)
            } else {
                Picker("Kind", selection: $draft.kind) {
                    ForEach(EntryKind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                taskOrIdeaFields
            }
        }
    }

    private func updateRoutine(_ spec: RoutineSpec) {
        draft.routine = spec
        draft.routineIssues.removeAll { issue in
            guard case .clock(let slot, _) = issue else { return false }
            return spec.slots.first(where: { $0.id == slot }).map { $0.minutes != nil } ?? true
        }
    }

    private var taskOrIdeaFields: some View {
        VStack(alignment: .leading, spacing: 14) {
            if draft.kind == .idea {
                Picker("Category", selection: $draft.category) {
                    ForEach(Category.allCases) { Text($0.rawValue).tag($0) }
                }
            } else {
                Toggle("Deadline", isOn: Binding(
                    get: { draft.deadline != nil },
                    set: { draft.deadline = $0 ? calendar.startOfDay(for: .now) : nil }
                ))
                if let deadline = draft.deadline {
                    DatePicker("Due date", selection: Binding(
                        get: { draft.deadline ?? deadline },
                        set: { draft.deadline = calendar.startOfDay(for: $0) }
                    ), displayedComponents: .date)
                }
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
            guard entry.kind == .plan, EntryLifecycle(entry).isActive,
                  let date = entry.plannedDay, calendar.isDate(date, inSameDayAs: day),
                  let time = entry.minutes else { return nil }
            return (entry.title, time)
        }
        let lines = (existing + [("This", minutes)]).sorted { $0.1 < $1.1 }
        return VStack(alignment: .leading, spacing: 7) {
            ForEach(lines.indices, id: \.self) { index in
                HStack {
                    Text(lines[index].0)
                    Spacer()
                    Text(clockLabel(lines[index].1, calendar: calendar))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.82))
                }
                .font(.footnote)
            }
        }
    }
}

private struct ReviewSaveButtonStyle: ButtonStyle {
    enum Size { case compact, primary }
    enum Appearance { case filled, secondary, quiet }

    var size: Size = .compact
    var fillsWidth = false
    var appearance: Appearance = .filled
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let fill: Color
        if !enabled {
            fill = Theme.surface
        } else {
            switch appearance {
            case .filled: fill = Color(white: configuration.isPressed ? 0.83 : 0.96)
            case .secondary: fill = Theme.surface.opacity(configuration.isPressed ? 0.65 : 1)
            case .quiet: fill = configuration.isPressed ? .white.opacity(0.09) : .clear
            }
        }
        let foreground = enabled ? (appearance == .filled ? Color(white: 0.08) : .white.opacity(0.9)) : Theme.muted
        return configuration.label
            .font(.system(size == .primary ? .subheadline : .footnote, weight: .semibold))
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .padding(.horizontal, size == .primary ? 17 : 10)
            .padding(.vertical, 7)
            .frame(minWidth: 44, minHeight: size == .primary ? 48 : 32)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .background(fill, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}
