import Foundation

enum RoutineAvailability {
    struct EarlierStart: Equatable {
        let minutes: Int

        var scope: String {
            "Start-time check using Weekplan task starts, routine starts, and known routine durations."
        }
    }

    private static let earlierStep = 15

    struct BusyInterval: Identifiable, Equatable {
        let id: String
        let start: Date
        let end: Date

        /// A start is a scheduled instant, and the duration is the whole activity.
        init?(id: String, start: Date?, durationMinutes: Int?) {
            guard !id.isEmpty, let start, start.timeIntervalSinceReferenceDate.isFinite,
                  let durationMinutes, durationMinutes > 0 else { return nil }
            let end = start.addingTimeInterval(TimeInterval(durationMinutes) * 60)
            guard end.timeIntervalSinceReferenceDate.isFinite, start < end else { return nil }
            self.id = id
            self.start = start
            self.end = end
        }

        func overlaps(_ other: Self) -> Bool {
            start < other.end && other.start < end
        }
    }

    static func interval(for occurrence: RoutineOccurrence, calendar: Calendar) -> BusyInterval? {
        guard occurrence.isScheduled, occurrence.completedAt == nil, occurrence.skippedAt == nil else { return nil }
        return BusyInterval(id: "routine/\(occurrence.id)", start: occurrence.scheduledInstant(in: calendar),
                            durationMinutes: occurrence.spec.durationMinutes)
    }

    static func conflicts(for proposed: BusyInterval, among scheduled: [BusyInterval]) -> [BusyInterval] {
        var seen: Set<String> = [proposed.id]
        return scheduled
            .filter { proposed.overlaps($0) }
            .sorted { ($0.start, $0.end, $0.id) < ($1.start, $1.end, $1.id) }
            .filter { seen.insert($0.id).inserted }
    }

    static func canSuggestEarlierStart(for entry: Entry) -> Bool {
        entry.kindName == EntryKind.plan.rawValue && EntryLifecycle(entry).isActive &&
            entry.plannedDay != nil && entry.minutes.map { (0..<1_440).contains($0) } == true &&
            entry.repeatRule == nil && entry.seriesKey == nil && entry.nextOccurrenceKey == nil
    }

    /// Checks a proposed start, not a free block. Entry does not store task durations.
    static func earlierStart(for entry: Entry, among plans: [Entry], routines: [RoutineOccurrence],
                             calendar: Calendar, now: Date = .now) -> EarlierStart? {
        guard let search = search(for: entry, among: plans, routines: routines, calendar: calendar, now: now) else {
            return nil
        }
        let firstCandidate = (search.latestMinute / earlierStep) * earlierStep
        let slot = stride(from: firstCandidate, through: 0, by: -earlierStep).first(where: search.allows)
        return slot.map(EarlierStart.init(minutes:))
    }

    /// Revalidates the start already shown to the user even if a closer one has since opened up.
    static func isEarlierStartAvailable(_ minutes: Int, for entry: Entry, among plans: [Entry],
                                        routines: [RoutineOccurrence], calendar: Calendar,
                                        now: Date = .now) -> Bool {
        search(for: entry, among: plans, routines: routines, calendar: calendar, now: now)?.allows(minutes) == true
    }

    private struct EarlierSearch {
        let day: RoutineDay
        let calendar: Calendar
        let now: Date
        let originalStart: Date
        let latestMinute: Int
        let blockedStarts: Set<Date>
        let busy: [BusyInterval]

        func allows(_ minute: Int) -> Bool {
            guard minute >= 0, minute <= latestMinute, minute.isMultiple(of: RoutineAvailability.earlierStep),
                  let instant = RoutineAvailability.wallClockStart(day: day, minutes: minute, calendar: calendar),
                  instant > now, originalStart.timeIntervalSince(instant) >= TimeInterval(RoutineAvailability.earlierStep * 60),
                  !blockedStarts.contains(instant) else { return false }
            return !busy.contains { $0.start <= instant && instant < $0.end }
        }
    }

    private static func search(for entry: Entry, among plans: [Entry], routines: [RoutineOccurrence],
                               calendar: Calendar, now: Date) -> EarlierSearch? {
        guard canSuggestEarlierStart(for: entry), let date = entry.plannedDay,
              let originalMinute = entry.minutes, originalMinute >= earlierStep else { return nil }
        let day = RoutineDay(date, calendar: calendar)
        guard let original = wallClockStart(day: day, minutes: originalMinute, calendar: calendar),
              original > now else { return nil }

        var blockedStarts: Set<Date> = []
        for other in plans where other.key != entry.key && other.kind == .plan && EntryLifecycle(other).isActive {
            guard let date = other.plannedDay, RoutineDay(date, calendar: calendar) == day,
                  let minute = other.minutes, let start = day.instant(at: minute, in: calendar) else { continue }
            blockedStarts.insert(start)
        }

        var busy: [BusyInterval] = []
        for occurrence in routines where occurrence.isScheduled && occurrence.completedAt == nil && occurrence.skippedAt == nil {
            if let interval = interval(for: occurrence, calendar: calendar) {
                busy.append(interval)
            } else if occurrence.scheduledDay == day,
                      let start = occurrence.scheduledInstant(in: calendar) {
                blockedStarts.insert(start)
            }
        }
        return EarlierSearch(day: day, calendar: calendar, now: now, originalStart: original,
                             latestMinute: originalMinute - earlierStep, blockedStarts: blockedStarts, busy: busy)
    }

    private static func wallClockStart(day: RoutineDay, minutes: Int, calendar: Calendar) -> Date? {
        guard let instant = day.instant(at: minutes, in: calendar) else { return nil }
        let actual = calendar.dateComponents([.hour, .minute], from: instant)
        // The occurrence scheduler moves a skipped DST minute forward, but don't offer a clock time that doesn't exist.
        guard actual.hour == minutes / 60, actual.minute == minutes % 60 else { return nil }
        return instant
    }
}
