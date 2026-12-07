import Foundation

enum Category: String, CaseIterable, Identifiable {
    case places = "Places", projects = "Projects", learn = "Learn", home = "Home"
    var id: Self { self }
}

enum EntryKind: String, CaseIterable, Identifiable {
    case plan = "Plan", idea = "Idea"
    var id: Self { self }
}

struct PlanningWeek {
    var calendar: Calendar
    var selected: Date

    var days: [Date] {
        let day = calendar.startOfDay(for: selected)
        let offset = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0 - offset, to: day) }
    }
}

struct CaptureToken: Identifiable {
    enum Value { case day(Date), time(Int, ambiguous: Bool) }
    let id: NSRange
    let value: Value
}

struct CaptureDraft: Identifiable {
    let id = UUID()
    var kind: EntryKind
    var title: String
    var day: Date?
    var minutes: Int?
    var ambiguousTime = false
    var category: Category = .projects
}

struct CaptureParser {
    let calendar: Calendar
    let today: Date
    let week: PlanningWeek
    let defaultDay: Date?
    let defaultKind: EntryKind
    let category: Category

    private let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    private var dayPattern: String {
        let names = (["today", "tomorrow"] + weekdays)
            .map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        return #"\b(?:(on)\s+)?("# + names + #"|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#
    }

    private var separatorPattern: String { #"(?:,?\s+and\s+|[;\n]\s*)(?=(?:an\s+)?idea\s+for\b)"# }
    private var ideaPattern: String { #"^\s*(?:an\s+)?idea\s+for\s+(?:(?:a|an)\s+)?"# }

    func tokens(in text: String) -> [CaptureToken] {
        var tokens: [CaptureToken] = []
        if let match = matches(dayPattern, in: text).first,
           let word = capture(2, match, text),
           let range = Range(match.range, in: text),
           !hasQualifiedDate(before: range.lowerBound, in: text),
           let date = resolveDay(word),
           let limit = calendar.date(byAdding: .year, value: 1, to: today), date <= limit {
            tokens.append(CaptureToken(id: match.range, value: .day(date)))
        }
        let timePattern = #"\bat\s+([0-9]{1,2})(?::([0-9]{2}))?(?:\s*([ap])\.?m\.?)?(?![\w:/])"#
        if let match = matches(timePattern, in: text).first,
           let hour = Int(capture(1, match, text) ?? ""), (0...23).contains(hour) {
            let minute = Int(capture(2, match, text) ?? "") ?? 0
            let meridiem = capture(3, match, text)?.lowercased()
            if minute < 60, meridiem == nil || (1...12).contains(hour) {
                let resolved = meridiem.map { hour % 12 + ($0 == "p" ? 12 : 0) } ?? hour
                tokens.append(CaptureToken(id: match.range, value: .time(resolved * 60 + minute, ambiguous: meridiem == nil && (1...12).contains(hour))))
            }
        }
        return tokens
    }

    func drafts(from text: String, ignoring ignored: Set<NSRange> = []) -> [CaptureDraft] {
        let separator = matches(separatorPattern, in: text).first
        let parts: [(String, Int)]
        if let separator, let range = Range(separator.range, in: text) {
            parts = [(String(text[..<range.lowerBound]), 0), (String(text[range.upperBound...]), NSMaxRange(separator.range))]
        } else {
            parts = [(text, 0)]
        }
        return parts.compactMap { part, offset in
            let ideaPrefix = matches(ideaPattern, in: part).first
            let kind: EntryKind = ideaPrefix == nil ? defaultKind : .idea
            var day = kind == .plan ? defaultDay : nil
            var minutes: Int?
            var ambiguous = false
            var removals = ideaPrefix.map { [$0.range] } ?? []
            if kind == .plan {
                for token in tokens(in: part) {
                    let original = NSRange(location: token.id.location + offset, length: token.id.length)
                    guard !ignored.contains(original) else { continue }
                    switch token.value {
                    case .day(let date): day = date
                    case .time(let time, let needsChoice):
                        minutes = time
                        ambiguous = needsChoice
                    }
                    removals.append(token.id)
                }
            }
            let buffer = NSMutableString(string: part)
            for range in removals.sorted(by: { $0.location > $1.location }) {
                buffer.replaceCharacters(in: range, with: "")
            }
            let title = (buffer as String)
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
                .trimmingCharacters(in: CharacterSet(charactersIn: " ,;"))
            guard !title.isEmpty else { return nil }
            return CaptureDraft(kind: kind, title: title, day: day, minutes: minutes, ambiguousTime: ambiguous, category: category)
        }
    }

    func visibleTokens(in text: String) -> [CaptureToken] {
        guard defaultKind == .plan else { return [] }
        if matches(ideaPattern, in: text).first != nil { return [] }
        if let split = matches(separatorPattern, in: text).first,
           let range = Range(split.range, in: text) {
            return tokens(in: String(text[..<range.lowerBound]))
        }
        return tokens(in: text)
    }

    func hasSlashDate(_ text: String) -> Bool {
        !matches(#"\b[0-9]{1,2}/[0-9]{1,2}(?:/[0-9]{2,4})?\b"#, in: text).isEmpty
    }

    func dateWarning(in text: String) -> String? {
        guard defaultKind == .plan,
              let match = matches(dayPattern, in: text).first,
              let word = capture(2, match, text),
              let range = Range(match.range, in: text) else { return nil }
        if hasQualifiedDate(before: range.lowerBound, in: text) {
            return "Kept the date wording in the title. You can set a planned day in Review or a deadline in the task editor."
        }
        if let date = resolveDay(word),
           let limit = calendar.date(byAdding: .year, value: 1, to: today), date > limit {
            return "Kept \(word) in the title because it’s more than a year away."
        }
        return nil
    }

    private func hasQualifiedDate(before index: String.Index, in text: String) -> Bool {
        !matches(#"\b(?:by|before|due|next|last)\s*$"#, in: String(text[..<index])).isEmpty
    }

    private func resolveDay(_ word: String) -> Date? {
        switch word.lowercased() {
        case "today": return calendar.startOfDay(for: today)
        case "tomorrow": return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))
        default: break
        }
        if let index = weekdays.firstIndex(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) {
            return week.days.first { calendar.component(.weekday, from: $0) == index + 1 }
        }
        let parts = word.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              calendar.component(.year, from: date) == parts[0],
              calendar.component(.month, from: date) == parts[1],
              calendar.component(.day, from: date) == parts[2] else { return nil }
        return date
    }

    private func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let expression = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private func capture(_ index: Int, _ match: NSTextCheckingResult, _ text: String) -> String? {
        Range(match.range(at: index), in: text).map { String(text[$0]) }
    }
}

func clockDate(_ minutes: Int, on day: Date, calendar: Calendar = .current) -> Date {
    calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
}

func clockLabel(_ minutes: Int, calendar: Calendar = .current) -> String {
    clockDate(minutes, on: Date(), calendar: calendar).formatted(date: .omitted, time: .shortened)
}
