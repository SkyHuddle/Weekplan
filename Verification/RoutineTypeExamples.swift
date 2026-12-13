import Foundation

// Worked examples 5.1 to 5.7 of the routines and recognised lists spec, and the capture fixes of its section 7.
// Everything is captured on Saturday, December 12, 2026.
var typeCalendar = Calendar(identifier: .gregorian)
typeCalendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
typeCalendar.firstWeekday = 2
let captureSaturday = typeCalendar.date(from: DateComponents(year: 2026, month: 12, day: 12))!
let typeParser = CaptureParser(calendar: typeCalendar, today: captureSaturday,
                               week: PlanningWeek(calendar: typeCalendar, selected: captureSaturday),
                               defaultDay: nil, defaultKind: .plan, category: .projects)
let firstCaptureDay = RoutineDay(rawValue: 20261212)
precondition(RoutineDay(captureSaturday, calendar: typeCalendar) == firstCaptureDay)

func routineDraft(_ text: String) -> CaptureDraft {
    let drafts = typeParser.drafts(from: text)
    precondition(drafts.count == 1 && drafts[0].routine != nil, "Expected one routine from “\(text)”, got \(drafts.map(\.title))")
    return drafts[0]
}

// 5.1 The evening face wash: a colon starts the steps; Personal care at 10 points.
let faceWashText = "Add an evening face wash routine: cleanser, toner and moisturizer"
let faceWash = routineDraft(faceWashText)
let faceWashSpec = faceWash.routine!
precondition(faceWash.title == "Face wash" && faceWashSpec.rule == .daily, "5.1 title: \(faceWash.title)")
precondition(faceWashSpec.slots.map(\.daypart) == [.evening] && faceWashSpec.slots[0].minutes == nil)
precondition(faceWashSpec.steps.map(\.title) == ["Cleanser", "Toner", "Moisturizer"], "5.1 steps: \(faceWashSpec.steps.map(\.title))")
precondition(faceWashSpec.steps.allSatisfy { $0.slotIDs == nil && $0.amount == nil })
precondition(faceWash.itemType == .personalCare && faceWash.itemTypeSource == .recognised)
precondition(faceWash.routineNotify == nil && faceWash.routineIssues.isEmpty && faceWash.canApprove,
             "No clock time and nothing asked: the face wash keeps the Timed only default.")
let faceWashPoints = TypeRecognizer.recognise(title: "Face wash", items: ["Cleanser", "Toner", "Moisturizer"], phrase: faceWashText)
precondition(faceWashPoints.score(.personalCare) == 10 && faceWashPoints.score(.shopping) == 0,
             "5.1 points: \(faceWashPoints.points)")

// 5.2 Vitamins through the day: two parts make it daily, each clause's steps go to its own time.
let vitaminsText = "vitamin D and omega 3 in the morning, magnesium before bed, remind me"
let vitamins = routineDraft(vitaminsText)
let vitaminsSpec = vitamins.routine!
let morningTime = vitaminsSpec.slots[0].id
let bedTime = vitaminsSpec.slots[1].id
precondition(vitamins.title == "Vitamins" && vitaminsSpec.rule == .daily, "5.2 title: \(vitamins.title)")
precondition(vitaminsSpec.slots.map(\.daypart) == [.morning, .beforeBed])
precondition(vitaminsSpec.steps.map(\.title) == ["Vitamin D", "Omega 3", "Magnesium"], "5.2 steps: \(vitaminsSpec.steps.map(\.title))")
precondition(vitaminsSpec.steps.map(\.slotIDs) == [[morningTime], [morningTime], [bedTime]])
precondition(vitaminsSpec.steps(for: morningTime).map(\.title) == ["Vitamin D", "Omega 3"])
precondition(vitaminsSpec.steps(for: bedTime).map(\.title) == ["Magnesium"])
precondition(vitamins.itemType == .medicine)
precondition(vitamins.routineNotify == RoutineNotifyChoice.defaults(for: .medicine, remindMe: true),
             "Remind me on a Medicine routine: every time, a follow-up after 1 hr, private text.")
precondition(vitamins.routineIssues == [.reminder] && !vitamins.canApprove,
             "Nothing delivers routine notifications yet, so Review still says reminders are unavailable.")
