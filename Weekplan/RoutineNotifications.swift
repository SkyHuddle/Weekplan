import Foundation

/// The clock time each part of the day notifies at when a routine time has no clock time of its own,
/// and the limits the planner keeps to.
struct RoutineNotificationSettings: Equatable {
    var morning = 8 * 60
    var afternoon = 13 * 60
    var evening = 18 * 60
    var beforeBed = 21 * 60 + 30
    /// Routine notifications are wanted for today and the next 6 days.
    var routineDays = 7
    /// Follow-ups are wanted only when they fire within this many hours.
    var followUpHours = 48
    /// No follow-up fires after this minute of its day (11:00 PM).
    var latestFollowUpMinute = 23 * 60
    /// The iPhone keeps at most this many pending notifications for one app.
    var limit = 64

    /// Anytime has no time of its own.
    func minutes(for part: RoutineDaypart) -> Int? {
        switch part {
        case .morning: return morning
        case .afternoon: return afternoon
        case .evening: return evening
        case .beforeBed: return beforeBed
        case .anytime: return nil
        }
    }
}

/// One notification that should be pending.
struct PlannedNotification: Equatable {
    /// Ties at the same minute go task, routine, follow-up, then identifier.
    enum Kind: Int {
        case task = 0, routine = 1, followUp = 2
    }

    var identifier: String
    var kind: Kind
    var fireDate: Date
    var title: String
    var body: String
    var threadIdentifier: String
    var categoryIdentifier: String
    var offersMarkDone: Bool
    /// true: a one-off calendar trigger without a time zone, so it fires at the same wall-clock time after travel.
    /// false: an absolute moment, as follow-ups are.
    var wallClock: Bool
    var occurrenceID: String?
    /// The last notification the iPhone holds when more are wanted than it can keep.
    var isLastHeld: Bool = false
}

struct RoutineNotificationPlan: Equatable {
    /// What should be pending, earliest first, at most the limit.
    var pending: [PlannedNotification]
    /// Everything wanted, for "Notifications set: N".
    var wantedCount: Int
}

/// Works out which routine notifications should be pending. This is pure logic: it does not call
/// UNUserNotificationCenter, ask for permission or show anything. Registering the plan with the notification
/// center, removing what is no longer wanted, the actions (Mark done, Snooze 10 min, Skip) and snoozes are a
/// later package.
enum RoutineNotificationPlanner {
    static let routineCategory = "ROUTINE"
    static let longRoutineCategory = "ROUTINE_LONG"
    /// What a Lock Screen with previews hidden shows.
    static let hiddenPreviewsPlaceholder = "Daysera"
    static let refillLine = "Open Daysera to set your next 7 notifications."
    /// Mark done is offered on a notification only when the person can see every step it checks off.
    static let markDoneStepLimit = 4

    private struct Timed {
        let occurrence: RoutineOccurrence
        let choice: RoutineNotifyChoice
        let minutes: Int
        let fire: Date
    }

    /// - Parameters:
    ///   - occurrences: projected occurrences from RoutineStore.occurrences(from:through:) for today and the next
    ///     days, so pauses, revisions, end days and the first-day rule already apply.
    ///   - choices: each routine's notification choice; a routine without one notifies only at its clock times.
    ///   - tasks: other wanted notifications (tasks and the rest), counted and sorted with the routines.
    static func plan(occurrences: [RoutineOccurrence], choices: [UUID: RoutineNotifyChoice],
                     tasks: [PlannedNotification] = [],
                     settings: RoutineNotificationSettings = RoutineNotificationSettings(),
                     now: Date, calendar: Calendar) -> RoutineNotificationPlan {
        let today = RoutineDay(now, calendar: calendar)
        let lastDay = today.adding(days: max(settings.routineDays, 1) - 1) ?? today
        let followUpLimit = now.addingTimeInterval(TimeInterval(settings.followUpHours) * 3_600)

        var timed: [Timed] = []
        for occurrence in occurrences {
            guard occurrence.isScheduled, occurrence.completedAt == nil, occurrence.skippedAt == nil,
                  occurrence.scheduledDay >= today, occurrence.scheduledDay <= lastDay else { continue }
            let choice = choices[occurrence.routineID] ?? RoutineNotifyChoice()
            guard let minutes = notifyMinutes(occurrence.slot, choice: choice, settings: settings),
                  let fire = occurrence.scheduledDay.instant(at: minutes, in: calendar) else { continue }
            timed.append(Timed(occurrence: occurrence, choice: choice, minutes: minutes, fire: fire))
        }

        var wanted = tasks.filter { $0.fireDate > now }
        for item in timed {
            if item.fire > now {
                wanted.append(firstNotification(item))
            }
            guard let followUp = followUpDate(for: item, among: timed, settings: settings, calendar: calendar),
                  followUp > now, followUp <= followUpLimit else { continue }
            wanted.append(followUpNotification(item, at: followUp))
        }

        let sorted = wanted.sorted { first, second in
            if first.fireDate != second.fireDate { return first.fireDate < second.fireDate }
            if first.kind != second.kind { return first.kind.rawValue < second.kind.rawValue }
            return first.identifier < second.identifier
        }
        var pending = Array(sorted.prefix(max(settings.limit, 0)))
        if sorted.count > pending.count, !pending.isEmpty {
            let last = pending.count - 1
            pending[last].isLastHeld = true
            pending[last].body += "\n" + refillLine
        }
        return RoutineNotificationPlan(pending: pending, wantedCount: sorted.count)
    }

