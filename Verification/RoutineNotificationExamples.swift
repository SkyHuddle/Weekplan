import Foundation

// The routine reminder rules of the routines and recognised lists spec (sections 3.2 to 3.7),
// including the 64-budget worked example of section 3.6. The planner is pure: nothing here touches
// UNUserNotificationCenter.
var noteCalendar = Calendar(identifier: .gregorian)
noteCalendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
noteCalendar.firstWeekday = 2
let saturday = RoutineDay(rawValue: 20261212)
let week = (0..<7).map { saturday.adding(days: $0)! }
let sunday = week[1]
let monday = week[2]

func at(_ day: RoutineDay, _ minutes: Int) -> Date {
    day.instant(at: minutes, in: noteCalendar)!
}

/// Spec wording uses a no-break space before AM and PM.
func clock(_ text: String) -> String {
    text.replacingOccurrences(of: " AM", with: "\u{00A0}AM").replacingOccurrences(of: " PM", with: "\u{00A0}PM")
}

func routineTime(_ routineID: UUID, _ spec: RoutineSpec, _ slot: RoutineSlot, on day: RoutineDay,
                done: [UUID: Date] = [:], completedAt: Date? = nil, skippedAt: Date? = nil,
                isScheduled: Bool = true) -> RoutineOccurrence {
    RoutineOccurrence(id: RoutineOccurrence.key(routineID: routineID, day: day, slotID: slot.id),
                      routineID: routineID, revisionID: routineID, spec: spec, slot: slot,
                      originalDay: day, scheduledDay: day, completedSteps: done,
                      completedAt: completedAt, skippedAt: skippedAt, mutationID: nil, isScheduled: isScheduled)
}

/// Every time of every day the routine is on, as RoutineStore.occurrences(from:through:) projects them.
func projected(_ routineID: UUID, _ spec: RoutineSpec, days: [RoutineDay]) -> [RoutineOccurrence] {
    var result: [RoutineOccurrence] = []
    for day in days where spec.includes(day) {
        for slot in spec.slots {
            result.append(routineTime(routineID, spec, slot, on: day))
        }
    }
    return result
}

func pendingNotification(_ plan: RoutineNotificationPlan, _ identifier: String) -> PlannedNotification? {
    plan.pending.first { $0.identifier == identifier }
}

func routinePrefix(_ routineID: UUID) -> String {
    "routine.\(routineID.uuidString)."
}

// The worked example: Saturday, December 12, 9:00 PM.
let saturdayNight = at(saturday, 21 * 60)

let vitaminsID = UUID()
let vitaminMorning = RoutineSlot(daypart: .morning)
let vitaminBed = RoutineSlot(daypart: .beforeBed)
let vitaminD = RoutineStep(title: "Vitamin D", amount: "1 capsule", slotIDs: [vitaminMorning.id])
let omega = RoutineStep(title: "Omega 3", amount: "2 capsules", slotIDs: [vitaminMorning.id])
let magnesium = RoutineStep(title: "Magnesium", slotIDs: [vitaminBed.id])
let vitamins = RoutineSpec(title: "Vitamins", slots: [vitaminMorning, vitaminBed], steps: [vitaminD, omega, magnesium],
                           startDay: saturday)
let vitaminsChoice = RoutineNotifyChoice(mode: .everyTime, followUpMinutes: 60)

let amoxicillinID = UUID()
let amoxicillinMorning = RoutineSlot(daypart: .morning)
let amoxicillinNoon = RoutineSlot(daypart: .afternoon, minutes: 720)
let amoxicillinNight = RoutineSlot(daypart: .beforeBed, context: "At night")
let amoxicillin = RoutineSpec(title: "Take amoxicillin", slots: [amoxicillinMorning, amoxicillinNoon, amoxicillinNight],
                              startDay: saturday, endDay: RoutineDay(rawValue: 20261218))

let gymID = UUID()
let gymSlot = RoutineSlot(minutes: 18 * 60 + 30)
let gym = RoutineSpec(title: "Gym", rule: .weekdays([2, 4, 6]), slots: [gymSlot], startDay: saturday)

