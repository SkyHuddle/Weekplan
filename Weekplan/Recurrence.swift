import Foundation

enum TaskRepeatRule: String, CaseIterable, Identifiable {
    case daily, weekly

    var id: Self { self }

    var title: String {
        switch self {
        case .daily: return "Daily"
        case .weekly: return "Weekly"
        }
    }

    func nextDay(after plannedDay: Date, calendar: Calendar) -> Date? {
        let step = self == .daily ? 1 : 7
        let start = calendar.startOfDay(for: plannedDay)
        return calendar.date(byAdding: .day, value: step, to: start)
            .map { calendar.startOfDay(for: $0) }
    }
}

extension TaskRepeatRule {
    // Call inside the completion transaction. The predecessor keeps its marker
    // after reopen so the same occurrence can never spawn another successor.
    static func successor(after entry: Entry, calendar: Calendar) -> Entry? {
        guard entry.kind == .plan, entry.nextOccurrenceKey == nil,
              let rawRule = entry.repeatRule, let rule = TaskRepeatRule(rawValue: rawRule),
              let day = entry.plannedDay, let nextDay = rule.nextDay(after: day, calendar: calendar)
        else { return nil }

        let series = entry.seriesKey ?? UUID()
        let next = Entry(entry.title, day: nextDay, minutes: entry.minutes, note: entry.note,
                         category: entry.category, sourceIdea: entry.sourceIdea)
        next.repeatRule = rule.rawValue
        next.seriesKey = series
        next.updateTags(entry.tagKeys)
        entry.seriesKey = series
        entry.nextOccurrenceKey = next.key
        return next
    }
}