var vitaminsContinued = vitamins
vitaminsContinued.continueWithoutReminder()
precondition(vitaminsContinued.canApprove && vitaminsContinued.routineNotify?.mode == .off)
precondition(vitaminsContinued.routineNotify?.followUpMinutes == nil && vitaminsContinued.routineNotify?.privateText == true)
let vitaminPoints = TypeRecognizer.recognise(title: "", items: ["Vitamin D", "Omega 3", "Magnesium"], phrase: vitaminsText)
precondition(vitaminPoints.type == .medicine && vitaminPoints.score(.medicine) == 5 && vitaminPoints.score(.personalCare) == 1,
             "5.2 points: \(vitaminPoints.points)")

// 5.3 Antibiotics morning, noon and night for 7 days: noon is 12:00 PM, night is At night, the end day is Fri Dec 18.
let antibioticText = "Take amoxicillin morning, noon and night for 7 days"
let antibiotic = routineDraft(antibioticText)
let antibioticSpec = antibiotic.routine!
precondition(antibiotic.title == "Take amoxicillin" && antibioticSpec.steps.isEmpty && antibioticSpec.rule == .daily,
             "5.3 title: \(antibiotic.title), steps: \(antibioticSpec.steps.map(\.title))")
precondition(antibioticSpec.slots.map(\.daypart) == [.morning, .afternoon, .beforeBed])
precondition(antibioticSpec.slots.map(\.minutes) == [nil, 720, nil] && antibioticSpec.slots[2].context == "At night")
precondition(antibioticSpec.startDay == firstCaptureDay && antibioticSpec.endDay == RoutineDay(rawValue: 20261218))
precondition(antibiotic.itemType == .medicine && antibiotic.routineIssues.isEmpty && antibiotic.canApprove)
precondition(antibiotic.routineNotify == RoutineNotifyChoice.defaults(for: .medicine))
precondition(TypeRecognizer.recognise(title: "Take amoxicillin", items: ["Take amoxicillin"], phrase: antibioticText)
    .score(.medicine) == 7, "5.3: the -cillin suffix 4, take and for 7 days 2, timing 1.")

// 5.4 to 5.7 Lists. Daysera has no lists yet; list capture will call recogniseList with a name and items.
let groceries = TypeRecognizer.recogniseList(title: "Groceries", items: ["milk", "eggs", "bread", "bananas"])
precondition(groceries.type == .shopping && groceries.score(.shopping) == 10, "5.4 points: \(groceries.points)")
let packing = TypeRecognizer.recogniseList(title: "Packing",
                                           items: ["passport", "charger", "adapter", "toothbrush", "swimsuit", "sunglasses"])
precondition(packing.type == .packing && packing.score(.packing) == 10, "5.5 points: \(packing.points)")
precondition(TypeRecognizer.recogniseList(title: "Packing for Rome", items: []).type == .packing)
let todo = TypeRecognizer.recogniseList(title: "To-do", items: ["call the bank", "renew passport", "fix the bike light"])
precondition(todo.type == nil && todo.score(.packing) == 1.5, "5.6 points: \(todo.points)")
let unsure = TypeRecognizer.recogniseList(title: "", items: ["cream", "serum", "milk"])
precondition(unsure.type == nil && unsure.score(.shopping) == 3.5 && unsure.score(.personalCare) == 2.5,
             "5.7 points: \(unsure.points)")
let skincareList = TypeRecognizer.recogniseList(title: "skincare", items: ["cream", "serum", "milk"])
precondition(skincareList.type == .personalCare && skincareList.score(.personalCare) == 7.5 &&
             skincareList.score(.shopping) == 3.5, "5.7 with a title: \(skincareList.points)")

// A title word outweighs items alone, but items that point strongly elsewhere leave it untyped.
let conflicted = TypeRecognizer.recogniseList(title: "Shopping", items: ["passport", "charger", "adapter"])
precondition(conflicted.type == nil && conflicted.score(.shopping) == 6 && conflicted.score(.packing) == 5)
// Phrasing and timing alone never make something Medicine.
let noMedicineWord = TypeRecognizer.recognise(title: "Walk", items: [], phrase: "take a walk every morning for 7 days")
precondition(noMedicineWord.type == nil && noMedicineWord.score(.medicine) == 3)
precondition(TypeRecognizer.hasMedicineWord("take lisinopril") && !TypeRecognizer.hasMedicineWord("take April off"))

// Remembered corrections: the 5.7 list made Personal care by the person.
let learned = TypeRecognizer.corrections(title: "Face things", items: ["cream", "serum", "milk"],
                                         from: nil, to: .personalCare, recognised: unsure)