let skincareID = UUID()
let skincare = RoutineSpec(title: "Skincare", slots: [RoutineSlot(daypart: .morning), RoutineSlot(daypart: .evening)],
                           steps: [RoutineStep(title: "Cleanser"), RoutineStep(title: "Moisturizer")], startDay: saturday)

let taskTimes: [(day: Int, minutes: Int)] = [(1, 600), (2, 600), (3, 600), (4, 600), (5, 600), (6, 600),
                                             (2, 900), (4, 900), (3, 1_140)]
var tasks: [PlannedNotification] = []
for (index, time) in taskTimes.enumerated() {
    tasks.append(PlannedNotification(identifier: "task.\(index)", kind: .task, fireDate: at(week[time.day], time.minutes),
                                     title: "Task \(index + 1)", body: "", threadIdentifier: "tasks",
                                     categoryIdentifier: "TASK", offersMarkDone: true, wallClock: true, occurrenceID: nil))
}

let everyRoutine = projected(vitaminsID, vitamins, days: week) + projected(amoxicillinID, amoxicillin, days: week) +
    projected(gymID, gym, days: week) + projected(skincareID, skincare, days: week)
let choices: [UUID: RoutineNotifyChoice] = [
    vitaminsID: vitaminsChoice,
    amoxicillinID: RoutineNotifyChoice.defaults(for: .medicine),
    skincareID: RoutineNotifyChoice()
]
let budget = RoutineNotificationPlanner.plan(occurrences: everyRoutine, choices: choices, tasks: tasks,
                                             now: saturdayNight, calendar: noteCalendar)

func countOf(_ plan: RoutineNotificationPlan, _ routineID: UUID, _ kind: PlannedNotification.Kind) -> Int {
    plan.pending.filter { $0.kind == kind && $0.identifier.hasPrefix(routinePrefix(routineID)) }.count
}

precondition(countOf(budget, vitaminsID, .routine) == 13, "Vitamins: tonight's Before bed and 2 a day Sunday to Friday.")
precondition(countOf(budget, amoxicillinID, .routine) == 19, "Amoxicillin: tonight and 3 a day to its end day.")
precondition(countOf(budget, gymID, .routine) == 3, "Gym: Monday, Wednesday and Friday at 6:30 PM.")
precondition(countOf(budget, skincareID, .routine) == 0, "Skincare has no clock time and is Timed only.")
let vitaminFollowUps = budget.pending.filter { $0.kind == .followUp && $0.identifier.hasPrefix(routinePrefix(vitaminsID)) }
precondition(vitaminFollowUps.map(\.fireDate) == [at(saturday, 22 * 60 + 30), at(sunday, 9 * 60),
                                                   at(sunday, 22 * 60 + 30), at(monday, 9 * 60)],
             "Follow-ups are wanted only within 48 hours.")
precondition(countOf(budget, amoxicillinID, .followUp) == 6)
precondition(budget.pending.filter { $0.kind == .task }.count == 9)
precondition(budget.wantedCount == 54 && budget.pending.count == 54, "54 set. iPhone holds all of them.")
precondition(budget.pending.allSatisfy { !$0.isLastHeld && !$0.body.contains(RoutineNotificationPlanner.refillLine) })
precondition(zip(budget.pending, budget.pending.dropFirst()).allSatisfy { pair in pair.0.fireDate <= pair.1.fireDate })
precondition(budget.pending.allSatisfy { $0.fireDate > saturdayNight }, "Nothing already passed is registered.")
precondition(pendingNotification(budget, RoutineNotificationPlanner.identifier(
    for: routineTime(vitaminsID, vitamins, vitaminMorning, on: saturday))) == nil, "This morning has passed.")

// A third medicine routine at three times a day passes 64: the earliest 64 are held and the 64th says so.
let ironID = UUID()
let iron = RoutineSpec(title: "Iron", slots: [RoutineSlot(daypart: .morning), RoutineSlot(daypart: .afternoon),
                                              RoutineSlot(daypart: .evening)], startDay: saturday)
var crowdedChoices = choices
crowdedChoices[ironID] = RoutineNotifyChoice.defaults(for: .medicine)
let crowdedOccurrences = everyRoutine + projected(ironID, iron, days: week)
let crowded = RoutineNotificationPlanner.plan(occurrences: crowdedOccurrences, choices: crowdedChoices, tasks: tasks,
                                              now: saturdayNight, calendar: noteCalendar)
