import Foundation

enum Category: String, CaseIterable, Identifiable, Codable {
    case places = "Places", projects = "Projects", learn = "Learn", home = "Home"
    var id: Self { self }
}

enum EntryKind: String, CaseIterable, Identifiable, Codable {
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
    enum Value { case day(Date), deadline(Date), time(Int, ambiguous: Bool) }
    let id: NSRange
    let value: Value
}

struct CaptureDraft: Identifiable, Codable, Equatable {
    let id: UUID
    var kind: EntryKind
    var title: String
    var day: Date?
    var minutes: Int?
    var ambiguousTime: Bool
    var category: Category
    var tagNames: [String]
    var deadline: Date?
    var routine: RoutineSpec?
    var routineIssues: [RoutineCaptureIssue]
    var requiresTaskRepeatChoice: Bool
    /// What sort of routine or list this is, when Slate recognised one or the person chose one.
    var itemType: ItemType?
    var itemTypeSource: TypeSource?
    /// nil means the routine notifies only at its clock times.
    var routineNotify: RoutineNotifyChoice?

    init(id: UUID = UUID(), kind: EntryKind, title: String, day: Date? = nil, minutes: Int? = nil,
         ambiguousTime: Bool = false, category: Category = .projects, tagNames: [String] = [],
         deadline: Date? = nil, routine: RoutineSpec? = nil, routineIssues: [RoutineCaptureIssue] = [],
         requiresTaskRepeatChoice: Bool = false, itemType: ItemType? = nil, itemTypeSource: TypeSource? = nil,
         routineNotify: RoutineNotifyChoice? = nil) {
        self.id = id
        self.kind = kind
        self.title = title
        self.day = day
        self.minutes = minutes
        self.ambiguousTime = ambiguousTime
        self.category = category
        self.tagNames = tagNames
        self.deadline = deadline
        self.routine = routine
        self.routineIssues = routineIssues
        self.requiresTaskRepeatChoice = requiresTaskRepeatChoice
        self.itemType = itemType
        self.itemTypeSource = itemTypeSource
        self.routineNotify = routineNotify
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try fields.decode(EntryKind.self, forKey: .kind)
        title = try fields.decode(String.self, forKey: .title)
        day = try fields.decodeIfPresent(Date.self, forKey: .day)
        minutes = try fields.decodeIfPresent(Int.self, forKey: .minutes)
        ambiguousTime = try fields.decodeIfPresent(Bool.self, forKey: .ambiguousTime) ?? false
        category = try fields.decodeIfPresent(Category.self, forKey: .category) ?? .projects
        tagNames = try fields.decodeIfPresent([String].self, forKey: .tagNames) ?? []
        deadline = try fields.decodeIfPresent(Date.self, forKey: .deadline)
        routine = try fields.decodeIfPresent(RoutineSpec.self, forKey: .routine)
        routineIssues = try fields.decodeIfPresent([RoutineCaptureIssue].self, forKey: .routineIssues) ?? []
        requiresTaskRepeatChoice = try fields.decodeIfPresent(Bool.self, forKey: .requiresTaskRepeatChoice) ?? false
        itemType = try fields.decodeIfPresent(ItemType.self, forKey: .itemType)
        itemTypeSource = try fields.decodeIfPresent(TypeSource.self, forKey: .itemTypeSource)
        routineNotify = try fields.decodeIfPresent(RoutineNotifyChoice.self, forKey: .routineNotify)
    }

    mutating func continueWithoutReminder() {
        guard routine != nil, routineIssues.contains(.reminder) else { return }
        routineIssues.removeAll { $0 == .reminder }
        var choice = routineNotify ?? RoutineNotifyChoice()
        choice.mode = .off
        choice.followUpMinutes = nil
        routineNotify = choice
    }

