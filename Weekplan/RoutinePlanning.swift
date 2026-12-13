import Foundation

/// Calendar labels are independent of the instant and time zone used to show them.
struct RoutineDay: Codable, Comparable, Hashable {
    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = rawValue
    }

    init(_ date: Date, calendar: Calendar = .current) {
        let parts = Self.gregorian(in: calendar).dateComponents([.year, .month, .day], from: date)
        rawValue = (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    static func gregorian(in calendar: Calendar) -> Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = calendar.timeZone
        result.locale = calendar.locale
        return result
    }

    /// Noon is used only as a reference for display and day-interval lookup.
    func date(in calendar: Calendar = .current) -> Date? {
        let calendar = Self.gregorian(in: calendar)
        let parts = DateComponents(year: rawValue / 10_000, month: rawValue / 100 % 100,
                                   day: rawValue % 100, hour: 12)
        guard let date = calendar.date(from: parts), RoutineDay(date, calendar: calendar) == self else {
            return nil
        }
        return date
    }

    // Civil arithmetic stays in UTC so a time zone's skipped days do not change the rule.
    private static let civilCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }()

    func adding(days: Int) -> RoutineDay? {
        let calendar = Self.civilCalendar
        guard let reference = date(in: calendar),
              let date = calendar.date(byAdding: .day, value: days, to: reference) else { return nil }
        return RoutineDay(date, calendar: calendar)
    }

    var weekday: Int? {
        let calendar = Self.civilCalendar
        return date(in: calendar).map { calendar.component(.weekday, from: $0) }
    }

    /// Repeated times resolve to their first instant. A gap resolves forward within this day.
    func instant(at minutes: Int, in calendar: Calendar = .current) -> Date? {
        guard (0..<1_440).contains(minutes), let reference = date(in: calendar) else { return nil }
        let calendar = Self.gregorian(in: calendar)
        guard let interval = calendar.dateInterval(of: .day, for: reference),
              let result = calendar.nextDate(after: interval.start.addingTimeInterval(-1),
                                             matching: DateComponents(hour: minutes / 60, minute: minutes % 60, second: 0),
                                             matchingPolicy: .nextTime,
                                             repeatedTimePolicy: .first),
              interval.contains(result), result < interval.end else { return nil }
        return result
    }
}

enum RoutineRule: Codable, Equatable {
    case daily
    /// Foundation weekday numbering: Sunday is 1 and Saturday is 7.
    case weekdays(Set<Int>)

    func includes(_ day: RoutineDay) -> Bool {
        switch self {
        case .daily: return true
        case .weekdays(let days): return day.weekday.map(days.contains) ?? false
        }
    }

    var title: String {
        switch self {
        case .daily: return "Daily"
        case .weekdays(let days):
            if days == Set(1...7) { return "Daily" }
            if days == Set(2...6) { return "Weekdays" }
            if days == [1, 7] { return "Weekends" }
            let symbols = Calendar.current.shortWeekdaySymbols
            return ([2, 3, 4, 5, 6, 7, 1].filter(days.contains).map { symbols[$0 - 1] }).joined(separator: ", ")
        }
    }
}

enum RoutineDaypart: String, CaseIterable, Codable, Identifiable {
    case morning = "Morning", afternoon = "Afternoon", evening = "Evening"
    case beforeBed = "Before bed", anytime = "Anytime"

    var id: Self { self }
}

struct RoutineSlot: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var daypart: RoutineDaypart = .anytime
    var minutes: Int? = nil
    var context: String? = nil

    var title: String {
        if let minutes { return clockLabel(minutes) }
        if let context, !context.isEmpty { return context }
        return daypart.rawValue
    }

    /// The minute of the day after which this time can no longer be done on the day the routine is made.
    /// A clock time lasts an hour; Morning ends at noon and Afternoon at 5 PM. nil means it lasts all day.
    var firstDayEnd: Int? {
        if let minutes { return minutes + 60 < 1_440 ? minutes + 60 : nil }
        switch daypart {
        case .morning: return 12 * 60
        case .afternoon: return 17 * 60
        case .evening, .beforeBed, .anytime: return nil
        }
    }
}

