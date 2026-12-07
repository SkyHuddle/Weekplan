import Foundation

var captureCalendar = Calendar(identifier: .gregorian)
captureCalendar.timeZone = TimeZone(secondsFromGMT: 0)!
captureCalendar.firstWeekday = 2
let captureToday = captureCalendar.date(from: DateComponents(year: 2026, month: 12, day: 6))!
let captureParser = CaptureParser(calendar: captureCalendar, today: captureToday,
                                  week: PlanningWeek(calendar: captureCalendar, selected: captureToday),
                                  defaultDay: nil, defaultKind: .plan, category: .projects,
                                  knownTags: ["Huddle", "Bruut"])

let skincare = captureParser.drafts(from: "Add skincare every evening.")
precondition(skincare.count == 1 && skincare[0].title == "Skincare" && skincare[0].canApprove)
precondition(skincare[0].routine?.rule == .daily && skincare[0].routine?.slots.first?.daypart == .evening)
precondition(skincare[0].routine?.slots.first?.minutes == nil)
precondition(skincare[0].routine?.startDay == RoutineDay(captureToday, calendar: captureCalendar))

let skincareSteps = captureParser.drafts(from: "Every evening, I want to cleanse my face, apply my serum, and moisturize.")
precondition(skincareSteps.count == 1 && skincareSteps[0].canApprove)
precondition(skincareSteps[0].routine?.steps.map(\.title) == ["Cleanse my face", "Apply my serum", "Moisturize"])
let twoSlots = captureParser.drafts(from: "I want to do skincare every morning and evening.")
precondition(twoSlots.count == 1 && twoSlots[0].routine?.slots.map(\.daypart) == [.morning, .evening])
precondition(Set(twoSlots[0].routine!.slots.map(\.id)).count == 2)

let mixed = captureParser.drafts(from: "For Huddle, fix signup and email the designer. Save an idea about program sharing for Bruut. Also add a daily reading routine.")
precondition(mixed.count == 4)
precondition(mixed[0].title == "Fix signup" && mixed[1].title == "Email the designer")
precondition(mixed[0].tagNames == ["Huddle"] && mixed[1].tagNames == ["Huddle"])
precondition(mixed[2].kind == .idea && mixed[2].tagNames == ["Bruut"])
precondition(mixed[3].title == "Reading" && mixed[3].routine?.rule == .daily && mixed[3].tagNames.isEmpty)

let ambiguous = captureParser.drafts(from: "Every weekday at nine.")
precondition(ambiguous.count == 1 && !ambiguous[0].canApprove)
precondition(ambiguous[0].routine?.rule == .weekdays(Set(2...6)))
if ambiguous[0].routineIssues.count == 1, case .clock(let slot, let minutes) = ambiguous[0].routineIssues[0] {
    precondition(slot == ambiguous[0].routine?.slots.first?.id && minutes == 9 * 60)
} else { preconditionFailure("Expected a specific AM/PM choice") }

let contextual = captureParser.drafts(from: "After dinner every day.")
precondition(contextual.count == 1 && contextual[0].canApprove)
precondition(contextual[0].routine?.slots.first?.context == "After dinner" && contextual[0].routine?.slots.first?.minutes == nil)
let namedContext = captureParser.drafts(from: "Add a daily skincare routine after work.")
precondition(namedContext.first?.routine?.slots.first?.context == "After work")
let nightly = captureParser.drafts(from: "Add skincare every night.")
precondition(nightly.first?.routine?.slots.first?.daypart == .beforeBed)

let repeatingTask = captureParser.drafts(from: "Submit the weekly report every Monday. Pay a bill every Tuesday.")
precondition(repeatingTask.count == 2 && repeatingTask.allSatisfy { $0.routine == nil && $0.requiresTaskRepeatChoice && !$0.canApprove })
let timeWithoutDay = captureParser.drafts(from: "Call the dentist at 9:00 AM.")
precondition(timeWithoutDay.count == 1 && timeWithoutDay[0].minutes == 540 && timeWithoutDay[0].day == nil && !timeWithoutDay[0].canApprove)
let ambiguousTaggedTask = captureParser.drafts(from: "For Huddle email designer tomorrow at 8.")
precondition(ambiguousTaggedTask.count == 1 && ambiguousTaggedTask[0].routine == nil)
precondition(ambiguousTaggedTask[0].tagNames == ["Huddle"] && ambiguousTaggedTask[0].ambiguousTime)
precondition(ambiguousTaggedTask[0].day == captureCalendar.date(byAdding: .day, value: 1, to: captureToday))

let existingRoutineCommand = "Add reading to my evening routine. Also skip my cleaning routine this weekend."
precondition(captureParser.containsExistingRoutineRequest(existingRoutineCommand))
precondition(captureParser.drafts(from: existingRoutineCommand).isEmpty)

switch captureParser.applyCorrection("Change Skincare to every morning and evening.", to: skincare) {
case .applied(let drafts, let approval):
    precondition(approval.isEmpty && drafts[0].id == skincare[0].id)
    precondition(drafts[0].routine?.slots.first?.id == skincare[0].routine?.slots.first?.id)
    precondition(drafts[0].routine?.slots.map(\.daypart) == [.morning, .evening])
default: preconditionFailure("Expected a single routine schedule correction")
}

let persisted = try JSONDecoder().decode([CaptureDraft].self, from: JSONEncoder().encode(skincareSteps))
precondition(persisted == skincareSteps)
print("Routine capture scenarios passed.")