    /// Re-evaluate a renamed draft once, with the same remembered choices as capture.
    mutating func refreshRoutineType(memory: ItemTypeMemory) {
        guard var spec = routine else { return }
        spec.title = title
        routine = spec
        guard itemTypeSource != .person else { return }
        let newType = TypeRecognizer.recogniseRoutine(spec, memory: memory).type
        guard newType != itemType else { return }
        let choice = routineNotify ?? RoutineNotifyChoice.defaults(for: itemType)
        routineNotify = choice.adjusted(from: itemType, to: newType)
        itemType = newType
        itemTypeSource = newType == nil ? nil : .recognised
    }

    var canApprove: Bool {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        if var routine {
            guard routineIssues.isEmpty else { return false }
            routine.title = title
            do { try routine.validate() }
            catch { return false }
            return true
        }
        return kind != .plan || (!requiresTaskRepeatChoice && !ambiguousTime && (minutes == nil || day != nil))
    }
}

enum DraftCorrectionResult {
    case applied([CaptureDraft], approvedIDs: [UUID])
    case clarification(String)
    case unrecognized
}

struct CaptureParser {
    let calendar: Calendar
    let today: Date
    let week: PlanningWeek
    var defaultDay: Date?
    let defaultKind: EntryKind
    let category: Category
    var defaultTags: [String] = []
    var knownTags: [String] = []
    /// Types the person set before, so the same name gets the same type again.
    var typeMemory: ItemTypeMemory = ItemTypeMemory()

    private let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    private var dayPattern: String {
        let names = (["today", "tomorrow"] + weekdays)
            .map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        return #"\b(?:(on)\s+)?("# + names + #"|[0-9]{4}-[0-9]{2}-[0-9]{2})\b"#
    }

    private enum DateRole: Equatable { case planned, deadline, unresolved }

    private struct DatePhrase {
        let word: String
        let range: NSRange
        let role: DateRole
    }