struct RoutineStep: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var title: String
    /// Free text such as "2 tablets" or "500 mg". It is shown as written and never read, counted or checked.
    var amount: String? = nil
    /// The times this step belongs to. nil means every time of the routine.
    var slotIDs: [UUID]? = nil

    func belongs(to slotID: UUID) -> Bool {
        guard let slotIDs else { return true }
        return slotIDs.contains(slotID)
    }
}

struct RoutineSpec: Codable, Equatable {
    var title: String
    var notes: String = ""
    var symbol: String = "repeat"
    var color: String? = nil
    var tagKeys: [UUID] = []
    var rule: RoutineRule = .daily
    var slots: [RoutineSlot] = [RoutineSlot()]
    var steps: [RoutineStep] = []
    var startDay: RoutineDay? = nil
    var endDay: RoutineDay? = nil
    var durationMinutes: Int? = nil
    var tagLabels: [UUID: String] = [:]

    var summary: String {
        ([rule.title] + slots.map(\.title)).joined(separator: " · ")
    }

    func includes(_ day: RoutineDay) -> Bool {
        (startDay.map { day >= $0 } ?? true) && (endDay.map { day <= $0 } ?? true) && rule.includes(day)
    }

    /// The steps that belong to one time, in list order.
    func steps(for slotID: UUID) -> [RoutineStep] {
        steps.filter { step in step.belongs(to: slotID) }
    }

    /// Only for intentional schedule edits. Return the steps the editor needs to warn about.
    @discardableResult
    mutating func keepStepsOnExistingTimes() -> [String] {
        let ids = Set(slots.map(\.id))
        var reassigned: [String] = []
        for index in steps.indices {
            guard let current = steps[index].slotIDs else { continue }
            let kept = current.filter { ids.contains($0) }
            if kept.isEmpty { reassigned.append(steps[index].title) }
            steps[index].slotIDs = kept.isEmpty || Set(kept) == ids ? nil : kept
        }
        return reassigned
    }

    func validate() throws {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RoutineError.invalid("Enter a routine name.")
        }
        if case .weekdays(let days) = rule,
           days.isEmpty || !days.isSubset(of: Set(1...7)) {
            throw RoutineError.invalid("Choose at least one repeat day.")
        }
        if slots.isEmpty || Set(slots.map(\.id)).count != slots.count {
            throw RoutineError.invalid("Keep at least one distinct time for this routine.")
        }
        if slots.contains(where: { slot in slot.minutes.map { !(0..<1_440).contains($0) } ?? false }) {
            throw RoutineError.invalid("Choose a valid time of day.")
        }
        if Set(steps.map(\.id)).count != steps.count || steps.contains(where: {
            $0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }) {
            throw RoutineError.invalid("Give each step a name.")
        }
        let slotIDs = Set(slots.map(\.id))
        for step in steps {
            if let times = step.slotIDs, times.isEmpty || !Set(times).isSubset(of: slotIDs) {
                let name = step.title.trimmingCharacters(in: .whitespacesAndNewlines)
                throw RoutineError.invalid("Choose a time for \(name).")
            }
            if let amount = step.amount, amount.count > 40 {
                throw RoutineError.invalid("Use 40 characters or fewer for an amount.")
            }
        }
        if let startDay, let endDay, endDay < startDay {
            throw RoutineError.invalid("The end date must be on or after the start date.")
        }
        if [startDay, endDay].compactMap({ $0 }).contains(where: { $0.weekday == nil }) {
            throw RoutineError.invalid("Choose valid start and end dates.")
        }
        if let durationMinutes, durationMinutes < 1 {
            throw RoutineError.invalid("Enter a duration greater than zero.")
        }
    }
}

