# Weekplan: adding and editing tasks, build hand-off

> Copied into the repository on 8 December 2026 and updated on 12 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/task/`](frames/task/). The live mock page (`task-flows.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). The sections dated 9 December 2026 (kit v2.16, the `refresh/v41-numo` round) are newer than [`../decisions.md`](../decisions.md) and have no frames in the repository; elsewhere, where this spec and the decisions list disagree, the decisions list is newer.


Decided by the owner: **A3** (typing to Slate), **B1** (chips and a compact wheel), **C1** (a sheet that pulls up), **D1** (a small glass reschedule menu), and the **E** gestures. Pictures: `task-flows.html`, section Decided; frames in `frames/` (T01 to T13, S1 to S7, C1-1 to C1-4, D1-1 and D1-2, E1 to E4, B1-2).

Six points are **assumed, change if the owner disagrees**:

1. A task added from a part-of-day card with no time stays in that part of day.
2. Delete is grey with a trash glyph. Red stays for overdue only.
3. Delete has no dialog. The row goes and Undo stays on screen.
4. A full swipe left opens Reschedule. It never deletes.
5. Add task stays on the first card, plus the dashed row at the end of the day.
6. When a day already has three Top Three tasks, a quiet line under the switch offers the three to swap out. No dialog.

Motion uses the tokens in [`motion-spec.md`](motion-spec.md): Tap, Settle, In, Out, Slate body, Reduced.

## What exists today (read from the code)

| Area | Where | What it does |
|---|---|---|
| Task model | `WeekplanApp.swift`, `Entry` | `title`, `note`, `plannedDay` (nil means Inbox), `minutes`, `deadline`, `repeatRule` (daily, weekly), `priorityDay` (Top Three, limit 3), `tagKeys`, `sourceIdea`, `completed`, `completedAt`, `archivedAt` |
| Part of day | `WeekplanScreen.daypartLabel(minutes:)` | Derived from the time only: before 12:00 Morning, before 17:00 Afternoon, else Evening; no time means Anytime. Routines have their own `RoutineSlot.daypart` |
| Add task row | `todayAddRow`, `quickAddTask(on:minutes:)` | On the first part card only. Opens `EntryEditor` (a Form) with the day and the active tag; no time, so the task lands in Anytime |
| Dashed row | `TodayDayEndRow` | Opens the editor with the next half hour after the day's end, no earlier than 6:00 PM (7:30 PM on the sample day) |
| Editor | `EntryEditor.swift` | Title, Tags (picker sheet), Note, Planned day toggle and date, Top Three toggle (a dialog when the day is full), Time toggle and picker, Timed items on this day, Repeat, Deadline, Source idea, Mark done or Reopen, Delete task (confirmation dialog) |
| Capture | `CaptureScreen.swift`, `CaptureParser` in `Planning.swift` | Voice and typed capture with a review of drafts. Parser knows today, tomorrow, weekday names, ISO dates, "at 10", "at 10am", deadline phrases ("due Friday", "by", "before"), corrections ("actually"), known tags led by "for". Tokens carry ranges. An ambiguous time blocks approval until chosen |
| Tide Line | `pebble-char/pebble-final.html` (approved design) | The listening screen: black, a cobalt liquid band with Slate's face, a grey status label, large two-tone words, checkbox rows, a bar with close, Done or Add to plan, and a round button |
| Reschedule | `rescheduleControl`, `missedTaskActions` | A menu for From earlier: Today, Choose a time this afternoon, Move to tomorrow, Move to Inbox, Pick a date (opens the editor) |
| Row swipes | `SwipeRow` | Right: Done on white. Left: delete at once on dark red, with Undo |
| Long press | `.contextMenu { missedTaskActions }` | Only for a task whose time has passed |
| Undo | `EntryFeedback`, `EntryFeedbackBar` | Deleted, done, moved, retimed; one bar with Undo |
| Routines | `RoutineViews.swift`, `RoutineSpec` | Steps (title only), rule, slots with a part of day, tags; pause, archive, skip |

