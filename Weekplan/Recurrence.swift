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