    /// Timed only: a time with a clock time. Every time: also a time without one, at its part's time. Off: none.
    static func notifyMinutes(_ slot: RoutineSlot, choice: RoutineNotifyChoice,
                              settings: RoutineNotificationSettings) -> Int? {
        guard choice.mode != .off, !choice.silentSlotIDs.contains(slot.id) else { return nil }
        if let minutes = slot.minutes { return minutes }
        return choice.mode == .everyTime ? settings.minutes(for: slot.daypart) : nil
    }

    static func identifier(for occurrence: RoutineOccurrence) -> String {
        "routine.\(occurrence.routineID.uuidString).\(occurrence.originalDay.rawValue).\(occurrence.slot.id.uuidString)"
    }

    /// 12-hour clock with a no-break space before AM or PM: "8:00 AM".
    static func clockText(_ minutes: Int) -> String {
        let hour = minutes / 60 % 24
        let minute = minutes % 60
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        let padded = minute < 10 ? "0\(minute)" : "\(minute)"
        return "\(twelve):\(padded)\u{00A0}\(hour < 12 ? "AM" : "PM")"
    }

    /// One follow-up, only if the routine has one, not after 11:00 PM, and not when the same routine's next time
    /// that day fires first (that notification covers it).
    private static func followUpDate(for item: Timed, among timed: [Timed], settings: RoutineNotificationSettings,
                                     calendar: Calendar) -> Date? {
        guard let minutes = item.choice.followUpMinutes, minutes > 0 else { return nil }
        let date = item.fire.addingTimeInterval(TimeInterval(minutes) * 60)
        guard let latest = item.occurrence.scheduledDay.instant(at: settings.latestFollowUpMinute, in: calendar),
              date <= latest else { return nil }
        let covered = timed.contains { other in
            other.occurrence.routineID == item.occurrence.routineID &&
                other.occurrence.scheduledDay == item.occurrence.scheduledDay &&
                other.occurrence.id != item.occurrence.id && other.fire > item.fire && other.fire <= date
        }
        return covered ? nil : date
    }

    private static func firstNotification(_ item: Timed) -> PlannedNotification {
        let occurrence = item.occurrence
        let steps = occurrence.steps
        let remaining = steps.filter { occurrence.completedSteps[$0.id] == nil }
        let time = clockText(item.minutes)
        let body: String
        if item.choice.privateText {
            if steps.isEmpty {
                body = time
            } else if remaining.count < steps.count {
                body = "\(remaining.count) of \(steps.count) left · \(time)"
            } else {
                body = "\(steps.count) \(steps.count == 1 ? "step" : "steps") · \(time)"
            }
        } else if steps.isEmpty {
            body = ([time] + firstTag(occurrence)).joined(separator: " · ")
        } else if remaining.count < steps.count {
            body = "\(remaining.count) of \(steps.count) left: \(stepList(remaining)) · \(time)"
        } else {
            body = "\(stepList(steps)) · \(time)"
        }
        return notification(item, identifier: identifier(for: occurrence), kind: .routine, fire: item.fire,
                            body: body, wallClock: true)
    }

    private static func followUpNotification(_ item: Timed, at date: Date) -> PlannedNotification {
        let occurrence = item.occurrence
        let remaining = occurrence.steps.filter { occurrence.completedSteps[$0.id] == nil }
        let since = "since \(clockText(item.minutes))"
        let body: String
        if item.choice.privateText || remaining.isEmpty {
            body = "Not checked off yet · \(since)"
        } else {
            body = "Not checked off yet: \(stepList(remaining)) · \(since)"
        }
        return notification(item, identifier: identifier(for: occurrence) + ".followup", kind: .followUp, fire: date,
                             body: body, wallClock: false)
    }

    private static func notification(_ item: Timed, identifier: String, kind: PlannedNotification.Kind, fire: Date,
                                     body: String, wallClock: Bool) -> PlannedNotification {
        let occurrence = item.occurrence
        let offersMarkDone = occurrence.steps.count <= markDoneStepLimit
        return PlannedNotification(identifier: identifier, kind: kind, fireDate: fire, title: title(for: item),
                                   body: body, threadIdentifier: "routine.\(occurrence.routineID.uuidString)",
                                   categoryIdentifier: offersMarkDone ? routineCategory : longRoutineCategory,
                                   offersMarkDone: offersMarkDone, wallClock: wallClock, occurrenceID: occurrence.id)
    }

    /// Private text names the time, not the routine: "Morning routine", "12:00 PM routine".
    private static func title(for item: Timed) -> String {
        let occurrence = item.occurrence
        if item.choice.privateText { return "\(slotLabel(occurrence.slot)) routine" }
        if occurrence.steps.isEmpty { return "\(occurrence.spec.title) · \(clockText(item.minutes))" }
        if occurrence.spec.slots.count > 1 { return "\(occurrence.spec.title) · \(slotLabel(occurrence.slot))" }
        return occurrence.spec.title
    }

    private static func slotLabel(_ slot: RoutineSlot) -> String {
        if let minutes = slot.minutes { return clockText(minutes) }
        if let context = slot.context, !context.isEmpty { return context }
        return slot.daypart.rawValue
    }

    /// "Vitamin D (1 capsule), Omega 3 (2 capsules)"; more than three: "Make the bed, Stretch, Water and 1 more".
    private static func stepList(_ steps: [RoutineStep]) -> String {
        let names = steps.prefix(3).map { step -> String in
            guard let amount = step.amount, !amount.isEmpty else { return step.title }
            return "\(step.title) (\(amount))"
        }
        let list = names.joined(separator: ", ")
        return steps.count > 3 ? "\(list) and \(steps.count - 3) more" : list
    }

    private static func firstTag(_ occurrence: RoutineOccurrence) -> [String] {
        guard let key = occurrence.spec.tagKeys.first, let label = occurrence.spec.tagLabels[key] else { return [] }
        return [label]
    }
}