## What changes

| Area | Change |
|---|---|
| Add task row and dashed row | Open Slate's sheet in **typing** mode instead of the editor, with a context: the day on screen and the card's part of day (the dashed row passes Evening). The keyboard must be up in the same transition: focus the field in the presentation transaction, so there is no second tap |
| Slate in the dock | Unchanged: a tap opens Tide Line (speaking). The keyboard button in the bar switches to typing in the same sheet; the microphone switches back |
| Parser | Runs as you type, after a 0.4 s pause; new words below |
| Editor (C1) | Becomes a sheet with a medium and a large height. Medium: title, When, Tag, Repeat, note, then Mark done (cobalt) and Reschedule. Large adds Top Three, Deadline, Move to Inbox, and Delete task alone at the bottom |
| Delete | No confirmation dialog anywhere; Undo always (assumed) |
| Top Three on a full day | A grey line under the switch: "Thursday has three already. Tap one to swap it out." with three buttons. Replaces the dialog (assumed) |
| Reschedule (D1) | One menu with a date beside each choice: Today; Tomorrow, Tue, Dec 8; This weekend, Sat, Dec 12; Next week, Mon, Dec 14; then Pick a day and Move to Inbox. The same menu from the button, a full swipe left, the long press and the C1 sheet |
| Swipes (E) | Right: Done on cobalt with a white check. Left: Reschedule on `#3A3A3E` and Delete on `#2A2A2D`, white glyphs. A full swipe left opens Reschedule (assumed) |
| Long press (E) | One menu for every task: Mark done, Reschedule (submenu), Change time, Tag (submenu), Add to Top Three, Move to Inbox, then Delete set apart. Use a plain role for Delete, not `.destructive`, so it is not red (assumed) |
| Alerts | Save errors, an ambiguous time and a time that has passed become grey lines in place. No alerts |

## What is new

- **Part of day without a time** (assumed). Add `daypart: String?` to `Entry` (optional, so the SwiftData migration is lightweight). Today files a task by `minutes` if set, else by `daypart`, else Anytime. Setting a time clears `daypart`.
- **The typed sheet** (Tide Line family). See per-screen notes.
- **Live recognition** with two tones and lit words.
- **Several tasks in one line**, split on ", and" and ";" (v2.16: also sentence ends and run-ons with no commas, through the on-device understanding; see *Capture review* below).
- **Correcting a reading**: tap a lit word for "Use as the day" or "Keep in the title".
- **B1 picker** in the keyboard's place.
- **Drag between parts of the day** (E4).

## Parser additions

Keep `CaptureParser`; add these, all returning token ranges so the field can colour them.

| Input | Reads as | Note |
|---|---|---|
| `10am`, `4pm`, `10:30a`, `7 pm` | a time | Today only "at 10am" works; allow a bare time with am or pm |
| `at 6` | the next 6 o'clock after now | At 8:42, 6:00 PM. Show the reading in a grey line with the other choice; do not block Add |
| `#work`, `#Home` | a tag, matched without case | An unknown tag offers New tag on the chip; never creates one silently |
| `tonight` | today, Evening | |
| `morning`, `this afternoon`, `evening` | a part of day | Needs `daypart` |
| `anytime` | no part, no time | |
| `this weekend` | the coming Saturday | Mon Dec 7 gives Sat Dec 12 |
| `next week` | next Monday | Gives Mon Dec 14 (week starts Monday; follow `weekStartsOn`) |
| `friday` (lower case) | the next Friday; today's weekday means a week ahead | Check whether the current pattern is case-sensitive |
| `remind me to`, `I need to`, `don't forget to` at the start | joining words, grey, dropped from the title | |
| `, and` / `;` | a split between tasks | Grey |
| A time that has passed today (`8am` at 8:42) | kept for today | A grey line offers Tomorrow, 8:00 AM |

