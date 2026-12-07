import Foundation

enum RoutineCaptureIssue: Codable, Equatable {
    case schedule(String)
    case clock(slot: UUID, minutes: Int)
    case reminder
}

struct RoutineCapture {
    let title: String
    let spec: RoutineSpec
    let issues: [RoutineCaptureIssue]

    static func isLeadingSchedule(_ text: String) -> Bool {
        !matches(#"^\s*(?:every\s+|daily\b|twice\s+daily\b|(?:on\s+)?weekdays\b|(?:on\s+)?weekends\b)"#, in: text).isEmpty
    }

    /// Existing-item requests must not fall through to new routine creation.
    static func isExistingItemRequest(_ text: String) -> Bool {
        let patterns = [
            #"^\s*(?:please\s+)?(?:skip|pause|resume|archive|delete|stop|reopen|reschedule|move|complete|mark)\b[^.!?]*\b(?:routines?|occurrences?|unfinished\s+tasks?)\b"#,
            #"^\s*(?:please\s+)?(?:add|put|insert)\b[^.!?]*\bto\s+(?:my|the|this|that)\b[^.!?]*\broutines?\b"#,
            #"^\s*(?:please\s+)?(?:check\s+off|mark\s+done|i\s+(?:finished|did|completed))\b[^.!?]*\b(?:routines?|occurrences?)\b"#
        ]
        return patterns.contains { !matches($0, in: text).isEmpty }
    }

    static func requiresTaskRepeatChoice(_ text: String) -> Bool {
        guard hasRecurrenceCue(text), matches(#"\broutine\b"#, in: text).isEmpty else { return false }
        let obligation = #"\b(?:pay|submit|file|renew|deliver|send|email|report|invoice|publish|book|confirm|review|buy|call)\b"#
        if !matches(obligation, in: text).isEmpty { return true }
        let habit = #"\b(?:skincare|exercise|walk|run|jog|read|stretch|meditate|journal|practice|workout|cleanse|brush|moisturize)\b"#
        return !isLeadingSchedule(text) && matches(dayparts + "|" + habit, in: text).isEmpty
    }

    private static func hasRecurrenceCue(_ text: String) -> Bool {
        !matches(#"\b(?:every|daily|nightly|weekly|weekdays?|weekends?|twice\s+(?:daily|a\s+day))\b"#, in: text).isEmpty
    }

    static func parse(_ input: String, today: Date, calendar: Calendar,
                      resolveDay: (String) -> Date?) -> RoutineCapture? {
        let text = clean(input)
        guard !text.isEmpty, !isExistingItemRequest(text), !requiresTaskRepeatChoice(text) else { return nil }
        let explicitRoutine = !matches(#"\broutine\b"#, in: text).isEmpty
        guard explicitRoutine || hasRecurrenceCue(text) else { return nil }

        let schedule = rule(in: text)
        var issues = schedule.issue.map { [$0] } ?? []
        let starts = matches(#"\bstart(?:ing|s)?\s+(?:on\s+)?(today|tomorrow|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#, in: text).first
        let start = starts.flatMap { group(1, in: $0, text: text) }.flatMap(resolveDay) ?? today
        if starts == nil, !matches(#"\bstart(?:ing|s)\b"#, in: text).isEmpty {
            issues.append(.schedule("Choose the first day for this routine."))
        }

        let timing = timing(in: text)
        issues.append(contentsOf: timing.issues)
        let reminder = matches(#"(?:,\s*|\s+)(?:(?:and\s+)?remind\s+me\b|(?:with\s+)?(?:a\s+)?reminder\b).*$"#, in: text).first
        if reminder != nil { issues.append(.reminder) }

        let stepLead = matches(#"\b(?:steps?\s*:\s*|(?:is|are)\s+made\s+up\s+of\s+|(?:consists?|made)\s+of\s+)"#, in: text).first
        var title = text
        var steps: [RoutineStep] = []
        if let stepLead, let range = Range(stepLead.range, in: text) {
            title = String(text[..<range.lowerBound])
            steps = stepNames(in: String(text[range.upperBound...])).map { RoutineStep(title: $0) }
        }
        title = removingCaptureWords(title)
        if steps.isEmpty, isLeadingSchedule(text) {
            let list = stepNames(in: title)
            if list.count > 1 {
                steps = list.map { RoutineStep(title: $0) }
                title = contextTitle(for: timing.slots.first?.daypart ?? .anytime)
            }
        }
        if title.isEmpty { title = contextTitle(for: timing.slots.first?.daypart ?? .anytime) }

        let spec = RoutineSpec(title: title, rule: schedule.rule, slots: timing.slots, steps: steps,
                               startDay: RoutineDay(start, calendar: calendar))
        return RoutineCapture(title: title, spec: spec, issues: issues)
    }

    static func scheduleCorrection(_ text: String, routine: RoutineSpec)
    -> (rule: RoutineRule?, slots: [RoutineSlot]?, issues: [RoutineCaptureIssue])? {
        let wantsRule = !matches(#"\b(?:every|daily|weekly|weekday|weekend)\b"#, in: text).isEmpty
        let wantsTiming = !matches(dayparts + "|" + clocks, in: text).isEmpty
        guard wantsRule || wantsTiming else { return nil }
        let schedule = rule(in: text)
        let timing = timing(in: text)
        var slots = timing.slots
        var issues = wantsRule ? (schedule.issue.map { [$0] } ?? []) : []
        if wantsTiming {
            for index in slots.indices where routine.slots.indices.contains(index) {
                let generatedID = slots[index].id
                let previousID = routine.slots[index].id
                slots[index] = RoutineSlot(id: previousID, daypart: slots[index].daypart,
                                           minutes: slots[index].minutes, context: slots[index].context)
                issues += timing.issues.compactMap {
                    if case .clock(let slot, let minutes) = $0, slot == generatedID {
                        return .clock(slot: previousID, minutes: minutes)
                    }
                    return nil
                }
            }
            let assigned = Set(slots.map(\.id))
            issues += timing.issues.filter {
                if case .clock(let slot, _) = $0 { return assigned.contains(slot) }
                return true
            }
        }
        return (wantsRule ? schedule.rule : nil, wantsTiming ? slots : nil, issues)
    }

    private static let weekdayNames = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    private static let dayparts = #"\b(?:before\s+(?:going\s+to\s+the\s+gym|bed)|after\s+(?:dinner|work)|when\s+i\s+wake\s+up|mornings?|afternoons?|evenings?|nightly|nights?|anytime)\b"#
    private static let clockWords = ["one", "two", "three", "four", "five", "six",
                                     "seven", "eight", "nine", "ten", "eleven", "twelve"]
    private static let clocks = #"\bat\s+([0-9]{1,2}|"# + clockWords.joined(separator: "|") + #")(?::([0-9]{2}))?(?:\s*([ap])\.?m\.?)?(?![\w:/])"#

    private static func rule(in text: String) -> (rule: RoutineRule, issue: RoutineCaptureIssue?) {
        if !matches(#"\b(?:every\s+(?:other\s+|\d+\s+)|(?:three|four|five|[3-9])\s+times\s+(?:a|per)\b|(?:once|twice|two\s+times)\s+(?:a|per)\s+(?:week|month|year)\b|monthly|yearly|every\s+(?:month|year|week)\b)"#, in: text).isEmpty {
            return (.daily, .schedule("Choose Daily or specific weekdays for this routine."))
        }
        if !matches(#"\b(?:weekdays?|workdays?)\b"#, in: text).isEmpty { return (.weekdays(Set(2...6)), nil) }
        if !matches(#"\bweekends?\b"#, in: text).isEmpty { return (.weekdays([1, 7]), nil) }
        let days = Set(weekdayNames.enumerated().compactMap { index, name in
            matches(#"\b"# + name + #"s?\b"#, in: text).isEmpty ? nil : index + 1
        })
        if !days.isEmpty { return (.weekdays(days), nil) }
        if !matches(#"\bweekly\b"#, in: text).isEmpty {
            return (.daily, .schedule("Choose which weekdays this routine repeats."))
        }
        return (.daily, nil)
    }

    private static func timing(in text: String) -> (slots: [RoutineSlot], issues: [RoutineCaptureIssue]) {
        var slots: [RoutineSlot] = []
        for match in matches(dayparts, in: text) {
            guard let value = group(0, in: match, text: text)?.lowercased() else { continue }
            let part: RoutineDaypart
            let context: String?
            switch value {
            case "before bed": part = .beforeBed; context = nil
            case "after dinner": part = .evening; context = "After dinner"
            case "after work": part = .anytime; context = "After work"
            case "when i wake up": part = .morning; context = "When I wake up"
            case "before going to the gym": part = .anytime; context = "Before going to the gym"
            case "morning", "mornings": part = .morning; context = nil
            case "afternoon", "afternoons": part = .afternoon; context = nil
            case "evening", "evenings": part = .evening; context = nil
            case "night", "nights", "nightly": part = .beforeBed; context = "At night"
            default: part = .anytime; context = nil
            }
            if !slots.contains(where: { $0.daypart == part && $0.context == context }) {
                slots.append(RoutineSlot(daypart: part, context: context))
            }
        }
        let twice = !matches(#"\b(?:twice\s+daily|(?:twice|two\s+times|2\s+times)\s+(?:a|per)\s+day)\b"#, in: text).isEmpty
        let timeMatches = matches(clocks, in: text)
        let targetCount = max(1, slots.count, timeMatches.count, twice ? 2 : 1)
        while slots.count < targetCount { slots.append(RoutineSlot()) }

        var issues: [RoutineCaptureIssue] = []
        if slots.count > 1, timeMatches.count == 1 {
            issues.append(.schedule("Choose which slot should use the stated clock time."))
            return (slots, issues)
        }
        for (index, match) in timeMatches.enumerated() {
            guard let token = group(1, in: match, text: text),
                  let hour = Int(token) ?? clockWords.firstIndex(of: token.lowercased()).map({ $0 + 1 }),
                  (0...23).contains(hour) else {
                issues.append(.schedule("Choose a valid time for this routine."))
                continue
            }
            let minute = group(2, in: match, text: text).flatMap(Int.init) ?? 0
            let suffix = group(3, in: match, text: text)?.lowercased()
            guard minute < 60, suffix == nil || (1...12).contains(hour) else {
                issues.append(.schedule("Choose a valid time for this routine."))
                continue
            }
            let meridiem = suffix ?? inferredMeridiem(hour, part: slots[index].daypart)
            if (1...12).contains(hour), meridiem == nil {
                issues.append(.clock(slot: slots[index].id, minutes: (hour % 12) * 60 + minute))
            } else {
                let resolved = meridiem.map { hour % 12 + ($0 == "p" ? 12 : 0) } ?? hour
                slots[index].minutes = resolved * 60 + minute
            }
        }
        return (slots, issues)
    }

    private static func inferredMeridiem(_ hour: Int, part: RoutineDaypart) -> String? {
        switch part {
        case .morning where (4...11).contains(hour): return "a"
        case .afternoon where hour == 12 || (1...5).contains(hour): return "p"
        case .evening where (4...11).contains(hour), .beforeBed where (6...11).contains(hour): return "p"
        default: return nil
        }
    }

    private static func removingCaptureWords(_ value: String) -> String {
        let weekdays = weekdayNames.joined(separator: "|")
        let patterns = [
            #"\bstart(?:ing|s)?\s+(?:on\s+)?(?:today|tomorrow|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#,
            #"(?:,\s*|\s+)(?:(?:and\s+)?remind\s+me\b|(?:with\s+)?(?:a\s+)?reminder\b).*$"#,
            clocks,
            #"\b(?:every\s+)?(?:"#+weekdays+#")s?(?:(?:\s*(?:,|and)\s*)(?:"#+weekdays+#")s?)*\b"#,
            #"\b(?:twice\s+daily|(?:twice|two\s+times|2\s+times)\s+(?:a|per)\s+day|(?:every\s+)?(?:days?|weekly|daily|monthly|yearly|weekdays?|weekends?|workdays?))\b"#,
            dayparts + #"(?:\s+and\s+"# + dayparts + #")*"#,
            #"\bevery\b\s*"#,
            #"^\s*(?:(?:also\s+)?(?:add|create|make|start)\s+)?(?:(?:i|we)\s+(?:want|need|have)\s+to\s+)?(?:do\s+)?(?:an?\s+|my\s+)?"#,
            #"\s*\broutine\s+(?:for|to)\s*|\s+routine$|^routine\s+"#
        ]
        let result = patterns.reduce(value) { text, pattern in
            let updated = replace(pattern, in: text)
            return clean(updated)
        }
        return sentenceCase(result)
    }

    static func stepNames(in text: String) -> [String] {
        replace(#",\s*(?:and\s+)?|;\s*|\s+and\s+"#, in: text, with: "\n")
            .split(separator: "\n").map { sentenceCase(clean(String($0))) }.filter { !$0.isEmpty }
    }

    private static func contextTitle(for part: RoutineDaypart) -> String {
        switch part {
        case .morning: return "Morning routine"
        case .afternoon: return "Afternoon routine"
        case .evening: return "Evening routine"
        case .beforeBed: return "Bedtime routine"
        case .anytime: return "Routine"
        }
    }

    private static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,:;.!?"))
    }

    private static func sentenceCase(_ text: String) -> String {
        text.prefix(1).uppercased() + String(text.dropFirst())
    }

    private static func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private static func replace(_ pattern: String, in text: String, with replacement: String = " ") -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return text }
        return regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: replacement)
    }

    private static func group(_ index: Int, in match: NSTextCheckingResult, text: String) -> String? {
        Range(match.range(at: index), in: text).map { String(text[$0]) }
    }
}
