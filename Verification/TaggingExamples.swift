// Concatenate after Planning.swift and run with Swift.
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
calendar.firstWeekday = 2
let today = calendar.date(from: DateComponents(year: 2026, month: 11, day: 30))!
let week = PlanningWeek(calendar: calendar, selected: today)
let parser = CaptureParser(calendar: calendar, today: today, week: week, defaultDay: nil,
                           defaultKind: .plan, category: .projects, knownTags: ["Huddle", "Family"])

func expect(_ input: String, titles: [String], tags: [[String]], using parser: CaptureParser = parser) {
    let items = parser.drafts(from: input)
    precondition(items.map { tagKey($0.title) } == titles.map(tagKey), "Wrong titles: \(input) -> \(items.map(\.title))")
    precondition(items.map { $0.tagNames.map(tagKey) } == tags.map { $0.map(tagKey) }, "Wrong scope: \(input) -> \(items.map(\.tagNames))")
}

expect("For Huddle, fix signup, review the logo, and email the designer.",
       titles: ["Fix signup", "Review the logo", "Email the designer"], tags: [["Huddle"],["Huddle"],["Huddle"]])
expect("Fix signup, review the logo, and email the designer for Huddle.",
       titles: ["Fix signup", "Review the logo", "Email the designer"], tags: [["Huddle"],["Huddle"],["Huddle"]])
expect("I need to fix the signup page, review the new logo, and email the designer for Huddle. Then for family, I need to buy Dad a birthday gift and book a restaurant.",
       titles: ["Fix the signup page","Review the new logo","Email the designer","Buy Dad a birthday gift","Book a restaurant"],
       tags: [["Huddle"],["Huddle"],["Huddle"],["Family"],["Family"]])
expect("For work, submit the report and review the deck. For family, book dinner.",
       titles: ["Submit the report", "Review the deck", "Book dinner"], tags: [["Work"],["Work"],["Family"]])
let dated = parser.drafts(from: "For Huddle, email the designer tomorrow and update pricing Friday.")
precondition(dated.count == 2 && dated.allSatisfy { $0.tagNames == ["Huddle"] })
precondition(dated[0].day == week.days[1] && dated[1].day == week.days[4])
let none = parser.drafts(from: "For Huddle, review the onboarding.")
precondition(none.count == 1 && none[0].day == nil && none[0].tagNames == ["Huddle"])
let mixed = parser.drafts(from: "For Huddle, fix signup. Also save an idea about referral rewards.")
precondition(mixed.map(\.kind) == [.plan, .idea] && mixed.allSatisfy { $0.tagNames == ["Huddle"] })
let idea = parser.drafts(from: "An idea for Huddle: let people create private groups.")
precondition(idea.first?.kind == .idea && idea.first?.tagNames == ["Huddle"])
expect("Review the family subscription plan for Huddle.", titles: ["Review the family subscription plan"], tags: [["Huddle"]])
expect("Call Dad about the Huddle website.", titles: ["Call Dad about the Huddle website"], tags: [[]])
expect("Review the Huddle homepage.", titles: ["Review the Huddle homepage"], tags: [["Huddle"]])
expect("For Huddle, review and approve the homepage. Also buy some groceries.",
       titles: ["Review and approve the homepage", "Buy some groceries"], tags: [["Huddle"],[]])
var filtered = parser
filtered.defaultTags = ["Huddle"]
expect("Update the screenshots.", titles: ["Update the screenshots"], tags: [["Huddle"]], using: filtered)
expect("For family, buy a birthday gift.", titles: ["Buy a birthday gift"], tags: [["Family"]], using: filtered)
let slash = parser.drafts(from: "Meeting 2/4 tomorrow")
precondition(slash.first?.title == "Meeting 2/4" && slash.first?.day != nil)
let token = parser.visibleTokens(in: "For Huddle, email the designer tomorrow and update pricing Friday.").last!
let edited = parser.drafts(from: "For Huddle, email the designer tomorrow and update pricing Friday.", ignoring: [token.id])
precondition(edited[1].title == "Update pricing Friday" && edited[1].day == nil)
if case .tags(let names, .replace, .recent(let count, nil))? = OrganizationCommand.parse("Those last three are for Huddle.") {
    precondition(names == ["Huddle"] && count == 3)
} else { preconditionFailure("Didn't recognize recent-batch correction") }
if case .tags(let names, .add, .single)? = OrganizationCommand.parse("Tag this as Family and Errands.") {
    precondition(names == ["Family", "Errands"])
} else { preconditionFailure("Didn't recognize multiple tags") }

