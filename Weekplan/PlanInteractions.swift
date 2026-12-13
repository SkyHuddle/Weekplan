import SwiftUI
import UIKit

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
        // The Button owns release/cancellation. Keep its target pinned while
        // the finger is still down, even if the normal deadline has passed.
        while down.contains(key) { try await Task.sleep(for: .milliseconds(16)) }
    }

    func reset() { down.removeAll() }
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