var roomy = RoutineNotificationSettings()
roomy.limit = 1_000
let everything = RoutineNotificationPlanner.plan(occurrences: crowdedOccurrences, choices: crowdedChoices, tasks: tasks,
                                                 settings: roomy, now: saturdayNight, calendar: noteCalendar)
precondition(everything.wantedCount == 78 && everything.pending.count == 78, "Iron adds 18 times and 6 follow-ups.")
precondition(crowded.wantedCount == 78 && crowded.pending.count == 64)
precondition(crowded.pending.dropLast().map(\.identifier) == everything.pending.prefix(63).map(\.identifier),
             "The earliest 64 are held.")
let lastHeld = crowded.pending[63]
precondition(lastHeld.isLastHeld && lastHeld.identifier == everything.pending[63].identifier)
precondition(lastHeld.body == everything.pending[63].body + "\n" + RoutineNotificationPlanner.refillLine)
precondition(RoutineNotificationPlanner.refillLine == "Open Daysera to set your next 7 notifications.")
precondition(crowded.pending.dropLast().allSatisfy { !$0.isLastHeld })

// Which times notify (3.2) and the part times (3.4).
precondition(RoutineNotificationSettings() == RoutineNotificationSettings(morning: 480, afternoon: 780, evening: 1_080,
                                                                         beforeBed: 1_290))
let timedOnly = RoutineNotifyChoice()
let everyTime = RoutineNotifyChoice(mode: .everyTime)
let clockSlot = RoutineSlot(daypart: .morning, minutes: 7 * 60 + 30)
func notifyAt(_ slot: RoutineSlot, _ choice: RoutineNotifyChoice, _ settings: RoutineNotificationSettings = RoutineNotificationSettings()) -> Int? {
    RoutineNotificationPlanner.notifyMinutes(slot, choice: choice, settings: settings)
}
precondition(notifyAt(clockSlot, timedOnly) == 450 && notifyAt(RoutineSlot(daypart: .morning), timedOnly) == nil,
             "Timed only: a clock time notifies, a part of the day does not.")
precondition(notifyAt(clockSlot, everyTime) == 450)
precondition(notifyAt(RoutineSlot(daypart: .morning), everyTime) == 480 && notifyAt(RoutineSlot(daypart: .afternoon), everyTime) == 780)
precondition(notifyAt(RoutineSlot(daypart: .evening), everyTime) == 1_080 && notifyAt(RoutineSlot(daypart: .beforeBed), everyTime) == 1_290,
             "Before bed notifies at 9:30 PM.")
precondition(notifyAt(RoutineSlot(daypart: .anytime), everyTime) == nil, "Anytime has no time.")
precondition(notifyAt(RoutineSlot(daypart: .evening, context: "After dinner"), everyTime) == 1_080 &&
             notifyAt(RoutineSlot(daypart: .afternoon, context: "At lunch"), everyTime) == 780 &&
             notifyAt(RoutineSlot(daypart: .beforeBed, context: "At night"), everyTime) == 1_290,
             "A labelled time uses its part's time.")
precondition(notifyAt(clockSlot, RoutineNotifyChoice(mode: .off)) == nil, "Off never notifies.")
precondition(notifyAt(clockSlot, RoutineNotifyChoice(mode: .everyTime, silentSlotIDs: [clockSlot.id])) == nil,
             "A silent time never notifies.")
var earlyMornings = RoutineNotificationSettings()
earlyMornings.morning = 7 * 60
precondition(notifyAt(RoutineSlot(daypart: .morning), everyTime, earlyMornings) == 420 &&
             notifyAt(clockSlot, everyTime, earlyMornings) == 450, "Changing a part time moves only times without a clock time.")

// Wording (3.7) and actions (3.8). The fire times are Sunday's.
let sundayMorning = routineTime(vitaminsID, vitamins, vitaminMorning, on: sunday)
let sundayMorningID = RoutineNotificationPlanner.identifier(for: sundayMorning)
precondition(sundayMorningID == "routine.\(vitaminsID.uuidString).20261213.\(vitaminMorning.id.uuidString)")
let morningReminder = pendingNotification(budget, sundayMorningID)!
precondition(morningReminder.title == "Morning routine" && morningReminder.body == clock("2 steps · 8:00 AM"),
             "Morning: \(morningReminder.title) / \(morningReminder.body)")