let changedInSpeech = "Email the designer Friday—actually, Thursday."
let correctedDate = parser.drafts(from: changedInSpeech)
precondition(correctedDate.count == 1 && correctedDate[0].title == "Email the designer")
precondition(correctedDate[0].day == week.days[3])
let correctedTokens = parser.visibleTokens(in: changedInSpeech)
if case .day(let date)? = correctedTokens.first?.value {
    precondition(correctedTokens.count == 1 && date == week.days[3])
} else { preconditionFailure("The corrected weekday should appear as a single chip") }
let retained = parser.drafts(from: changedInSpeech, ignoring: [correctedTokens[0].id])
precondition(retained[0].day == nil && retained[0].title == "Email the designer Friday—actually, Thursday")

// A capitalized idea title must survive the general trailing “for <tag>” rule.
let mixedDestinations = parser.drafts(from: "Call Jo today. Save an idea for Garden sketch. Book tickets.")
precondition(mixedDestinations.map(\.kind) == [.plan, .idea, .plan])
precondition(mixedDestinations.map(\.day) == [today, nil, nil])
precondition(mixedDestinations[1].title == "Garden sketch." && mixedDestinations.allSatisfy { $0.tagNames.isEmpty })
let inlineGarden = parser.drafts(from: "Call Jo and save an idea for Garden sketch")
precondition(inlineGarden.map(\.kind) == [.plan, .idea] && inlineGarden.last?.title == "Garden sketch")
expect("Review the idea for Huddle.", titles: ["Review the idea"], tags: [["Huddle"]])
expect("Save an idea about program sharing for Bruut.", titles: ["program sharing"], tags: [["Bruut"]])

let explicitIdea = parser.drafts(from: "For Huddle, review the homepage. Also save an idea for Bruut about program sharing")
precondition(explicitIdea.map(\.kind) == [.plan, .idea])
precondition(explicitIdea[0].tagNames == ["Huddle"] && explicitIdea[1].tagNames == ["Bruut"])
precondition(explicitIdea[1].title == "program sharing" && explicitIdea[1].day == nil)
let inlineIdea = parser.drafts(from: "For Huddle, review the homepage, and save an idea for Bruut about program sharing")
precondition(inlineIdea.map(\.tagNames) == [["Huddle"], ["Bruut"]])

let deadlineSentence = "Email the designer Thursday at 2 PM, due Friday."
let deadlineDraft = parser.drafts(from: deadlineSentence)[0]
precondition(deadlineDraft.title == "Email the designer")
precondition(deadlineDraft.day == week.days[3] && deadlineDraft.minutes == 840 && deadlineDraft.deadline == week.days[4])
let deadlineOnly = parser.drafts(from: "Email the designer by Thursday")[0]
precondition(deadlineOnly.title == "Email the designer" && deadlineOnly.day == nil && deadlineOnly.deadline == week.days[3])
precondition(parser.dateWarning(in: "Email the designer by Thursday") == nil)
let deadlineChip = parser.visibleTokens(in: deadlineSentence).last!
if case .deadline(let date) = deadlineChip.value {
    precondition(date == week.days[4])
} else { preconditionFailure("Expected a separate deadline chip") }
let deadlineIgnored = parser.drafts(from: deadlineSentence, ignoring: [deadlineChip.id])[0]
precondition(deadlineIgnored.deadline == nil && deadlineIgnored.day == week.days[3])

