import Foundation

enum RoutineAvailability {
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
        guard occurrence.completedAt == nil, occurrence.skippedAt == nil else { return nil }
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
}