Rules: a typed day other than the context day drops the context's part of day (it becomes Anytime unless a part or time is typed). A tapped chip rewrites the lit words in the text, so text and chips never disagree. "Keep in the title" marks the range as plain for this draft.

## Per-screen notes for SwiftUI

### Typed sheet (A3), frames T02 to T12

- One view for speaking and typing: `SlateCaptureSheet(mode: .speaking | .typing, context: AddContext)`. `AddContext` = day, part of day, active tag filter.
- Presentation: full screen over Today, black. Band: the Tide Line band; typing height 96 pt at 0.8 scale (about 120 pt), calm surface; speaking 150 (about 188 pt), moving with the voice. Switch with Settle; the face moves and scales with Settle; eyes and mouth use Tap.
- Face: Slate's face floating in the band (the tile melts into it, as Tide Line). Moods: listening while typing; thinking for 0.4 s after a pause of 0.4 s; then neutral with the label "Ready to add"; happy for 0.9 s after Add with a nod (Slate body); thinking for a reading Slate made for you; apologetic when saving fails.
- Label: 12 pt grey `#A1A1A6`, centred: Typing, Ready to add, Not added, Listening.
- Field: `TextField(axis: .vertical)`, about 28 pt semibold. Return must add, not insert a line: handle the newline in `onChange` (a vertical text field inserts "\n" and does not call `onSubmit`) or use a `UITextView` wrapper. `.submitLabel(.next)`.
- Colouring: an `AttributedString` rebuilt from the token ranges: joining words `#8E8E93`; lit words white on cobalt at 42% opacity with a 6 pt corner. Rebuild after the pause, not per key, to keep the caret steady.
- Result: one task shows its chips under the field (day, time or part, tag); several show rows led by the **kind button** (v2.16: the to-do square, idea bulb, list glyph or routine arrows, with a small chevron), the title and chips; five or more show compact rows (see *Capture review* below). Chips are 44 pt tall, `#1C1C1F` with a faint top edge; unset ones grey.
- Under an empty field: "Adding to Today · Morning", two tones, then (v2.16, B2) the grey line "One thing or several. Separate them with commas or “and”." (`C.typed_hint()`). Both hide once you type and come back when the field is empty again; neither shows while "Added to …" lines are up.
- Bar, above the keyboard: close, a wide button (Done when empty, Add to plan, Add 2 to plan; cobalt when there is something to add), and microphone (keyboard while speaking).
- Return or Add to plan saves, clears the field, keeps focus, and shows "Added to Morning" lines above the bar (In); they fold away after 3 s (Out). The tasks are saved at once; Today updates behind the sheet.
- Closing: the sheet drains back into the dock tile (Settle). Today then shows new rows with a cobalt wash that fades over 1.6 s, the count rolls (Settle, 0.1 s delay), Slate nods in the dock, and a receipt "3 tasks added" with Undo (undoes the whole session).
- Speed: from Add task, a plain task is one tap, type, Return. From the dock it is one tap more. Possible fix, not decided: open in the mode used last.

### B1 picker, frames T08 and B1-2

- Tapping a day or time chip resigns the keyboard and shows a panel of the keyboard's height in its place; the bar stays above it. The tapped chip turns cobalt and reads its name (Time, Day) while open.
- Rows: Today, Tomorrow, Sat 12 (the coming weekend), and a calendar button; the four parts of the day as a segmented control; a compact wheel (hour, 5-minute steps, AM or PM). The calendar button opens the month at the same height: past days dimmed, today light cobalt, the chosen day on a cobalt square. No dots or lines under dates.
- Tapping the field again brings the keyboard back.

### C1 sheet, frames C1-1 to C1-4

- `.presentationDetents([.medium, .large])`. Medium: title (editable), When, Tag, Repeat, note, Mark done (cobalt), Reschedule (D1 menu). Large: plus Top Three, Deadline, Move to Inbox, Delete task (plain, grey, last).
- Delete: dismiss, remove the row (Out, then Settle), show the Undo bar. No dialog.
- Top Three on a full day: the switch turns on, and a grey line lists the three with buttons; tapping one swaps on save. The current code's `DailyPriorities.assign(… replacing:)` already supports this.
- Routine: the same sheet with Repeats, Part of day, Tag, Steps (reorder with handles, Add step), Continue or Start (opens the guided timeline), Skip today, and Pause or archive at the bottom.