precondition(morningReminder.kind == .routine && morningReminder.fireDate == at(sunday, 480) && morningReminder.wallClock)
precondition(morningReminder.threadIdentifier == "routine.\(vitaminsID.uuidString)" && morningReminder.occurrenceID == sundayMorning.id)
precondition(morningReminder.categoryIdentifier == "ROUTINE" && morningReminder.offersMarkDone)
let morningFollowUp = pendingNotification(budget, sundayMorningID + ".followup")!
precondition(morningFollowUp.title == "Morning routine" && !morningFollowUp.wallClock && morningFollowUp.kind == .followUp)
precondition(morningFollowUp.body == clock("Not checked off yet · since 8:00 AM"))
let bedtime = pendingNotification(budget, RoutineNotificationPlanner.identifier(for: routineTime(vitaminsID, vitamins, vitaminBed, on: sunday)))!
precondition(bedtime.title == "Before bed routine" && bedtime.body == clock("1 step · 9:30 PM"),
             "Each time lists only its own steps.")

let gymMonday = pendingNotification(budget, RoutineNotificationPlanner.identifier(for: routineTime(gymID, gym, gymSlot, on: monday)))!
precondition(gymMonday.title == clock("6:30 PM routine") && gymMonday.body == clock("6:30 PM"))

let privateMorning = pendingNotification(budget, RoutineNotificationPlanner.identifier(
    for: routineTime(amoxicillinID, amoxicillin, amoxicillinMorning, on: sunday)))!
precondition(privateMorning.title == "Morning routine" && privateMorning.body == clock("8:00 AM"),
             "Medicine text is private: the time, not the routine.")
let privateNoon = pendingNotification(budget, RoutineNotificationPlanner.identifier(
    for: routineTime(amoxicillinID, amoxicillin, amoxicillinNoon, on: sunday)))!
precondition(privateNoon.title == clock("12:00 PM routine") && privateNoon.body == clock("12:00 PM"))
let privateNight = pendingNotification(budget, RoutineNotificationPlanner.identifier(
    for: routineTime(amoxicillinID, amoxicillin, amoxicillinNight, on: sunday)))!
precondition(privateNight.title == "At night routine" && privateNight.body == clock("9:30 PM"))
let privateFollowUp = pendingNotification(budget, privateMorning.identifier + ".followup")!
precondition(privateFollowUp.title == "Morning routine" && privateFollowUp.body == clock("Not checked off yet · since 8:00 AM"))
precondition(budget.pending.allSatisfy { !$0.identifier.hasPrefix(routinePrefix(amoxicillinID)) || !$0.body.contains("amoxicillin") })

func single(_ spec: RoutineSpec, choice: RoutineNotifyChoice,
            done: [UUID: Date] = [:]) -> PlannedNotification? {
    let routineID = UUID()
    let plan = RoutineNotificationPlanner.plan(occurrences: [routineTime(routineID, spec, spec.slots[0], on: sunday, done: done)],
                                               choices: [routineID: choice], now: saturdayNight, calendar: noteCalendar)
    return plan.pending.first { $0.kind == .routine }
}

let faceSteps = RoutineSpec(title: "Skincare", slots: [RoutineSlot(daypart: .evening)],
                            steps: [RoutineStep(title: "Cleanser"), RoutineStep(title: "Toner"), RoutineStep(title: "Moisturizer")])
