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
    var tagNames: [String] = []
}

struct CaptureParser {
    let calendar: Calendar
    let today: Date
    let week: PlanningWeek
    let defaultDay: Date?
    let defaultKind: EntryKind
    let category: Category
    var defaultTags: [String] = []
    var knownTags: [String] = []

    private let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    private var dayPattern: String {
        let names = (["today", "tomorrow"] + weekdays)
            .map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        return #"\b(?:(on)\s+)?("# + names + #"|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#
    }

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

    private struct Clause {
        var content: NSRange
        var kind: EntryKind
        var tags: [String]
    }

    private let actionPattern = #"(?:(?:save\s+)?(?:an?\s+)?idea\s+(?:for|about|to)\b|(?:buy|book|call|check|clean|collect|create|confirm|contact|deliver|design|discuss|draft|edit|email|file|finish|fix|follow|get|handle|look|make|meet|order|organize|pay|pick|plan|prepare|publish|read|research|review|schedule|send|set|ship|submit|take|test|update|visit|write)\b)"#

    private func clauses(in input: String) -> [Clause] {
        let text = input as NSString
        let breaks = matches(#"[;\n]+\s*|(?<!\b[ap]\.m\.)(?<=[.!?])\s+|(?<=\s)(?=then\s+for\s+)"#, in: input)
        var groups: [NSRange] = []
        var start = 0
        for boundary in breaks.map(\.range) + [NSRange(location: text.length, length: 0)] {
            if boundary.location > start {
                groups.append(NSRange(location: start, length: boundary.location - start))
            }
            start = NSMaxRange(boundary)
        }

        var carry: [String] = []
        return groups.flatMap { group -> [Clause] in
            var body = group
            var raw = text.substring(with: body)
            var assigned: [String]?
            var kind = defaultKind
            let previous = carry

            func trimPrefix(_ length: Int) {
                body = NSRange(location: body.location + length, length: body.length - length)
                raw = text.substring(with: body)
            }
            if let lead = matches(#"^\s*(?:then|also)\b[,\s]*"#, in: raw).first { trimPrefix(NSMaxRange(lead.range)) }
            if let lead = matches(#"^\s*(?:save\s+)?(?:an?\s+)?idea\s+for\s+([^:;!?.,]+)\s*:\s*"#, in: raw).first,
               let tag = capture(1, lead, raw) {
                assigned = splitTagNames(tag)
                kind = .idea
                trimPrefix(NSMaxRange(lead.range))
            } else if let lead = matches(#"^\s*(?:this(?: one)? is\s+)?for\s+([^,:;!?.]+?)(?:\s*[:,]\s*|\s+(?=(?:i|we)\s+(?:need|have|want)\s+to\b))"#, in: raw).first,
                      let tag = capture(1, lead, raw) {
                assigned = splitTagNames(tag)
                trimPrefix(NSMaxRange(lead.range))
            }

            if let phrase = matches(#"(?:,\s*)?\s+(?:tag(?:ged)?\s+(?:this|these|it)\s+as|tags?\s*:)\s*([^.!?]+)[.!?]?$"#, in: raw).first,
               let name = capture(1, phrase, raw) {
                assigned = splitTagNames(name)
                body.length = phrase.range.location
                raw = text.substring(with: body)
            } else if assigned == nil,
                      let suffix = matches(#"\s+for\s+([\p{L}][\p{L}\p{N}'’& -]{0,50})[.!?]?$"#, in: raw).last,
                      let name = capture(1, suffix, raw), isLikelyTag(name) {
                assigned = splitTagNames(name)
                body.length = suffix.range.location
                raw = text.substring(with: body)
            }

            let scope = assigned ?? defaultTags
            let split = matches(#"(?:,\s*(?:and\s+)?|\s+and\s+)(?="# + actionPattern + ")", in: raw)
            var pieces: [Clause] = []
            var position = 0
            let local = raw as NSString
            for boundary in split.map(\.range) + [NSRange(location: local.length, length: 0)] {
                guard boundary.location >= position else { continue }
                let range = NSRange(location: position, length: boundary.location - position)
                let partial = local.substring(with: range)
                let clean = removingLead(partial)
                if boundary.location < local.length, clean.text.split(whereSeparator: \.isWhitespace).count < 2 {
                    continue
                }
                let itemKind = clean.idea ? .idea : kind
                let inherited = itemKind == .idea && assigned == nil && !previous.isEmpty ? previous : scope
                let offset = body.location + position + clean.removed
                let length = (clean.text as NSString).length
                if length > 0 {
                    let inferred = inherited.isEmpty && assigned == nil ? mentionedProject(in: clean.text).map { [$0] } ?? [] : []
                    pieces.append(Clause(content: NSRange(location: offset, length: length), kind: itemKind,
                                         tags: inherited.isEmpty ? inferred : inherited))
                }
                position = NSMaxRange(boundary)
            }
            // A follow-on idea can refer to the preceding group. A fresh task
            // without a group uses only the visible default.
            carry = assigned ?? (pieces.allSatisfy { $0.kind == .idea } ? previous : [])
            return pieces
        }
    }

    private func removingLead(_ text: String) -> (text: String, removed: Int, idea: Bool) {
        let body = text as NSString
        let lead = matches(#"^\s*(?:(?:i|we)\s+(?:need|have|want)\s+to\s+)?"#, in: text).first?.range.length ?? 0
        let rest = body.substring(from: lead)
        let idea = matches(#"^(?:save\s+)?(?:an?\s+)?idea\s+(?:for|about|to)\s+(?:(?:a|an)\s+)?"#, in: rest).first
        let removed = lead + (idea?.range.length ?? 0)
        return (body.substring(from: removed), removed, idea != nil)
    }

    private func mentionedProject(in text: String) -> String? {
        let generic = ["work", "family", "personal", "school", "errands", "calls", "shopping"]
        let names = knownTags.filter { !generic.contains(tagKey($0)) }.sorted { $0.count > $1.count }
        return names.first { name in
            let project = NSRegularExpression.escapedPattern(for: name)
            let prefix = #"^(?:review|fix|update|check|test|open|redesign)\s+(?:the\s+)?"#
            let suffix = #"(?:['’]s\b|\s+(?:app|home\s?page|website|site|logo|onboarding|signup|dashboard|landing page)\b)"#
            return !matches(prefix + project + suffix, in: text).isEmpty
        }
    }

    private func isLikelyTag(_ name: String) -> Bool {
        let key = tagKey(name)
        let normal = key.hasPrefix("the ") ? String(key.dropFirst(4)) : key
        let established = knownTags.contains { tagKey($0) == key || normal == tagKey($0) + " app" }
        if established || ["work", "family", "personal", "school", "errands", "calls", "shopping"].contains(key) { return true }
        guard !key.hasPrefix("a "), !key.hasPrefix("an "), !key.hasPrefix("the "),
              !key.hasPrefix("this "), !key.hasPrefix("next "), !key.contains(" and "),
              key.count <= 40, !key.isEmpty else { return false }
        return name.trimmingCharacters(in: .whitespaces).first?.isUppercase == true
    }

    func drafts(from text: String, ignoring ignored: Set<NSRange> = []) -> [CaptureDraft] {
        let source = text as NSString
        return clauses(in: text).compactMap { clause in
            let part = source.substring(with: clause.content)
            let buffer = NSMutableString(string: part)
            var day = clause.kind == .plan ? defaultDay : nil
            var minutes: Int?
            var ambiguous = false
            if clause.kind == .plan {
                let active = tokens(in: part).filter {
                    !ignored.contains(NSRange(location: clause.content.location + $0.id.location, length: $0.id.length))
                }
                for token in active.sorted(by: { $0.id.location > $1.id.location }) {
                    switch token.value {
                    case .day(let date): day = date
                    case .time(let time, let needsChoice):
                        minutes = time
                        ambiguous = needsChoice
                    }
                    buffer.deleteCharacters(in: token.id)
                }
            }
            let title = (buffer as String)
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
                .trimmingCharacters(in: CharacterSet(charactersIn: clause.kind == .idea ? " ,;" : " ,;.!?"))
            guard !title.isEmpty else { return nil }
            let display = clause.kind == .plan ? title.prefix(1).uppercased() + String(title.dropFirst()) : title
            return CaptureDraft(kind: clause.kind, title: display, day: day, minutes: minutes,
                                ambiguousTime: ambiguous, category: category, tagNames: clause.tags)
        }
    }

    func visibleTokens(in text: String) -> [CaptureToken] {
        let source = text as NSString
        return clauses(in: text).flatMap { clause -> [CaptureToken] in
            guard clause.kind == .plan else { return [] }
            return tokens(in: source.substring(with: clause.content)).map { token in
                CaptureToken(id: NSRange(location: clause.content.location + token.id.location, length: token.id.length),
                             value: token.value)
            }
        }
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


func tagKey(_ name: String) -> String {
    name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
}

func splitTagNames(_ names: String) -> [String] {
    let separator = try? NSRegularExpression(pattern: #",\s*(?:and\s+)?|\s+and\s+"#, options: .caseInsensitive)
    let separated = separator?.stringByReplacingMatches(
        in: names, range: NSRange(names.startIndex..., in: names), withTemplate: "\n"
    ) ?? names
    var seen: Set<String> = []
    return separated.components(separatedBy: .newlines).compactMap { part in
        let name = part.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?\"“”")))
        guard !name.isEmpty, name.count <= 50, seen.insert(tagKey(name)).inserted else { return nil }
        return name
    }
}

enum OrganizationCommand {
    enum Target { case recent(Int?, EntryKind?), single, named(String) }
    enum Change { case add, remove, replace }
    case relationship(child: String, parent: String)
    case alias(name: String, tag: String)
    case tags([String], Change, Target)
    case show(String, advice: String? = nil)
    case clarification(String)

    static func parse(_ input: String) -> Self? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?")))
        func groups(_ pattern: String) -> [String]? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
                  let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
            return (1..<match.numberOfRanges).map { index in
                Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
            }
        }
        if let parts = groups(#"^(?:remember\s+that\s+)?(.+?)\s+is\s+(?:also\s+called|also\s+known\s+as)\s+(.+)$"#) {
            return .alias(name: parts[1], tag: parts[0])
        }
        if let parts = groups(#"^(?:this task|this idea|this one|that one)\s+(?:belongs\s+(?:to|under)|is\s+for)\s+(.+)$"#) {
            return .tags(splitTagNames(parts[0]), .replace, .single)
        }
        if let parts = groups(#"^(?:remember\s+that\s+|anything\s+for\s+)?(.+?)\s+(?:belongs\s+(?:to|under)|is\s+under)\s+(.+)$"#),
           !["this task", "this idea", "that one", "this one"].contains(tagKey(parts[0])) {
            return .relationship(child: parts[0], parent: parts[1])
        }
        if let parts = groups(#"^(?:remember\s+that\s+)?(.+?)\s+is\s+(?:one\s+of\s+my\s+|my\s+|a\s+)?(work|family|personal|school)(?:\s+projects?)?$"#) {
            return .relationship(child: parts[0], parent: parts[1])
        }
        if let parts = groups(#"^(?:all\s+of\s+)?those(?:\s+last)?(?:\s+(\d+|one|two|three|four|five|six|seven|eight|nine|ten))?(?:\s+(tasks|items|ideas))?\s+(?:are|were)\s+(?:all\s+)?for\s+(.+)$"#) {
            let small = ["one","two","three","four","five","six","seven","eight","nine","ten"]
            let count = Int(parts[0]) ?? small.firstIndex(of: parts[0].lowercased()).map { $0 + 1 }
            let type = parts[1].lowercased()
            let kind: EntryKind? = type == "tasks" ? .plan : type == "ideas" ? .idea : nil
            return .tags(splitTagNames(parts[2]), .replace, .recent(count, kind))
        }
        if let parts = groups(#"^(?:tag\s+(?:this|that|this task|that one)\s+as|add\s+tags?\s+)\s+(.+)$"#) {
            return .tags(splitTagNames(parts[0]), .add, .single)
        }
        if let parts = groups(#"^add\s+(.+?)\s+to\s+(?:that one|this one|it)(?:\s+too)?$"#) {
            return .tags(splitTagNames(parts[0]), .add, .single)
        }
        if let parts = groups(#"^move\s+(?:the\s+)?(.+?)\s+to\s+(.+)$"#) {
            if groups(#"\s+to\s+(?:today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|next\b.+|[0-9]{4}-[0-9]{2}-[0-9]{2})$"#) != nil {
                return .clarification("Open that task to change its planned day.")
            }
            return .tags(splitTagNames(parts[1]), .replace, .named(parts[0]))
        }
        if let parts = groups(#"^remove\s+(?:the\s+)?(.+?)(?:\s+tag)?\s+from\s+(?:the\s+)?(.+)$"#) {
            return .tags(splitTagNames(parts[0]), .remove, .named(parts[1]))
        }
        if let parts = groups(#"^i (?:have|only have) \d+ minutes[,.;]?\s+what could i (?:get done|do) for\s+(.+)$"#) {
            return .show(parts[0], advice: "Weekplan doesn’t have duration estimates yet. Check the open tasks in this tag and your full schedule.")
        }
        if let parts = groups(#"^what (.+?) (?:stuff|tasks) do i need to handle(?: before .+)?$"#) {
            return .show(parts[0], advice: "Check the planned days and unscheduled tasks in this tag.")
        }
        if let parts = groups(#"^i want to focus more on\s+(.+?)(?:\s+this week)?$"#) {
            return .show(parts[0])
        }
        if let parts = groups(#"^help me plan(?: my)?\s+(.+?)\s+tasks(?:\s+for)?\s+this week$"#) {
            return .show(parts[0], advice: "Use the week and Unscheduled views to choose a day. The time editor still shows every timed item.")
        }
        if let parts = groups(#"^(?:show\s+me\s+(?:everything|what|my tasks|my ideas)(?:\s+[^.!?]*?)?\s+for|help\s+me\s+plan(?:\s+my)?|what\s+.+?\s+stuff\s+do\s+i\s+need\s+to\s+handle\s+for)\s+(.+?)(?:\s+tasks)?(?:\s+this\s+week)?$"#) {
            return .show(parts[0])
        }
        return nil
    }
}