### D1 menu, frames D1-1 and D1-2

- A `Menu` from the Reschedule button with leading icons and trailing dates. After a choice, the row leaves From earlier (Out, then Settle), the overdue count rolls, and the receipt reads "Moved to tomorrow" with Undo. Repeating tasks keep today's rule: they move in their own editor.

### E gestures, frames E1 to E4

- Replace `SwipeRow` with `.swipeActions` only if the list becomes a `List`; otherwise extend `SwipeRow` to two trailing actions and a full-swipe threshold that opens Reschedule.
- Drag: `.draggable` on task rows and `.dropDestination` on part cards. Dropping a task with no time sets `daypart`; dropping a timed task in another part asks for a time there (B1). Each gesture is also a VoiceOver action.

### States, frames S1 to S7

| State | Behaviour |
|---|---|
| Empty | Return does nothing; Done or close shuts the sheet. No message |
| Long title | The field wraps; no limit; the row shows one line with an ellipsis, as now |
| Ambiguous time | Take the next matching time; a grey line says so and offers the other one |
| Passed time | Keep it for today (it shows dimmed as a past item); offer tomorrow |
| Save failed | Keep the text; the label reads Not added; Slate apologetic; Try again in a grey line |
| Large text | The field and chips scale; chips stay on one line and scroll sideways; the keyboard keeps its size |
| Another day | Opening from another day sets that day in the context; "Added to Wed, Dec 9" |

### VoiceOver

See the table on the page. The field announces its context; the recognised reading is announced once after the pause; each chip is a button with its value; "Added to …" lines are announcements, not focusable.

## Capture review, listening and Suggest steps (owner, December 9, 2026; kit v2.16)

Approved from `refresh/v41-numo/numo-ideas.html` (frames a1 to a5, b1, b2). Rules: [`rules.md`](rules.md) §1, §6, §16, §22, §23. Kit: `components.kind_button`,
`kind_menu`, `parsed_item`, `review_row_compact`, `review_group`, `review_more`, `land_line`, `listen_example`, `typed_hint`, `steps_offer_section`,
`steps_proposal_section`, `steps_footer`, `routine_day_sheet`; data `capture_review` and `dd.land_parts`, `dd.review_compact`, `dd.example_shown`,
`dd.offer_retired`, `dd.steps_primary`, `dd.steps_receipt`, `dd.yesterday_fact`. Release 1 unless marked R2.

### The kind button and the kind menu (A1)