let oneTime = single(faceSteps, choice: everyTime)!
precondition(oneTime.title == "Evening routine" && oneTime.body == clock("3 steps · 6:00 PM"))
let resetSteps = ["Make the bed", "Stretch", "Water", "Journal"].map { RoutineStep(title: $0) }
let reset = RoutineSpec(title: "Morning reset", slots: [RoutineSlot(daypart: .morning, minutes: 420)], steps: resetSteps)
let fourSteps = single(reset, choice: timedOnly)!
precondition(fourSteps.title == clock("7:00 AM routine") && fourSteps.body == clock("4 steps · 7:00 AM"))
precondition(fourSteps.categoryIdentifier == "ROUTINE" && fourSteps.offersMarkDone, "Up to 4 steps offer Mark done.")
var longReset = reset
longReset.steps.append(RoutineStep(title: "Read"))
let fiveSteps = single(longReset, choice: timedOnly)!
precondition(fiveSteps.categoryIdentifier == "ROUTINE_LONG" && !fiveSteps.offersMarkDone)
let healthKey = UUID()
var tagged = RoutineSpec(title: "Take amoxicillin", slots: [RoutineSlot(daypart: .afternoon, minutes: 720)])
tagged.tagKeys = [healthKey]
tagged.tagLabels = [healthKey: "Health"]
let withTag = single(tagged, choice: timedOnly)!
precondition(withTag.title == clock("12:00 PM routine") && withTag.body == clock("12:00 PM"))
let privateSteps = RoutineNotifyChoice(mode: .everyTime, privateText: true)
let twoSteps = RoutineSpec(title: "Vitamins", slots: [RoutineSlot(daypart: .morning)],
                           steps: [RoutineStep(title: "Vitamin D"), RoutineStep(title: "Omega 3")])
precondition(single(twoSteps, choice: privateSteps)?.body == clock("2 steps · 8:00 AM"))
precondition(single(twoSteps, choice: privateSteps, done: [twoSteps.steps[0].id: saturdayNight])?.body == clock("1 of 2 left · 8:00 AM"))
let partlyDone = single(twoSteps, choice: everyTime, done: [twoSteps.steps[0].id: saturdayNight])!
precondition(partlyDone.title == "Morning routine" && partlyDone.body == clock("1 of 2 left · 8:00 AM"))

// Untyped and legacy routines, edited labels and explicit choices cannot expose free text.
let noMetadata = RoutineNotificationPlanner.plan(occurrences: projected(UUID(), tagged, days: [sunday]),
                                                  choices: [:], now: saturdayNight, calendar: noteCalendar)
precondition(noMetadata.pending.count == 1)
precondition(noMetadata.pending[0].title == clock("12:00 PM routine") && noMetadata.pending[0].body == clock("12:00 PM"))
let customSlot = RoutineSlot(daypart: .morning, context: "After amoxicillin")
let custom = RoutineSpec(title: "Prescription", slots: [customSlot],
                         steps: [RoutineStep(title: "Unlisted name", amount: "Secret amount")])
let customID = UUID()
for privacy in [false, true] {
    let choice = RoutineNotifyChoice(mode: .everyTime, followUpMinutes: 60, privateText: privacy, timeSensitive: true)
    let reminders = RoutineNotificationPlanner.plan(occurrences: projected(customID, custom, days: [sunday]),
                                                      choices: [customID: choice], now: saturdayNight, calendar: noteCalendar)
    precondition(reminders.pending.count == 2)
    precondition(reminders.pending.allSatisfy { $0.title == "Morning routine" && $0.timeSensitive })
    precondition(reminders.pending[0].body == clock("1 step · 8:00 AM"))
    precondition(reminders.pending[1].body == clock("Not checked off yet · since 8:00 AM"))
    precondition(choice.protectingMedicine(.medicine).privateText)
}

let asked = RoutineNotifyChoice.defaults(for: .medicine, remindMe: true)
let restored = try JSONDecoder().decode(RoutineNotifyChoice.self, from: JSONEncoder().encode(asked))
let corrected = restored.adjusted(from: .medicine, to: .personalCare)
precondition(corrected.mode == .everyTime && corrected.followUpMinutes == nil)
var overridden = asked
overridden.privateText = true
overridden.followUpMinutes = nil
let cleared = overridden.adjusted(from: .medicine, to: nil)
precondition(cleared.privateText && cleared.adjusted(from: nil, to: .medicine).followUpMinutes == nil)

// Done, skipped, paused and passed times are not wanted; neither are their follow-ups.
let doneMorning = routineTime(vitaminsID, vitamins, vitaminMorning, on: sunday,
                             done: [vitaminD.id: saturdayNight, omega.id: saturdayNight], completedAt: saturdayNight)
