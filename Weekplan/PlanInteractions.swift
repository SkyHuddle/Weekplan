import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Anchor the hold to the first displayed update. A slow render must not consume
/// the time the person has to undo. Only the first two refreshes need a display link.
@MainActor
private final class CheckDisplay: NSObject {
    private var arrived: CheckedContinuation<Void, Never>?
    private var firstFrame = true

    func waitForPresentation() async {
        await withCheckedContinuation { continuation in
            arrived = continuation
            let link = CADisplayLink(target: self, selector: #selector(refresh(_:)))
            link.add(to: .main, forMode: .common)
        }
    }

    @objc private func refresh(_ link: CADisplayLink) {
        if firstFrame { firstFrame = false; return }
        link.invalidate()
        arrived?.resume()
        arrived = nil
    }
}

@MainActor
final class CompletionPresses {
    private var down: Set<String> = []

    func update(_ key: String, pressed: Bool) {
        if pressed { down.insert(key) } else { down.remove(key) }
    }

    func hold(_ key: String, animation: Duration, duration: Duration) async throws {
        await CheckDisplay().waitForPresentation()
        try await Task.sleep(for: animation + duration)
        // The check target owns release/cancellation. Keep its target pinned while
        // the finger is still down, even if the normal deadline has passed.
        while down.contains(key) { try await Task.sleep(for: .milliseconds(16)) }
    }

    func reset() { down.removeAll() }
}

/// A single target handles each physical release, including two releases between
/// SwiftUI updates. Keep the primary accessibility action independent of touch.
struct CompletionButton<Label: View>: View {
    let key: String
    let presses: CompletionPresses
    let action: () -> Void
    @ViewBuilder var label: () -> Label
    @Environment(\.isEnabled) private var enabled
    @Environment(\.dayseraReduceMotion) private var reduced
    @State private var pressed = false

    var body: some View {
        // The decorative marks hide their own accessibility nodes. The outer
        // container is the single button throughout both check and Undo states.
        ZStack {
            label()
                .scaleEffect(pressed && !reduced ? 0.9 : 1)
                .brightness(pressed ? 0.05 : 0)
                .animation(TodayMotion.press(reduced), value: pressed)
                .overlay {
                    CheckSurface(key: key, enabled: enabled, press: { value in
                        presses.update(key, pressed: value)
                        pressed = value
                    }, activate: action)
                    .id(key)
                    .transaction { $0.animation = nil }
                    .accessibilityHidden(true)
                }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if enabled { action() } }
        .onDisappear {
            if pressed {
                presses.update(key, pressed: false)
                pressed = false
            }
        }
    }
}

/// Observe touch delivery before UIScrollView delays touches to its subviews.
/// The recognizer stays possible until release, so scrolling can take over.
private struct CheckSurface: UIViewRepresentable {
    let key: String
    let enabled: Bool
    let press: (Bool) -> Void
    let activate: () -> Void

    func makeUIView(context: Context) -> Target {
        let target = Target()
        target.addGestureRecognizer(target.tap)
        return target
    }

    func updateUIView(_ view: Target, context: Context) {
        let tap = view.tap
        if tap.key != key || !enabled { tap.clear() }
        tap.key = key
        tap.press = press
        tap.activate = activate
        view.isUserInteractionEnabled = enabled
    }

    final class Target: UIView {
        let tap = CheckTap(target: nil, action: nil)

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { tap.clear() }
        }
    }

    final class CheckTap: UIGestureRecognizer {
        var key: String?
        var press: ((Bool) -> Void)?
        var activate: (() -> Void)?
        private var start: CGPoint?
        private var pendingAction: (() -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard start == nil, touches.count == 1, let touch = touches.first,
                  let window = view?.window else { fail(); return }
            let point = touch.location(in: window)
            guard point.x > 24, point.x < window.bounds.width - 24 else { fail(); return }
            start = point
            // Pin the original action even if the step label updates under the finger.
            pendingAction = activate
            press?(true)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            if !valid(touches.first) { fail() }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
            fail()
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
            guard state == .possible, valid(touches.first), let action = pendingAction else {
                fail()
                return
            }
            clear()
            state = .recognized
            action()
        }

        override func reset() {
            clear()
            super.reset()
        }

        override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
            false
        }

        private func valid(_ touch: UITouch?) -> Bool {
            guard let start, let touch, let view, let window = view.window,
                  view.isUserInteractionEnabled, view.bounds.contains(touch.location(in: view)) else {
                return false
            }
            let end = touch.location(in: window)
            return hypot(end.x - start.x, end.y - start.y) < 10
        }

        private func fail() {
            clear()
            if state == .possible { state = .failed }
        }

        func clear() {
            guard start != nil else { return }
            start = nil
            pendingAction = nil
            press?(false)
        }
    }
}

