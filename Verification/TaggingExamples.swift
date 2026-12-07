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
print("Natural-language tagging examples passed.")
