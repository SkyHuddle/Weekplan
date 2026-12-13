# Daysera: routines that cover medicine and care, and lists Slate recognises

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. It has no frames or mock page yet (section 6 lists the mockups needed). The owner's decisions of 12 December 2026 (section 9) are newer than [`../decisions.md`](../decisions.md).


December 12, 2026. Status: **approved**: the owner approved all five decisions in section 9 on December 12, 2026. **Partly built** on
branch `wp/routine-logic` (not merged; CI passed on December 12): steps that belong to some times and free-text amounts, the first-day
rule, the six recognised types with remembered corrections (`TypeRecognizer`, `TypeMemory`), the capture fixes in section 7 (Review
still says routine reminders are unavailable), and a pure notification planner that schedules nothing yet. No new screens are built
(section 6). It builds on rules.md (kit v2.16), the
lists spec (v39), the reminders spec (v40), the Numo round (v41), the habits and focus spec, the scope audit (v38), the engineering and
product plans and [`../decisions.md`](../decisions.md). Where this spec changes one of those, it says so in a line that starts **Changes:**.

The owner asked for two things:

1. "Properly cover things like an evening face-wash routine and a medicine checklist taken through the day. Figure it out, give your
   recommendations and do the logic."
2. "It would be cool if we had auto tagged lists / to do lists and it would know what they are."

