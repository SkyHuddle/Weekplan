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
    /// The type Slate recognised, if any.
    let type: ItemType?
    /// What the person asked for ("remind me") or the type's defaults. nil means clock times only.
    let notify: RoutineNotifyChoice?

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
        let habit = #"\b(?:skincare|exercise|walk|run|jog|read|stretch|meditate|journal|practice|workout|cleanse|brush|moisturi[sz]e|floss|shave|wash\s+my\s+face|face\s+wash)\b"#
        // "Take" is a habit word only with a medicine word ("take vitamin D every morning").
        let takesMedicine = !matches(#"\btake\b"#, in: text).isEmpty && TypeRecognizer.hasMedicineWord(text)
        return !isLeadingSchedule(text) && !takesMedicine && matches(dayparts + "|" + habit, in: text).isEmpty
    }

    private static func hasRecurrenceCue(_ text: String) -> Bool {
        !matches(#"\b(?:every|daily|nightly|weekly|weekdays?|weekends?|twice\s+(?:daily|a\s+day))\b"#, in: text).isEmpty
    }

    /// Words that make a routine without "every": two or more parts of the day ("morning, noon and night"),
    /// "N times a day", or "for N days" said with a time or a "take".
    private static func hasRoutineCue(_ text: String) -> Bool {
        if hasRecurrenceCue(text) || timesPerDay(in: text) != nil { return true }
        let parts = Set(partSlots(in: text).map(\.daypart).filter { $0 != .anytime })
        if parts.count >= 2 { return true }
        guard !matches(durationPattern, in: text).isEmpty else { return false }
        return !matches(dayparts + "|" + clocks, in: text).isEmpty ||
            !matches(#"^\s*(?:(?:i|we)\s+(?:need\s+to\s+|have\s+to\s+)?)?take\b"#, in: text).isEmpty
    }

    /// A part of the day, a clock time, a weekday or a repeat cue.
    static func hasTimingWords(_ text: String) -> Bool {
        if hasRecurrenceCue(text) || timesPerDay(in: text) != nil { return true }
        if !matches(dayparts + "|" + clocks, in: text).isEmpty { return true }
        return !matches(#"\b(?:"# + weekdayNames.joined(separator: "|") + #")s?\b"#, in: text).isEmpty
    }

    static func parse(_ input: String, today: Date, calendar: Calendar,
                      resolveDay: (String) -> Date?, memory: ItemTypeMemory = ItemTypeMemory()) -> RoutineCapture? {
        let original = clean(input)
        let text = clean(replace(leadingReminder, in: original))
        guard !text.isEmpty, !isExistingItemRequest(text), !requiresTaskRepeatChoice(text) else { return nil }
        let explicitRoutine = !matches(#"\broutine\b"#, in: text).isEmpty
        guard explicitRoutine || hasRoutineCue(text) else { return nil }

        // "until Friday" ends the routine; it is not a repeat day.
        let schedule = rule(in: replace(untilPattern, in: text))
        var issues = schedule.issue.map { [$0] } ?? []
        let starts = matches(#"\bstart(?:ing|s)?\s+(?:on\s+)?(today|tomorrow|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#, in: text).first
        let start = starts.flatMap { group(1, in: $0, text: text) }.flatMap(resolveDay) ?? today
        if starts == nil, !matches(#"\bstart(?:ing|s)\b"#, in: text).isEmpty {
            issues.append(.schedule("Choose the first day for this routine."))
        }
        let startDay = RoutineDay(start, calendar: calendar)
        let lastDay = endDay(in: text, from: startDay, resolveDay: resolveDay, calendar: calendar)

        let times = timing(in: text)
        issues.append(contentsOf: times.issues)
        // Nothing delivers routine notifications yet, so Review keeps saying so; the request is still recorded.
        let reminder = matches(reminderPattern, in: text).first
        let remindMe = original != text || reminder != nil
        if remindMe { issues.append(.reminder) }
        var spoken = text
        if let reminder, let range = Range(reminder.range, in: text) {
            spoken = String(text[..<range.lowerBound])
        }

        let stepLead = matches(#"\b(?:steps?\s*:\s*|(?:is|are)\s+made\s+up\s+of\s+|(?:consists?|made)\s+of\s+)|\s*:(?![0-9])\s*"#, in: spoken).first
        var titleText = spoken
        var stepText: String? = nil
        if let stepLead, let range = Range(stepLead.range, in: spoken) {
            titleText = String(spoken[..<range.lowerBound])
            stepText = String(spoken[range.upperBound...])
        }

        var steps: [RoutineStep] = []
        var saidTitle = ""
        if let byTime = stepsByTime(in: stepText ?? spoken, slots: times.slots) {
            steps = byTime
            saidTitle = stepText == nil ? "" : removingCaptureWords(titleText)
        } else {
            if let stepText { steps = makeSteps(stepNames(in: removingScheduleWords(stepText))) }
            saidTitle = removingCaptureWords(titleText)
            if steps.isEmpty, isLeadingSchedule(text) {
                let list = stepNames(in: saidTitle)
                if list.count > 1 {
                    steps = makeSteps(list)
                    saidTitle = ""
                }
            }
        }

        let items = steps.isEmpty ? (saidTitle.isEmpty ? [] : [saidTitle]) : steps.map(recognitionText)
        let recognised = TypeRecognizer.recognise(title: saidTitle, items: items, phrase: text, memory: memory)
        let type = recognised.type

        var title = saidTitle
        if title.isEmpty {
            if let type, times.slots.count >= 2 {
                title = TypeRecognizer.routineName(for: type, items: items)
            } else {
                title = contextTitle(for: times.slots.first?.daypart ?? .anytime)
            }
        }

        let notify: RoutineNotifyChoice? = type == .medicine || remindMe
            ? RoutineNotifyChoice.defaults(for: type, remindMe: remindMe) : nil
        let spec = RoutineSpec(title: title, rule: schedule.rule, slots: times.slots, steps: steps,
                               startDay: startDay, endDay: lastDay)
        return RoutineCapture(title: title, spec: spec, issues: issues, type: type, notify: notify)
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
            // A time's position can change when another time is inserted or removed.
            // Match unchanged slots first, then unambiguous clock edits within the same part.
            var remaining = routine.slots
            var previousIDs: [UUID: UUID] = [:]
            for exact in [true, false] {
                for slot in slots where previousIDs[slot.id] == nil {
                    func matchesTime(_ other: RoutineSlot) -> Bool {
                        other.daypart == slot.daypart && other.context == slot.context &&
                            (!exact || other.minutes == slot.minutes)
                    }
                    let candidates = remaining.filter(matchesTime)
                    guard candidates.count == 1, let previous = candidates.first,
                          !slots.contains(where: {
                              $0.id != slot.id && previousIDs[$0.id] == nil && matchesTime($0)
                          }) else { continue }
                    previousIDs[slot.id] = previous.id
                    remaining.removeAll { $0.id == previous.id }
                }
            }
            for index in slots.indices {
                if let id = previousIDs[slots[index].id] { slots[index].id = id }
            }
            issues += timing.issues.map { issue in
                guard case .clock(let id, let minutes) = issue else { return issue }
                return .clock(slot: previousIDs[id] ?? id, minutes: minutes)
            }
        }
        return (wantsRule ? schedule.rule : nil, wantsTiming ? slots : nil, issues)
    }

    private static let weekdayNames = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    private static let dayparts = #"\b(?:before\s+(?:going\s+to\s+the\s+gym|bed)|after\s+(?:dinner|work|breakfast)|with\s+(?:dinner|breakfast|lunch)|at\s+lunch|lunchtime|when\s+i\s+wake\s+up|mornings?|noon|midday|afternoons?|evenings?|nightly|nights?(?!\s+(?:cream|serum|mask|oil)\b)|anytime)\b"#
    private static let clockWords = ["one", "two", "three", "four", "five", "six",
                                     "seven", "eight", "nine", "ten", "eleven", "twelve"]
    private static let clocks = #"\bat\s+([0-9]{1,2}|"# + clockWords.joined(separator: "|") + #")(?::([0-9]{2}))?(?:\s*([ap])\.?m\.?)?(?![\w:/])"#
    private static let numberWords = ["one", "two", "three", "four", "five", "six", "seven",
                                      "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen"]
    private static let leadingReminder = #"^(?:please\s+)?(?:remind|notify)\s+me\b(?:\s+to\b)?\s*"#
    private static let reminderPattern = #"(?:,\s*|\s+)(?:(?:and\s+)?(?:remind|notify)\s+me\b|(?:with\s+)?(?:a\s+)?reminder\b).*$"#
    private static let timesPerDayPattern = #"\b(?:(?:once|twice)\s+(?:a|per)\s+day|twice\s+daily|(?:one|two|three|four|five|six|seven|eight|nine|ten|[0-9]{1,2})\s+times\s+(?:a|per)\s+day|[0-9]{1,2}\s*x\s+(?:a|per)\s+day)\b"#
    /// "for 7 days", "for a week", "for two weeks". Group 1 is the number, group 2 the unit.
    private static let durationPattern = #"\bfor\s+(a|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|[0-9]{1,3})\s+(days?|weeks?)\b"#
    /// "until Friday", "until Dec 18". Group 1 is a day word, groups 2 and 3 a month and a day of the month.
    private static let untilPattern = #"\buntil\s+(?:(today|tomorrow|[0-9]{4}-[0-9]{2}-[0-9]{2}|sunday|monday|tuesday|wednesday|thursday|friday|saturday)|(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?\s+([0-9]{1,2})(?:st|nd|rd|th)?)\b"#
    private static let amountUnits = #"(?:tablets?|capsules?|pills?|drops?|puffs?|sprays?|sachets?|mg|mcg|µg|g|ml|iu|teaspoons?|tsp)\b"#

    private static func rule(in text: String) -> (rule: RoutineRule, issue: RoutineCaptureIssue?) {
        if !matches(#"\b(?:every\s+(?:other\s+|\d+\s+(?!hours?\b))|(?:three|four|five|[3-9])\s+times\s+(?:a|per)\s+(?!day\b)|(?:once|twice|two\s+times)\s+(?:a|per)\s+(?:week|month|year)\b|monthly|yearly|every\s+(?:month|year|week)\b)"#, in: text).isEmpty {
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

    /// "twice a day" is 2, "three times a day" is 3, "once a day" is 1.
    private static func timesPerDay(in text: String) -> Int? {
        guard let match = matches(timesPerDayPattern, in: text).first,
              let phrase = group(0, in: match, text: text)?.lowercased() else { return nil }
        if phrase.hasPrefix("once") { return 1 }
        if phrase.hasPrefix("twice") { return 2 }
        let digits = String(phrase.prefix { $0.isNumber })
        if !digits.isEmpty { return Int(digits) }
        let word = String(phrase.prefix { $0.isLetter })
        return numberWords.firstIndex(of: word).map { $0 + 1 }
    }

    /// The parts of the day a number of times a day stands for, so each time can notify.
    private static func defaultParts(_ count: Int) -> [RoutineDaypart] {
        switch count {
        case 2: return [.morning, .evening]
        case 3: return [.morning, .afternoon, .evening]
        case 4: return [.morning, .afternoon, .evening, .beforeBed]
        default: return []
        }
    }

    private static func slotSignature(_ raw: String) -> (part: RoutineDaypart, context: String?, minutes: Int?) {
        let value = raw.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        switch value {
        case "before bed": return (.beforeBed, nil, nil)
        case "after dinner": return (.evening, "After dinner", nil)
        case "with dinner": return (.evening, "With dinner", nil)
        case "after work": return (.anytime, "After work", nil)
        case "when i wake up": return (.morning, "When I wake up", nil)
        case "after breakfast": return (.morning, "After breakfast", nil)
        case "with breakfast": return (.morning, "With breakfast", nil)
        case "before going to the gym": return (.anytime, "Before going to the gym", nil)
        case "morning", "mornings": return (.morning, nil, nil)
        case "noon", "midday": return (.afternoon, nil, 12 * 60)
        case "at lunch", "with lunch", "lunchtime": return (.afternoon, "At lunch", nil)
        case "afternoon", "afternoons": return (.afternoon, nil, nil)
        case "evening", "evenings": return (.evening, nil, nil)
        case "night", "nights", "nightly": return (.beforeBed, "At night", nil)
        default: return (.anytime, nil, nil)
        }
    }

    private static func partSlots(in text: String) -> [RoutineSlot] {
        var slots: [RoutineSlot] = []
        for match in matches(dayparts, in: text) {
            guard let value = group(0, in: match, text: text) else { continue }
            let signature = slotSignature(value)
            if !slots.contains(where: {
                $0.daypart == signature.part && $0.context == signature.context && $0.minutes == signature.minutes
            }) {
                slots.append(RoutineSlot(daypart: signature.part, minutes: signature.minutes, context: signature.context))
            }
        }
        return slots
    }

    private static func timing(in text: String) -> (slots: [RoutineSlot], issues: [RoutineCaptureIssue]) {
        var slots = partSlots(in: text)
        var issues: [RoutineCaptureIssue] = []
        let perDay = timesPerDay(in: text) ?? 1
        if perDay >= 5 || !matches(#"\bevery\s+[0-9]+\s+hours?\b"#, in: text).isEmpty {
            // No interval maths: the person picks the times.
            issues.append(.schedule("Choose the times for this routine."))
        } else if perDay >= 2 {
            for part in defaultParts(perDay) where slots.count < perDay && !slots.contains(where: { $0.daypart == part }) {
                slots.append(RoutineSlot(daypart: part))
            }
        }
        let timeMatches = matches(clocks, in: text)
        let targetCount = max(1, slots.count, timeMatches.count, perDay <= 4 ? perDay : 1)
        while slots.count < targetCount { slots.append(RoutineSlot()) }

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

    /// "for 7 days" ends on the start day plus 6; "until Friday" ends on the next Friday on or after the start.
    private static func endDay(in text: String, from start: RoutineDay, resolveDay: (String) -> Date?,
                               calendar: Calendar) -> RoutineDay? {
        if let match = matches(durationPattern, in: text).first,
           let number = group(1, in: match, text: text)?.lowercased(),
           let unit = group(2, in: match, text: text)?.lowercased() {
            var count = Int(number) ?? 0
            if number == "a" {
                count = 1
            } else if let index = numberWords.firstIndex(of: number) {
                count = index + 1
            }
            let days = unit.hasPrefix("week") ? count * 7 : count
            return days >= 1 ? start.adding(days: days - 1) : nil
        }
        guard let match = matches(untilPattern, in: text).first else { return nil }
        if let word = group(1, in: match, text: text)?.lowercased() {
            if let index = weekdayNames.firstIndex(of: word) {
                for offset in 0..<7 {
                    if let day = start.adding(days: offset), day.weekday == index + 1 { return day }
                }
                return nil
            }
            return resolveDay(word).map { RoutineDay($0, calendar: calendar) }
        }
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard let month = group(2, in: match, text: text).flatMap({ months.firstIndex(of: String($0.lowercased().prefix(3))) }),
              let dayOfMonth = group(3, in: match, text: text).flatMap({ Int($0) }) else { return nil }
        let year = start.rawValue / 10_000
        let candidate = RoutineDay(rawValue: year * 10_000 + (month + 1) * 100 + dayOfMonth)
        let resolved = candidate < start ? RoutineDay(rawValue: candidate.rawValue + 10_000) : candidate
        return resolved.weekday == nil ? nil : resolved
    }

    /// Steps said with their own times ("vitamin D and omega 3 in the morning, magnesium before bed").
    /// Each comma-separated clause that names one part of the day gives its steps to that time; a clause
    /// without one gives its steps to every time. Needs at least two clauses with a time and something to do.
    private static func stepsByTime(in text: String, slots: [RoutineSlot]) -> [RoutineStep]? {
        guard slots.count > 1 else { return nil }
        var steps: [RoutineStep] = []
        var timedClauses = 0
        for piece in replace(stepSeparator, in: text, with: "\n").components(separatedBy: "\n") {
            let found = matches(dayparts, in: piece).compactMap { group(0, in: $0, text: piece) }.map(slotSignature)
            var times: [UUID]? = nil
            if let first = found.first {
                let sameTime = found.allSatisfy { $0.part == first.part && $0.context == first.context && $0.minutes == first.minutes }
                guard sameTime, let slot = slots.first(where: {
                    $0.daypart == first.part && $0.context == first.context && (first.minutes == nil || $0.minutes == first.minutes)
                }) else { return nil }
                times = [slot.id]
                timedClauses += 1
            }
            let withoutTake = replace(#"^\s*(?:(?:i|we)\s+(?:need\s+to\s+|have\s+to\s+)?)?take\s+"#, in: piece)
            let names = stepNames(in: removingScheduleWords(withoutTake))
            if names.isEmpty {
                if times != nil { return nil }
                continue
            }
            for var step in makeSteps(names) {
                step.slotIDs = times
                steps.append(step)
            }
        }
        return timedClauses >= 2 ? steps : nil
    }

    /// Moves an amount out of a step's name: "2 tablets of ibuprofen" is Ibuprofen (2 tablets),
    /// "magnesium 200 mg" is Magnesium (200 mg). Amounts are never read as times.
    private static func makeSteps(_ names: [String]) -> [RoutineStep] {
        names.map(parsedStep)
    }

    static func parsedStep(_ text: String) -> RoutineStep {
        let name = sentenceCase(clean(text))
        let number = #"[0-9]+(?:[.,][0-9]+)?"#
        let amount = number + #"\s*"# + amountUnits + #"|[0-9]+\s*[x×]\s*[0-9]+|[0-9]+\s+sets?\s+of\s+[0-9]+"#
        let leading = #"^("# + amount + #")\s+(?:of\s+)?(.+)$"#
        let trailing = #"^(.+?)\s+("# + amount + #")$"#
        if let match = matches(leading, in: name).first,
           let value = group(1, in: match, text: name), let title = group(2, in: match, text: name) {
            return RoutineStep(title: sentenceCase(clean(title)), amount: clean(value))
        }
        if let match = matches(trailing, in: name).first,
           let title = group(1, in: match, text: name), let value = group(2, in: match, text: name) {
            return RoutineStep(title: sentenceCase(clean(title)), amount: clean(value))
        }
        return RoutineStep(title: name)
    }

    /// Compare each keystroke with the step at the start of the edit. A new name must not
    /// inherit the previous step's amount. Allow entering the amount first on a blank row.
    static func editedStep(_ original: RoutineStep, name: String) -> RoutineStep {
        guard name != original.title else { return original }
        var result = original
        let parsed = parsedStep(name)
        result.title = parsed.amount == nil ? name : parsed.title
        result.amount = parsed.amount ?? (original.title.isEmpty ? original.amount : nil)
        return result
    }

    private static func recognitionText(_ step: RoutineStep) -> String {
        guard let amount = step.amount else { return step.title }
        return step.title + " " + amount
    }

    /// Removes the words that set the schedule, leaving what the routine is.
    private static func removingScheduleWords(_ value: String) -> String {
        let weekdays = weekdayNames.joined(separator: "|")
        let lead = #"(?:\b(?:in\s+the|at)\s+)?"#
        let patterns = [
            #"\bstart(?:ing|s)?\s+(?:on\s+)?(?:today|tomorrow|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#,
            reminderPattern,
            durationPattern,
            untilPattern,
            timesPerDayPattern,
            #"\bevery\s+[0-9]+\s+hours?\b"#,
            clocks,
            #"\b(?:every\s+)?(?:"#+weekdays+#")s?(?:(?:\s*(?:,|and)\s*)(?:"#+weekdays+#")s?)*\b"#,
            #"\b(?:twice\s+daily|(?:twice|two\s+times|2\s+times)\s+(?:a|per)\s+day|(?:every\s+)?(?:days?|weekly|daily|monthly|yearly|weekdays?|weekends?|workdays?))\b"#,
            lead + dayparts + #"(?:\s*,?\s*(?:and\s+)?"# + lead + dayparts + #")*"#,
            #"\bevery\b\s*"#
        ]
        return patterns.reduce(value) { text, pattern in
            clean(replace(pattern, in: text))
        }
    }

    private static func removingCaptureWords(_ value: String) -> String {
        let patterns = [
            #"^\s*(?:(?:also\s+)?(?:add|create|make|start)\s+)?(?:(?:i|we)\s+(?:want|need|have)\s+to\s+)?(?:do\s+)?(?:an?\s+|my\s+)?"#,
            #"\s*\broutine\s+(?:for|to)\s*|\s+routine$|^routine\s+"#
        ]
        let result = patterns.reduce(removingScheduleWords(value)) { text, pattern in
            let updated = replace(pattern, in: text)
            return clean(updated)
        }
        return sentenceCase(result)
    }

    // A comma between two digits belongs to the amount, even in a timed clause.
    private static let stepSeparator = #"(?:(?<![0-9]),|,(?![0-9])|;)\s*(?:and\s+)?"#

    static func stepNames(in text: String) -> [String] {
        replace(stepSeparator + #"|\s+and\s+"#, in: text, with: "\n")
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

/// One remembered correction, as stored: "name:morning pill" or "word:cream".
struct TypeMemoryEntry: Equatable {
    var key: String
    /// For a name, the person's type (nil is "no type"). For a word, the type it now counts toward, if any.
    var type: ItemType?
    /// For a word, the type it must stop counting toward.
    var notType: ItemType?
}

/// The corrections the person made, read before recognising anything.
struct ItemTypeMemory: Equatable {
    struct NameChoice: Equatable {
        var type: ItemType?
    }

    struct WordChoice: Equatable {
        var type: ItemType?
        var notType: ItemType?
    }

    var names: [String: NameChoice] = [:]
    var words: [String: WordChoice] = [:]

    init() {}

    init(entries: [TypeMemoryEntry]) {
        for entry in entries {
            if entry.key.hasPrefix("name:") {
                names[String(entry.key.dropFirst(5))] = NameChoice(type: entry.type)
            } else if entry.key.hasPrefix("word:") {
                words[String(entry.key.dropFirst(5))] = WordChoice(type: entry.type, notType: entry.notType)
            }
        }
    }
}

struct TypeResult: Equatable {
    /// The applied type, or nil when nothing reached 4 points with a lead of 2.
    var type: ItemType?
    var points: [ItemType: Double]
    var signals: [String]
    var fromMemory: Bool

    func score(_ type: ItemType) -> Double { points[type] ?? 0 }

    /// The highest-scoring type with any points, whether or not it was applied.
    var leader: ItemType? {
        var best: ItemType? = nil
        for type in ItemType.allCases where score(type) > 0 {
            if let current = best, score(current) >= score(type) { continue }
            best = type
        }
        return best
    }
}

/// Recognises what sort of list or routine something is from its words, on the iPhone, with no model.
/// Points: a title word 5; items in the type's lexicon 4 × matching ÷ all, rounded to 0.5; phrasing 2;
/// structure 1. A type is applied at 4 points or more with a lead of 2. Medicine also needs a medicine word.
enum TypeRecognizer {
    static func recognise(title: String, items: [String], phrase: String = "",
                          memory: ItemTypeMemory = ItemTypeMemory(), isRoutine: Bool = false) -> TypeResult {
        let name = normalisedName(title)
        if !name.isEmpty, let remembered = memory.names[name] {
            return TypeResult(type: remembered.type, points: [:], signals: ["Remembered name: \(name)"], fromMemory: true)
        }
        let titleText = words(title)
        let itemTexts = items.map { words($0) }.filter { !$0.isEmpty }
        let spoken = phrase.isEmpty ? ([title] + items).joined(separator: ", ") : phrase
        let timed = isRoutine || RoutineCapture.hasTimingWords(spoken)
        let nounList = !timed && !itemTexts.isEmpty && itemTexts.allSatisfy { item in
            guard let first = item.split(separator: " ").first else { return false }
            return !actionWords.contains(String(first))
        }
        var points: [ItemType: Double] = [:]
        var signals: [String] = []
        var lexical: Set<ItemType> = []
        for type in ItemType.allCases {
            var score = 0.0
            if !titleText.isEmpty, (titleWords[type] ?? []).contains(where: { matchesWords($0, in: titleText) }) {
                score += 5
                lexical.insert(type)
                signals.append("\(type.title): title")
            }
            let matching = itemTexts.filter { itemMatches($0, type: type, memory: memory) }.count
            if matching > 0 {
                let share = 4 * Double(matching) / Double(itemTexts.count)
                score += (share * 2).rounded() / 2
                lexical.insert(type)
                signals.append("\(type.title): \(matching) of \(itemTexts.count) items")
            }
            let destination = type == .packing && spoken.range(of: #"\b[Ff]or\s+\p{Lu}\p{L}+\b"#,
                                                              options: .regularExpression) != nil
            if destination || phrasing[type].map({ !matches($0, in: spoken).isEmpty }) == true {
                score += 2
                signals.append("\(type.title): phrasing")
            }
            let structured: [ItemType] = timed ? [.medicine, .personalCare, .workout, .chores] : [.shopping, .packing]
            if (timed || nounList) && structured.contains(type) {
                score += 1
                signals.append("\(type.title): structure")
            }
            points[type] = score
        }
        let scores = ItemType.allCases.map { points[$0] ?? 0 }.sorted(by: >)
        let best = scores.first ?? 0
        let runnerUp = scores.count > 1 ? scores[1] : 0
        var applied: ItemType? = nil
        if best >= 4, best - runnerUp >= 2,
           let top = ItemType.allCases.first(where: { (points[$0] ?? 0) == best }),
           top != .medicine || lexical.contains(.medicine) {
            applied = top
        }
        return TypeResult(type: applied, points: points, signals: signals, fromMemory: false)
    }

    static func routineItems(_ spec: RoutineSpec) -> [String] {
        spec.steps.map { step in
            [step.title, step.amount].compactMap { $0 }.joined(separator: " ")
        }
    }

    static func recogniseRoutine(_ spec: RoutineSpec, memory: ItemTypeMemory) -> TypeResult {
        let items = routineItems(spec)
        return recognise(title: spec.title, items: items.isEmpty ? [spec.title] : items,
                         memory: memory, isRoutine: true)
    }

    /// The entry point for lists. Daysera has no lists yet; list capture calls this with the list's name and items.
    static func recogniseList(title: String, items: [String], memory: ItemTypeMemory = ItemTypeMemory()) -> TypeResult {
        recognise(title: title, items: items, phrase: "", memory: memory)
    }

    /// The corrections to remember when the person sets a type: the name, and the words that misled the rules.
    /// When there was no type before, the words that misled are those of the type that scored highest.
    static func corrections(title: String, items: [String], from oldType: ItemType?, to newType: ItemType?,
                            recognised: TypeResult? = nil, memory: ItemTypeMemory = ItemTypeMemory()) -> [TypeMemoryEntry] {
        var entries: [TypeMemoryEntry] = []
        let name = normalisedName(title)
        if !name.isEmpty { entries.append(TypeMemoryEntry(key: "name:" + name, type: newType, notType: nil)) }
        guard let misled = oldType ?? recognised?.leader, misled != newType else { return entries }
        var seen = Set<String>()
        for item in items {
            for entry in matchedEntries(in: words(item), for: misled, memory: memory) where seen.insert(entry).inserted {
                // A learned word disappears from its learned type when replaced. Keep the original exclusion.
                let excluded = memory.words[entry]?.notType ?? misled
                entries.append(TypeMemoryEntry(key: "word:" + entry, type: newType,
                                               notType: excluded == newType ? misled : excluded))
            }
        }
        return entries
    }

    /// A routine with a type and two or more times, said without a name, is named after its type.
    static func routineName(for type: ItemType, items: [String]) -> String {
        switch type {
        case .medicine:
            let texts = items.map { words($0) }.filter { !$0.isEmpty }
            let supplementsOnly = !texts.isEmpty && texts.allSatisfy { text in
                supplements.contains(where: { matchesWords($0, in: text) })
            }
            return supplementsOnly ? "Vitamins" : "Medicine"
        case .personalCare:
            return "Skincare"
        case .shopping, .packing, .workout, .chores:
            return type.title
        }
    }

    static func hasMedicineWord(_ text: String) -> Bool {
        let normalised = words(text)
        if !matchedEntries(in: normalised, for: .medicine).isEmpty { return true }
        return (titleWords[.medicine] ?? []).contains(where: { matchesWords($0, in: normalised) })
    }

    /// Lowercase, trimmed, without "my", "the", "a", "list", "routine" and a trailing plural "s".
    static func normalisedName(_ name: String) -> String {
        let dropped: Set<String> = ["my", "the", "a", "list", "routine"]
        var result = words(name).split(separator: " ").map(String.init).filter { !dropped.contains($0) }
            .joined(separator: " ")
        if result.count > 1, result.hasSuffix("s") { result.removeLast() }
        return result
    }

    /// The lexicon entries of one type found in an item, after the person's corrections.
    static func matchedEntries(in item: String, for type: ItemType,
                               memory: ItemTypeMemory = ItemTypeMemory()) -> [String] {
        var found = (lexicon[type] ?? []).filter { matchesWords($0, in: item) }
        if type == .medicine {
            let suffixed = item.split(separator: " ").map(String.init).filter { word in
                medicineSuffixes.contains(where: { word.hasSuffix($0) && word.count >= $0.count + 3 })
            }
            found += suffixed
        }
        found.removeAll { memory.words[$0]?.notType == type }
        for (word, choice) in memory.words where choice.type == type && matchesWords(word, in: item) {
            found.append(word)
        }
        return found
    }

    private static func itemMatches(_ item: String, type: ItemType, memory: ItemTypeMemory) -> Bool {
        !matchedEntries(in: item, for: type, memory: memory).isEmpty
    }

    // A task like “renew passport” matches an item but does not get the extra noun-list point.
    private static let actionWords: Set<String> = [
        "add", "arrange", "book", "bring", "buy", "call", "change", "check", "clean", "collect", "confirm",
        "do", "drop", "email", "file", "find", "finish", "fix", "get", "go", "make", "order", "pack", "pay",
        "pick", "post", "prepare", "read", "renew", "repair", "return", "review", "schedule", "send", "submit",
        "take", "visit", "wash", "write"
    ]

    /// Lowercase words separated by single spaces, without punctuation.
    static func words(_ text: String) -> String {
        var result = ""
        var pendingSpace = false
        for scalar in text.lowercased().unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                if pendingSpace && !result.isEmpty { result += " " }
                pendingSpace = false
                result.unicodeScalars.append(scalar)
            } else {
                pendingSpace = true
            }
        }
        return result
    }

    /// An entry matches as whole words, also as a plural ("egg" matches "eggs", "tomato" matches "tomatoes").
    private static func matchesWords(_ entry: String, in text: String) -> Bool {
        let padded = " " + text + " "
        return padded.contains(" " + entry + " ") || padded.contains(" " + entry + "s ") ||
            padded.contains(" " + entry + "es ")
    }

    private static func matches(_ pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private static let titleWords: [ItemType: [String]] = [
        .shopping: ["grocery", "groceries", "shopping", "supermarket", "food shop", "hardware store"],
        .packing: ["packing", "pack", "trip", "holiday", "vacation", "suitcase"],
        .medicine: ["medicine", "meds", "medication", "pill", "tablet", "vitamin", "supplement", "prescription",
                    "antibiotic", "inhaler"],
        .personalCare: ["skincare", "skin care", "face wash", "facial", "grooming", "teeth", "haircare", "hair care",
                        "self care"],
        .workout: ["workout", "gym", "training", "exercise", "leg day", "push day", "run plan"],
        .chores: ["chores", "chore", "cleaning", "housework", "tidy", "tidying"]
    ]

    private static let phrasing: [ItemType: String] = [
        .medicine: #"\btake\b|\b(?:once|twice|[0-9]+\s+times|(?:two|three|four)\s+times)\s+(?:a|per)\s+day\b|\bfor\s+(?:a|[0-9]+|one|two|three|four|five|six|seven|eight|nine|ten)\s+(?:days?|weeks?)\b|\bwith\s+food\b|\b[0-9]+(?:\.[0-9]+)?\s*(?:mg|mcg|ml|iu|tablets?|capsules?|pills?|drops?|puffs?)\b"#,
        .packing: #"\bpack\b|\bfor\s+(?:the|my|our)\s+trip\b"#,
        .shopping: #"\b(?:buy|get|pick\s+up)\b|\bfrom\s+the\s+(?:store|shop|supermarket)\b"#,
        .workout: #"\b[0-9]+\s+(?:sets|reps)\b|\b[0-9]+\s*[x×]\s*[0-9]+\b"#,
        .chores: #"\bclean\b|\bwash\s+the\b|\btake\s+out\b"#
    ]

    private static let medicineSuffixes = ["cillin", "mycin", "cycline", "pril", "sartan", "olol", "statin",
                                           "prazole", "azole", "dronate"]

    /// The supplements part of the Medicine lexicon. A routine of only these is named "Vitamins".
    private static let supplements = [
        "vitamin", "multivitamin", "omega 3", "magnesium", "iron", "zinc", "probiotic", "melatonin", "fish oil",
        "calcium", "folic acid", "b12", "biotin", "collagen", "turmeric", "glucosamine", "cod liver oil",
        "electrolyte", "vitamin d", "vitamin c"
    ]

    // A first version of each lexicon, kept short enough to read; more entries are data plus tests.
    private static let lexicon: [ItemType: [String]] = [
        .shopping: [
            "milk", "egg", "bread", "banana", "apple", "orange", "lemon", "lime", "avocado", "tomato", "potato",
            "onion", "garlic", "carrot", "cucumber", "lettuce", "spinach", "broccoli", "pepper", "mushroom",
            "berries", "strawberries", "blueberries", "raspberries", "grape", "pear", "peach", "melon", "butter",
            "cheese", "yogurt", "yoghurt", "cream", "sour cream", "chicken", "beef", "pork", "mince", "bacon", "ham",
            "sausage", "fish", "salmon", "tuna", "shrimp", "prawn", "rice", "pasta", "noodle", "flour", "sugar",
            "salt", "olive oil", "vinegar", "cereal", "oats", "granola", "coffee", "tea", "juice", "sparkling water",
            "soda", "beer", "wine", "chocolate", "biscuit", "cookie", "cracker", "chips", "crisps", "nut",
            "peanut butter", "jam", "honey", "ketchup", "mayo", "mayonnaise", "mustard", "soup", "bean", "lentil",
            "chickpea", "tofu", "hummus", "bagel", "tortilla", "wrap", "cake", "ice cream", "pea", "corn", "celery",
            "zucchini", "courgette", "aubergine", "eggplant", "cabbage", "kale", "basil", "parsley", "coriander",
            "cilantro", "ginger", "stock", "broth", "yeast", "toilet paper", "paper towel", "kitchen roll",
            "dish soap", "washing up liquid", "detergent", "bin bag", "trash bag", "battery", "batteries",
            "light bulb", "tape", "foil", "cling film", "sponge", "tissue", "nappies", "diaper", "pet food",
            "cat food", "dog food", "water", "bread roll", "baguette", "sourdough", "oat milk", "almond milk",
            "soy milk", "soya milk", "cream cheese", "mozzarella", "parmesan", "cheddar", "cottage cheese", "feta",
            "quinoa", "couscous", "barley", "brown rice", "spaghetti", "penne", "lasagna", "lasagne", "ramen",
            "sardine", "cod", "turkey", "lamb", "steak", "cauliflower", "asparagus", "leek", "beetroot", "radish",
            "pumpkin", "squash", "sweet potato", "mango", "pineapple", "kiwi", "cherry", "cherries", "plum",
            "watermelon", "grapefruit", "raisins", "almond", "walnut", "cashew", "pistachio", "peanut", "honeydew",
            "baking powder", "baking soda", "cocoa", "vanilla", "cinnamon", "cumin", "paprika", "oregano", "thyme",
            "chilli", "chili", "soy sauce", "pesto", "tomato paste", "coconut milk", "hummous", "dishwasher tablets",
            "garbage bags", "trash bags", "bin liners", "aluminium foil", "aluminum foil", "laundry detergent"
        ],
        .packing: [
            "passport", "charger", "phone charger", "adapter", "travel adapter", "plug adapter", "toothbrush",
            "toothpaste", "swimsuit", "swimming costume", "bathing suit", "swim shorts", "sock", "underwear",
            "pyjamas", "pajamas", "sunglasses", "boarding pass", "ticket", "visa", "headphones", "earphones",
            "earbuds", "laptop", "jacket", "raincoat", "umbrella", "hat", "sandal", "flip flops", "hiking boots",
            "beach towel", "travel pillow", "neck pillow", "luggage", "wallet", "camera", "power bank",
            "toiletries", "shorts", "t shirt", "jeans", "swimwear", "snorkel", "guidebook", "travel insurance",
            "visa documents", "itinerary", "flight confirmation", "hotel booking", "neck cushion",
            "luggage tag", "packing cube", "carry on", "backpack", "rucksack", "duffel bag", "daypack", "money belt",
            "travel wallet", "passport cover", "currency", "cash", "credit card", "driving licence", "driver s license",
            "swimming trunks", "bikini", "swim goggles", "goggles", "sun hat", "beach bag", "beach sandals",
            "walking shoes", "trainers", "sneakers", "boots", "trousers", "pants", "shirt", "dress", "skirt", "sweater",
            "jumper", "hoodie", "coat", "gloves", "scarf", "belt", "bra", "sleepwear", "nightwear", "slippers",
            "sleep mask", "earplugs", "ear plugs", "travel plug", "adaptor", "power adapter", "usb cable", "charging cable",
            "portable charger", "battery pack", "camera charger", "memory card", "e reader", "toiletry bag", "wash bag",
            "razor", "hairbrush", "comb", "travel towel", "water bottle", "insect repellent", "first aid kit"
        ],
        .medicine: [
            "tablet", "capsule", "pill", "drops", "eye drops", "ear drops", "inhaler", "nasal spray", "spray",
            "patch", "injection", "dose", "mg", "mcg", "ml", "iu", "vitamin", "multivitamin", "omega 3",
            "magnesium", "iron", "zinc", "probiotic", "melatonin", "fish oil", "calcium", "folic acid", "b12",
            "biotin", "collagen", "turmeric", "glucosamine", "cod liver oil", "electrolyte", "antibiotic",
            "antihistamine", "ibuprofen", "paracetamol", "acetaminophen", "aspirin", "naproxen", "codeine",
            "tramadol", "morphine", "metformin", "insulin", "levothyroxine", "thyroxine", "amlodipine",
            "ranitidine", "famotidine", "sertraline", "fluoxetine", "citalopram", "escitalopram", "paroxetine",
            "venlafaxine", "duloxetine", "bupropion", "mirtazapine", "trazodone", "amitriptyline", "gabapentin",
            "pregabalin", "prednisone", "prednisolone", "hydrocortisone", "cetirizine", "loratadine",
            "fexofenadine", "salbutamol", "albuterol", "montelukast", "warfarin", "apixaban", "rivaroxaban",
            "clopidogrel", "furosemide", "hydrochlorothiazide", "spironolactone", "levetiracetam", "lamotrigine",
            "valproate", "lithium", "methotrexate", "allopurinol", "colchicine", "ciprofloxacin", "nitrofurantoin",
            "finasteride", "tamsulosin", "sildenafil", "estradiol", "progesterone", "methylphenidate",
            "semaglutide", "tirzepatide", "dulaglutide", "liraglutide", "glipizide", "glimepiride", "gliclazide",
            "empagliflozin", "dapagliflozin", "sitagliptin", "pioglitazone", "glucagon", "bisoprolol", "carvedilol",
            "nifedipine", "diltiazem", "verapamil", "clonidine", "digoxin", "clonazepam", "alprazolam", "lorazepam",
            "diazepam", "zolpidem", "hydroxyzine", "buspirone", "aripiprazole", "quetiapine", "risperidone",
            "olanzapine", "doxepin", "propranolol", "lisdexamfetamine", "atomoxetine", "oxcarbazepine", "topiramate",
            "carbamazepine", "baclofen", "cyclobenzaprine", "meloxicam", "diclofenac", "celecoxib", "oxycodone",
            "dexamethasone", "methylprednisolone", "fluticasone", "budesonide", "tiotropium",
            "diphenhydramine", "epinephrine", "adrenaline", "cephalexin", "cefalexin", "clindamycin", "trimethoprim",
            "sulfamethoxazole", "acyclovir", "aciclovir", "valaciclovir", "valacyclovir", "oseltamivir", "ondansetron",
            "docusate", "lactulose", "senna", "loperamide", "folate", "thiamine", "cyanocobalamin", "cholecalciferol"
        ],
        .personalCare: [
            "cleanser", "cleanse", "toner", "serum", "moisturizer", "moisturiser", "moisturize", "moisturise",
            "sunscreen", "spf", "retinol", "retinoid", "eye cream", "night cream", "face cream", "cream", "floss",
            "mouthwash", "brush teeth", "brush my teeth", "teeth", "shave", "makeup remover", "make up remover",
            "conditioner", "shampoo", "hair mask", "face mask", "sheet mask", "exfoliate", "exfoliator",
            "wash face", "wash my face", "face wash", "lip balm", "deodorant", "lotion", "body lotion",
            "micellar water", "cleansing oil", "face oil", "hair oil", "hyaluronic acid", "niacinamide", "skincare"
        ],
        .workout: [
            "squat", "push up", "pushup", "press up", "plank", "lunge", "deadlift", "bench press", "rep", "sets",
            "warm up", "cool down", "stretch", "stretching", "run", "running", "jog", "jogging", "km", "mile",
            "pull up", "pullup", "chin up", "burpee", "crunch", "sit up", "situp", "yoga", "pilates", "cardio",
            "rowing", "bicep curl", "curl", "shoulder press", "overhead press", "leg press", "calf raise",
            "hip thrust", "kettlebell", "dumbbell", "barbell", "treadmill", "cycling", "swim", "swimming", "hiit",
            "abs", "mobility", "foam roll", "jump rope", "jumping jacks"
        ],
        .chores: [
            "vacuum", "hoover", "laundry", "dishes", "dishwasher", "bin", "bins", "trash", "rubbish", "recycling",
            "mop", "dust", "dusting", "wipe", "change the sheets", "change sheets", "clean the bathroom",
            "clean the kitchen", "iron", "ironing", "sweep", "tidy", "declutter", "fold laundry", "fold clothes",
            "wash the car", "mow the lawn", "mow", "water the plants", "water plants", "take out the trash",
            "empty the dishwasher", "clean the fridge", "scrub", "make the bed", "washing up", "clean the windows"
        ]
    ]
}