precondition(learned == [
    TypeMemoryEntry(key: "name:face thing", type: .personalCare, notType: nil),
    TypeMemoryEntry(key: "word:cream", type: .personalCare, notType: .shopping),
    TypeMemoryEntry(key: "word:milk", type: .personalCare, notType: .shopping)
], "Corrections: \(learned)")
let typeMemory = ItemTypeMemory(entries: learned)
let relearned = TypeRecognizer.recogniseList(title: "", items: ["cream", "serum", "milk"], memory: typeMemory)
precondition(relearned.type == .personalCare && relearned.score(.personalCare) == 4 && relearned.score(.shopping) == 1,
             "Corrected words: \(relearned.points)")
let byName = TypeRecognizer.recogniseList(title: "My face things", items: ["soap"], memory: typeMemory)
precondition(byName.fromMemory && byName.type == .personalCare, "The same name gets the person's type.")
let noTypeMemory = ItemTypeMemory(entries: TypeRecognizer.corrections(title: "Morning pills", items: [],
                                                                      from: .medicine, to: nil))
let stillUntyped = TypeRecognizer.recognise(title: "My morning pills", items: ["Vitamin D"],
                                            phrase: "my morning pills every morning", memory: noTypeMemory)
precondition(stillUntyped.fromMemory && stillUntyped.type == nil, "No type is remembered too.")
let pillsText = "Add a pills routine every morning"
let unremembered = routineDraft(pillsText)
precondition(unremembered.title == "Pills" && unremembered.itemType == .medicine)
let pillsMemory = ItemTypeMemory(entries: TypeRecognizer.corrections(title: "Pills", items: [], from: .medicine, to: nil))
let rememberedCapture = CaptureParser(calendar: typeCalendar, today: captureSaturday,
                                      week: PlanningWeek(calendar: typeCalendar, selected: captureSaturday),
                                      defaultDay: nil, defaultKind: .plan, category: .projects,
                                      typeMemory: pillsMemory).drafts(from: pillsText)
precondition(rememberedCapture.count == 1 && rememberedCapture[0].title == "Pills")
precondition(rememberedCapture[0].itemType == nil && rememberedCapture[0].routineNotify == nil,
             "Capture reads the person's corrections before the rules.")

// Section 7 fixes.
let noon = routineDraft("Take vitamin D every day at noon")
precondition(noon.title == "Take vitamin D" && noon.routine!.slots.count == 1, "Noon: \(noon.title)")
precondition(noon.routine!.slots[0].daypart == .afternoon && noon.routine!.slots[0].minutes == 720)
let midday = routineDraft("Stretch at midday every day")
precondition(midday.title == "Stretch" && midday.routine!.slots[0].minutes == 720)
let lunch = routineDraft("Take iron with lunch every day")
precondition(lunch.title == "Take iron" && lunch.routine!.slots[0].daypart == .afternoon &&
             lunch.routine!.slots[0].context == "At lunch" && lunch.routine!.slots[0].minutes == nil)
let breakfast = routineDraft("Take a probiotic after breakfast every day")
precondition(breakfast.routine!.slots[0].daypart == .morning && breakfast.routine!.slots[0].context == "After breakfast")

let threeTimes = routineDraft("Take magnesium three times a day")
precondition(threeTimes.title == "Take magnesium" && threeTimes.routineIssues.isEmpty && threeTimes.routine!.rule == .daily)
precondition(threeTimes.routine!.slots.map(\.daypart) == [.morning, .afternoon, .evening])
let twice = routineDraft("Stretch twice a day")
precondition(twice.title == "Stretch" && twice.routine!.slots.map(\.daypart) == [.morning, .evening],
             "Twice a day is Morning and Evening, so both times can notify.")
let fiveTimes = routineDraft("Take my pills 5 times a day")
precondition(fiveTimes.routineIssues == [.schedule("Choose the times for this routine.")] && !fiveTimes.canApprove)
let everyEightHours = routineDraft("Take ibuprofen every 8 hours")
precondition(everyEightHours.title == "Take ibuprofen" &&
             everyEightHours.routineIssues == [.schedule("Choose the times for this routine.")])

let forAWeek = routineDraft("Take magnesium every evening for a week")
precondition(forAWeek.title == "Take magnesium" && forAWeek.routine!.endDay == RoutineDay(rawValue: 20261218))
let untilFriday = routineDraft("Take amoxicillin every morning until Friday")
precondition(untilFriday.routine!.rule == .daily && untilFriday.routine!.endDay == RoutineDay(rawValue: 20261218),
             "Until Friday ends the routine; it is not a repeat day.")