enum RoutineDefinitionState: String, Codable, CaseIterable {
    case active, paused, archived
}

struct RoutineSummary: Identifiable {
    let id: UUID
    let revisionID: UUID
    let spec: RoutineSpec
    let state: RoutineDefinitionState
    let effectiveDay: RoutineDay
    let resumeDay: RoutineDay?
}

enum RoutineOccurrenceStatus: String, CaseIterable {
    case pending = "To do"
    case partial = "Partially completed"
    case completed = "Completed"
    case skipped = "Skipped"
    case notCheckedOff = "Not checked off"
}

struct RoutineOccurrence: Identifiable, Equatable {
    let id: String
    let routineID: UUID
    let revisionID: UUID
    let spec: RoutineSpec
    let slot: RoutineSlot
    let originalDay: RoutineDay
    let scheduledDay: RoutineDay
    let completedSteps: [UUID: Date]
    let completedAt: Date?
    let skippedAt: Date?
    let mutationID: UUID?
    var isScheduled: Bool = true

    static func key(routineID: UUID, day: RoutineDay, slotID: UUID) -> String {
        "\(routineID.uuidString)/\(day.rawValue)/\(slotID.uuidString)"
    }

    /// The steps of this time only. A time without its own steps is ticked once, like a routine without steps.
    var steps: [RoutineStep] { spec.steps(for: slot.id) }

    var completedStepCount: Int { steps.filter { completedSteps[$0.id] != nil }.count }

    var nextUncheckedStep: RoutineStep? {
        steps.first { completedSteps[$0.id] == nil }
    }

    /// Step timestamps survive relaunch. The occurrence key breaks ties between simultaneous updates.
    static func resumeCandidate(in visibleOccurrences: [Self], today: RoutineDay) -> Self? {
        visibleOccurrences.compactMap { occurrence -> (Self, Date)? in
            guard occurrence.isScheduled, occurrence.scheduledDay == today,
                  occurrence.completedAt == nil, occurrence.skippedAt == nil,
                  occurrence.nextUncheckedStep != nil,
                  let lastCheck = occurrence.steps.compactMap({ occurrence.completedSteps[$0.id] }).max()
            else { return nil }
            return (occurrence, lastCheck)
        }.max { ($0.1, $0.0.id) < ($1.1, $1.0.id) }?.0
    }

    func status(asOf day: RoutineDay) -> RoutineOccurrenceStatus {
        if skippedAt != nil { return .skipped }
        if completedAt != nil { return .completed }
        if completedStepCount > 0 { return .partial }
        return scheduledDay < day ? .notCheckedOff : .pending
    }

    func scheduledInstant(in calendar: Calendar = .current) -> Date? {
        slot.minutes.flatMap { scheduledDay.instant(at: $0, in: calendar) }
    }
}

enum RoutineError: LocalizedError {
    case invalid(String)
    case changed
    case missing
    case collision

    var errorDescription: String? {
        switch self {
        case .invalid(let message): return message
        case .changed: return "This routine has changed. Open its current details and try again."
        case .missing: return "This routine is no longer available."
        case .collision: return "This routine already has an occurrence on that day."
        }
    }
}

/// What sort of list or routine something is. A type only sets defaults; it never changes the kind.
enum ItemType: String, Codable, CaseIterable, Identifiable {
    case shopping, packing, medicine, personalCare, workout, chores

    var id: Self { self }

    var title: String {
        switch self {
        case .shopping: return "Shopping"
        case .packing: return "Packing"
        case .medicine: return "Medicine"
        case .personalCare: return "Personal care"
        case .workout: return "Workout"
        case .chores: return "Chores"
        }
    }

    var symbol: String {
        switch self {
        case .shopping: return "basket"
        case .packing: return "suitcase"
        case .medicine: return "pills"
        case .personalCare: return "sparkles"
        case .workout: return "figure.strengthtraining.traditional"
        case .chores: return "house"
        }
    }
}