let skippedBed = routineTime(vitaminsID, vitamins, vitaminBed, on: sunday, skippedAt: saturdayNight)
let pausedMonday = routineTime(vitaminsID, vitamins, vitaminMorning, on: monday, isScheduled: false)
let nextSaturday = routineTime(vitaminsID, vitamins, vitaminMorning, on: saturday.adding(days: 7)!)
let quiet = RoutineNotificationPlanner.plan(occurrences: [doneMorning, skippedBed, pausedMonday, nextSaturday],
                                            choices: [vitaminsID: vitaminsChoice], now: saturdayNight, calendar: noteCalendar)
precondition(quiet.pending.isEmpty && quiet.wantedCount == 0, "Only today and the next 6 days are wanted.")

// Follow-ups: never after 11:00 PM, and not when the same routine's next time that day fires first.
func followUps(_ spec: RoutineSpec, followUp: Int) -> [Date] {
    let routineID = UUID()
    let plan = RoutineNotificationPlanner.plan(occurrences: projected(routineID, spec, days: [sunday]),
                                               choices: [routineID: RoutineNotifyChoice(mode: .everyTime, followUpMinutes: followUp)],
                                               now: saturdayNight, calendar: noteCalendar)
    return plan.pending.filter { $0.kind == .followUp }.map(\.fireDate)
}
let bedOnly = RoutineSpec(title: "Magnesium", slots: [RoutineSlot(daypart: .beforeBed)])
precondition(followUps(bedOnly, followUp: 60) == [at(sunday, 22 * 60 + 30)])
precondition(followUps(bedOnly, followUp: 120).isEmpty, "11:30 PM is after 11:00 PM.")
precondition(followUps(RoutineSpec(title: "Late", slots: [RoutineSlot(minutes: 22 * 60)]), followUp: 60) == [at(sunday, 23 * 60)])
let closeTimes = RoutineSpec(title: "Eye drops", slots: [RoutineSlot(minutes: 480), RoutineSlot(minutes: 510)])
precondition(followUps(closeTimes, followUp: 60) == [at(sunday, 570)], "The 8:30 AM notification covers the 8:00 AM one.")

let onTheHour = RoutineSpec(title: "Hourly", slots: [RoutineSlot(minutes: 480), RoutineSlot(minutes: 540)])
precondition(followUps(onTheHour, followUp: 60) == [at(sunday, 540), at(sunday, 600)],
             "An equal time is not before the follow-up.")

// Ties at the same minute: task, routine, follow-up.
let stretchID = UUID()
let stretch = RoutineSpec(title: "Stretch", slots: [RoutineSlot(minutes: 540)])
let tieTask = PlannedNotification(identifier: "task.tie", kind: .task, fireDate: at(sunday, 540), title: "Call Sam", body: "",
                                  threadIdentifier: "tasks", categoryIdentifier: "TASK", offersMarkDone: true,
                                  wallClock: true, occurrenceID: nil)
let ties = RoutineNotificationPlanner.plan(occurrences: [sundayMorning, routineTime(stretchID, stretch, stretch.slots[0], on: sunday)],
                                           choices: [vitaminsID: vitaminsChoice], tasks: [tieTask],
                                           now: saturdayNight, calendar: noteCalendar)
let atNine = ties.pending.filter { $0.fireDate == at(sunday, 540) }
precondition(atNine.map(\.kind) == [.task, .routine, .followUp], "Ties: \(atNine.map(\.identifier))")

// Daylight saving: 2:30 AM on Sunday, March 14, 2027 does not exist and fires at 3:30 AM.
let springDay = RoutineDay(rawValue: 20270314)
let early = RoutineSpec(title: "Early pill", slots: [RoutineSlot(minutes: 150)])
let earlyID = UUID()
let spring = RoutineNotificationPlanner.plan(occurrences: [routineTime(earlyID, early, early.slots[0], on: springDay)],
                                             choices: [:], now: at(RoutineDay(rawValue: 20270313), 720), calendar: noteCalendar)
precondition(spring.pending.count == 1 && spring.pending[0].fireDate == springDay.instant(at: 150, in: noteCalendar))
precondition(noteCalendar.component(.hour, from: spring.pending[0].fireDate) == 3)
print("Routine notification times, wording, follow-ups, ties, daylight saving and the 64 budget passed.")