    private func datePhrases(in text: String) -> [DatePhrase] {
        let source = text as NSString
        var phrases: [DatePhrase] = []
        for match in matches(dayPattern, in: text) {
            guard let word = capture(2, match, text) else { continue }
            let prefix = source.substring(to: match.range.location)
            let deadline = matches(#"(?:(?:,\s*|\s+)(?:(?:but|and)\s+)?)?\b(?:due(?:\s+(?:by|before|on))?|by|before|(?:with\s+(?:a\s+)?deadline(?:\s+of)?|deadline(?:\s+(?:is|of|on))?))\s*$"#, in: prefix).last
            let qualified = !matches(#"\b(?:next|last)\s*$"#, in: prefix).isEmpty
            var range = deadline.map { NSUnionRange($0.range, match.range) } ?? match.range
            var role: DateRole = qualified ? .unresolved : deadline == nil ? .planned : .deadline
            if let preceding = phrases.last, deadline == nil, !qualified {
                let end = NSMaxRange(preceding.range)
                if preceding.role != .unresolved, end <= range.location {
                    let gap = source.substring(with: NSRange(location: end, length: range.location - end))
                    if !matches(#"^\s*[,—–-]?\s*(?:actually|sorry|make\s+that|no(?:,?\s+wait)?)\s*[:,—–-]?\s*$"#, in: gap).isEmpty {
                        range = NSUnionRange(preceding.range, range)
                        role = preceding.role
                        phrases.removeLast()
                    }
                }
            }
            phrases.append(DatePhrase(word: word, range: range, role: role))
        }
        return phrases
    }

    func tokens(in text: String) -> [CaptureToken] {
        let dates = datePhrases(in: text)
        var tokens: [CaptureToken] = []
        for role: DateRole in [.planned, .deadline] {
            if let phrase = dates.first(where: { $0.role == role }),
               let date = permittedDay(phrase.word) {
                tokens.append(CaptureToken(id: phrase.range, value: role == .deadline ? .deadline(date) : .day(date)))
            }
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
        return tokens.sorted(by: { $0.id.location < $1.id.location })
    }

    private struct Clause {
        var content: NSRange
        var kind: EntryKind
        var tags: [String]
        var explicitIdea: Bool
    }

    private let actionPattern = #"(?:(?:save\s+)?(?:an?\s+)?idea\s+(?:for|about|to)\b|(?:also\s+)?add\s+(?:an?\s+)?(?:daily\s+|weekly\s+|routine\b)|(?:buy|book|call|check|clean|collect|create|confirm|contact|deliver|design|discuss|draft|edit|email|file|finish|fix|follow|get|handle|look|make|meet|order|organize|pay|pick|plan|prepare|publish|read|research|review|schedule|send|set|ship|submit|take|test|update|visit|write)\b)"#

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
            var explicitIdea = false
            let previous = carry

            func trimPrefix(_ length: Int) {
                body = NSRange(location: body.location + length, length: body.length - length)
                raw = text.substring(with: body)
            }
            if let lead = matches(#"^\s*(?:then|also)\b[,\s]*"#, in: raw).first { trimPrefix(NSMaxRange(lead.range)) }
            if let lead = taggedIdeaLead(in: raw) {
                assigned = lead.tags
                kind = .idea
                explicitIdea = true
                trimPrefix(lead.length)
            } else if let lead = matches(#"^\s*(?:this(?: one)? is\s+)?for\s+([^,:;!?.]+?)(?:\s*[:,]\s*|\s+(?=(?:i|we)\s+(?:need|have|want)\s+to\b))"#, in: raw).first,
                      let tag = capture(1, lead, raw) {
                assigned = splitTagNames(tag)
                trimPrefix(NSMaxRange(lead.range))
            } else if let lead = knownTagLead(in: raw) {
                assigned = [lead.name]
                trimPrefix(lead.length)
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
            let startsRoutine = !explicitIdea && RoutineCapture.isLeadingSchedule(raw)
            let split = startsRoutine ? [] : matches(#"(?:,\s*(?:and\s+)?|\s+and\s+)(?="# + actionPattern + ")", in: raw)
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
                let inherited = clean.tags ?? (itemKind == .idea && assigned == nil && !previous.isEmpty ? previous : scope)
                let offset = body.location + position + clean.removed
                let length = (clean.text as NSString).length
                if length > 0 {
                    let inferred = inherited.isEmpty && assigned == nil ? mentionedProject(in: clean.text).map { [$0] } ?? [] : []
                    pieces.append(Clause(content: NSRange(location: offset, length: length), kind: itemKind,
                                         tags: inherited.isEmpty ? inferred : inherited,
                                         explicitIdea: explicitIdea || clean.idea))
                }
                position = NSMaxRange(boundary)
            }
            // A follow-on idea can refer to the preceding group. A fresh task
            // without a group uses only the visible default.
            carry = assigned ?? (pieces.allSatisfy { $0.kind == .idea } ? previous : [])
            return pieces
        }
    }

    private func knownTagLead(in text: String) -> (name: String, length: Int)? {
        for name in knownTags.sorted(by: { $0.count > $1.count }) {
            let tag = NSRegularExpression.escapedPattern(for: name)
            if let match = matches(#"^\s*for\s+"# + tag + #"\s+(?="# + actionPattern + ")", in: text).first {
                return (name, NSMaxRange(match.range))
            }
        }
        return nil
    }

    private func taggedIdeaLead(in text: String) -> (length: Int, tags: [String])? {
        let start = #"^\s*(?:save\s+)?(?:an?\s+)?idea\s+for\s+"#
        if let match = matches(start + #"([^:;!?]+?)\s*:\s*"#, in: text).first,
           let name = capture(1, match, text) {
            let tags = splitTagNames(name)
            return tags.isEmpty ? nil : (match.range.length, tags)
        }
        guard let match = matches(start + #"([^:;!?.,]+?)\s+about\s+"#, in: text).first,
              let name = capture(1, match, text),
              !["a ", "an ", "the "].contains(where: { tagKey(name).hasPrefix($0) }) else { return nil }
        let tags = splitTagNames(name)
        return tags.isEmpty ? nil : (match.range.length, tags)
    }

    private func removingLead(_ text: String) -> (text: String, removed: Int, idea: Bool, tags: [String]?) {
        let body = text as NSString
        let lead = matches(#"^\s*(?:(?:i|we)\s+(?:need|have|want)\s+to\s+)?"#, in: text).first?.range.length ?? 0
        let rest = body.substring(from: lead)
        if let tagged = taggedIdeaLead(in: rest) {
            let removed = lead + tagged.length
            return (body.substring(from: removed), removed, true, tagged.tags)
        }
        let idea = matches(#"^(?:save\s+)?(?:an?\s+)?idea\s+(?:for|about|to)\s+(?:(?:a|an)\s+)?"#, in: rest).first
        let removed = lead + (idea?.range.length ?? 0)
        return (body.substring(from: removed), removed, idea != nil, nil)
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
            if !clause.explicitIdea {
                guard !RoutineCapture.isExistingItemRequest(part) else { return nil }
                if let routine = capturedRoutine(in: part) {
                    return CaptureDraft(kind: .plan, title: routine.title, category: category,
                                        tagNames: clause.tags, routine: routine.spec, routineIssues: routine.issues,
                                        itemType: routine.type, itemTypeSource: routine.type == nil ? nil : .recognised,
                                        routineNotify: routine.notify)
                }
                if RoutineCapture.requiresTaskRepeatChoice(part) {
                    let phrase = part.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,!?;")))
                    guard !phrase.isEmpty else { return nil }
                    return CaptureDraft(kind: .plan, title: phrase.prefix(1).uppercased() + String(phrase.dropFirst()),
                                        category: category, tagNames: clause.tags, requiresTaskRepeatChoice: true)
                }
            }
            let buffer = NSMutableString(string: part)
            var day = clause.kind == .plan ? defaultDay : nil
            var deadline: Date?
            var minutes: Int?
            var ambiguous = false
            if clause.kind == .plan {
                let active = tokens(in: part).filter {
                    !ignored.contains(NSRange(location: clause.content.location + $0.id.location, length: $0.id.length))
                }
                for token in active.sorted(by: { $0.id.location > $1.id.location }) {
                    switch token.value {
                    case .day(let date): day = date
                    case .deadline(let date): deadline = date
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
                                ambiguousTime: ambiguous, category: category, tagNames: clause.tags,
                                deadline: deadline)
        }
    }

    private func capturedRoutine(in text: String) -> RoutineCapture? {
        RoutineCapture.parse(text, today: today, calendar: calendar, resolveDay: permittedDay, memory: typeMemory)
    }

    func containsExistingRoutineRequest(_ text: String) -> Bool {
        let source = text as NSString
        return clauses(in: text).contains { clause in
            !clause.explicitIdea && RoutineCapture.isExistingItemRequest(source.substring(with: clause.content))
        }
    }

    func visibleTokens(in text: String) -> [CaptureToken] {
        let source = text as NSString
        return clauses(in: text).flatMap { clause -> [CaptureToken] in
            let part = source.substring(with: clause.content)
            guard clause.kind == .plan, capturedRoutine(in: part) == nil,
                  !RoutineCapture.isExistingItemRequest(part),
                  !RoutineCapture.requiresTaskRepeatChoice(part) else { return [] }
            return tokens(in: part).map { token in
                CaptureToken(id: NSRange(location: clause.content.location + token.id.location, length: token.id.length),
                             value: token.value)
            }
        }
    }

    func hasSlashDate(_ text: String) -> Bool {
        !matches(#"\b[0-9]{1,2}/[0-9]{1,2}(?:/[0-9]{2,4})?\b"#, in: text).isEmpty
    }

    func dateWarning(in text: String) -> String? {
        let source = text as NSString
        for clause in clauses(in: text) where clause.kind == .plan {
            let part = source.substring(with: clause.content)
            if capturedRoutine(in: part) != nil { continue }
            for phrase in datePhrases(in: part) {
                if phrase.role == .unresolved {
                    return "Kept the date wording in the title. You can set a planned day or deadline in Review."
                }
                if let date = resolveDay(phrase.word),
                   let limit = calendar.date(byAdding: .year, value: 1, to: today), date > limit {
                    return "Kept \(phrase.word) in the title because it’s more than a year away."
                }
            }
        }
        return nil
    }

    private enum DraftEdit {
        case tags(String, [String], OrganizationCommand.Change)
        case kind(String, EntryKind)
        case date(String, String, deadline: Bool)
        case routineStep(String, String?, String?)
        case approve(String)
        case append(String)
    }

    /// Applies a correction atomically to the editable drafts. The supplied order
    /// can include already-saved IDs so ordinal references keep their displayed meaning.
    func applyCorrection(_ input: String, to drafts: [CaptureDraft], selectedID: UUID? = nil,
                         referenceOrder: [UUID]? = nil) -> DraftCorrectionResult {
        let clauses = correctionClauses(in: input)
        guard !clauses.isEmpty else { return .unrecognized }
        let commands = clauses.map(parseDraftEdit)
        guard commands.contains(where: { $0 != nil }) else { return .unrecognized }
        guard commands.allSatisfy({ $0 != nil }) else {
            return .clarification("I couldn’t understand one of the changes. Give the item’s title or number and say what to change.")
        }

        var updated = drafts
        var order = referenceOrder ?? drafts.map(\.id)
        var approved: [UUID] = []
        for (edit, alsoApprove) in commands.compactMap({ $0 }) {
            let target: String
            switch edit {
            case .tags(let reference, _, _), .kind(let reference, _),
                 .date(let reference, _, _), .routineStep(let reference, _, _), .approve(let reference):
                target = reference
            case .append(let phrase):
                let newDrafts = self.drafts(from: phrase)
                guard !newDrafts.isEmpty else { return .clarification("What item should I add to this review?") }
                guard !alsoApprove || newDrafts.count == 1 else {
                    return .clarification("Say which new item to add, or review them one at a time.")
                }
                updated.append(contentsOf: newDrafts)
                order.append(contentsOf: newDrafts.map(\.id))
                if alsoApprove { approved.append(newDrafts[0].id) }
                continue
            }

            guard let index = correctionTarget(target, in: updated, selectedID: selectedID, order: order) else {
                return .clarification("Which draft should I change? Use its full title or number, or select it in Review.")
            }
            var draft = updated[index]
            switch edit {
            case .tags(_, let names, let change):
                guard !names.isEmpty else { return .clarification("Which tag should I use?") }
                switch change {
                case .add:
                    let existing = Set(draft.tagNames.map(tagKey))
                    draft.tagNames += names.filter { !existing.contains(tagKey($0)) }
                case .remove:
                    let removing = Set(names.map(tagKey))
                    draft.tagNames.removeAll { removing.contains(tagKey($0)) }
                case .replace:
                    draft.tagNames = names
                }
            case .kind(_, let kind):
                draft.kind = kind
                draft.routine = nil
                draft.routineIssues = []
                draft.routineNotify = nil
                draft.itemType = nil
                draft.itemTypeSource = nil
                if kind == .idea {
                    draft.day = nil
                    draft.deadline = nil
                    draft.minutes = nil
                    draft.ambiguousTime = false
                }
            case .date(_, let word, let isDeadline):
                guard draft.kind == .plan else {
                    return .clarification("“\(draft.title)” is an idea. Change it to a task to set a date.")
                }
                if var routine = draft.routine {
                    guard !isDeadline else {
                        return .clarification("“\(draft.title)” is a routine. Choose a repeat schedule or a first day.")
                    }
                    if let schedule = RoutineCapture.scheduleCorrection(word, routine: routine) {
                        if let rule = schedule.rule { routine.rule = rule }
                        if let slots = schedule.slots {
                            routine.slots = slots
                            let reassigned = routine.keepStepsOnExistingTimes()
                            if let name = reassigned.first {
                                return .clarification("Choose a time for \(name) in the routine editor before removing its time.")
                            }
                        }
                        draft.routine = routine
                        draft.routineIssues = draft.routineIssues.filter {
                            if case .reminder = $0 { return true }
                            if case .clock = $0 { return schedule.slots == nil }
                            return false
                        } + schedule.issues
                        break
                    }
                    guard let day = permittedDay(word) else {
                        return .clarification("Say a first date, weekday schedule, or time for “\(draft.title)”.")
                    }
                    routine.startDay = RoutineDay(day, calendar: calendar)
                    draft.routine = routine
                    break
                }
                guard let date = datePhrases(in: word).first, date.role != .unresolved,
                      date.range.location == 0, NSMaxRange(date.range) == (word as NSString).length,
                      let day = permittedDay(date.word) else {
                    return .clarification("Which date should I use? Say a weekday, today, tomorrow, or an exact date.")
                }
                if isDeadline { draft.deadline = day } else { draft.day = day }
            case .routineStep(_, let previous, let replacement):
                guard var routine = draft.routine else {
                    return .clarification("“\(draft.title)” doesn’t have routine steps.")
                }
                if let previous {
                    let words = referenceWords(previous)
                    let matches = routine.steps.indices.filter { words.isSubset(of: referenceWords(routine.steps[$0].title)) }
                    guard !words.isEmpty, matches.count == 1 else {
                        return .clarification("Which step in “\(draft.title)” did you mean? Use its full name.")
                    }
                    if let replacement {
                        let parsed = RoutineCapture.parsedStep(replacement)
                        routine.steps[matches[0]].title = parsed.title
                        routine.steps[matches[0]].amount = parsed.amount
                    } else {
                        routine.steps.remove(at: matches[0])
                    }
                } else if let replacement {
                    let steps = RoutineCapture.stepNames(in: replacement)
                    guard !steps.isEmpty else { return .clarification("What step should I add?") }
                    routine.steps.append(contentsOf: steps.map { RoutineCapture.parsedStep($0) })
                }
                draft.routine = routine
            case .approve:
                break
            case .append:
                break
            }
            updated[index] = draft
            if alsoApprove { approved.append(draft.id) }
        }
        var seen: Set<UUID> = []
        return .applied(updated, approvedIDs: approved.filter { seen.insert($0).inserted })
    }

    private func correctionClauses(in input: String) -> [String] {
        let source = input as NSString
        let breaks = matches(#"\s*[;\n]+\s*|(?<=[.!?])\s+"#, in: input)
        var start = 0
        var clauses: [String] = []
        for boundary in breaks.map(\.range) + [NSRange(location: source.length, length: 0)] {
            let part = source.substring(with: NSRange(location: start, length: boundary.location - start))
            start = NSMaxRange(boundary)
            clauses += splitCorrections(part)
        }
        return clauses
    }

    private func splitCorrections(_ input: String) -> [String] {
        let text = cleanCorrection(input)
        guard !text.isEmpty else { return [] }
        let source = text as NSString
        for split in matches(#"(?:,\s*|\s+)and\s+"#, in: text) {
            let before = source.substring(to: split.range.location)
            let after = source.substring(from: NSMaxRange(split.range))
            // Keep tag lists, task titles, and an explicit "and add it" attached.
            if !matches(#"^(?:add|save|approve)\s+(?:it|this one|that one)(?:\b|$)"#, in: after).isEmpty {
                continue
            }
            if parseDraftEdit(after) != nil, parseDraftEdit(before) != nil {
                return [cleanCorrection(before)] + splitCorrections(after)
            }
        }
        return [text]
    }

    private func cleanCorrection(_ input: String) -> String {
        let punctuation = CharacterSet(charactersIn: ".!?")
        return input.trimmingCharacters(in: .whitespacesAndNewlines.union(punctuation))
    }

    private func parseDraftEdit(_ input: String) -> (DraftEdit, Bool)? {
        let text = cleanCorrection(input)
        let approval = matches(#"(?:,\s*|\s+)and\s+(?:add|save|approve)\s+(?:it|that one|this one)$"#, in: text).first
        var command = approval.map { (text as NSString).substring(to: $0.range.location) } ?? text
        if let preamble = matches(#"^(?:actually|please)\b[,\s]+"#, in: command).first {
            command = (command as NSString).substring(from: preamble.range.length)
        }
        let alsoApprove = approval != nil
        func groups(_ pattern: String) -> [String]? {
            guard let match = matches(pattern, in: command).first else { return nil }
            return (1..<match.numberOfRanges).map { capture($0, match, command) ?? "" }
        }
        if let parts = groups(#"^(?:you\s+missed|you\s+forgot|i\s+forgot)(?:\s+to\s+(?:add|save))?\s+(.+)$"#) {
            return (.append(missingItemTitle(parts[0])), alsoApprove)
        }
        if let parts = groups(#"^add\s+(.+?)\s+as\s+(?:a\s+)?step\s+to\s+(.+)$"#) {
            return (.routineStep(parts[1], nil, parts[0]), alsoApprove)
        }
        if let parts = groups(#"^remove\s+(.+?)\s+step\s+from\s+(.+)$"#) {
            return (.routineStep(parts[1], parts[0], nil), alsoApprove)
        }
        if let parts = groups(#"^change\s+(.+?)\s+step\s+in\s+(.+?)\s+to\s+(.+)$"#) {
            return (.routineStep(parts[1], parts[0], parts[2]), alsoApprove)
        }
        if let parts = groups(#"^(?:make|turn|change|mark)\s+(.+?)\s+(?:(?:into|as|to)\s+)?(?:an?\s+)?(idea|task|plan)$"#)
            ?? groups(#"^(.+?)\s+(?:should\s+(?:actually\s+)?be|is(?:\s+actually)?|was)\s+(?:an?\s+)?(idea|task|plan)$"#) {
            return (.kind(parts[0], tagKey(parts[1]) == "idea" ? .idea : .plan), alsoApprove)
        }
        if let parts = groups(#"^(.+?)\s+(?:is\s+due(?:\s+(?:by|on|before))?|has\s+(?:a\s+)?deadline\s+(?:of|on))\s+(.+)$"#)
            ?? groups(#"^(?:change|set|move)\s+(?:the\s+)?deadline\s+for\s+(.+?)\s+to\s+(.+)$"#)
            ?? groups(#"^(?:change|set|move)\s+(.+?)['’]s\s+deadline\s+to\s+(.+)$"#) {
            return (.date(parts[0], parts[1], deadline: true), alsoApprove)
        }
        if let parts = groups(#"^(?:change|set|move)\s+(.+?)['’]s\s+(?:schedule|repeat|cadence|timing|daypart|start day)\s+to\s+(.+)$"#) {
            return (.date(parts[0], parts[1], deadline: false), alsoApprove)
        }
        if let parts = groups(#"^(?:change|move|reschedule|set)\s+(.+?)\s+(?:to|for|on)\s+(.+)$"#) {
            if !datePhrases(in: parts[1]).isEmpty || !tagKey(command).hasPrefix("move ") {
                return (.date(parts[0], parts[1], deadline: false), alsoApprove)
            }
            return (.tags(parts[0], splitTagNames(parts[1]), .replace), alsoApprove)
        }
        if let parts = groups(#"^(.+?)\s+(?:is\s+for|belongs\s+(?:to|under)|should\s+be\s+under)\s+(.+)$"#) {
            return (.tags(parts[0], splitTagNames(parts[1]), .replace), alsoApprove)
        }
        if let parts = groups(#"^tag\s+(.+?)\s+as\s+(.+)$"#) {
            return (.tags(parts[0], splitTagNames(parts[1]), .add), alsoApprove)
        }
        if let parts = groups(#"^remove\s+(?:the\s+)?(.+?)(?:\s+tag)?\s+from\s+(.+)$"#) {
            return (.tags(parts[1], splitTagNames(parts[0]), .remove), alsoApprove)
        }
        if let parts = groups(#"^add\s+(.+?)\s+to\s+((?:this|that)\s+one|it)(?:\s+too)?$"#) {
            return (.tags(parts[1], splitTagNames(parts[0]), .add), alsoApprove)
        }
        if let parts = groups(#"^(?:also\s+)?(?:add|save)\s+(?:another\s+|one more\s+)?((?:an?\s+)?idea\s+(?:for|about|to)\s+.+)$"#)
            ?? groups(#"^(?:also\s+)?(?:add|save)\s+(?:another\s+|one more\s+)?(?:a\s+)?(?:task|plan)\s*:\s*(.+)$"#) {
            return (.append(parts[0]), alsoApprove)
        }
        if let parts = groups(#"^(?:add|save|approve)\s+(it|this(?:\s+one)?|that(?:\s+one)?|the\s+.+|(?:draft|item|task|idea)\s+\d+|#\d+)$"#) {
            return (.approve(parts[0]), true)
        }
        if let parts = groups(#"^(?:also\s+)?(?:add|save)\s+(?:another\s+|one more\s+)?(.+)$"#) {
            return (.append(parts[0]), alsoApprove)
        }
        return nil
    }

    private func missingItemTitle(_ phrase: String) -> String {
        let verbs = ["buying": "Buy", "booking": "Book", "calling": "Call", "emailing": "Email",
                     "paying": "Pay", "scheduling": "Schedule", "sending": "Send", "writing": "Write"]
        let words = phrase.split(maxSplits: 1, whereSeparator: \.isWhitespace)
        guard let first = words.first, let verb = verbs[tagKey(String(first))] else { return phrase }
        return ([verb] + words.dropFirst().map(String.init)).joined(separator: " ")
    }

    private func correctionTarget(_ target: String, in drafts: [CaptureDraft], selectedID: UUID?,
                                  order: [UUID]) -> Int? {
        let normalized = tagKey(target)
        if let position = referencePosition(normalized, count: order.count) {
            guard order.indices.contains(position) else { return nil }
            return drafts.firstIndex { $0.id == order[position] }
        }
        let words = referenceWords(target)
        if words.isEmpty {
            if let selectedID { return drafts.firstIndex { $0.id == selectedID } }
            return drafts.count == 1 ? 0 : nil
        }
        let names = drafts.map { referenceWords($0.title) }
        let exact = names.indices.filter { names[$0] == words }
        if exact.count == 1 { return exact[0] }
        if exact.count > 1 { return nil }
        let matches = names.indices.filter { words.isSubset(of: names[$0]) }
        return matches.count == 1 ? matches[0] : nil
    }

    private func referenceWords(_ text: String) -> Set<String> {
        let filler: Set<String> = ["the", "a", "an", "one", "task", "idea", "plan", "draft", "item", "this", "that", "it", "routine", "my"]
        let words = tagKey(text).split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        return Set(words).subtracting(filler)
    }

    private func referencePosition(_ target: String, count: Int) -> Int? {
        let words = referenceWords(target)
        guard words.count == 1, let word = words.first else { return nil }
        let ordinals = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
        if word == "last" { return count - 1 }
        if let position = ordinals.firstIndex(of: word) { return position }
        let digits = word.prefix(while: { $0.isNumber })
        let suffix = String(word.dropFirst(digits.count))
        guard ["", "st", "nd", "rd", "th"].contains(suffix), let number = Int(digits) else { return nil }
        return number - 1
    }

    private func permittedDay(_ word: String) -> Date? {
        guard let date = resolveDay(word),
              let limit = calendar.date(byAdding: .year, value: 1, to: today),
              date <= limit else { return nil }
        return date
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

func clockLabel(_ minutes: Int, on day: Date = .now, calendar: Calendar = .current) -> String {
    clockDate(minutes, on: day, calendar: calendar).formatted(date: .omitted, time: .shortened)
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