**Interpretation of request 2 (mine, not the owner's words):** when someone captures or creates a list or a routine, Slate recognises
what sort of thing it is (groceries, packing, medicine, skincare, a workout, chores and so on), labels it, and gives it the right icon
and the right behaviour for that sort of thing, with nothing to set up. The person can change or remove the label in one place, and
Slate remembers the change.

## Terms used in this spec

| Term | Meaning |
|---|---|
| **Kind** | Existing word (rules §16): what an item *is* in Daysera: Task, Idea, On a list, Routine. Shown by the kind button in capture review. |
| **Type** | **New.** What sort of list or routine it is: Shopping, Packing, Medicine, Personal care, Workout, Chores. A type is optional. Kind and type are separate: a Medicine *type* can be on a routine (pills through the day) or on a list (things to get from the pharmacy). |
| **Time** | Existing word in the routine editor ("Add another time"); in code a `RoutineSlot`. One part of the day (Morning, Afternoon, Evening, Before bed, Anytime), an optional clock time and an optional label ("After dinner"). |
| **Step** | Existing word; in code a `RoutineStep`. One thing to tick inside a routine: "Cleanser", "Vitamin D". This spec keeps "step" on screen; the brief's "items" means steps. |
| **Occurrence** | Existing; one time of one routine on one day ("Vitamins, Morning, Sat Dec 12"). It is ticked, partly ticked, skipped or left. |
| **Notify mode** | **New.** Which times of a routine notify: *Timed only* (times with a clock time), *Every time*, or *Off*. |
| **Follow-up** | **New.** One extra notification for an occurrence that still is not checked off a set time after its first notification. |
| **Private text** | **New.** Notification wording that does not show the routine's name or its steps. |
| **Part time** | Existing (reminders spec §2.4): the clock time a part of the day notifies at, set in Settings › Notifications (Morning 8:00 AM, Afternoon 1:00 PM, Evening 6:00 PM). This spec adds Before bed. |
| **Type memory** | **New.** What Slate keeps on the iPhone when the person corrects a type, so the same mistake is not made twice. |

---

## 1. Recommendations on one page

| # | Recommendation | Why |
|---|---|---|
| 1 | **A step can belong to some times of a routine, not all.** Each step gets an optional list of the times it belongs to; empty means every time (today's behaviour). One routine "Vitamins" holds Vitamin D and Omega 3 in the Morning and Magnesium Before bed. | Medicine and supplements differ by time of day. Tagging steps (rather than copying a list per time) keeps one ordered list, lets the same pill sit at two times as one step, and leaves every existing routine unchanged. |
| 2 | **A step can carry a free-text amount** ("2 tablets", "500 mg", "3 × 10"). Shown in grey after the name; never read, counted or checked by Daysera. | People need to see the dose they wrote, but any arithmetic on it would be medical logic the product plan rules out. |
| 3 | **Each time of a routine is its own notification**, scheduled one occurrence at a time (never as an iOS repeating request), and removed when that time is checked off or skipped. | A repeating request cannot be cancelled for one day, so a pill ticked at 7:50 AM would still buzz at 8:00 AM. Per-occurrence requests follow ticks, skips, pauses and edits exactly. |
| 4 | **Notify mode defaults: Timed only for every routine** (the decided R1 rule: a routine notifies at its start time, rules §18), **Every time** when the person said "remind me", and **Every time for the Medicine type**, shown as a Notify chip before Add. | Keeps "no notification the person did not ask for" (scope audit A6 rule 7) for everything except medicine, where a silent default is the bigger risk. The chip makes the default visible and one tap to undo. Owner decision 1. |
| 5 | **A time without a clock time notifies at its part time.** Morning 8:00 AM, Afternoon 1:00 PM, Evening 6:00 PM (already decided), **Before bed 9:30 PM** (new), Anytime has none (it asks "Pick a time to be notified"). | One setting, already in Settings, already explained in capture. Anytime has no sensible default. |
| 6 | **"Mark done" on the notification** checks off every step of that time without opening the app when the time has four steps or fewer; with five or more, the notification has Snooze and Skip only and a tap opens the checklist. | Four names fit in the body, so the person sees what they are marking. Ticking a longer unseen list blindly is more likely wrong than helpful. |
| 7 | **One follow-up, on by default only for Medicine**, 1 hr after the time's notification, only if the occurrence is still not checked off and not skipped. Never the word "missed", no counts of days, no streaks. | One nudge covers the real failure (seen, put down, forgotten) without becoming nagging. "Not checked off yet" reuses History's wording. |
| 8 | **Medicine notifications use private text by default**: "Morning routine · 2 steps · 8:00 AM", not "Amoxicillin". The person can turn names on per routine. | Product plan §J: no medical names in notification text unless the person turns it on. Lock Screens are seen by others. |
| 9 | **No refill counts, no dose maths, no interaction checks, no advice**, ever, from rules or from the model. Suggest steps (R2-24) is hidden on Medicine routines. | A wrong "you have 3 left" is a health claim. Apple's Foundation Models rules forbid medical-domain outputs. A person who wants a refill prompt can add a repeating task ("Order more Vitamin D", every 4 weeks), which already exists. |
| 10 | **Six types in the first version**: Shopping, Packing, Medicine, Personal care, Workout, Chores. Each changes only defaults (icon, notification defaults, privacy, one reuse behaviour). "Watch and read" waits for Release 2. | Short enough to recognise well and test fully; each one changes something real. Watch and read needs a non-reusable list, which changes the approved list page. Owner decision 5. |
| 11 | **Recognition is rules on the iPhone**, in `PlannerCore` beside today's parser: title words, a lexicon per type, phrasing and structure, added up as points. A type is applied only at **4 points or more with a lead of 2**; otherwise nothing is applied. Medicine needs a lexical signal and is never applied by the model alone. | Today's capture is rule-based English regex on the iPhone (verified, section 4.1); the plan says the app never depends on AI. Points make the threshold testable on Linux in CI. |
| 12 | **A type never changes the kind** (list or routine). Timing words do that. Types never restrict anything: every default they set can be changed or turned off. | Predictable: the person's words decide what they get; the type only decorates and sets defaults. |
| 13 | **The type shows as a type chip** on a single captured item and as a **Type** submenu in the kind menu, and the kind button draws the type's glyph. On the routine sheet and the list page it is a **Type** row. | Changes the brief's starting point: a single captured item has no kind button (task spec, assumption 1), and the most common case (one routine said at once) would have had no way to correct the type. |
| 14 | **Corrections are remembered** by name (the same name gets the person's type next time) and by step or item (the words that misled the rules stop counting for that type). On the iPhone only; cleared by Delete everything. | "It would know what they are" has to include learning from the person, without a hidden model. |
| 15 | **Lists and routines stay two things.** The kind menu already is the switch ("List" or "Routine · Repeats"). | They tick differently: a list item stays checked until the person unchecks it (across days); a routine step resets every occurrence and keeps history. Merging them would reopen the approved Lists design and the routine engine for no new ability. Conversion between them is a Release 2 menu item. |
| 16 | **Capture fixes** for "noon", "N times a day", "for 7 days", "remind me", a colon before the steps, steps that belong to one time, and amounts (section 7). | Each one fails today in the code; the examples in section 5 depend on them. |
| 17 | **First-day rule:** when a routine is created, a time whose part of the day has already ended that day is not shown that day. | Today a routine made at 3:00 PM shows its Morning occurrence as "To do" and later "Not checked off" in History for a time that never had a chance. |

---

## 2. Data model

### 2.1 What exists (verified in `RoutinePlanning.swift` and `RoutineStore.swift`)

- `RoutineSpec` (Codable, stored as JSON in `RoutineRevision.specData`): `title, notes, symbol = "repeat", color, tagKeys, rule,
  slots: [RoutineSlot], steps: [RoutineStep], startDay, endDay, durationMinutes, tagLabels`. Revisions are effective-dated; edits apply
  from a chosen day (the editor's minimum is tomorrow; the store refuses today if today has recorded activity).
- `RoutineSlot`: `id, daypart (Morning, Afternoon, Evening, Before bed, Anytime), minutes: Int?, context: String?`.
- `RoutineStep`: `id, title`. One step list, shared by every slot.
- `RoutineOccurrence` (projected, not stored unless changed): key `routineID/dayKey/slotID`; `completedSteps: [UUID: Date]`,
  `completedAt`, `skippedAt`. `completedStepCount`, `nextUncheckedStep`, `resumeCandidate` and the store's `toggle`, `markAllDone`,
  `reopen` and `RoutineProgress.updateParent` all read `spec.steps`.
- SwiftData models: `RoutineDefinition (key, createdAt, revisionMarker)`, `RoutineRevision`, `RoutineOccurrenceRecord`.
- `CaptureDraft` (custom decoder with `decodeIfPresent` for every newer field) carries `routine: RoutineSpec?` and
  `routineIssues: [RoutineCaptureIssue]`, where `.reminder` makes Review say "Reminders for routines are unavailable."
- Lists (`ItemList`, `ListItem`) are not built; F14 adds them (lists spec §4).

**A trap to avoid:** `RoutineSpec`, `RoutineSlot` and `RoutineStep` use synthesized `Codable`. A synthesized decoder ignores default
values: a new non-optional field with a default (`var amount: String = ""`) makes every stored spec fail to decode. **Every new field
below is optional**, or the type gets a hand-written decoder, as `CaptureDraft` already has.

### 2.2 Changes

**`RoutineStep`** (inside the dated spec JSON; no SwiftData change)

```swift
// Before
struct RoutineStep: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var title: String
}

// After
struct RoutineStep: Codable, Equatable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var amount: String? = nil        // free text: "2 tablets", "500 mg". Never parsed after capture.
    var slotIDs: [UUID]? = nil       // nil = every time of the routine (today's behaviour)
}
```

**`RoutineSpec`**: one new helper, no new stored field.

```swift
extension RoutineSpec {
    /// The steps that belong to one time, in list order.
    func steps(for slotID: UUID) -> [RoutineStep] {
        steps.filter { $0.slotIDs.map { $0.contains(slotID) } ?? true }
    }
}
```

`validate()` gains: every `slotIDs` is non-empty and a subset of `slots.map(\.id)` ("Choose a time for Magnesium."); an `amount` is at
most 40 characters. `normalizedSpec` turns an empty `slotIDs` or one that lists every slot into `nil`, and trims `amount` (empty → `nil`).
Removing a time in the editor moves the steps that belonged only to it onto every time and says so in the editor ("Magnesium now
shows at every time."), so nothing silently disappears.

**`RoutineOccurrence`**: every reader of `spec.steps` changes to the time's own steps.

```swift
extension RoutineOccurrence {
    var steps: [RoutineStep] { spec.steps(for: slot.id) }
}
// completedStepCount, nextUncheckedStep, resumeCandidate, RoutineStore.toggle (step membership check),
// markAllDone, reopen and RoutineProgress.updateParent(using:) take occurrence.steps, not occurrence.spec.steps.
```

A time whose filtered list is empty behaves as a routine without steps does today: one tick for the whole time.

**`RoutineDefinition`** (SwiftData; three optional properties, a lightweight migration that rides F14's Schema V2)

```swift
// Before
@Model final class RoutineDefinition {
    var key: UUID
    var createdAt: Date
    var revisionMarker: UUID
}

// After
@Model final class RoutineDefinition {
    var key: UUID
    var createdAt: Date
    var revisionMarker: UUID
    var typeName: String?        // ItemType.rawValue; nil = no type
    var typeSourceName: String?  // "recognised" | "person"
    var notifyData: Data?        // JSON RoutineNotifyChoice; nil = defaults (section 3.2)
}
```

Type and notification choices live on the definition, **not** in the dated spec, because a person who turns notifications off or
corrects a type means *now*, not "from tomorrow", and the store refuses a same-day spec edit once today has a tick.

```swift
enum ItemType: String, Codable, CaseIterable {
    case shopping, packing, medicine, personalCare, workout, chores
}

enum TypeSource: String, Codable { case recognised, person }

struct RoutineNotifyChoice: Codable, Equatable {
    enum Mode: String, Codable { case timedOnly, everyTime, off }
    var mode: Mode
    var followUpMinutes: Int?      // nil = no follow-up; 30, 60 or 120
    var privateText: Bool          // true = no routine or step names in notification text
    var timeSensitive: Bool        // per routine, off unless the person turns it on (reminders spec §2.1)
    var silentSlotIDs: [UUID]      // times the person turned off one by one
    // Hand-written init(from:) with decodeIfPresent and these defaults:
    // mode .timedOnly, followUpMinutes nil, privateText false, timeSensitive false, silentSlotIDs [].
}
```

**`ItemList`** (planned in F14; add before F14 freezes): `typeName: String?`, `typeSourceName: String?`. `ListItem` is unchanged (lists v1
keeps quantities in the item's words).

**`CaptureDraft`**: `itemType: ItemType?`, `itemTypeSource: TypeSource?`, `routineNotify: RoutineNotifyChoice?`, each read with
`decodeIfPresent`. `RoutineCaptureIssue.reminder` is retired (section 7): an old saved review session that still holds it decodes it,
sets `routineNotify.mode = .everyTime` and drops the issue.

**`TypeMemory`** (new SwiftData model, rides F14 if F14 is not yet frozen, otherwise its own schema step in the store lane)

```swift
@Model final class TypeMemory {
    var key: String          // "name:morning pill" or "word:cream"
    var typeName: String?    // the person's type; nil = "no type" for a name, or "not this type" for a word
    var notTypeName: String? // for word entries: the type this word must stop counting toward
    var updatedAt: Date
}
```

### 2.3 Migration of existing routines

1. **Specs.** Stored JSON has no `amount` or `slotIDs`; both decode as `nil`, which means "every time" and "no amount". Behaviour is
   identical. A golden fixture test (F09) decodes a pre-change spec and checks that every occurrence has the same steps as before.
2. **Definitions.** New properties are `nil`: no type, notify choice defaults. The default for a routine with no type is
   **Timed only**, which is exactly the decided R1 rule (rules §18: only routines with a start time notify). The shipped app schedules
   no notifications today, so no one loses one.
3. **Backfill of types, once,** in the launch backfill service guarded by `dataVersion` (F14's pattern): run the recogniser
   (section 4) on each routine's title and steps. Above the threshold it writes `typeName` with source `recognised`. It changes nothing
   else: no notification is turned on by a backfill. A routine backfilled as Medicine gets `privateText = true` (the safe direction).
   The icon follows the type only where `symbol` is still `"repeat"` (section 4.6).
4. **Undo receipts and occurrence records** need nothing: progress is keyed by step ID per occurrence, and step IDs are unchanged.
5. **Export (F20)** gains the three definition fields, list type fields and `TypeMemory`; **Delete everything** deletes `TypeMemory`.

### 2.4 First-day rule (small projection change)

In `RoutineStore.occurrences(from:through:)`, on the day the routine was created (`RoutineDay(definition.createdAt)`), skip a projected
time whose part of the day has ended at `createdAt` (part ends come from Settings › Parts of the day, R1-18b; before that build, Morning
ends 12:00 PM, Afternoon 5:00 PM, Evening and Before bed at midnight, Anytime never). A timed slot uses its clock time plus 60 minutes
instead of the part end. Recorded occurrences are never hidden.

---

## 3. Reminder logic

### 3.1 How this fits the reminders spec and R1-12

The reminders spec (v40) governs: the 64 rule, refills at every wake point (§4.4), stable identifiers, wall-clock times, permission
states, Upcoming notifications, "not sent". This section adds routines to that machinery.

**Changes:**
- Reminders spec §4.3 identifier `routine.{id}` becomes per occurrence: `routine.{routineID}.{dayKey}.{slotID}`, its follow-up
  `routine.{routineID}.{dayKey}.{slotID}.followup`, its snooze `snooze.routine.{routineID}.{dayKey}.{slotID}`. Thread: `routine.{routineID}`.
- Reminders spec §4.2: "a repeating request counts once; use it when every occurrence is the same" stays true for tasks (Weekly review),
  but **routines never use repeating requests**, because a tick or skip must silence one day's notification (recommendation 3).
- Engineering plan F18: the routine categories "Start Routine and Skip Today" become `ROUTINE` (Mark done · Snooze 10 min · Skip) and
  `ROUTINE_LONG` (Snooze 10 min · Skip). "Start" is the tap. "Skip Today" becomes "Skip", because a routine with two times skips one time,
  not the day.
- Engineering plan R1-12's **N3 "routine start"** becomes **N3 "routine times"**: Timed only by default, as decided, plus Every time
  when asked or for Medicine.
- Reminders spec §5.1 group "When you say “in the morning”" gains **Before bed 9:30 PM** and a wider footnote (section 3.4).

### 3.2 Which times notify

For each active routine (visibility `active` that day, inside start and end day, rule includes the day), for each time on that day:

| Notify mode | A time with a clock time | A time without one |
|---|---|---|
| **Timed only** (default; also every routine that has no notify choice stored) | notifies at its clock time | does not notify |
| **Every time** | at its clock time | at its part time (3.4); Anytime: no notification, and the routine sheet's Notify row says "Anytime has no time. Pick one to be notified." |
| **Off** | no | no |

A time in `silentSlotIDs` never notifies. Permission denied or hidden: nothing is scheduled and the routine's Notify row says
"Notifications are off for Daysera" with Open iPhone Settings (reminders spec §5).

**Defaults when a routine is made:**

| How it was made | Mode | Follow-up | Private text |
|---|---|---|---|
| Any routine with no type, Personal care, Workout, Chores | Timed only | none | off |
| The person said "remind me" / "notify me" | Every time | none (Medicine: 1 hr) | as the type says |
| Medicine type | **Every time** (shown as a Notify chip before Add; owner decision 1) | **1 hr** | **on** |
| The Weekly Reset template (exists in code) | Timed only | none | off |

The permission primer follows the reminders spec §5: the first time a routine would schedule anything and permission was never asked,
the routine is saved first, then the primer, then the iPhone alert.

### 3.3 When notifications are scheduled and rescheduled

Routine notifications are planned by the same `NotificationPlanner.plan(snapshot, settings, now)` (F18) from projected occurrences
(`RoutineStore.occurrences(from:through:)`), so every rule the store already applies (revisions by day, pause, resume day, archive,
start and end day, moved occurrences, the first-day rule) is applied to notifications for free.

| Event | What happens to notifications |
|---|---|
| Routine created | Refill. Its occurrences from now on are wanted (horizon in 3.6). |
| **A step ticked** (app, widget, notification, Siri) | The occurrence is partly done: its pending request keeps its identifier and its body is rewritten ("1 of 2 left: Omega 3 · 8:00 AM"); same for its follow-up. |
| **All steps ticked**, or a step-less time ticked | Its pending request and follow-up are removed; its delivered notification is removed (`removeDeliveredNotifications`). |
| Undo / Reopen | If the time's fire time is still ahead, the request is added back; if only the follow-up's time is ahead, the follow-up is added back. |
| **Skip** (app or the notification's Skip) | Pending request and follow-up removed; delivered notification removed. Reopen restores as Undo does. |
| **Move** an occurrence to another day (existing `move`) | Its requests follow `scheduledDay`. |
| **Pause** (with or without a resume day) | Refill. Paused days are not projected, so their requests are removed. A resume day inside the routine horizon (3.6) gets its requests in the same refill; a later one gets them at a later refill, like any day beyond the horizon. |
| **Archive / Delete** | All its pending requests removed; delivered ones removed. |
| **Edit that applies from tomorrow** (the editor's "Changes begin") | Today's requests are untouched (today still uses the old revision). From the effective day, requests are built from the new revision: new times get requests, removed times lose theirs, a changed clock time replaces the request (same identifier, new trigger: the scheduler compares trigger date, title and body, and removes and re-adds when any differ). |
| **Notification choices changed** (mode, follow-up, private text, a silent time) | Applies at once, today included: these live on the definition, not the dated spec. Refill. |
| **Type changed** | Only what the type's defaults touched and the person has not overridden changes (section 4.6). Refill. |
| **Part times changed** in Settings | Refill: every time that uses a part time moves; times with a clock time do not. |
| **Time-zone change** (`NSSystemTimeZoneDidChange`) | Routine times are wall-clock, like tasks (reminders spec §4.6): one-off `UNCalendarNotificationTrigger` with year, month, day, hour and minute and **no time zone**, so iOS fires 8:00 AM local in the new zone before Daysera even runs. On the next run the planner recomputes civil days in the new zone. Follow-ups and snoozes are **absolute moments** (time zone set in the components). |
| **Daylight saving** | `RoutineDay.instant(at:)` already resolves a missing time forward and a repeated time to the first instant; the planner uses it. |
| **Clock change** (`NSSystemClockDidChange`) | Refill; nothing already passed is registered. |
| **The routine's end day passes** | Nothing after the end day is wanted. The last day's requests fire normally. |
| Yesterday's routine ticked (R2, habits spec §17b) | No effect on notifications (they were for yesterday). |

### 3.4 Clock times for times without one

| Part of the day | Notifies at (default) | Where it is set |
|---|---|---|
| Morning (also "When I wake up", "After breakfast") | 8:00 AM | Settings › Notifications › When you say “in the morning” (exists) |
| Afternoon (also "At lunch") | 1:00 PM | same (exists) |
| Evening (also "After dinner") | 6:00 PM | same (exists) |
| **Before bed** (also "At night") | **9:30 PM (new)** | same group, new row |
| Anytime | none | the routine's own times |

A labelled time uses its part's time ("After dinner" → 6:00 PM); the person sets a clock time on that time to change it. The group's
footnote becomes: "The time a notification uses for “remind me in the morning” and for a routine time with no clock time. When the
parts of your day start is set in Parts of the day."

**Changes:** reminders spec §5.1 item 3 (adds Before bed, widens the footnote). Before bed 9:30 PM is owner decision 4.

### 3.5 The follow-up

- **When:** at the occurrence's fire time + `followUpMinutes` (default 60; choices 30 min, 1 hr, 2 hr), if at that moment the
  occurrence is not completed and not skipped. Because the app is not running then, the follow-up is a pending one-off request
  registered with the first one and **removed** whenever a tick, skip or snooze makes it unnecessary (every tick runs Daysera code:
  in the app, the widget's App Intent, or the notification action).
- **At most one per occurrence.** A snooze replaces it: snoozing removes the follow-up, and the snoozed notification is the reminder.
- **Not sent** if the same routine's next time that day fires before the follow-up would (the next notification covers it), or if the
  follow-up would fire after 11:00 PM.
- **Defaults:** on (1 hr) for Medicine; off for every other type and for no type; the person can turn it on for any routine.
- **Words:** "Not checked off yet" (History's own status wording). Never "missed", "late", "overdue", "forgot", "again", a count of
  days, or a streak.
- **Counts toward the 64** like any request, but only within the next 48 hours (3.6).
- Quiet hours (F18) do not apply: the person turned the follow-up on (it is shown on the routine sheet with its time).

### 3.6 The 64 budget with many routines (concrete rule)

The reminders spec's rule stands: build everything wanted, sort by fire time, register the first 64, mark the 64th as last held.
Routines repeat for ever, so "everything wanted" needs a horizon:

1. **Routine first notifications** are wanted for **today and the next 6 days** (7 civil days).
2. **Follow-ups** are wanted only when they fire **within the next 48 hours**.
3. **Snoozes, tasks, the Morning brief and the rest** keep their reminders-spec rules.
4. Sort the whole set by fire time; ties go task, routine, follow-up, then identifier. Register the first 64. Never register anything
   already passed.
5. The count line "Notifications set: N" counts what is wanted under 1 to 3. The last held notification keeps its second line ("Open
   Daysera to set your next 7 notifications.").

Worked example (Saturday, December 12, 9:00 PM; the person has Vitamins at Morning and Before bed, Every time, follow-up 1 hr; Amoxicillin
at Morning, 12:00 PM and At night until Fri Dec 18, Every time, follow-up 1 hr; Gym Mon, Wed, Fri at 6:30 PM, Timed only; Skincare Morning
and Evening, Timed only, no clock time; 9 timed tasks with notifications over the next week):

| Wanted | Count |
|---|---|
| Vitamins: tonight's Before bed (this morning has passed) + 2 a day Sun to Fri | 13 |
| Amoxicillin: tonight + 3 a day Sun to Fri (its end day) | 19 |
| Gym: Mon, Wed, Fri at 6:30 PM | 3 |
| Skincare: no clock time, Timed only | 0 |
| Follow-ups firing before Mon 9:00 PM: Vitamins 4 (Sat 10:30 PM, Sun 9:00 AM, Sun 10:30 PM, Mon 9:00 AM), Amoxicillin 6 | 10 |
| Tasks | 9 |
| **Total** | **54: all held**, "54 set. iPhone holds all of them." |

If the same person also took a third medicine routine at three times a day, the total would pass 64; the earliest 64 are held (about
five days ahead), the 64th carries the refill line, and Daysera refills on the next open, widget tick or notification action. Nothing is
ever dropped silently: what passes while not held is reported once as "2 notifications weren't sent · Show" (reminders spec §4.5).
Device test to add to reminders spec §12: a one-off wall-clock request whose time is skipped by a time-zone change (flying east past
8:00 AM): check whether iOS delivers it late or drops it. The intended result is that it is dropped and Daysera reports it as not sent.

**Why not merge notifications that fire at the same minute** (three routines all at Morning, 8:00 AM)? It would save budget, but a merged
notification cannot have an exact "Mark done". Not in R1; the planner logs how often merging would have helped, and R2 decides on data.

### 3.7 Wording

All times use the 12-hour clock with AM/PM and no-break spaces (rules §9). Titles and bodies follow the reminders spec §3 pattern.

| Case | Title | Body |
|---|---|---|
| One time, steps | `Skincare` | `Cleanser, Toner, Moisturizer · 6:00 PM` |
| A routine with two or more times adds the time | `Vitamins · Morning` | `Vitamin D (1 capsule), Omega 3 (2 capsules) · 8:00 AM` |
| More than three steps | `Morning reset` | `Make the bed, Stretch, Water and 1 more · 7:00 AM` |
| No steps | `Take amoxicillin · 12:00 PM` | `12:00 PM` (with a tag: `12:00 PM · Health`) |
| Partly done when it fires | `Vitamins · Morning` | `1 of 2 left: Omega 3 · 8:00 AM` |
| Follow-up | `Vitamins · Morning` | `Not checked off yet: Omega 3 · since 8:00 AM` |
| **Private** | `Morning routine` (the time's label: `Before bed routine`, `12:00 PM routine`, `After dinner routine`) | `2 steps · 8:00 AM`; no steps: `8:00 AM` |
| Private follow-up | `Morning routine` | `Not checked off yet · since 8:00 AM` |
| Snoozed | as the first | as the first, the time replaced by `Snoozed from 8:00 AM` |
| Last held | as its own | its body, then the second line `Open Daysera to set your next 7 notifications.` |

Every category sets `hiddenPreviewsBodyPlaceholder` to "Daysera" so a Lock Screen with previews hidden shows nothing more. Private
text also applies wherever a routine's name would appear outside the app (widget rows use `privacySensitive()`; the R2 routine Live
Activity says "Routine · Step 2 of 3").

### 3.8 Actions

| Category | When | Actions (long press) | Tap |
|---|---|---|---|
| `ROUTINE` | the time has 0 to 4 steps | **Mark done** (background; checks off every step of this time: `RoutineStore.markAllDone`, then removes the delivered notification and the follow-up, writes nothing else) · **Snooze 10 min** (background; one-off in the same thread) · **Skip** (background; `RoutineStore.skip`) | opens Plan at the routine's row and opens its checklist sheet for that time |
| `ROUTINE_LONG` | 5 or more steps | **Snooze 10 min** · **Skip** | the same |

- `authenticationRequired` is off for all three, as for tasks; Skip is not destructive (Reopen undoes it).
- The action handler fetches the occurrence fresh by its key; if the routine changed underneath (`RoutineError.changed`) it retries once
  with the fresh occurrence, and if the occurrence no longer exists it removes the notification and does nothing else.
- A routine's expanded notification (R1-25's content extension) shows the time's steps as rows with their amounts and the same Snooze
  until choices as tasks, except **Tomorrow**, which is not offered for routines (a routine time is not moved by a notification).
- VoiceOver: "Mark Vitamins, Morning, done", "Skip Vitamins, Morning".

---

## 4. Type recognition

### 4.1 How capture understands words today (verified)

`CaptureParser.drafts(from:)` (`Planning.swift`) splits a sentence into clauses and calls `RoutineCapture.parse` (`RoutineCapture.swift`),
which is **rule-based English regular expressions** (`NSRegularExpression`), **pure Foundation**, running **on the iPhone**. There is no
model anywhere in the app today (no `FoundationModels`, `NaturalLanguage` or network code). The engineering plan moves this code into
`PlannerCore` (F07), tested on Linux; the on-device model arrives in stages behind a flag (§6.4, A0 to A4) and the app must work without it.

**So recognition is designed the same way:** a pure-Swift `TypeRecognizer` in `PlannerCore`, deterministic, with lexicons shipped in the
app, tested on Linux against the capture corpus. Nothing leaves the iPhone (rules §12; product plan: medical items are "Sensitive, on
device only").

| Runs where | What |
|---|---|
| `PlannerCore` (iPhone; Linux in CI) | `TypeRecognizer.recognise(title:items:phrase:structure:memory:) -> TypeResult` (type or none, points per type, the signals that fired) |
| `PlannerStore` (iPhone) | `TypeMemory` read and write; the backfill |
| On-device model, from A2 (Release 2) | may only break a tie between types that already have 2 points or more from rules; never introduces Medicine; never runs on medicine text at all once Medicine is a candidate (Apple's acceptable-use rules for medical domains) |
| Nothing | off the iPhone |

### 4.2 The types for the first version

| Type | Usual kind | Glyph | Why it earns a place |
|---|---|---|---|
| **Shopping** | list | the kit's Groceries basket | The most common list (scope audit: about 1.6 grocery trips a week). Covers groceries and other shops; the name tells them apart (Groceries, Hardware store). Its lexicon is the lists spec's no-comma lexicon, so recognition and splitting share one word list. |
| **Packing** | list | the kit's suitcase (Packing for Lisbon) | Reused trip after trip, so it gets the one reuse behaviour (4.6). Distinct vocabulary (charger, passport). |
| **Medicine** | routine (a list when nothing is timed: a pharmacy run) | pill (new kit glyph) | The owner's case. The only type that changes notifications and privacy. |
| **Personal care** | routine | the existing `sparkles` (the editor's "Skincare") | The owner's face-wash case: skincare, teeth, hair, shaving. |
| **Workout** | routine | the existing strength figure | Common routine on set weekdays; existing icon; clear vocabulary (squats, reps). |
| **Chores** | routine on a day, or a list | the existing `house` | Common weekly routine ("Saturday chores"); clear vocabulary. |

**Release 2: Watch and read** (books to read, shows to watch). It needs a list whose checked items are kept as a record rather than
reused, which changes the approved list page; owner decision 5. **Not types:** work, errands, study, pets, baby. They are tasks or tags,
or too rare to justify a lexicon now; each can be added later as data plus tests.

### 4.3 Signals and points

Text is lowercased; US and UK spellings are both in every lexicon (moisturizer, moisturiser). A lexicon entry matches an item or a title
when it appears as whole words in it ("renew passport" contains "passport").

| Signal | Points | Examples |
|---|---|---|
| **Title word** for the type (the name said, or the noun before "list" / "routine") | **5** | Shopping: grocery, groceries, shopping, supermarket, food shop, hardware store. Packing: packing, pack, trip, holiday, vacation, suitcase. Medicine: medicine, meds, medication, pills, tablets, vitamins, supplements, prescription, antibiotics, inhaler. Personal care: skincare, skin care, face wash, facial, grooming, teeth, haircare, self-care. Workout: workout, gym, training, exercise, leg day, push day, run plan. Chores: chores, cleaning, housework, tidy, tidying. |
| **Items in the type's lexicon** | **4 × (matching items ÷ all items)**, rounded to 0.5; one matching item is enough (example 5.6: 1 of 3 → 1.5), as `TypeRecognizer` does | Shopping: the food lexicon (milk, eggs, bread, bananas…, about 1,500 entries) plus common non-food (batteries, light bulbs, tape). Packing: passport, charger, adapter, toothbrush, swimsuit, socks, sunglasses, boarding pass… (about 200). Medicine: forms and units (tablet, capsule, pill, drops, inhaler, spray, patch, injection, dose, mg, mcg, ml, IU), supplements (vitamin, omega 3, magnesium, iron, zinc, probiotic, melatonin, fish oil), the 300 most common generic medicine names, and suffixes (-cillin, -mycin, -cycline, -pril, -sartan, -olol, -statin, -prazole, -azole, -dronate). Personal care: cleanser, toner, serum, moisturizer, sunscreen, SPF, retinol, eye cream, floss, mouthwash, brush teeth, shave, makeup remover, conditioner, hair mask… Workout: squats, push-ups, plank, lunges, deadlift, bench press, reps, sets, warm up, cool down, stretch, run, km, miles. Chores: vacuum, hoover, laundry, dishes, bins, trash, mop, dust, wipe, change the sheets, clean the bathroom… |
| **Phrasing** | **2** (once per type) | Medicine: "take …", "N times a day", "for N days", "with food", an amount with a medicine unit ("500 mg", "2 tablets"). Packing: "pack …", "for the trip", "for Lisbon". Shopping: "buy", "get", "pick up", "from the store". Workout: "N sets", "N reps", "N × N". Chores: "clean", "wash the", "take out". |
| **Structure** | **1** | Timing words (a part of the day, a clock time, a repeat cue): +1 to Medicine, Personal care, Workout, Chores. No timing words and items that are nouns: +1 to Shopping and Packing. |

### 4.4 Threshold and precedence

1. **The person's memory first.** If `TypeMemory` holds `name:<normalised name>`, that type (or "no type") is used and nothing else is
   computed. Normalising: lowercase, trim, drop "my", "the", "a", "list", "routine", a trailing plural "s" ("My morning pills" → "morning pill").
2. **Points.** Add the signals per type. Word memories adjust the lexicons first: a `word:` entry with `notTypeName` stops that word
   counting for that type; with `typeName` it counts for that type as if it were in its lexicon.
3. **Apply a type only when the top type has at least 4 points and leads the second by at least 2.** Otherwise apply **no type**. No
   question is asked: a missing type costs nothing, and the type row or chip is one tap away.
4. **Medicine needs a lexical signal**: a Medicine title word or at least one item in the Medicine lexicon. Phrasing and structure alone
   never make something Medicine (they only add to it), and the model never applies it.
5. The weights encode the order **title, then items, then phrasing, then structure**: a title word (5) always outweighs items alone
   (at most 4), but if the items point strongly at another type the lead rule (2 points) leaves the thing untyped rather than guessing.
6. **Adding to an existing list or routine never changes its type.** Recognition runs when a list or routine is created and when it is
   renamed (if its type was not set by the person).

### 4.5 Where recognition happens

- **Capture** (spoken or typed): after `CaptureParser` has made its drafts and before Review, each list or routine draft gets a type.
  Tasks and ideas never get one.
- **New list / New routine** by hand: when the name field loses focus, the Type row fills in (grey "Recognised" under it); Save keeps it.
- **Rename**: re-run if the type's source is `recognised` or none.
- **Backfill** of existing routines (2.3), once.

### 4.6 What each type changes

Every change is a **default**. The person can change any of them, and the type never overrides something the person set.

| Type | Icon | Kind | Order and sections | Notifications | Privacy | Reuse |
|---|---|---|---|---|---|---|
| Shopping | basket | as said (no timing → list) | as typed (v1: no aisles; lists spec §5) | none (lists never notify in v1) | normal | Uncheck all (exists) |
| Packing | suitcase | list | as typed | none | normal | **Use again**: saying "packing list for Rome" when a Packing list exists offers "Packing · use again" (unchecks every item and pins it to the day said) or "New list", nothing pre-chosen, as "Which list?" does |
| Medicine | pill | as said (timing → routine; no timing → list, for example a pharmacy run) | on the routine page, steps grouped under their times | Every time, follow-up 1 hr (routines) | **private text on**; widget rows `privacySensitive()`; Suggest steps hidden | — |
| Personal care | sparkles | as said | grouped under times when steps differ by time | Timed only | normal | — |
| Workout | strength figure | as said | grouped under times | Timed only | normal | — |
| Chores | house | as said | grouped under times | Timed only | normal | — |
| No type | the routine arrows (`repeat`) / the generic list glyph | as said | as typed | Timed only | normal | Uncheck all |

**The icon rule:** a routine shows `spec.symbol` if the person chose one (anything but `"repeat"`), otherwise its type's glyph, otherwise
`repeat`. The type never writes `symbol`, so a correction needs no dated revision. Lists: the type's glyph, unless the list's own glyph
was chosen.

**When the type changes** (corrected or cleared): icon follows the rule above; notify mode, follow-up and private text change only if they
still equal the old type's defaults (a person's own choice stays); the Packing reuse offer appears or goes. The receipt says what moved:
"Vitamins · Medicine · notifications private · Undo".

### 4.7 How a correction is remembered

When the person sets a type (or "No type") on a list or routine, from the type chip, the kind menu's Type submenu or the Type row:

1. Write `name:<normalised name>` → the chosen type (or `nil` for no type).
2. For the old type A (if any): every item or step whose words matched A's lexicon gets `word:<entry>` with `notTypeName = A`. If the new
   type B is not none, the same words get `typeName = B`.
3. Undo of the change (or of the capture's Add) removes these entries.
4. Limits: at most 500 entries, oldest dropped first. Kept on the iPhone only; in Export; cleared by Delete everything.
5. Release 2: Settings › Slate › What Slate knows lists them in plain words ("“Morning stack” is Medicine", "“cream” is not Shopping"),
   each deletable.

---

## 5. Worked examples

All captured on **Saturday, December 12, 2026**, settings at their defaults, notifications allowed. "Points" shows the top two types.

### 5.1 The evening face wash

**Said:** "Add an evening face wash routine: cleanser, toner and moisturizer"

| | |
|---|---|
| Today in the code | Becomes a routine (the word "routine"), but the colon is not a step lead, so it has **no steps** and the title is "Face wash routine: cleanser, toner and moisturizer" (traced by reading `RoutineCapture.parse`; not run). |
| Parse (after fixes) | Routine "Face wash", Every day, one time: Evening; steps Cleanser, Toner, Moisturizer (every time). |
| Points | Personal care: title "face wash" 5 + items 3 of 3 → 4 + structure 1 = **10**. Shopping 0. Applied. |
| Capture shows | One item: routine arrows replaced by the sparkles glyph, "Face wash", chips **Every day** · **Evening** · **Personal care** (type chip). No Notify chip (no clock time, nothing asked). Add. |
| Notifications | None (Timed only, untimed). If the person later sets 9:45 PM on the time: "Face wash" / "Cleanser, Toner, Moisturizer · 9:45 PM", Mark done available. |
| Plan | Evening card: sparkles glyph, "Face wash", three segments, "Next: Cleanser". |

### 5.2 Vitamins through the day

**Said:** "vitamin D and omega 3 in the morning, magnesium before bed, remind me"

| | |
|---|---|
| Today in the code | **Not a routine**: no recurrence word ("every", "daily", "nightly"…), so `RoutineCapture.parse` returns nothing and the clause goes to the task path with "remind me" in its words (traced by reading; not run). |
| Parse (after fixes) | Two parts said → Every day (new cue). Times: Morning, Before bed. Clauses split at the comma; each clause's steps go to its time: Vitamin D, Omega 3 → Morning; Magnesium → Before bed. "Omega 3": the number has no "at", AM/PM or part, so it stays in the name. "remind me" → Notify Every time. No name said → the type's name: **Vitamins** (every step is in the supplements part of the lexicon; otherwise "Medicine"). |
| Points | Medicine: items 3 of 3 → 4 + structure 1 = **5**; Personal care 1. Lead 4. Applied. |
| Capture shows | "Vitamins", pill glyph; chips **Every day** · **Morning · Before bed** · **Notify at 8:00 AM and 9:30 PM** · **Medicine**; steps listed under "Morning" and "Before bed"; grey note: "“Morning” notifies at 8:00 AM and “Before bed” at 9:30 PM, set in Settings › Notifications. Notifications say “Morning routine”, not the names." Add. |
| Stored | `steps`: Vitamin D (`slotIDs` [Morning]), Omega 3 ([Morning]), Magnesium ([Before bed]). Definition: type medicine (recognised), notify Every time, follow-up 60, private. |
| Notifications tonight and tomorrow | 9:30 PM "Before bed routine" / "1 step · 9:30 PM" (actions Mark done, Snooze 10 min, Skip). If not ticked: 10:30 PM "Before bed routine" / "Not checked off yet · since 9:30 PM". Sun 8:00 AM "Morning routine" / "2 steps · 8:00 AM". |

### 5.3 Antibiotics morning, noon and night for 7 days

**Said:** "Take amoxicillin morning, noon and night for 7 days" (at 3:00 PM)

| | |
|---|---|
| Today in the code | **Not a routine**: no recurrence word ("night" is a part, "nightly" would be a cue). "noon" is not a known word; "for 7 days" is not read. |
| Parse (after fixes) | Three parts → Every day. Times: Morning; **noon → Afternoon at 12:00 PM**; night → Before bed, label "At night". "for 7 days" → end day = start + 6 = **Fri, Dec 18**. Title as said: "Take amoxicillin". No steps (one tick per time). |
| Points | Medicine: items: "amoxicillin" (suffix -cillin) 1 of 1 → 4 + phrasing ("take", "for 7 days") 2 + structure 1 = **7**. Applied. |
| Capture shows | "Take amoxicillin", pill glyph; chips **Every day · until Fri, Dec 18** · **Morning · 12:00 PM · At night** · **Notify at 8:00 AM, 12:00 PM and 9:30 PM** · **Medicine**. No dose maths, no advice, nothing about how to take it. |
| First-day rule | At 3:00 PM, Morning (ended at noon) and the 12:00 PM time (ended at 1:00 PM) are not shown today; At night is. |
| Notifications | Tonight 9:30 PM "At night routine" / "9:30 PM" (private; no steps, so Mark done ticks the time). Last on Fri, Dec 18 at 9:30 PM. Nothing after. |
| History | Each time is its own row: "Take amoxicillin · 12:00 PM · Completed 12:06 PM", "Not checked off" for one left alone. |

### 5.4 A grocery list

**Said:** "Make me a grocery list, I need milk, eggs, bread and bananas"

| | |
|---|---|
| Result | The lists spec's **New list**: name **Groceries** (alias table), 4 items, `Make list · 4 items`. |
| Points | Shopping: title 5 + items 4 of 4 → 4 + structure 1 = **10**. Applied. |
| What the type adds | The basket glyph (which the lists spec already gave Groceries by name) and the **Shopping** type chip. No notification, no sections. Nothing else changes from the approved Lists design. |

### 5.5 A packing list reused for each trip

**Said (first time):** "Packing list: passport, charger, adapter, toothbrush, swimsuit and sunglasses"
→ List **Packing**, type Packing (title 5 + items 6 of 6 → 4 + structure 1 = **10**), 6 items. After the trip every item is checked; the
page's one cobalt button is **Uncheck all** (lists spec).

**Said (next trip, in January):** "Packing list for Rome on January 9"
→ No items said and a Packing list exists, so capture shows the choice: **Packing** · "use again: unchecks 6 and pins it to Sat, Jan 9"
and **New list** "Packing for Rome". Nothing is pre-chosen. Choosing the first unchecks all, pins to Jan 9 (Anytime), receipt
"Packing · 6 unchecked · pinned Sat, Jan 9 · Undo".

### 5.6 A plain to-do list that gets no type

**Said:** "Make a to-do list: call the bank, renew passport, fix the bike light"
→ List **To-do**, 3 items. Points: Packing items 1 of 3 ("passport") → 1.5 + structure 1 = **2.5**; nothing else. Below 4: **no type**,
generic list glyph, no type chip shown (an unset type is never shown, as an unset Tag is not in compact rows). The person can still turn
items into tasks with the kind button.

### 5.7 An ambiguous one

**Said:** "cream, serum, milk"
→ No list named and no timing words: the lists spec's flow (with lists: **Which list?**, nothing guessed, `Add as a task instead`;
with none: three Inbox tasks). Points: Shopping cream, milk 2 of 3 → 2.5 + structure 1 = **3.5**; Personal care cream, serum 2 of 3 → 2.5.
Top below 4 and lead 1: **no type**. If the person then makes it a new list and sets its type to Personal care, Slate remembers
`word:cream` not Shopping and `word:milk` as Personal care ("cleansing milk"), and the name memory for the list.
**Said instead:** "skincare: cream, serum, milk" → title word: Personal care 5 + 2.5 = 7.5 against Shopping 3.5: Personal care.

---

## 6. Where it appears

Described against the designed screens (rules, kit v2.16, the lists, reminders and task specs).

**Plan (Today).** A routine time is one row in its part's card, as now (rules §5: no trailing time; segments and "Next: …" in the meta).
Changes: the leading glyph follows the icon rule (pill, sparkles…); segments count **only that time's steps** (Vitamins in Morning shows two
segments, in Before bed one); "Next" adds the amount in grey ("Next: Magnesium · 1 tablet"). No bell on routine rows (rules §5 keeps the
trailing slot empty; the notification lives on the sheet). A Medicine routine shows its names on Plan (it is the person's own screen);
only text that leaves the app is private. Nothing is added above the list.

**Capture review (Tide Line and typed sheet).** Single item: a **type chip** after the existing chips (glyph and name; tap opens the type
menu: the six types, a divider, No type; cobalt check on the current one). Two to four items (chip rows) and five or more (compact rows):
the kind button draws the type's glyph; the **kind menu** gains a final group **Type ›** (a submenu with the same choices), shown only for
List and Routine kinds. A routine's steps are listed under their times when they differ. The landing line counts routines as now
("1 routine"). The Notify chip shows every time that will notify ("Notify at 8:00 AM and 9:30 PM").

**The routine sheet** (task spec: Repeats, Part of day, Tag, Steps…; the guided G2 timeline). Rows in order: Repeats ("Every day · until
Fri, Dec 18"), **Times** (each time with its clock or part and its steps under it, each step with its amount; "Add a step to Morning"), Tag,
**Type** (glyph, name, "Recognised" in grey until the person sets it), then a **Notify** group: Notify (Timed only, Every time, Off), each
time's switch, Follow-up (Off, 30 min, 1 hr, 2 hr), **Private notifications** ("Say “Morning routine”, not the names"), Time sensitive.
A "Today" line under the title: "Morning · done 8:04 AM · Before bed · not yet". The G2 timeline shows the steps of the time it was opened
for. The editor (`RoutineSpecFields`): each step gains an Amount field and an "At" choice (All times, or each time by name).

**Lists tab and list page.** The list card's glyph follows the type. The list page's ⋯ menu gains **Type ›**. Packing's "use again"
appears in capture only. No other change to the approved Lists design.

**History.** Unchanged statuses (Completed, Partially completed, Skipped, Not checked off), one row per time. The row's meta shows the
time ("Vitamins · Before bed · Completed 9:41 PM"). Type glyphs replace the repeat glyph.

**Settings.**
- Notifications › When you say “in the morning”: adds **Before bed 9:30 PM**; new footnote (3.4).
- Notifications › Your day › **Routines** (the existing row) opens a page: "A routine with a clock time · At its time"; "Medicine ·
  Every time, follow-up 1 hr, private"; footnote "Each routine can change these on its sheet."
- Notifications › Upcoming notifications: routine rows ("Vitamins · Morning", rule "Every day · Morning", "8:00 AM"; private routines show
  "Morning routine" here too, with the name in grey beneath only inside the app).
- Habits and routines (R1-18b): rows show the type glyph.
- Slate › What Slate knows › Types (Release 2).

**New mockups needed:** the routine sheet with times, per-time steps, amounts and the Notify group; the editor's Amount and "At" fields;
the single-item type chip and its menu; the kind menu's Type submenu; Packing's "use again" choice; notification banners (normal, two-time,
private, follow-up, partly done, `ROUTINE_LONG`) and the expanded routine notification; Settings › Notifications › Routines and the Before
bed row; Upcoming with routine rows; the list page ⋯ › Type. Plan rows need only a glyph swap (no new frame).

---

## 7. Capture fixes

All in `PlannerCore` (`RoutineCapture.swift` today), each with corpus cases.

| # | Problem today (read in code) | Fix |
|---|---|---|
| 1 | **"noon" is not a word the parser knows** (the `dayparts` pattern at `RoutineCapture.swift` line 114 has morning, afternoon, evening, night, before bed, after dinner, after work, when I wake up, anytime; nothing for noon, midday or lunch). | "noon", "midday" → Afternoon with clock 12:00 PM. "at lunch", "lunchtime", "with lunch" → Afternoon, label "At lunch", no clock. Also "after breakfast", "with breakfast" → Morning with that label; "with dinner" → Evening, label "With dinner". |
| 2 | **Several parts without "every" are not a routine** (`hasRecurrenceCue`, line 37, needs every, daily, nightly, weekly, weekdays, weekends or twice a day). | New recurrence cues meaning Every day: two or more distinct parts of the day; "N times a day"; "for N days/weeks"; "every night/morning" already works. |
| 3 | **"three times a day" asks the wrong question**: `rule(in:)` (line 120) matches `(three|four|five|[3-9]) times (a|per)` and returns "Choose Daily or specific weekdays for this routine." | Exclude "a day / per day / daily" from that pattern. "N times a day" makes N times: 2 → Morning, Evening; 3 → Morning, Afternoon, Evening; 4 → adds Before bed; 5 or more → the issue "Choose the times for this routine." "Every N hours" → the same issue (no interval maths in v1). The capture says "3 times a day: Morning, Afternoon and Evening. Change any time." |
| 4 | "twice a day" makes two **Anytime** times (`RoutineSlot()` default, line 160). | Morning and Evening, so they can notify. (Changes current behaviour; no existing example asserts it.) |
| 5 | **"for 7 days" is not read.** | "for N days", "for a week", "for N weeks", "until Friday", "until Dec 18" set `endDay` (N days = start + N − 1). "for 20 minutes" is a duration (habits, R2), never an end. |
| 6 | **"remind me" is refused** (`.reminder` issue → "Reminders for routines are unavailable."). | "remind me", "notify me" are filler and set Notify Every time; an Anytime-only routine gets the chip "Pick a time to be notified" and the note "You said remind me, but no time. Pick one, or it won't notify." (reminders spec wording). Retire the issue (2.2). |
| 7 | **A colon is not a step lead** (line 60 knows "steps:", "is made up of", "consists of"). | "…routine: a, b and c" and "…list: a, b" split after the colon. |
| 8 | Steps cannot belong to one time. | When a sentence has comma-separated clauses that each carry a part of the day, each clause's steps belong to that clause's time. A clause without a part of the day belongs to every time. |
| 9 | Amounts stay in the step title. | `<number> <unit>` or `<unit> of` (tablet(s), capsule(s), pill(s), drop(s), puff(s), spray(s), sachet(s), mg, mcg, µg, g, ml, IU, teaspoon/tsp, "N × N", "N sets of N") moves into `amount`: "2 tablets of ibuprofen" → Ibuprofen (2 tablets); "magnesium 200 mg" → Magnesium (200 mg). Such numbers never become times (rules §23). |
| 10 | "in the" is left in titles once the part is removed. | Remove "in the", "at", "before" when they lead a removed part of the day. |
| 11 | UK spellings and face words missing from the habit word list (line 32: "moisturize", "cleanse", "brush"). | Add moisturise, wash my face, face wash, floss, shave, take (with a medicine signal). |
| 12 | No name said for a multi-part routine gives "Morning routine" from the first part only (`contextTitle`). | With a type and two or more times, use the type's name ("Vitamins" or "Medicine", "Skincare", "Workout", "Chores"); otherwise as now. |
| 13 | Type recognition | `TypeRecognizer` runs on every list and routine draft (section 4). |

About 80 new corpus phrasings: the seven examples in section 5, every fix above, 20 medicine phrasings with amounts, 15 ambiguous item
sets that must stay untyped, 10 UK spellings, and the messy-dump set's rule that no number becomes a time without "at", AM/PM or a part.

---

## 8. Release 1 and Release 2

Sizes use the plan's S, M, L. New package IDs continue the plan's numbering.

**Release 1**

| Item | Change | Size |
|---|---|---|
| **F14** Schema V2 | Add `RoutineDefinition.typeName`, `typeSourceName`, `notifyData`; `ItemList.typeName`, `typeSourceName`; the `TypeMemory` model. Backfill of routine types in the same `dataVersion` service. | +S (inside M) |
| **F18** Notification scheduler | Routine occurrences as one-off requests; the 7-day routine horizon and 48-hour follow-up horizon; per-occurrence identifiers; content comparison on refill; `ROUTINE` and `ROUTINE_LONG` replace "Start Routine and Skip Today". Linux tests: tick, partial tick, skip, pause and resume, edit from tomorrow, zone change, DST, the 55- and 70-request examples. | +S to M (inside L) |
| **R1-04** Parser additions | Capture fixes 1 to 12 and the corpus. | +M (R1-04 becomes M to L) |
| **R1-12** Notifications | N3 becomes routine times (3.2); Before bed part time and footnote; the Routines page in Your day; routine rows in Upcoming. | +S |
| **R1-25** Notification actions | The routine categories handled by the same background handler (Mark done → `markAllDone`, Skip, Snooze); the expanded routine view in the content extension. | +S |
| **R1-28 (new)** Times with their own steps, and amounts | `RoutineStep.amount`, `slotIDs`, `RoutineSpec.steps(for:)`, every `spec.steps` reader moved to `occurrence.steps`, validation and normalisation, the first-day rule, the editor's Amount and "At", the routine sheet's Times section and Today line, Plan row segments per time. | M |
| **R1-29 (new)** Routine notification choices | `RoutineNotifyChoice` and its defaults per type, the Notify group on the routine sheet, follow-up, private text and placeholders, Time sensitive per routine, the wording table, `privacySensitive()` on widget routine rows. | M |
| **R1-30 (new)** Recognised types | `TypeRecognizer` with six lexicons in `PlannerCore` (Linux-tested); capture's type chip and the kind menu's Type submenu; Type rows on the routine sheet and list page; the icon rule; correction memory; Packing "use again". Two PRs: (a) Core and data, (b) the screens. | M to L |
| **R1-22** Lists through Slate | Calls the recogniser for new lists; Packing's use-again choice uses the Which list? pattern. | +S |
| **R2-24** Suggest steps (already R2) | Hidden for the Medicine type. | none |

Dependencies: R1-28 after F10 and F13 (routines split); R1-29 after F14, F18, R1-12, R1-28; R1-30 (a) after F07 and R1-04, (b) after R1-03,
R1-21, R1-22. R1-28 and R1-30 (a) are parallel-safe (different files).

**Release 2**

| Item | Size |
|---|---|
| Watch and read type (a list whose checked items are kept as a record; Uncheck all moves to ⋯) | S |
| Settings › Slate › What Slate knows › Types (learned corrections shown in words, each deletable) | S |
| "Make it repeat" on a list and "Make it a list" on a routine (convert, carrying items, type and name) | S |
| On-device model as a tie-breaker for types (A2 and later; never Medicine) | S |
| Same-minute merging of routine notifications, only if R1's planner logs show budget pressure | S |
| Yesterday's routine stays tickable (R2-02, decided) applies per time, Medicine included | none |
| Not planned: refill counts, dose or interval maths, interaction checks, aisles or sections for Shopping | – |

---

## 9. Owner decisions

**Decided December 12, 2026:** the owner approved all five as recommended. Medicine routines notify at every time by default;
medicine notifications are private by default; types are not tags; Before bed notifies at 9:30 PM and Anytime has no default time;
six types in Release 1 and Watch and read in Release 2. The recommendations below are kept as the record of what was decided.

At most five; each has a recommendation.

1. **Medicine routines notify at every time by default** (shown as the Notify chip before Add, one tap to change), against the scope
   audit's rule 7, "no notification the person did not ask for". **Recommend yes.** A medicine routine that stays silent fails the person
   more than a visible, removable default annoys them; every other type keeps Timed only.
2. **Medicine notifications are private by default** ("Morning routine · 2 steps · 8:00 AM"), names on by choice. **Recommend yes**, as the
   product plan already says for medical names.
3. **Types are not tags.** The owner said "auto tagged"; this spec puts the type in its own field, not in the person's tags (Huddle,
   Bruut), so the tag filter on Plan and the Tags settings stay the person's own. Filtering by type comes with Search's filter chips
   (R2-23). **Recommend: types are not tags.**
4. **Before bed notifies at 9:30 PM by default**, and Anytime times never get a default time. **Recommend yes.**
5. **Six types in Release 1** (Shopping, Packing, Medicine, Personal care, Workout, Chores), **Watch and read in Release 2.**
   **Recommend yes.**

Assumed, change freely: the follow-up at 1 hr with choices 30 min, 1 hr, 2 hr and nothing after 11:00 PM; four steps as the limit for
Mark done on a notification; a 7-day horizon for routine notifications; the first-day rule using part ends; the names "Personal care" and
"Not checked off yet".

## 10. What was checked

Read in code: the routine types and store, the capture parser, the review's routine issue text, the routine editor and its icon list,
History's routine statuses, `CaptureDraft`'s decoder, the absence of any notification scheduling and of any model or network code. The
example traces in section 5 ("today in the code") were done by reading the regular expressions, not by running them. Nothing was built
or run when this spec was written; the build since then is described in the status line at the top.
