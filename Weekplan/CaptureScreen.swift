import AVFoundation
import Combine
import SwiftData
import SwiftUI
import UIKit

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
    private enum Stage { case listening, typing, review, receipt }
    private enum InputPurpose { case initial, append, correct }

    let launch: CaptureLaunch
    let entries: [Entry]
    private let resumedDay: Date?
    let finish: (ApprovalDestination?, UUID?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @Query(sort: \Entry.created) private var savedEntries: [Entry]
    @Environment(\.captureTileFrame) private var tileFrame
    @Environment(\.dayseraReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dayseraContrast) private var reviewContrast
    @Environment(\.scenePhase) private var scenePhase
    @State private var fieldFocused = false
    @State private var selection: NSRange?
    @State private var voiceSuffix = ""
    @State private var heardWords = false
    @State private var permissionIntro = false
    @State private var permissionExplained = false
    @State private var permissionDenied = false
    @State private var missedSpeech = false
    @State private var surfaceProgress: CGFloat = 0
    @State private var openingProgress: CGFloat = 0
    @State private var foregroundReady: Bool
    @State private var compactReview = false
    @State private var reviewContentWidth: CGFloat = 0
    @ScaledMetric(relativeTo: .footnote) private var actionColumnWidth: CGFloat = 100

    // Choose a shared column from available space, never from the length of a title.
    private var reviewActionWidth: CGFloat? {
        guard !dynamicTypeSize.isAccessibilitySize else { return nil }
        let minimum = ReviewCard.textInset + 8 + 112 + actionColumnWidth
        return reviewContentWidth > 0 && reviewContentWidth < minimum ? nil : actionColumnWidth
    }

    private var reviewBarHeight: CGFloat {
        TodayMetrics.controlSize - TodayMetrics.topBarLift + 8
    }
    @State private var recordingID = UUID()
    @ScaledMetric(relativeTo: .title2) private var inputHeight: CGFloat = 106
    @Namespace private var barGlass
    @AppStorage("capture.hintCount") private var hintCount = 0
    @State private var counted = false
    @State private var speech: SpeechCapture?
    @State private var speaker: AVSpeechSynthesizer?
    @State private var purpose: InputPurpose = .initial
    @State private var stage: Stage
    @State private var transcript: String
    @State private var ignored: Set<NSRange> = []
    @State private var drafts: [CaptureDraft] = []
    @State private var saved: Set<UUID> = []
    private enum ReviewFocus: Hashable { case added, draft(UUID) }
    @AccessibilityFocusState private var reviewFocus: ReviewFocus?
    @State private var transfer: ApprovalTransfer?
    @State private var approving: Set<UUID> = []
    @State private var justChanged: Set<UUID> = []
    @State private var touchGuard: UUID?
    @State private var closing = false
    @State private var hasStoredInput = false
    #if DEBUG
    @State private var injectedReviewFailure = false
    #endif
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

    init(launch: CaptureLaunch, entries: [Entry], finish: @escaping (ApprovalDestination?, UUID?) -> Void) {
        self.launch = launch
        self.entries = entries
        self.finish = finish
        let restored = launch.resuming?.review
        resumedDay = restored?.inputDay
        let linkedDraft = launch.sourceTitle.map {
            CaptureDraft(kind: .plan, title: $0, day: nil, tagNames: launch.parser.defaultTags)
        }
        let manualRoutine = launch.startRoutine
            ? CaptureDraft(kind: .plan, title: "", tagNames: launch.parser.defaultTags,
                           routine: RoutineSpec(title: "", startDay: RoutineDay(launch.parser.today, calendar: launch.parser.calendar)))
            : nil
        let initialDraft = linkedDraft ?? manualRoutine
        let freshStage: Stage = initialDraft != nil ? .review : launch.mode == .type ? .typing : .listening
        let firstStage: Stage = restored.map { $0.drafts.isEmpty || $0.pendingInput != nil ? .typing : .review } ?? freshStage
        _stage = State(initialValue: firstStage)
        _foregroundReady = State(initialValue: firstStage == .typing)
        let restoredText = restored?.drafts.isEmpty == true ? restored?.source ?? "" : launch.sourceTitle ?? ""
        _transcript = State(initialValue: restored?.pendingInput ?? restoredText)
        _hasStoredInput = State(initialValue: restored?.pendingInput != nil)
        if let correction = restored?.pendingCorrection {
            _purpose = State(initialValue: correction ? .correct : .append)
        }
        _activeTagNames = State(initialValue: restored?.inputTags ?? launch.parser.defaultTags)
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
        if let resumedDay { parser.defaultDay = resumedDay }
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
        stage == .listening
    }

    private var inputMode: Bool { showsVoiceCapture || stage == .typing }

    var body: some View {
        GeometryReader { viewport in
            captureScroll
                .modifier(CaptureWordsReveal(
                    progress: stage == .typing ? surfaceProgress + 1 - openingProgress : surfaceProgress,
                    moving: inputMode && tileFrame != nil && !reduceMotion
                ))
                .padding(.top, inputMode ? max(0, 181 - viewport.safeAreaInsets.top) :
                            stage == .review ? reviewBarHeight : 0)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if stage == .receipt { header }
                }
                .overlay(alignment: .top) {
                    if stage == .review {
                        reviewBar
                            .padding(.top, -TodayMetrics.topBarLift)
                            .accessibilitySortPriority(1)
                    } else if inputMode {
                        Color.clear.frame(height: 44)
                            .overlay(alignment: .topTrailing) {
                                if stage == .typing && fieldFocused {
                                    Button { fieldFocused = false } label: {
                                        Image(systemName: "keyboard.chevron.compact.down")
                                            .frame(width: 44, height: 44)
                                            .weekplanGlass(in: Circle(), fallback: Theme.todayControl)
                                    }
                                    .accessibilityLabel("Hide keyboard")
                                    .accessibilityIdentifier("capture.hideKeyboard")
                                    .padding(.trailing, 20)
                                }
                            }
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if stage == .review { reviewFooter }
                    if inputMode { inputBar }
                }
                .background(alignment: .top) {
                    if stage == .review {
                        ReviewBackdrop(compact: compactReview, bandHeight: viewport.safeAreaInsets.top + reviewBarHeight)
                    }
                }
                .opacity(foregroundReady ? 1 : 0)
        }
        .background {
            CaptureSurface(progress: surfaceProgress, opening: openingProgress, tile: tileFrame, input: inputMode, typing: stage == .typing,
                           mood: captureMood, recorder: speech, active: scenePhase == .active && !closing && !fieldFocused,
                           reduced: reduceMotion)
        }
        .allowsHitTesting(!closing)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { exit() }
        .preferredColorScheme(.dark)
        .buttonStyle(.plain)
        .tint(.white)
        .dayseraFeedback(.success, trigger: approvedAt)
        .onAppear {
            guard !closing else { return }
            // Request focus in the presentation transaction, after the screen is attached.
            if stage == .typing { fieldFocused = true }
            withAnimation(TodayMotion.settle(reduceMotion)) {
                surfaceProgress = 1
                openingProgress = 1
            }
            withAnimation(TodayMotion.enter(reduceMotion)) { foregroundReady = true }
        }
        .onChange(of: stage) { _, _ in
            compactReview = false
            cancelApprovalFeedback()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { _ in
            cancelApprovalFeedback()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification).receive(on: RunLoop.main)) { note in
            if let number = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber,
               number.uintValue == AVAudioSession.InterruptionType.began.rawValue {
                interruptSpeech()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification).receive(on: RunLoop.main)) { note in
            if let number = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber,
               number.uintValue == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                interruptSpeech()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { cancelApprovalFeedback() }
            if phase == .background && !closing {
                interruptSpeech()
                fieldFocused = false
                speaker?.stopSpeaking(at: .immediate)
                _ = preserveReviewIfNeeded()
            }
            if phase == .active, !isDemo, permissionDenied, !SpeechCapture.accessDenied {
                permissionDenied = false
                message = nil
            }
        }
        .onDisappear {
            cancelApprovalFeedback()
            stopInput()
        }
    }

    private var captureScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: inputMode ? 12 : 22) {
                if inputMode { inputStatus }
                if !permissionIntro, purpose == .initial, inputMode,
                   let day = resumedDay ?? launch.parser.defaultDay {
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
                if !permissionIntro, inputMode,
                   !launch.parser.defaultTags.isEmpty || !activeTagNames.isEmpty {
                    Button {
                        if showsVoiceCapture { showTyping(nil) }
                        fieldFocused = false
                        openTagEditor(.context, names: activeTagNames)
                    } label: {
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
                case .listening: voiceCapture
                case .typing: typing
                case .review: review
                case .receipt: receiptView
                }
            }
            .padding(.horizontal, stage == .review ? TodayMetrics.sideInset : 20)
            .padding(.top, inputMode ? 2 : stage == .review ? 10 : 24)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: stage) { await runStage() }
        .task(id: stage == .listening ? recordingID : nil) { await listen() }
        .task(id: finalizingSpeech ? recordingID : nil) {
            guard finalizingSpeech,
                  (try? await Task.sleep(for: .milliseconds(850))) != nil,
                  !closing, stage == .listening, finalizingSpeech else { return }
            speech?.stop()
            finishTranscript()
        }
        .onChange(of: transcript) { _, _ in ignored = [] }
        .task(id: speech?.isListening == true && !heardWords ? recordingID : nil) {
            guard speech?.isListening == true, !heardWords,
                  (try? await Task.sleep(for: .seconds(8))) != nil,
                  speech?.isListening == true, !heardWords, !closing else { return }
            missedSpeech = true
            showTyping("I didn’t hear anything. Try again or type here.")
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
    }

    private func endCapture(_ completion: @escaping () -> Void) {
        withAnimation(TodayMotion.exit(reduceMotion)) { foregroundReady = false }
        withAnimation(TodayMotion.settle(reduceMotion), completionCriteria: .logicallyComplete) {
            surfaceProgress = 0
        } completion: {
            completion()
        }
    }

    private var reviewBar: some View {
        WeekplanGlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                TodayGlassButton(systemImage: "xmark", label: "Close", action: exit)
                Text(reviewTitle)
                    .font(Theme.dateTitle(size: 21.25))
                    .tracking(-0.25)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityShowsLargeContentViewer { Text(reviewTitle) }
                reviewMenu
            }
        }
        .frame(height: TodayMetrics.controlSize)
        .padding(.horizontal, TodayMetrics.sideInset)
    }

    private var header: some View {
        WeekplanGlassGroup(spacing: 10) {
            HStack {
                Spacer()
                headerButton("Done", alignment: .trailing, action: exit)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .frame(minHeight: 44)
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
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: TodayMetrics.controlSize, height: TodayMetrics.controlSize)
                .contentShape(Circle())
                .weekplanGlass(in: Circle(), fallback: Theme.todaySolidControl)
        }
        .accessibilityLabel("Review options")
        .accessibilityShowsLargeContentViewer { Label("Review options", systemImage: "ellipsis") }
    }

    private var captureMood: PebbleMood {
        if closing { return .neutral }
        if finalizingSpeech { return .thinking }
        if speech?.isListening == true { return .listening }
        if missedSpeech { return .apologetic }
        return .neutral
    }

    private var inputStatus: some View {
        VStack(spacing: 8) {
            Text(showsVoiceCapture ? voiceStatus : purpose == .correct ? "Correct drafts" : "Typing")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("capture.status")
            if canStopListening {
                CaptureLevel(recorder: speech, reduced: reduceMotion)
                if !hasInput && hintCount < 5 && !heardWords {
                    Text("Try “Call the dentist tomorrow at 10 and buy milk.”")
                        .font(.footnote).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var voiceCapture: some View {
        if permissionIntro {
            Text("Allow microphone and speech recognition access to turn your words into drafts on this iPhone. The microphone is used only while you speak to \(PebbleCharacter.displayName).")
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(hasInput ? transcript : "Your words will appear here.")
                .font(.title2)
                .foregroundStyle(hasInput ? .white : Theme.muted)
                .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
            Text("Speech is transcribed on this iPhone.")
                .font(.footnote).foregroundStyle(Theme.muted)
        }
    }

    private var voiceStatus: String {
        if permissionIntro { return "Talk to \(PebbleCharacter.displayName)" }
        if finalizingSpeech { return "Finishing transcription…" }
        if canStopListening { return "Listening" }
        if isDemo { return "Sample capture" }
        return "Preparing microphone…"
    }

    private var canStopListening: Bool {
        stage == .listening && !finalizingSpeech && speech?.isListening == true
    }

    // M11: only the symbols and material change. The inset follows the system keyboard.
    private var inputBar: some View {
        WeekplanGlassGroup(spacing: 10) {
            if permissionIntro {
                Button("Continue") {
                    guard permissionIntro else { return }
                    permissionIntro = false
                    permissionExplained = true
                    recordingID = UUID()
                }
                .buttonStyle(ReviewSaveButtonStyle(size: .primary, fillsWidth: true))
            } else {
                HStack(spacing: 10) {
                    Button(action: exit) {
                        Image(systemName: purpose == .initial ? "xmark" : "chevron.left")
                            .frame(width: 50, height: 50)
                            .contentShape(Circle())
                            .weekplanGlass(in: Circle(), fallback: Theme.todayControl)
                            .captureGlassID("close", in: barGlass)
                    }
                    .accessibilityLabel(purpose == .initial ? "Cancel" : "Back")
                    .accessibilityIdentifier("capture.cancel")
                    .keyboardShortcut(.cancelAction)
                    primaryInputButton
                    Button(action: switchCaptureMode) {
                        Image(systemName: showsVoiceCapture ? "keyboard" : permissionDenied ? "mic.slash" : "mic.fill")
                            .contentTransition(.opacity)
                            .frame(width: 50, height: 50)
                            .contentShape(Circle())
                            .weekplanGlass(in: Circle(), fallback: Theme.todayControl)
                            .captureGlassID(showsVoiceCapture ? "kb" : "mic", in: barGlass)
                            .animation(TodayMotion.settle(reduceMotion), value: showsVoiceCapture)
                    }
                    .accessibilityLabel(showsVoiceCapture ? "Type" : permissionDenied ? "Open Settings" :
                                        purpose == .correct ? "Speak changes" : "Use voice")
                    .accessibilityIdentifier(showsVoiceCapture ? "capture.type" : "capture.voice")
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.todayCanvas)
    }

    private var primaryInputButton: some View {
        let enabled = showsVoiceCapture ? canStopListening : hasInput
        return Button {
            if showsVoiceCapture {
                guard canStopListening else { return }
                if speech?.finish() == true { finalizingSpeech = true }
            } else if hasInput {
                fieldFocused = false
                countCapture()
                submit()
            }
        } label: {
            Text(showsVoiceCapture ? "Stop" : submitLabel)
                .font(.body.weight(.semibold))
        }
        // Keep title and opaque fill in the same button layer. A glass background can
        // reparent above its title when the keyboard changes the inset.
        .buttonStyle(ReviewSaveButtonStyle(size: .primary, fillsWidth: true, appearance: .accent))
        .accessibilityIdentifier("capture.submit")
        .disabled(!enabled)
        .keyboardShortcut(.return, modifiers: .command)
    }

    private func switchCaptureMode() {
        if showsVoiceCapture {
            showTyping(nil)
        } else if permissionDenied && isDemo {
            fieldFocused = true
        } else if permissionDenied, let settings = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(settings)
        } else {
            startListening()
        }
    }

    private var typing: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let message {
                Text(message)
                    .font(.footnote).foregroundStyle(.white)
                    .accessibilityIdentifier("capture.issue")
            }
            let prompt = dynamicTypeSize.isAccessibilitySize ? "Type here" :
                purpose == .correct ? "Change the designer email to Thursday…" : "What’s on your mind?"
            CaptureTextView(text: $transcript, selection: $selection, focused: $fieldFocused,
                            label: purpose == .correct ? "Describe a correction" : "What would you like to add?",
                            placeholder: prompt,
                            isCurrent: { [session = recordingID] in
                                stage == .typing && recordingID == session && !closing
                            })
                .frame(height: min(inputHeight, 164))
                .background(Theme.todayCard, in: RoundedRectangle(cornerRadius: 14))
                .overlay(alignment: .topLeading) {
                    if transcript.isEmpty {
                        Text(prompt)
                            .font(.title2)
                            .foregroundStyle(Theme.muted)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 12)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            if !hasInput && purpose != .correct {
                Text("One thing or several. Separate them with commas or “and”.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            ForEach(Array((purpose == .correct ? [] : preview).prefix(4).enumerated()), id: \.offset) { _, draft in
                VStack(alignment: .leading, spacing: 4) {
                    Label(draft.title, systemImage: draft.routine != nil ? "repeat" : draft.kind == .idea ? "lightbulb" : "circle")
                        .font(.subheadline.weight(.medium))
                        .accessibilityLabel("\(draft.reviewKind), \(draft.title)")
                    if let routine = draft.routine {
                        Text(routine.summary).font(.footnote).foregroundStyle(Theme.muted)
                    } else if draft.kind == .plan {
                        Text(draft.ambiguousTime ? "Choose AM or PM in Review" :
                             draft.requiresTaskRepeatChoice ? "Choose a repeat option in Review" :
                             draft.day?.formatted(date: .abbreviated, time: .omitted) ?? "Inbox")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                    if !draft.tagNames.isEmpty {
                        Text(draft.tagNames.joined(separator: " · ")).font(.footnote).foregroundStyle(Theme.nextBlue)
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

    private var destinations: [ApprovalDestination] {
        var snapshots: [UUID: EntrySnapshot] = [:]
        for entry in savedEntries where saved.contains(entry.key) && EntryLifecycle(entry).isActive {
            snapshots[entry.key] = EntrySnapshot(entry)
        }
        let routines = RoutineStore(context: modelContext, calendar: parser.calendar)
        return ApprovalDestination.liveGroups(in: reviewState, calendar: parser.calendar,
                                              today: parser.today, entries: snapshots, store: routines)
    }

    private func primaryDestination(_ groups: [ApprovalDestination]) -> ApprovalDestination? {
        guard reviewState.pending.isEmpty else { return nil }
        return groups.first { $0.target == .day(parser.calendar.startOfDay(for: parser.today)) } ?? groups.first
    }

    private func destinationTitle(_ group: ApprovalDestination) -> String {
        group.title(today: parser.today, calendar: parser.calendar)
    }

    /// Preview the routing for longer captures. This is deliberately separate from the
    /// Added receipt, which only ever counts successful writes.
    private func pendingDestinations(_ pending: [CaptureDraft]) -> String {
        let days = pending.compactMap { draft -> Date? in
            guard draft.kind == .plan, draft.routine == nil, let day = draft.day else { return nil }
            return parser.calendar.startOfDay(for: day)
        }
        let counts = Dictionary(grouping: days, by: { $0 }).mapValues(\.count)
        let today = parser.calendar.startOfDay(for: parser.today)
        let dates = [today] + counts.keys.filter { $0 != today }.sorted()
        var parts = dates.compactMap { day -> String? in
            guard let count = counts[day] else { return nil }
            let title = destinationTitle(ApprovalDestination(target: .day(day), ids: []))
            return "\(count) for \(title)"
        }
        let routines = pending.filter { $0.routine != nil }.count
        let ideas = pending.filter { $0.kind == .idea }.count
        let inbox = pending.count - days.count - routines - ideas
        if inbox > 0 { parts.append("\(inbox) to Inbox") }
        if ideas > 0 { parts.append("\(ideas) \(ideas == 1 ? "idea" : "ideas")") }
        if routines > 0 { parts.append("\(routines) \(routines == 1 ? "routine" : "routines")") }
        return parts.joined(separator: " · ")
    }

    private func showDestination(_ group: ApprovalDestination) -> some View {
        Button {
            guard !replacedControl, let current = destinations.first(where: { $0.target == group.target }) else { return }
            close(showing: current)
        } label: {
            Label("Show \(destinationTitle(group))", systemImage: "arrow.right")
                .frame(minHeight: 44)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityIdentifier(group.identifier(calendar: parser.calendar))
        .disabled(replacedControl)
    }

    private var review: some View {
        let groups = destinations
        let primary = primaryDestination(groups)
        let detail = groups.map { group in
            let name = destinationTitle(group)
            return groups.count == 1 && group.ids.count == saved.count ? name : "\(name) (\(group.ids.count))"
        }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: TodayMetrics.cardSpacing) {
            reviewSummary
            reviewUtilities
            AddedSummary(count: saved.count, emptyTitle: emptyTrayTitle, detail: detail, expanded: addedExpanded) {
                cancelApprovalFeedback()
                addedExpanded.toggle()
            }
            .accessibilityFocused($reviewFocus, equals: .added)
            reviewNotices
            reviewRows(groups: groups)
            if addedExpanded {
                ForEach(groups.filter { $0.target != primary?.target }) { group in
                    showDestination(group)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.nextBlue)
                }
            }
            if let id = discardUndo {
                Button("Undo discard") {
                    discarded.remove(id)
                    discardUndo = nil
                    persist()
                }
                .foregroundStyle(.white)
                .frame(minHeight: 44)
            }
        }
        .lineLimit(nil)
        .multilineTextAlignment(.leading)
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.frame(in: .scrollView(axis: .vertical)).minY < -16
        } action: { scrolled in
            withAnimation(reduceMotion ? nil : TodayMotion.enter(false)) { compactReview = scrolled }
        }
        .approvalOverlay(transfer, cancel: cancelApprovalFeedback)
        .onChange(of: reduceMotion) { _, _ in cancelApprovalFeedback() }
        .onChange(of: addedExpanded) { _, expanded in
            if !expanded { cancelApprovalFeedback() }
        }
    }

    private func reviewRows(groups: [ApprovalDestination]) -> some View {
        let rows = drafts.filter { draft in
            if discarded.contains(draft.id) { return false }
            if saved.contains(draft.id) { return addedExpanded && !fixesOnly }
            return !fixesOnly || flagged.contains(draft.id)
        }
        let prominentApproval = batchApprovalDrafts.isEmpty
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { draft in
                if saved.contains(draft.id) {
                    addedRow(draft, group: groups.first { $0.ids.contains(draft.id) })
                } else if let index = drafts.firstIndex(where: { $0.id == draft.id }) {
                    reviewRow(at: index, prominentApproval: prominentApproval)
                        .accessibilityFocused($reviewFocus, equals: .draft(draft.id))
                }
                if draft.id != rows.last?.id {
                    Line().padding(.leading, ReviewCard.textInset)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width.rounded() } action: { width in
            reviewContentWidth = width
        }
        .padding(.horizontal, ReviewCard.inset)
        .background(ReviewCard())
    }

    private func addedRow(_ draft: CaptureDraft, group: ApprovalDestination?) -> some View {
        let entry = savedEntries.first { $0.key == draft.id }
        let layout = reviewActionWidth == nil
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            HStack(spacing: ReviewCard.gap) {
                ReviewKindMark(symbol: draft.approvalSymbol, saved: true)
                    .approvalMark(.draft(draft.id))
                VStack(alignment: .leading, spacing: 4) {
                    if let entry {
                        Button { receiptEntry = entry } label: {
                            addedTitle(entry.title, group: group)
                        }
                        .accessibilityHint("Edit saved item")
                    } else {
                        addedTitle(draft.title, group: group)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            if approvalUndo[draft.id] != nil || routineApprovalUndo[draft.id] != nil {
                Button("Undo add") { undoItem(draft.id) }
                    .buttonStyle(ReviewSaveButtonStyle(appearance: .quiet))
                    .disabled(replacedControl && justChanged.contains(draft.id))
                    .accessibilityIdentifier("review.undo.\(draft.id)")
                    .accessibilityLabel("Undo adding \(draft.reviewKind.lowercased()) \(draft.title)")
                    .accessibilityHint("Removes the saved item and returns its draft to Review.")
                    .frame(width: reviewActionWidth, alignment: .trailing)
            }
        }
        .padding(.vertical, 8)
        .frame(minHeight: TodayMetrics.rowHeight + 10)
    }

    private func addedTitle(_ title: String, group: ApprovalDestination?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.rowTitle)
                .fixedSize(horizontal: false, vertical: true)
            Text(group.map { "Added · \(destinationTitle($0))" } ?? "Added")
                .fixedSize(horizontal: false, vertical: true)
                .font(Theme.rowMetadata)
                .foregroundStyle(reviewContrast == .increased ? .white : Theme.todayDim)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var emptyTrayTitle: String {
        let pending = reviewState.pending
        if pending.count == 1, let only = pending.first {
            return "0 of 1 \(only.reviewKind.lowercased()) added"
        }
        return pending.isEmpty ? "Nothing added" : "0 of \(pending.count) added"
    }

    private var reviewTitle: String {
        let count = reviewState.waitingCount
        if startEditingID != nil, drafts.count == 1, count == 1 {
            return drafts.first?.routine != nil ? "New routine" : drafts.first?.kind == .idea ? "New idea" : "New task"
        }
        return count == 0 ? "Review complete" : count == 1 ? "Review 1 item" : "Review \(count) items"
    }

    @ViewBuilder
    private var reviewSummary: some View {
        let pending = reviewState.pending
        // Retain the summary line on the last save so the tray stays put.
        // A completed review describes what was added, excluding discarded drafts.
        let items = pending.isEmpty ? drafts.filter { saved.contains($0.id) } : pending
        if !items.isEmpty {
            let routines = items.filter { $0.routine != nil }.count
            let ideas = items.filter { $0.kind == .idea }.count
            let tasks = items.count - routines - ideas
            let labels = [
                tasks > 0 ? "\(tasks) \(tasks == 1 ? "task" : "tasks")" : nil,
                ideas > 0 ? "\(ideas) \(ideas == 1 ? "idea" : "ideas")" : nil,
                routines > 0 ? "\(routines) \(routines == 1 ? "routine" : "routines")" : nil
            ]
            Text(pending.count >= 5 ? pendingDestinations(pending) : labels.compactMap { $0 }.joined(separator: " · "))
                .font(.headline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
    }

    private var flaggedPending: [CaptureDraft] { reviewState.pending.filter { flagged.contains($0.id) } }

    @ViewBuilder
    private var reviewUtilities: some View {
        if !sourceText.isEmpty || !reviewState.pending.isEmpty {
            let stacked = VStack(alignment: .leading, spacing: 0) {
                transcriptControl
                correctionControl
            }
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    stacked
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            transcriptControl
                            Spacer(minLength: 0)
                            correctionControl
                        }
                        stacked
                    }
                }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
        }
        if transcriptExpanded, !sourceText.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text(sourceText).font(.subheadline)
                ForEach(corrections.indices, id: \.self) { index in
                    Text(corrections[index]).font(.footnote)
                }
            }
            .foregroundStyle(.white)
            .padding(TodayMetrics.rowInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ReviewCard())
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
        let large = dynamicTypeSize.isAccessibilitySize
        return Group {
            if let primary = primaryDestination(destinations) {
                showDestination(primary)
                    .buttonStyle(ReviewSaveButtonStyle(size: .primary, fillsWidth: true, appearance: .accent))
                    .padding(7)
                    .weekplanGlass(in: RoundedRectangle(cornerRadius: 31, style: .continuous),
                                   interactive: false, fallback: Theme.todaySolidControl)
            } else if eligible.isEmpty {
                addMoreButton
                    .padding(.vertical, 3)
                    .weekplanGlass(in: Capsule(), fallback: Theme.todaySolidControl)
            } else {
                let stacked = VStack(spacing: 5) {
                    addMoreButton
                    batchApprovalButton(eligible)
                }
                Group {
                    if large {
                        stacked
                    } else {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) {
                                addMoreButton.fixedSize(horizontal: true, vertical: false)
                                batchApprovalButton(eligible)
                            }
                            stacked
                        }
                    }
                }
                .padding(7)
                .frame(maxWidth: .infinity)
                .weekplanGlass(in: RoundedRectangle(cornerRadius: 31, style: .continuous),
                               interactive: false, fallback: Theme.todaySolidControl)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, TodayMetrics.sideInset)
        .padding(.top, 8)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity)
        .background {
            GeometryReader { proxy in
                TodayDockScrim(height: proxy.size.height + 28)
                    .offset(y: -28)
            }
            .allowsHitTesting(false)
        }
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
            .buttonStyle(ReviewSaveButtonStyle(size: .primary, fillsWidth: true, appearance: .accent))
            .disabled(replacedControl && eligible.contains(where: { justChanged.contains($0.id) }))
    }

    private var batchApprovalDrafts: [CaptureDraft] {
        guard !fixesOnly, drafts.count > 1 else { return [] }
        let eligible = reviewState.eligible.filter { duplicate(for: $0) == nil }
        // A lone failed item already has a dedicated Retry action in its row.
        if eligible.count == 1, let only = eligible.first, failed.contains(only.id) { return [] }
        return eligible
    }

    private func reviewRow(at index: Int, prominentApproval: Bool) -> some View {
        let draft = drafts[index]
        let flagged = flagged.contains(draft.id)
        let duplicate = duplicate(for: draft)
        let swipeApproval: (() -> Void)? = flagged || duplicate != nil || !draft.canApprove ? nil : { approve([draft]) }
        return SwipeRow(leading: "Add", toggle: swipeApproval,
                        delete: { flagDraft(draft.id) }, trailing: "Needs changes",
                        trailingColor: Theme.surface, trailingForeground: .white, rowBackground: .clear) {
            DraftReviewRow(
                draft: $drafts[index], calendar: launch.parser.calendar,
                duplicate: duplicate, prominentApproval: prominentApproval,
                actionWidth: reviewActionWidth, timedEntries: savedEntries,
                position: index + 1, flagged: flagged, failed: failed.contains(draft.id),
                protectAdd: replacedControl && justChanged.contains(draft.id),
                changes: changedFields[draft.id] ?? [], initialEdit: draft.id == startEditingID,
                editTags: { openTagEditor(.draft(index), names: drafts[index].tagNames) },
                flag: { flagDraft(draft.id) }, clearFlag: { clearFlag(draft.id) },
                discard: { discard(draft.id) }, split: { startSplit(draft) },
                save: { approve([draft], includingFlagged: true, includingDuplicates: true) }
            )
        }
    }

    private func runStage() async {
        guard !Task.isCancelled && !closing else { return }
        switch stage {
        case .listening:
            break // The recording has a separate, cancellable identity.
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
            break
        case .receipt:
            break
        case .review:
            do {
                let keys = try store.approvedKeys(in: batchID)
                saved = Set(drafts.map(\.id)).intersection(keys)
                failed.subtract(saved)
                flagged.subtract(saved)
                addedExpanded = !saved.isEmpty
            } catch {
                receiptIssue = "Couldn’t load the saved items. Reopen Review to try again."
                return
            }
            persist()
        }
    }

    private var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("--demo") || launch.mode == .demo }

    private func listen() async {
        guard !Task.isCancelled, !closing, stage == .listening, scenePhase != .background else { return }
        if isDemo {
            #if DEBUG
            let flags = ProcessInfo.processInfo.arguments
            if flags.contains("--preview-speech-interrupted") {
                if transcript.isEmpty { transcript = "Call Sam tomorrow" }
                interruptSpeech()
                return
            }
            if flags.contains("--preview-speech-denied") {
                permissionDenied = true
                showTyping("Microphone access is off. Type here or enable it in Settings.")
                return
            }
            if flags.contains("--preview-speech-silence") {
                missedSpeech = true
                showTyping("I didn’t hear anything. Try again or type here.")
                return
            }
            #endif
            guard launch.mode == .demo && purpose == .initial && transcript.isEmpty else {
                showTyping("Voice recording is off in the demo. Type here.")
                return
            }
            transcript = "Dentist Thursday at 11, and an idea for a family recipe app."
            // Keep the labelled sample readable for the demo only. No recording or artificial wait in live capture.
            guard (try? await Task.sleep(for: .milliseconds(2200))) != nil,
                  stage == .listening, !closing else { return }
            var results = preview
            for index in results.indices {
                results[index].ambiguousTime = false
                if results[index].kind == .idea {
                    let title = results[index].title.trimmingCharacters(in: CharacterSet(charactersIn: "."))
                    results[index].title = title.prefix(1).uppercased() + String(title.dropFirst())
                }
            }
            showReview(results)
            return
        }
        if !permissionExplained && SpeechCapture.needsIntroduction {
            permissionIntro = true
            return
        }
        let recorder = speech ?? SpeechCapture()
        speech = recorder
        await recorder.start(onUpdate: { spoken in
            guard stage == .listening, !closing, !spoken.isEmpty else { return }
            heardWords = true
            let leftGap = voicePrefix.last.map { $0.isWhitespace ? "" : " " } ?? ""
            let rightGap = voiceSuffix.first.map { $0.isWhitespace || $0.isPunctuation ? "" : " " } ?? ""
            let beforeCaret = voicePrefix + leftGap + spoken
            transcript = beforeCaret + rightGap + voiceSuffix
            selection = NSRange(location: beforeCaret.utf16.count, length: 0)
        }, onFinish: finishTranscript, onError: { error in
            guard stage == .listening && !closing else { return }
            permissionDenied = recorder.settingsRequired
            if finalizingSpeech { finishTranscript() }
            else { showTyping(error) }
        })
    }

    private func countCapture() {
        guard !counted, !isDemo, purpose == .initial, hasInput, launch.resuming == nil else { return }
        counted = true
        hintCount = min(5, hintCount + 1)
    }

    private func finishTranscript() {
        guard stage == .listening, !closing else { return }
        finalizingSpeech = false
        guard heardWords, hasInput else {
            missedSpeech = true
            showTyping("I didn’t hear anything. Try again or type here.")
            return
        }
        countCapture()
        if purpose == .initial, OrganizationCommand.parse(transcript) != nil {
            showTyping("Check the instruction, then tap Apply.")
        } else {
            submit()
        }
    }

    private func stopInput() {
        speech?.stop()
        speaker?.stopSpeaking(at: .immediate)
        fieldFocused = false
        finalizingSpeech = false
        permissionIntro = false
    }

    private func interruptSpeech() {
        guard stage == .listening && !closing else { return }
        showTyping("Listening stopped. Your words are here. Continue typing or try again.")
    }

    private func showTyping(_ status: String?) {
        speech?.stop()
        finalizingSpeech = false
        permissionIntro = false
        message = status
        stage = .typing
        fieldFocused = scenePhase != .background
    }

    private func startListening() {
        guard stage == .typing && !closing else { return }
        fieldFocused = false
        speaker?.stopSpeaking(at: .immediate)
        message = nil
        missedSpeech = false
        heardWords = false
        let end = transcript.endIndex
        let range = selection.flatMap { Range($0, in: transcript) } ?? (end..<end)
        voicePrefix = String(transcript[..<range.lowerBound])
        voiceSuffix = String(transcript[range.upperBound...])
        recordingID = UUID()
        stage = .listening
    }

    private func beginInput(_ next: InputPurpose) {
        purpose = next
        transcript = ""
        selection = nil
        receiptIssue = nil
        missedSpeech = false
        showTyping(next == .correct ? "Name a draft and what should change." : "Add anything you missed.")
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
        do {
            try store.storeReview(reviewState, key: batchID)
            hasStoredInput = false
        } catch { receiptIssue = "Couldn’t preserve this review. Keep it open and try again." }
    }

    private func showReview(_ results: [CaptureDraft]) {
        sourceText = transcript
        sourceNote = linkedSource?.note
        drafts = results
        stage = .review
        persist()
    }

    private func startManualEntry() {
        let kind = launch.parser.defaultKind
        let draft = CaptureDraft(kind: kind, title: "", day: kind == .plan ? parser.defaultDay : nil, tagNames: activeTagNames)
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

    /// Ignore an accidental second touch when Add becomes Undo or Show under the finger.
    /// Buttons on unrelated rows remain available. Store identity is the replay guard.
    private var replacedControl: Bool {
        touchGuard != nil && !UIAccessibility.isVoiceOverRunning
    }

    private func protectReplacement(_ ids: Set<UUID>) {
        justChanged = ids
        let token = UUID()
        touchGuard = token
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            if touchGuard == token { touchGuard = nil }
        }
    }

    private func cancelApprovalFeedback() {
        transfer = nil
    }

    private func approve(_ candidates: [CaptureDraft], includingFlagged: Bool = false, includingDuplicates: Bool = false) {
        guard approving.isEmpty, !closing else { return }
        let requested = Set(candidates.map(\.id))
        var eligible = drafts.filter {
            requested.contains($0.id) && !saved.contains($0.id) && !discarded.contains($0.id)
                && (includingFlagged || !flagged.contains($0.id))
                && (includingDuplicates || duplicate(for: $0) == nil) && $0.canApprove
        }
        guard !eligible.isEmpty, !(replacedControl && eligible.contains(where: { justChanged.contains($0.id) })) else { return }
        cancelApprovalFeedback()
        approving = Set(eligible.map(\.id))
        defer { approving = [] }
        let demo = ProcessInfo.processInfo.arguments.contains("--demo")
        #if DEBUG
        // Drive the real validation, rollback and retry paths without altering the editable draft.
        if demo, !injectedReviewFailure, ProcessInfo.processInfo.arguments.contains("--preview-review-fail-first") {
            injectedReviewFailure = true
            eligible[0].title = ""
        }
        #endif
        let result = store.saveReviewed(eligible, batch: batchID, source: linkedSource, demo: launch.mode == .demo,
                                        review: reviewState, calendar: parser.calendar,
                                        routineNow: demo ? parser.today : .now)
        let committed = result.state
        let added = committed.approved.subtracting(saved)
        saved = committed.approved
        failed = committed.failed
        flagged = committed.flagged
        approvalUndo = committed.approvalSnapshots
        routineApprovalUndo = committed.routineApprovalRevisions ?? [:]
        receiptIssue = result.issue
        fixesOnly = false
        protectReplacement(approving)
        if !added.isEmpty {
            addedExpanded = true
            approvedAt = .now
            if eligible.count == 1, !reduceMotion, !UIAccessibility.isVoiceOverRunning {
                transfer = ApprovalTransfer(draftID: eligible[0].id, symbol: eligible[0].approvalSymbol)
            }
        }
        if let unresolved = committed.pending.first(where: { failed.contains($0.id) || !$0.canApprove }) {
            reviewFocus = .draft(unresolved.id)
        } else {
            reviewFocus = .added
        }
        let unready = committed.pending.filter { !$0.canApprove }.count
        let confirmed = ApprovalDestination.groups(in: committed, calendar: parser.calendar, today: parser.today,
                                                   entries: committed.approvalSnapshots)
        let names = confirmed.filter { !added.isDisjoint(with: $0.ids) }.map(destinationTitle)
        var announcement = names.isEmpty ? "\(added.count) added." : "\(added.count) added to \(names.joined(separator: ", "))."
        if !failed.isEmpty { announcement += " \(failed.count) couldn’t be saved. Retry." }
        if unready > 0 { announcement += unready == 1 ? " One needs details." : " \(unready) need details." }
        UIAccessibility.post(notification: .announcement, argument: announcement)
    }

    private func undoItem(_ key: UUID) {
        guard !closing, approving.isEmpty, saved.contains(key), !(replacedControl && justChanged.contains(key)),
              approvalUndo[key] != nil || routineApprovalUndo[key] != nil else { return }
        cancelApprovalFeedback()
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
            addedExpanded = !saved.isEmpty
            protectReplacement([key])
            reviewFocus = .draft(key)
            fixesOnly = false
            receiptIssue = "Returned to review."
            UIAccessibility.post(notification: .announcement, argument: "Returned to Review. \(saved.count) saved.")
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
                filterOnClose = nil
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
        if matches { return .stored }
        let priorMatch = reviewState.pending.prefix { $0.id != draft.id }.contains { earlier in
            guard earlier.routine == nil, earlier.kind == draft.kind, tagKey(earlier.title) == tagKey(draft.title) else {
                return false
            }
            if draft.kind == .idea { return true }
            guard let first = earlier.day, let second = draft.day else { return earlier.day == nil && draft.day == nil }
            return parser.calendar.isDate(first, inSameDayAs: second) && earlier.minutes == draft.minutes
        }
        return priorMatch ? .earlierDraft : nil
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
            stopInput()
            purpose = .initial
            stage = .review
            persist()
        } else {
            close()
        }
    }

    @discardableResult
    private func preserveReviewIfNeeded() -> Bool {
        guard stage != .receipt else { return true }
        var state = reviewState
        if stage == .typing || showsVoiceCapture {
            let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                state.pendingInput = transcript
                state.pendingCorrection = purpose == .initial ? nil : purpose == .correct
                state.inputTags = activeTagNames
                state.inputDay = parser.defaultDay
            }
        }
        guard !drafts.isEmpty || !sourceText.isEmpty || state.pendingInput != nil || hasStoredInput else { return true }
        if state.pendingInput == nil && drafts.isEmpty { state.source = "" }
        do {
            try store.storeReview(state, key: batchID)
            hasStoredInput = state.pendingInput != nil
            return true
        } catch {
            receiptIssue = "Couldn’t preserve this review. Keep it open and try again."
            return false
        }
    }

    private func close(showing destination: ApprovalDestination? = nil) {
        guard !closing, approving.isEmpty else { return }
        stopInput()
        cancelApprovalFeedback()
        guard preserveReviewIfNeeded() else { return }
        closing = true
        let filter = stage == .receipt ? filterOnClose : nil
        endCapture { finish(destination, filter) }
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

private enum DraftDuplicate {
    case stored, earlierDraft
}

private extension CaptureDraft {
    var approvalSymbol: String { routine != nil ? "repeat" : kind == .idea ? "lightbulb" : "calendar" }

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
    let actionWidth: CGFloat?
    let timedEntries: [Entry]
    let position: Int
    let flagged: Bool
    let failed: Bool
    let protectAdd: Bool
    let changes: [String]
    let initialEdit: Bool
    let editTags: () -> Void
    let flag: () -> Void
    let clearFlag: () -> Void
    let discard: () -> Void
    let split: () -> Void
    let save: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dayseraContrast) private var reviewContrast
    @State private var editing = false

    private var detail: Text {
        if let routine = draft.routine { return Text(routine.summary) }
        guard draft.kind == .plan else { return Text("\(draft.category.rawValue) · No reminders") }
        guard let day = draft.day else { return Text("Inbox") }
        let date = day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
        if draft.ambiguousTime { return Text("\(date) · Choose AM or PM") }
        guard let time = draft.minutes else { return Text(date) }
        let timeLabel = Text(clockLabel(time, calendar: calendar)).monospacedDigit()
        return Text("\(date) · \(timeLabel)")
    }

    private var title: String { draft.title.isEmpty ? "Untitled draft" : draft.title }
    private var kind: String { draft.reviewKind }
    private var symbol: String { draft.approvalSymbol }

    private var summary: Text {
        let timing: Text
        if let routine = draft.routine {
            timing = Text(routine.summary)
        } else if draft.kind == .idea {
            timing = Text("Ideas")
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
            timing = Text("Inbox")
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
                if let actionWidth {
                    HStack(spacing: 8) {
                        draftSummary
                        compactAction.frame(width: actionWidth, alignment: .trailing)
                    }
                } else {
                    stackedRow
                }
                if showsFieldNotes {
                    fieldNotes
                        .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 0 : ReviewCard.textInset)
                        .padding(.bottom, 9)
                }
                if draft.kind == .plan && draft.ambiguousTime && draft.day != nil {
                    timeChoices.padding(.leading, dynamicTypeSize.isAccessibilitySize ? 0 : ReviewCard.textInset)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { if initialEdit { editing = true } }
    }

    private var stackedRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            draftSummary
            compactAction
                .padding(.leading, dynamicTypeSize.isAccessibilitySize ? 0 : ReviewCard.textInset)
                .padding(.bottom, 10)
        }
    }

    private var draftSummary: some View {
        Button { editing = true } label: {
            HStack(alignment: .center, spacing: ReviewCard.gap) {
                ReviewKindMark(symbol: symbol, saved: false)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Theme.rowTitle)
                        .fixedSize(horizontal: false, vertical: true)
                    summary
                        .font(Theme.rowMetadata)
                        .foregroundStyle(reviewContrast == .increased ? .white : Theme.todayDim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: TodayMetrics.rowHeight + 10, alignment: .leading)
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
        let heading = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 8) {
            heading {
                Label("\(position) · \(kind)", systemImage: symbol)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.muted)
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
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
        .padding(.vertical, 8)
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
                Text("\(routine.steps.count) \(routine.steps.count == 1 ? "step" : "steps")")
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
                    Button("Continue without reminder") { clearIssue(issue) }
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
        .buttonStyle(ReviewSaveButtonStyle(appearance: prominentApproval ? .accent : .quiet))
        .accessibilityLabel(actionTitle)
        .accessibilityIdentifier(failed ? "review.retry.\(draft.id)" : actionTitle)
        .accessibilityHint(approvalHint)
        .disabled(protectAdd || !draft.canApprove || (flagged && !editing))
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
        if duplicate == .earlierDraft { return "A matching draft is earlier in this review." }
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
    enum Appearance { case filled, accent, secondary, quiet }

    var size: Size = .compact
    var fillsWidth = false
    var appearance: Appearance = .filled
    @Environment(\.isEnabled) private var enabled
    @Environment(\.dayseraContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    func makeBody(configuration: Configuration) -> some View {
        let fill: Color
        if !enabled {
            fill = Theme.surface
        } else {
            switch appearance {
            case .filled: fill = Color(white: configuration.isPressed ? 0.83 : 0.96)
            case .accent: fill = contrast == .increased || configuration.isPressed ? Theme.strongDayBlue : Theme.dayBlue
            case .secondary: fill = Theme.todayControl.opacity(configuration.isPressed ? 0.65 : 1)
            case .quiet: fill = configuration.isPressed ? .white.opacity(0.09) : .clear
            }
        }
        let foreground: Color = !enabled ? Theme.muted : appearance == .filled ? Theme.ink :
            appearance == .quiet && contrast != .increased ? Theme.nextBlue : .white
        let radius: CGFloat = typeSize.isAccessibilitySize ? 17 : size == .primary ? 24 : 16
        return configuration.label
            .font(.system(size == .primary ? .subheadline : .footnote, weight: .semibold))
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, size == .primary ? 17 : 10)
            .padding(.vertical, 7)
            .frame(minWidth: 44, minHeight: size == .primary ? 48 : 32)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

private struct CaptureTileFrameKey: EnvironmentKey {
    static let defaultValue: CGRect? = nil
}

extension EnvironmentValues {
    var captureTileFrame: CGRect? {
        get { self[CaptureTileFrameKey.self] }
        set { self[CaptureTileFrameKey.self] = newValue }
    }
}

// Voice waits for the tile to clear the label. Type is readable from the first frame.
// Closing still hides the words before the tile leaves the crest.
private struct CaptureWordsReveal: AnimatableModifier {
    static let crest: CGFloat = 0.82
    var progress: CGFloat
    let moving: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let visible = min(1, max(0, (progress - Self.crest) / (1 - Self.crest)))
        content.opacity(moving ? Double(visible) : 1)
    }
}

/// M10. One surface and one tile. Keep the cradle fixed when the wave moves (rules §11).
private struct CaptureSurface: View, Animatable {
    var progress: CGFloat
    var opening: CGFloat
    let tile: CGRect?
    let input: Bool
    let typing: Bool
    let mood: PebbleMood
    let recorder: SpeechCapture?
    let active: Bool
    let reduced: Bool
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(progress, opening) }
        set { progress = newValue.first; opening = newValue.second }
    }

    var body: some View {
        GeometryReader { proxy in
            let bounds = proxy.frame(in: .global)
            let destination = tile.flatMap { frame in
                !frame.isEmpty && bounds.contains(frame) ? frame.offsetBy(dx: -bounds.minX, dy: -bounds.minY) : nil
            }
            let collapse = input && !reduced && destination != nil
            let start = destination ?? .zero
            // Type presents its full header and editor alongside the native keyboard.
            // Keep Slate at the crest, above the words. Under Reduce Motion only its opacity changes.
            let fadeArtwork = reduced && typing
            let artworkOpacity = fadeArtwork ? Double(opening) : 1
            let surfaceOpacity = reduced && !typing ? progress : min(1, progress + 1 - opening)
            // Rise on a darkening full canvas, then join the crest. Only closing contracts the canvas.
            let rise = collapse && !typing ? min(1, max(0, opening / CaptureWordsReveal.crest)) : 1
            let fraction = collapse ? min(1, max(0, progress + 1 - opening)) : 1
            let width = start.width + (proxy.size.width - start.width) * fraction
            let height = start.height + (proxy.size.height - start.height) * fraction
            let mid = CGPoint(x: start.midX + (proxy.size.width / 2 - start.midX) * fraction,
                              y: start.midY + (proxy.size.height / 2 - start.midY) * fraction)
            let faceX = width / 2 + (start.midX - proxy.size.width / 2) * (1 - rise) * fraction
            let lift: CGFloat = typing && !reduced ? 6 * (1 - opening) : 0
            let faceY = start.height / 2 + (144 + lift + (start.midY - 144) * (1 - rise) - start.height / 2) * fraction
            let flood = min(1, max(0, (0.75 - fraction) / 0.55))
            let cover = flood * flood * (3 - 2 * flood)
            let wave = 144 * rise + 18 * sin(.pi * rise)
            let edge = wave + (height - wave) * cover
            ZStack {
                Color.black.opacity(0.6 * Double(progress))
                ZStack(alignment: .top) {
                    ZStack {
                        Theme.todayCanvas
                        if input {
                            CaptureWave(edge: edge, compact: typing ? 1 : 0, active: active && !reduced,
                                        recorder: recorder)
                                .animation(reduced ? nil : TodayMotion.settle(false), value: typing)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: fraction >= 1 ? 0 : 20 + 30 * sqrt(fraction),
                                                 style: .continuous))
                    // Cover Today from the first typed frame, including the keyboard's first layout.
                    .opacity(Double(min(1, fraction / 0.28)))
                    if input {
                        CaptureFace(mood: mood, size: start.width + (58 - start.width) * fraction * rise,
                                    recorder: recorder, active: active)
                            .position(x: faceX, y: faceY)
                            .opacity(artworkOpacity)
                    }
                }
                .frame(width: width, height: height)
                .position(mid)
                .opacity(collapse ? 1 : Double(surfaceOpacity))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .ignoresSafeArea()
    }
}

private struct CaptureFace: View {
    let mood: PebbleMood
    let size: CGFloat
    let recorder: SpeechCapture?
    let active: Bool

    var body: some View {
        PebbleCharacterView(mood: mood, size: size, isActive: active, voiceLevel: active ? recorder?.level ?? 0 : 0)
    }
}

private struct CaptureWave: View, Animatable {
    let edge: CGFloat
    var compact: CGFloat
    var animatableData: CGFloat {
        get { compact }
        set { compact = newValue }
    }
    let active: Bool
    let recorder: SpeechCapture?

    var body: some View {
        let recording = active && recorder?.isListening == true
        let level = recording ? recorder?.level ?? 0 : 0
        Canvas { context, size in
            let side = max(0, edge - 20 - 16 * compact + 12 * level)
            var wave = Path()
            wave.move(to: .zero)
            wave.addLine(to: CGPoint(x: 0, y: side))
            wave.addCurve(to: CGPoint(x: size.width / 2, y: edge),
                          control1: CGPoint(x: size.width * 0.25, y: side + 6 * level),
                          control2: CGPoint(x: size.width * 0.35, y: edge))
            wave.addCurve(to: CGPoint(x: size.width, y: side),
                          control1: CGPoint(x: size.width * 0.65, y: edge),
                          control2: CGPoint(x: size.width * 0.75, y: side - 6 * level))
            wave.addLine(to: CGPoint(x: size.width, y: 0))
            wave.closeSubpath()
            context.fill(wave, with: .color(PebbleCharacter.tile))
        }
    }
}

private struct CaptureLevel: View {
    let recorder: SpeechCapture?
    let reduced: Bool

    var body: some View {
        let level = reduced ? 0 : recorder?.level ?? 0
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { index in
                Capsule().fill(Theme.nextBlue)
                    .frame(width: 3, height: 4 + (14 - CGFloat(abs(index - 2)) * 4) * level)
            }
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }
}

// UITextView exposes UTF-16 selection on iOS 17. Never replace the text during marked-text input.
private struct CaptureTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var selection: NSRange?
    @Binding var focused: Bool
    let label: String
    let placeholder: String
    let isCurrent: @MainActor () -> Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> CaptureEditor {
        let view = CaptureEditor()
        view.delegate = context.coordinator
        view.font = .preferredFont(forTextStyle: .title2)
        view.adjustsFontForContentSizeCategory = true
        view.textColor = .white
        view.backgroundColor = .clear
        view.keyboardDismissMode = .interactive
        view.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        view.accessibilityIdentifier = "capture.input"
        return view
    }

    func updateUIView(_ view: CaptureEditor, context: Context) {
        context.coordinator.owner = self
        if view.accessibilityLabel != label { view.accessibilityLabel = label }
        if view.accessibilityHint != placeholder { view.accessibilityHint = placeholder }
        if view.text != text && view.markedTextRange == nil {
            context.coordinator.updating = true
            view.text = text
            if let selection, selection.location != NSNotFound, NSMaxRange(selection) <= view.textStorage.length {
                view.selectedRange = selection
            } else {
                view.selectedRange = NSRange(location: view.textStorage.length, length: 0)
            }
            context.coordinator.updating = false
        }
        if view.wantsKeyboard != focused {
            view.wantsKeyboard = focused
            view.scheduleFocus()
        }
    }

    static func dismantleUIView(_ view: CaptureEditor, coordinator: Coordinator) {
        view.delegate = nil
        view.focusRequest?.cancel()
    }

    final class CaptureEditor: UITextView {
        var wantsKeyboard = false
        var focusRequest: Task<Void, Never>?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            scheduleFocus()
        }

        // Responder changes can synchronously relayout the keyboard inset. Finish the
        // current SwiftUI update first, then honor only the latest mounted editor.
        func scheduleFocus() {
            focusRequest?.cancel()
            guard window != nil else { return }
            focusRequest = Task { @MainActor [weak self] in
                guard let self, !Task.isCancelled, self.window != nil,
                      let coordinator = self.delegate as? Coordinator,
                      coordinator.owner.isCurrent(),
                      coordinator.owner.focused == self.wantsKeyboard else { return }
                if wantsKeyboard && !isFirstResponder { becomeFirstResponder() }
                if !wantsKeyboard && isFirstResponder { resignFirstResponder() }
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var owner: CaptureTextView
        var updating = false
        init(_ owner: CaptureTextView) { self.owner = owner }

        func textViewDidChange(_ textView: UITextView) {
            guard !updating, owner.isCurrent() else { return }
            owner.text = textView.text
            owner.selection = textView.selectedRange
        }
        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !updating, owner.isCurrent(), textView.isFirstResponder, textView.text == owner.text,
                  owner.selection != textView.selectedRange else { return }
            owner.selection = textView.selectedRange
        }
        func textViewDidBeginEditing(_ textView: UITextView) {
            if !updating && owner.isCurrent() && !owner.focused { owner.focused = true }
        }
        func textViewDidEndEditing(_ textView: UITextView) {
            if !updating && owner.isCurrent() && owner.focused { owner.focused = false }
        }
    }
}

private extension View {
    @ViewBuilder func captureGlassID(_ id: String, in namespace: Namespace.ID) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) { glassEffectID(id, in: namespace) }
        else { self }
        #else
        self
        #endif
    }
}