/// The checked control still represents this exact saved change until its hold expires.
struct RoutineMark {
    let token = UUID()
    let step: RoutineStep?
    let receipt: RoutineUndo

    func matches(_ occurrence: RoutineOccurrence) -> Bool {
        guard receipt.matches(occurrence) else { return false }
        if let step { return occurrence.completedSteps[step.id] != nil }
        return occurrence.completedAt != nil
    }
}

struct SavedRowLanding: Equatable {
    let token = UUID()
    let id: UUID
    let occurrenceID: String?
}

struct SavedRowWash: ViewModifier {
    let landing: SavedRowLanding?
    let id: UUID?
    @Environment(\.dayseraReduceMotion) private var reduced
    @Environment(\.dayseraContrast) private var contrast
    @State private var lit = false

    func body(content: Content) -> some View {
        content.overlay {
            RoundedRectangle(cornerRadius: 12)
                .fill(Theme.dayBlue.opacity(lit ? 0.18 : 0))
                .overlay {
                    if contrast == .increased {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.nextBlue, lineWidth: 2).opacity(lit ? 1 : 0)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .task(id: landing?.token) {
            guard let id, landing?.id == id else { lit = false; return }
            withAnimation(reduced ? TodayMotion.fade : .easeIn(duration: 0.15)) { lit = true }
            do { try await Task.sleep(for: .milliseconds(reduced ? 250 : 150)) }
            catch { return }
            withAnimation(reduced ? TodayMotion.fade : .easeOut(duration: 0.45)) { lit = false }
        }
    }
}

struct CompletionTitle: ViewModifier {
    let checked: Bool
    @Environment(\.dayseraReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var size

    @ViewBuilder
    func body(content: Content) -> some View {
        if size.isAccessibilitySize || reduced {
            content.strikethrough(checked, color: Theme.todayDim)
                .animation(TodayMotion.fade, value: checked)
        } else {
            content.overlay(alignment: .leading) {
                Rectangle().fill(Theme.todayDim).frame(height: 1)
                    .scaleEffect(x: checked ? 1 : 0, anchor: .leading)
                    .animation(TodayMotion.strike(reduced), value: checked)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// The chooser works on values. Only pressing an explicit choice writes to the store.
struct PlanMoveSheet: View {
    let title: String
    let originalDay: Date?
    let minutes: Int?
    let today: Date
    let calendar: Calendar
    var applyingToDraft = false
    var allowInbox = true
    let apply: (Date?, Int?) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var selection = Date.now
    @State private var picking = false
    @State private var failed = false
    @State private var saving = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(verbatim: title).font(.headline).fixedSize(horizontal: false, vertical: true)
                    Text(previous).foregroundStyle(Theme.muted)
                    if applyingToDraft { Text("Save the task to apply changes.").font(.footnote) }
                }
                Section {
                    if originalDay.map({ calendar.isDate($0, inSameDayAs: today) }) != true {
                        dayButton("Today", date: today, identifier: "today")
                    }
                    if let tomorrow = calendar.date(byAdding: .day, value: 1, to: today),
                       originalDay.map({ calendar.isDate($0, inSameDayAs: tomorrow) }) != true {
                        dayButton("Tomorrow", date: tomorrow, identifier: "tomorrow")
                    }
                    if picking {
                        DatePicker("Day", selection: $selection, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                        Button("Use this day") { save(selection) }
                            .accessibilityIdentifier("reschedule.apply")
                    } else {
                        Button("Pick a day") {
                            selection = originalDay ?? today
                            picking = true
                        }
                        .accessibilityIdentifier("reschedule.pickDay")
                    }
                    if allowInbox && originalDay != nil {
                        Button("Move to Inbox") { save(nil) }.accessibilityIdentifier("reschedule.inbox")
                    }
                }
            }
            .navigationTitle(originalDay == nil ? "Pick a day" : "Reschedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }.accessibilityIdentifier("reschedule.cancel")
                }
            }
            .alert("Couldn’t move this task", isPresented: $failed) {
                Button("Retry") { save(retryDay) }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Check that the task hasn’t changed, then try again.") }
        }
        .tint(Theme.nextBlue)
    }

    private var previous: String {
        guard let originalDay else { return "Inbox" }
        let date = originalDay.formatted(date: .abbreviated, time: .omitted)
        guard let minutes else { return date }
        return date + " · " + clockLabel(minutes, on: originalDay, calendar: calendar)
    }

    private func dayButton(_ label: String, date: Date, identifier: String) -> some View {
        Button { save(date) } label: {
            LabeledContent(label, value: date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("reschedule." + identifier)
    }

    @State private var retryDay: Date?

    private func save(_ day: Date?) {
        guard !saving else { return }
        saving = true
        let destination = day.map { calendar.startOfDay(for: $0) }
        if apply(destination, destination == nil ? nil : minutes) {
            dismiss()
        } else {
            retryDay = day
            saving = false
            failed = true
        }
    }
}