enum TypeSource: String, Codable {
    case recognised, person
}

extension RoutineSpec {
    /// The icon rule: a symbol the person chose, otherwise the type's glyph, otherwise the routine arrows.
    func displaySymbol(type: ItemType?) -> String {
        if symbol != "repeat" { return symbol }
        return type?.symbol ?? "repeat"
    }
}

/// Which times of a routine notify, and how. Stored on the routine's definition, not in its dated spec,
/// so a change applies at once.
struct RoutineNotifyChoice: Codable, Equatable {
    enum Mode: String, Codable {
        case timedOnly, everyTime, off
    }

    // Preserve explicit choices even if they happen to match a later type's defaults.
    private var modeChosen: Bool
    private var followUpChosen: Bool
    private var privacyChosen: Bool
    var mode: Mode { didSet { modeChosen = true } }
    /// nil means no follow-up; otherwise 30, 60 or 120.
    var followUpMinutes: Int? { didSet { followUpChosen = true } }
    var privateText: Bool { didSet { privacyChosen = true } }
    var timeSensitive: Bool
    var silentSlotIDs: [UUID]

    init(mode: Mode? = nil, followUpMinutes: Int? = nil, privateText: Bool? = nil,
         timeSensitive: Bool = false, silentSlotIDs: [UUID] = []) {
        self.mode = mode ?? .timedOnly
        self.followUpMinutes = followUpMinutes
        self.privateText = privateText ?? false
        self.timeSensitive = timeSensitive
        self.silentSlotIDs = silentSlotIDs
        modeChosen = mode != nil
        followUpChosen = followUpMinutes != nil
        privacyChosen = privateText != nil
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        mode = try fields.decodeIfPresent(Mode.self, forKey: .mode) ?? .timedOnly
        followUpMinutes = try fields.decodeIfPresent(Int.self, forKey: .followUpMinutes)
        privateText = try fields.decodeIfPresent(Bool.self, forKey: .privateText) ?? false
        timeSensitive = try fields.decodeIfPresent(Bool.self, forKey: .timeSensitive) ?? false
        silentSlotIDs = try fields.decodeIfPresent([UUID].self, forKey: .silentSlotIDs) ?? []
        modeChosen = try fields.decodeIfPresent(Bool.self, forKey: .modeChosen) ?? false
        followUpChosen = try fields.decodeIfPresent(Bool.self, forKey: .followUpChosen) ?? false
        privacyChosen = try fields.decodeIfPresent(Bool.self, forKey: .privacyChosen) ?? false
    }

    static func defaults(for type: ItemType?, remindMe: Bool = false) -> Self {
        let medicine = type == .medicine
        var result = Self(mode: medicine || remindMe ? .everyTime : .timedOnly,
                          followUpMinutes: medicine ? 60 : nil, privateText: medicine)
        result.modeChosen = remindMe
        result.followUpChosen = false
        result.privacyChosen = false
        return result
    }

    func protectingMedicine(_ type: ItemType?) -> Self {
        guard type == .medicine, !privateText else { return self }
        var result = self
        result.privateText = true
        result.privacyChosen = false
        return result
    }

    func adjusted(from oldType: ItemType?, to newType: ItemType?) -> Self {
        let old = Self.defaults(for: oldType)
        var result = Self.defaults(for: newType)
        // Older records have no explicit flags, so also preserve deviations from the old defaults.
        if modeChosen || mode != old.mode { result.mode = mode }
        if followUpChosen || followUpMinutes != old.followUpMinutes { result.followUpMinutes = followUpMinutes }
        if privacyChosen || privateText != old.privateText { result.privateText = privateText }
        result.timeSensitive = timeSensitive
        result.silentSlotIDs = silentSlotIDs
        return result.protectingMedicine(newType)
    }
}