| | Behaviour |
|---|---|
| Where | Every row of the capture review when it holds two or more items (chip rows and compact rows). A single captured item has no row, so no kind button: its kind changes by saying or typing it again, or from the item's sheet after Add (assumed, below). Tracker logs (water, steps, a habit) keep a plain glyph. |
| The button | The kind glyph (to-do square, idea bulb, the list's own glyph, routine arrows) with a small chevron under its trailing corner; 26 pt drawn, **44 pt hit area**; pressed state while its menu is up. |
| The menu | `kind_menu`: header = the row's title; Task, Idea, On <list> (note “List”), Routine (note “Repeats”), a divider, Another list…. The current kind carries the cobalt check (rules §16). It opens below the row, or above it when there is less room (rules §7). |
| On <list> | The list the words named; otherwise the list last added to. Another list… opens the kit's Which list? choices (lists spec). |
| No list exists | The list row is absent and the last row reads New list…: a name field replaces the menu (keyboard up, placeholder “List name”, Return confirms, X cancels). The row becomes “On <name>” and the list is created only when Add N runs. Cancel leaves the kind unchanged. |
| Task → Idea | Day, time, part, Notify and Tag chips go; the chip reads “New idea” (or the matched idea's name if the words match one, as Inbox does). |
| Task → On a list | The chips become “On Groceries” and the item's fact (“new”, “checked, goes back on”, “already on it”). Commas inside the title stay one item. |
| Task → Routine | Chips: the repeat said, else “Every day”; the part of day said, else Anytime. The routine's steps start empty (its sheet adds them). |
| Idea, list item or routine → Task | A day said keeps it; otherwise **Inbox**. A time said brings back its Notify chip. |
| The words | Never edited by a kind change. Marks the new kind can't use turn plain; changing back restores them. |
| Counts | Add N keeps its count. The landing line (A2) and the group headings (B1) update at once. |
| Undo | The menu is its own undo (choose the old kind). After Add N, the receipt's Undo removes the whole capture, as before. |
| Inbox | The same menu is the **Kind** row of Inbox's item sheet (tabs spec). |
| VoiceOver | The button: “Task. Double-tap to change what this is.” (`dd.kind_aria`); a list item: “On Groceries. …”. The menu items are radio buttons. |

### Where a long dump lands (A2) and compact rows (B1)

- **Threshold:** `dd.review_compact(n)`: **five items or more** use compact rows and the landing line; **four or fewer** keep the chip rows
  with no landing line (exactly four: chip rows, as T06). The threshold counts every row, lists' items included.
- **The landing line:** centred above the capture buttons, counts white and words grey, from `dd.land_parts`: today, other days (soonest
  first, “for tomorrow”, “for Wed, Dec 9”), Inbox, ideas (“1 idea”, “2 ideas”), each list (“3 on Groceries”), routines. It wraps to two
  lines at most (balanced); at larger text it may take three. VoiceOver reads it once after the rows: “Twelve items: 2 for today, …”.
- **Undated tasks go to Inbox, never Today**, whenever capture was opened from Slate's dock and no day was said. Capture opened from a day
  or a part-of-day card keeps that day (its context).
- **Compact rows** (`review_row_compact`): under small grey group labels in the landing line's order (Today, Tomorrow, Wed, Dec 9, Inbox,
  Groceries, Ideas, Routines). Each row: the kind button, the title on one line with an ellipsis, the trailing grey fact (a time
  “10:00 AM”, “Anytime”, a part, “new”, “already on it”, “Every day”; nothing for Inbox). A **timed** task shows its Notify chip on its
  own line under the row (rules §22); no other chip shows; an unset Tag never shows (rules §16). Mixed timed and untimed rows sit in one
  group in time order, untimed last.
- **Tap a row** to expand it in place to the full chip row (the kit's `parsed_item`, its chips editable as usual); tap again or tap
  another row to fold it. Only one row is expanded at a time.
- **Overflow:** the rows scroll under a fade above the landing line; “and 9 more below” ends the visible part when it is cut.
- **Dynamic Type:** at accessibility sizes (AX1 and up) the title may wrap to two lines and the trailing fact moves under it (never cut);
  the group labels and the landing line grow; the buttons keep their place.
- **VoiceOver:** each compact row is one element: “Call the landlord, Tomorrow, 10:00 AM, notifies at 9:50 AM. Task.” with the actions
  Change kind and Show details. Group labels are headers.

### The listening example (A3) and the typed hint (B2)

- **Example:** while listening and before any word arrives, one grey line under the level meter: “Try: call the dentist tomorrow at 10,
  milk and eggs for Groceries, an idea for Mom’s birthday” (`listen_example`). Shown for the person's **first five captures**
  (`dd.example_shown`): a capture is a Tide Line session in which anything was heard or typed; closing an empty session does not count.
  Stored as `captureCount` (an integer, on the iPhone). The line disappears when the first word arrives (Out, 150 ms) and does not come
  back in that session. First run's first “Say it” is capture one, so it shows there too; nothing else in first run changes.
- **Typed hint:** see *Typed sheet* above. Both lines are plain grey text, not buttons; VoiceOver reads the example once after
  “Listening” and the hint after the field's context.
- **Large text:** the example wraps and grows downward from under Slate (like the words); it never pushes the buttons.

### Suggest steps (A4, R2, free)

- **Where:** the task sheet's Checklist (R2, reminders spec 9.1), only while the checklist is **empty**: “Suggest steps” under Add item,
  led by Slate's small tile (grey and white: an offer, not cobalt). Hidden when the on-device model is not available on the iPhone.
- **Thinking:** a tap turns the row into Slate's thinking face and “Suggesting…” for as long as the model takes (no spinner, no blocking:
  the rest of the sheet still works).
- **Proposal:** three to six steps from the task's title (and its note, if any), each a row with a switch, all on except steps Slate
  marks unsure; the heading “Slate suggests” with “3 of 4 on”; the note “Suggested on this iPhone from the task’s title. Turn off what you
  don’t need.”; the pinned pair Not now · Add 3 steps (“Add 1 step”; with every switch off, “Add steps”, disabled). Mark done and
  Reschedule return when the proposal closes.
- **After Add:** the kept steps become the checklist in order (“0 of 3”), the receipt “3 steps added · Undo” (4 s); Undo removes exactly
  those steps. Steps can then be edited, reordered and deleted like any checklist item.
- **Not now** closes the proposal and leaves the checklist empty with the row still offered. **Failure** (nothing useful): the grey line
  “Slate couldn’t suggest steps for this one.” replaces the row for that sheet.
- **Repeating tasks:** the steps follow the checklist's own rule (reminders spec 9.1). **Free:** not behind premium.
- **VoiceOver:** “Suggest steps, button”; each proposal row “Pick the weekend, switch, on”.

### Task widgets: two tap areas (A5b)

- Every task row on a Daysera widget (Today list, Next up, the large Today) has **two areas** (`widgets.task_row_areas`): the **square**
  (44 pt hit area) is an App Intent that ticks the task without opening the app; the row then shows the done mark and the struck title
  until the next widget reload (as the List widget). **Everything else** (title, meta, time, the header and Slate's tile) is a link that
  opens Daysera at that item (the header and Slate open Plan). Nothing outside the square completes anything.
- **VoiceOver:** the square “Mark Review the homepage done”; the rest “Review the homepage. Opens Daysera.”
- A routine row's square on a widget opens the routine (its steps are ticked in the app).

### Test set for on-device understanding (messy dumps)

Add to the capture evaluation suite (engineering plan): run-ons with no commas (“Fold the clothes in the dryer. Put the clothes in the
washer. Start the dishwasher”), 10 to 15 items in one breath, numbers that are not times (“measured 12 34”, “room 205”, “3 kids”),
emoji-only items (“🛒”, “🎂 Mom”), mixed kinds in one breath (task, idea, list items, routine). Pass: no number becomes a time without
“at”, AM/PM or a part of the day; no item is dropped or merged; each kind is right or one tap from right (A1).

### Assumptions in this section

1. A single captured item gets no kind button (no row); its kind changes in its sheet after Add or by saying it again.
2. New list… asks for a name in place; the list is created only when Add runs.
3. A routine made by a kind change defaults to Every day · Anytime when nothing was said.
4. Compact rows expand one at a time, in place.
5. “Capture” for the example's count means a session with any words; the count is per iPhone.
6. Suggest steps shows only while the checklist is empty and the on-device model is available; three to six steps.
7. A routine row's square on a widget opens the routine rather than ticking a step.

## Not verified

- Drawn at 0.8 scale in a browser; nothing was run on a device. The keyboard and its height are drawn from memory.
- Showing a custom panel in the keyboard's place is not a standard SwiftUI feature: build it as the keyboard dismissing and the panel appearing in a `safeAreaInset`, matched to the last keyboard height.
- A vertical `TextField` and Return: the newline handling above needs a device check.
- Parser timing (0.4 s) and the 3 s "Added" lines are first guesses.
