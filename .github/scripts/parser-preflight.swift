// The capture-parser preflight from simulator-preview.yml ("Verify sample capture parsing"), unchanged.
// linux-logic-checks.sh appends it to RoutinePlanning.swift, Planning.swift and RoutineCapture.swift.
// If you change the checks here, change them there too until F06/F07 replace both with unit tests.

var calendar = Calendar(identifier: .gregorian)
calendar.firstWeekday = 2
let sunday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
let week = PlanningWeek(calendar: calendar, selected: sunday)
let parser = CaptureParser(calendar: calendar, today: sunday, week: week,
                           defaultDay: nil, defaultKind: .plan, category: .projects)
let drafts = parser.drafts(from: "Dentist Thursday at 11, and an idea for a family recipe app.")
precondition(drafts.count == 2)
precondition(drafts[0].title == "Dentist", "Expected Dentist, got \(drafts[0].title)")
precondition(drafts[0].day == week.days[3] && drafts[0].minutes == 660)
precondition(drafts[1].kind == .idea && drafts[1].title == "family recipe app.")
let slashDate = parser.drafts(from: "Meeting 2/4 tomorrow")
precondition(slashDate.first?.title == "Meeting 2/4" && slashDate.first?.day != nil)