let review = [
    CaptureDraft(kind: .plan, title: "Review the homepage", day: week.days[2], tagNames: ["Huddle"]),
    CaptureDraft(kind: .plan, title: "Book a restaurant", tagNames: ["Family"]),
    CaptureDraft(kind: .plan, title: "Email the designer", day: week.days[4], minutes: 840, tagNames: ["Huddle"])
]
let compound = "The homepage one is for Bruut. The restaurant one should be an idea. The designer email is due Thursday."
if case .applied(let drafts, let approved) = parser.applyCorrection(compound, to: review) {
    precondition(approved.isEmpty && drafts.map(\.id) == review.map(\.id))
    precondition(drafts[0].tagNames == ["Bruut"] && drafts[0].day == review[0].day)
    precondition(drafts[1].kind == .idea && drafts[1].tagNames == ["Family"])
    precondition(drafts[2].deadline == week.days[3] && drafts[2].day == week.days[4] && drafts[2].minutes == 840)
} else { preconditionFailure("Named corrections should apply to each distinct draft") }
let clauseJoin = "The homepage one is for Bruut, and the restaurant one is an idea."
if case .applied(let drafts, let approved) = parser.applyCorrection(clauseJoin, to: review) {
    precondition(drafts[0].tagNames == ["Bruut"] && drafts[1].kind == .idea && approved.isEmpty)
} else { preconditionFailure("Conjoined corrections should remain distinct from tag lists") }

if case .applied(let drafts, let approved) = parser.applyCorrection("Change the designer email to Thursday and add it.", to: review) {
    precondition(drafts[2].id == review[2].id && drafts[2].day == week.days[3])
    precondition(approved == [review[2].id])
} else { preconditionFailure("Explicit approval should apply only to the edited ID") }
if case .applied(let drafts, let approved) = parser.applyCorrection("You missed buying the birthday gift.", to: review) {
    precondition(drafts.count == 4 && Array(drafts.prefix(3)).map(\.id) == review.map(\.id))
    precondition(drafts[3].title == "Buy the birthday gift" && drafts[3].day == nil && approved.isEmpty)
} else { preconditionFailure("A missing item should append an unapproved draft") }
if case .applied(let drafts, let approved) = parser.applyCorrection(
    "Make the second one an idea.", to: Array(review.dropFirst()), referenceOrder: review.map(\.id)
) {
    precondition(approved.isEmpty && drafts[0].id == review[1].id && drafts[0].kind == .idea && drafts[1].kind == .plan)
} else { preconditionFailure("Display numbers must survive approval of an earlier draft") }
if case .clarification = parser.applyCorrection(
    "Make the first one an idea.", to: Array(review.dropFirst()), referenceOrder: review.map(\.id)
) {} else { preconditionFailure("A saved ordinal must not move to another draft") }
let duplicateTargets = review + [CaptureDraft(kind: .plan, title: "Email the designer about timing")]
if case .clarification = parser.applyCorrection("Change the email to Thursday and add it.", to: duplicateTargets) {
} else { preconditionFailure("Ambiguous references cannot approve any draft") }

let roundTrip = try JSONDecoder().decode(CaptureDraft.self, from: JSONEncoder().encode(deadlineDraft))
precondition(roundTrip.id == deadlineDraft.id && roundTrip.day == deadlineDraft.day &&
             roundTrip.deadline == deadlineDraft.deadline && roundTrip.minutes == deadlineDraft.minutes)
let previous = try JSONDecoder().decode(CaptureDraft.self, from: Data(#"{"kind":"Plan","title":"A task"}"#.utf8))
precondition(previous.tagNames.isEmpty && previous.category == .projects && previous.deadline == nil && !previous.ambiguousTime)
print("Natural-language tagging and draft correction examples passed.")

let large = (1...20).map { index in
    index.isMultiple(of: 2) ? "An idea for Bruut: Program \(index)" : "For Huddle, review page \(index)"
}.joined(separator: ". ")
let longDrafts = parser.drafts(from: large)
precondition(longDrafts.count == 20 && longDrafts.filter { $0.kind == .idea }.count == 10)
print("Twenty mixed items retain their individual kinds and scope.")