let untilDate = routineDraft("Take vitamin D every day until Dec 24")
precondition(untilDate.routine!.endDay == RoutineDay(rawValue: 20261224))
let minutesOnly = routineDraft("Stretch every morning for 20 minutes")
precondition(minutesOnly.routine!.endDay == nil, "For 20 minutes is a duration, never an end.")

let notifyMe = routineDraft("Stretch every morning and notify me")
precondition(notifyMe.title == "Stretch" && notifyMe.routineIssues == [.reminder])
precondition(notifyMe.routineNotify == RoutineNotifyChoice.defaults(for: nil, remindMe: true), "Remind me sets Every time.")
for phrase in ["Remind me to stretch every morning", "Please notify me to stretch every morning"] {
    let leading = routineDraft(phrase)
    precondition(leading.title == "Stretch" && leading.routineNotify == notifyMe.routineNotify)
    precondition(leading.routineIssues == [.reminder] && !leading.canApprove)
}
let takeEveryDay = routineDraft("Take vitamin D every day")
precondition(!takeEveryDay.requiresTaskRepeatChoice && takeEveryDay.itemType == .medicine,
             "Take with a medicine word is a routine, not a repeating task.")
precondition(routineDraft("Floss every day").title == "Floss")

let colonSteps = routineDraft("Add a skincare routine: cleanser, serum and sunscreen every morning")
precondition(colonSteps.title == "Skincare" && colonSteps.routine!.slots.map(\.daypart) == [.morning])
precondition(colonSteps.routine!.steps.map(\.title) == ["Cleanser", "Serum", "Sunscreen"], "Colon: \(colonSteps.routine!.steps.map(\.title))")
let clockColon = routineDraft("Stretch every day at 7:30 am")
precondition(clockColon.title == "Stretch" && clockColon.routine!.steps.isEmpty && clockColon.routine!.slots[0].minutes == 450,
             "The colon in a clock time does not start steps.")

let meds = routineDraft("Evening meds: 2 tablets of ibuprofen and magnesium 200 mg every evening")
precondition(meds.title == "Meds" && meds.itemType == .medicine)
precondition(meds.routine!.steps.map(\.title) == ["Ibuprofen", "Magnesium"], "Amounts: \(meds.routine!.steps.map(\.title))")
precondition(meds.routine!.steps.map(\.amount) == ["2 tablets", "200 mg"])

// Review and saved-routine editing use the same step-name binding. Save can
// happen before focus moves, including after a paste or a partial edit.
let originalStep = RoutineStep(title: "Ibuprofen", amount: "2 tablets", slotIDs: [UUID()])
for text in ["Iron 10 mg", "10 mg of iron", "Iron"] {
    let edited = RoutineCapture.editedStep(originalStep, name: text)
    precondition(edited.id == originalStep.id && edited.slotIDs == originalStep.slotIDs)
    precondition(edited.title == "Iron" && edited.amount == (text == "Iron" ? nil : "10 mg"))
}
precondition(RoutineCapture.editedStep(originalStep, name: "Iron 10 m").amount == nil)
precondition(RoutineCapture.editedStep(originalStep, name: originalStep.title) == originalStep)
let amountFirst = RoutineStep(title: "", amount: "1 scoop")
precondition(RoutineCapture.editedStep(amountFirst, name: "Protein").amount == "1 scoop")

for amount in ["0,5 mg", "0.5 mg"] {
    let decimal = routineDraft("Evening meds: \(amount) of melatonin every evening at 8 pm").routine!
    precondition(decimal.steps.count == 1 && decimal.steps[0].title == "Melatonin" && decimal.steps[0].amount == amount)
    precondition(decimal.slots.map(\.minutes) == [1200])
}
let timedDecimals = routineDraft("Vitamin D 0,5 mg in the morning, magnesium 1,5 mg before bed").routine!
precondition(timedDecimals.steps.map(\.amount) == ["0,5 mg", "1,5 mg"])
precondition(timedDecimals.steps.map(\.slotIDs) == timedDecimals.slots.map { [$0.id] })
for replacement in ["Iron 10 mg", "Iron"] {
    switch typeParser.applyCorrection("Change Ibuprofen step in Meds to \(replacement)", to: [meds]) {
    case .applied(let drafts, _):
        let step = drafts[0].routine!.steps[0]
        precondition(step.id == meds.routine!.steps[0].id && step.title == "Iron")
        precondition(step.amount == (replacement == "Iron" ? nil : "10 mg"))
    default:
        preconditionFailure("Expected a step correction")
    }
}

let workout = routineDraft("Workout: 3 sets of 10 squats and plank 3 x 30 every Monday")
precondition(workout.title == "Workout" && workout.routine!.rule == .weekdays([2]) && workout.itemType == .workout)
precondition(workout.routine!.steps.map(\.title) == ["Squats", "Plank"] && workout.routine!.steps.map(\.amount) == ["3 sets of 10", "3 x 30"])

precondition(routineDraft("Stretch in the morning every day").title == "Stretch", "“in the” goes with the part of the day.")
let skincareByTime = routineDraft("Cleanser and serum in the morning, night cream before bed")
precondition(skincareByTime.title == "Skincare" && skincareByTime.itemType == .personalCare,
             "A typed routine with two times and no name is named after its type.")
precondition(skincareByTime.routine!.steps.map(\.title) == ["Cleanser", "Serum", "Night cream"])

precondition(typeParser.drafts(from: "Book a hotel for 3 days").first?.routine == nil, "A stay is not a routine.")
precondition(typeParser.drafts(from: "Meet Sam at noon").first?.routine == nil, "One part of the day alone is not a routine.")

// What existing captures still do.
let evening = routineDraft("Every evening, I want to cleanse my face, apply my serum, and moisturize.")
precondition(evening.title == "Evening routine" && evening.routine!.steps.count == 3 && evening.itemType == .personalCare)
let plainSkincare = routineDraft("Add skincare every evening.")
precondition(plainSkincare.title == "Skincare" && plainSkincare.itemType == .personalCare && plainSkincare.routineNotify == nil)

// Inserting or reordering times keeps the steps with their original part of the day.
let reordered = RoutineCapture.scheduleCorrection("every evening, before bed and morning", routine: vitaminsSpec)!.slots!
precondition(reordered.count == 3 && reordered[1].id == bedTime && reordered[2].id == morningTime)
precondition(vitaminsSpec.steps(for: reordered[0].id).isEmpty)
switch typeParser.applyCorrection("Change Vitamins to every morning.", to: [vitamins]) {
case .clarification(let message):
    precondition(message.contains("Magnesium"))
default:
    preconditionFailure("Removing Magnesium's only time requires clarification")
}

var strayStep = vitaminsSpec
strayStep.steps[2].slotIDs = [UUID()]
do {
    try strayStep.validate()
    preconditionFailure("A step must belong to one of the routine's times.")
} catch RoutineError.invalid(let message) {
    precondition(message == "Choose a time for Magnesium.")
} catch {
    preconditionFailure("Unexpected error: \(error)")
}
var longAmount = faceWashSpec
longAmount.steps[0].amount = String(repeating: "a", count: 41)
do {
    try longAmount.validate()
    preconditionFailure("An amount is at most 40 characters.")
} catch RoutineError.invalid(let message) {
    precondition(message == "Use 40 characters or fewer for an amount.")
} catch {
    preconditionFailure("Unexpected error: \(error)")
}

let medicineDefaults = RoutineNotifyChoice.defaults(for: .medicine)
precondition(medicineDefaults.adjusted(from: .medicine, to: nil) == RoutineNotifyChoice())
var personChoice = medicineDefaults
personChoice.followUpMinutes = 120
precondition(personChoice.adjusted(from: .medicine, to: nil) == RoutineNotifyChoice(followUpMinutes: 120),
             "A follow-up the person chose stays when the type changes.")
precondition(faceWashSpec.displaySymbol(type: .personalCare) == "sparkles")
var chosenSymbol = faceWashSpec
chosenSymbol.symbol = "moon.stars"
precondition(chosenSymbol.displaySymbol(type: .personalCare) == "moon.stars")

let savedReview = try JSONDecoder().decode([CaptureDraft].self, from: JSONEncoder().encode([vitamins, antibiotic, meds]))
precondition(savedReview == [vitamins, antibiotic, meds], "Types, notification requests, times and amounts survive a saved review.")
let olderDraft = try JSONDecoder().decode(CaptureDraft.self, from: Data(#"{"kind":"Plan","title":"A task"}"#.utf8))
precondition(olderDraft.itemType == nil && olderDraft.itemTypeSource == nil && olderDraft.routineNotify == nil)
let emptyChoice = try JSONDecoder().decode(RoutineNotifyChoice.self, from: Data("{}".utf8))
precondition(emptyChoice == RoutineNotifyChoice())
print("Routine capture fixes, the six types, points, thresholds, precedence and remembered corrections passed.")
