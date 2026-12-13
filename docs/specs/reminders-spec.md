# Daysera: reminders you can trust, and small additions (round v40 spec)

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. No frames are kept in the repository: the mock page (`reminders.html`), its frames (`frames/`), the kit snapshot (`kit-snap/`) and the tools named below stay in the design working folder; see [the specs index](index.md). It is newer than [`../decisions.md`](../decisions.md); where they disagree, follow this spec and ask the owner.


December 9, 2026. The frames are in `reminders.html` (54 frames plus one “not built” appendix frame, images in `frames/`). This file holds the rules precise enough to build.
Everything is composed from the shared kit (a snapshot of `v36-core/kit`, kit v2.15 (this design folded in; the later fixes in section 11.1b), in `kit-snap/`) in layout G0. The few things the
kit still lacks, and the six places where it differs from this design, are in section 11.

The owner's test for section A: **"if somebody says for us to remind them, we need to remind them."** Every rule below either makes the
notification arrive, or makes the app say plainly, at the moment it matters, why it can't.

---

## 1. Releases

| Piece | Release | Notes |
|---|---|---|
| Notify row, options, Custom, Plan bell | **R1** | Replaces the single "Task notifications: 10 min before" rule. |
| "Remind me" in capture (time chip + Notify chip) | **R1** | |
| Notification actions: Mark done, Snooze 10 min; expanded snooze choices | **R1** | The expanded choices need a notification content extension (interactive, iOS 12+). |
| Trust states: primer, denied, Focus, Time sensitive per task, 64 limit, Upcoming notifications, test, not-sent | **R1** | |
| Deadlines shown (meta line, Due row, Search) | **R1** | The data exists (audit bug 7). |
| Move the rest of today | **R1** | |
| Trackers off until turned on; the end-of-list card; Settings › Essentials | **R1** | Whether trackers ship in R1 at all is the scope audit's question; this is how they appear if they do. |
| First run: no extra step (recommended) | **R1** | Option 1 (the question) is designed, not recommended. |
| Checklist inside a task | **R2** | Same item model as Lists. |
| Replan my day | **R2** | Deterministic first. |
| Share extension | **R2** | |

---

## 2. Notify

### 2.1 Options and default
- Options, in this order: **None · At time · 5 min before · 10 min before · 30 min before · 1 hr before · Custom**. Custom is a day and a
  time (any day; today, tomorrow or a picked day), so a task with no time can still notify. Durations follow the glossary ("1 hr", not "1 hour").
- **Default** ("Notify by default", Settings › Notifications › Tasks) applies to a task **with a time** when it is created or gets a time.
  **Owner, December 9:** a task **with a time** defaults to **10 min before**; a task **without a time** defaults to **None**. Both are
  editable in Settings › Notifications › Tasks. These are the defaults on a new iPhone too, so the permission primer appears the first time
  a timed task is created or a Notify choice is made (section 5). The demo person keeps the kit's 10 min (`rules.task.lead_min`).
- **Time sensitive** is a per-task switch (in the Notify menu and in Custom), off by default; Settings › Notifications › Tasks › Time sensitive
  is the default for new tasks. Daysera never turns it on by itself. iOS asks the person the first time a Time Sensitive notification breaks
  through a Focus, and they can turn it off for Daysera in iPhone Settings; Daysera reads `timeSensitiveSetting` and shows it on Upcoming.
- A task keeps its notification choice when it is rescheduled: relative choices (At time, N before) move with the task; a Custom day and
  time stays where it is unless it would now be after the task's new time on the same day, in which case it moves with the task by the same
  offset. A task moved to Inbox loses its notification (Inbox items have no day).
- Checking a task cancels its pending notification. Unchecking (Undo) re-adds it if its time is still ahead.

### 2.2 The Notify row (task sheet)
Rows in the first card: **When · Notify · Due**. Then Length, Tag, Repeat; Checklist (R2); Note; Top three, Start focus.

| State | Row |
|---|---|
| Timed task | "Notify" with the value ("10 min before", "At time", "Today · 5:30 PM") |
| No time, nothing set | subtitle "Pick a time to be notified"; a tap opens Custom |
| Notifications not allowed | subtitle "Notifications are off for Daysera", the saved value dimmed, then a row "Open iPhone Settings" (leave-app glyph) |
| Time sensitive on | the value, then " · Time sensitive" in the subtitle |

The Notify menu: the chosen option carries the checkmark; "Default" labels the default once; Custom has the calendar glyph; Time sensitive is
a toggle item in its own group.

### 2.3 On Plan: the bell (decision drawn in A1)
- A bell (Tier B `notifications`, 11 pt of ink, white 70%, sized in em like the Top three star) at the end of the meta line **only when the
  task's notification is not the default**: At time, 5/30 min or 1 hr before, Custom, or any choice on a task that has no time.
- Timed task: the bell alone (the time is in the trailing slot). Untimed task: the bell and the notify time ("5:30 PM"; another day:
  "Tue · 9:00 AM").
- None: no mark. Default: no mark.
- Snoozed: the bell is replaced by the snooze glyph and "Snoozed to 3:10 PM" until it fires.
- Meta order: star · tag · in N min · bell · checklist count · due.
- **One line, always.** If the meta line would wrap at the current text size, drop the **tag** first, then the **due day**. Never drop
  the bell, its time, the snooze line, "in N min" or the checklist count. The dropped facts stay in the task sheet and VoiceOver.
  Mock rule of thumb (11 pt meta): 27 characters on a timed row, 36 on an untimed one (`base40.fit_meta`).
- VoiceOver: "Notifies at 3:00 PM", "Snoozed to 3:10 PM".
- While notifications are not allowed, bells stay as they are (they describe the task's choice); the state is said in the sheet, capture
  and Settings, not on every row.

### 2.4 Saying it to Slate
- "Remind me (to) …" and "Notify me (to) …" are filler (grey, never in the title) and **set Notify**: the capture shows a Notify chip
  ("Notify at 3:00 PM") beside the day and time chips before Add is tapped.
- A clock time with "remind me" sets the task's time **and** Notify = At time ("Remind me to call the dentist at 3" → Today, 3:00 PM,
  Notify at 3:00 PM).
- An hour without AM/PM resolves to the next occurrence between 7:00 AM and 9:59 PM (at 8:42 AM "at 3" is 3:00 PM; at 4:00 PM "at 3" is
  tomorrow 3:00 PM and the day chip says Tomorrow).
- A part of the day ("tomorrow morning", "this afternoon", "in the evening") puts the task untimed in that part and sets Custom to that
  part's **notify time** (owner, December 9), which is separate from when the part starts: **Morning 8:00 AM, Afternoon 1:00 PM, Evening
  6:00 PM** by default, editable in Settings › Notifications › When you say "in the morning". The capture says where the time comes from:
  "“In the morning” notifies at 8:00 AM, set in Settings › Notifications. Tap the chip to pick another time." A notify time earlier than
  now on today resolves to the next day only when the person said "tomorrow"; otherwise the chip shows the passed time in grey with the
  note "That time has passed today. Tap the chip to pick another time." (never silently tomorrow).
- A duration ("in 20 minutes") sets Custom to now + duration (8:42 AM → 9:02 AM) as an absolute moment; the task goes untimed into today's
  current part.
- "Remind me" with nothing that resolves to a time: the Notify chip reads "Pick a time to be notified" (grey), and the note under the
  chips says "You said remind me, but no time. Pick one, or it won't notify." Add still adds; the task sheet keeps the same line.
- **A spoken “remind me” never ends without a set notification or a visible “Pick a time to be notified”** (rules §21, kit v2.13). When such an
  item lands in Inbox (no time heard), the Inbox row and the item's sheet show the Notify row “Pick a time to be notified”; “Add to Wednesday”
  opens the Notify row's Custom with Wednesday chosen; if the person adds it without a time, the receipt reads “Call the landlord about the
  drip under the sink → Wed, Dec 9 · Pick a time to be notified” (`inbox_notify_rows`, `inbox_remind_receipt`; frame `a2-inbox-remind`).
- Notifications not allowed: the Notify chip reads "Notifications off" (mute glyph, grey), the note says "Notifications are off for Daysera.
  The task will be saved, but it can't notify you until they're on." with Open iPhone Settings. Add still adds.
- The first time any notification is set and permission was never asked, the task is saved first, then the primer shows, then the iPhone
  alert.

---

## 3. The notification

| Part | Content |
|---|---|
| Title | the task title |
| Body | `{time}` or `{time} · {tag}` (the task's time; for an untimed task, the notify time). The last held notification adds a second line (section 4.5). |
| Thread | `task.{id}` (one per task, so a snooze replaces rather than stacks) |
| Category | `TASK`: actions **Mark done** (background, `authenticationRequired` off, destructive off) and **Snooze 10 min** (background) |
| Expanded content | the task as a Plan row, the next item after it, and "Snooze until": 30 min · 1 hr · This evening · Tomorrow, each with the time it means |
| Interruption level | `.active`; `.timeSensitive` when the task's Time sensitive is on |
| Sound | the default sound |
| Tap | opens Plan at the task's row |

- **Mark done** checks the task (Done today, the count, the record), removes the delivered notification (`removeDeliveredNotifications`),
  cancels any pending one for the task, and sends nothing else.
- **Snooze 10 min** schedules a one-off for now + 10 min in the same thread and removes the delivered one. Plan shows "Snoozed to 3:10 PM".
- **30 min, 1 hr**: the same with that delay. **This evening**: the evening notify time (6:00 PM); offered only before it. **Tomorrow** is a
  Reschedule, not a snooze (glossary: no snoozing for days): the task moves to tomorrow at the same time with its notification, and the
  record says "Moved to tomorrow".
- A snooze never changes the task's time. Snoozes count toward the 64 (section 4).
- **Not acted on**: the delivered notification stays in Notification Center until the person clears it or checks the task. Daysera never
  re-sends it and never sends a "you missed" notification. On Plan the task is an ordinary past row today, and Left over from the next day.
- No notification for a task while a focus session on that task is running (kit rule); its pending one is cancelled when focus starts.

---

## 4. Scheduling: the 64 and refills

### 4.1 What Daysera wants scheduled
Every future notification the person asked for, in time order: task notifications (one per occurrence for one-off times), snoozes, routines
with a start time, the Morning brief, the Evening wrap, Waiting in Inbox, pace and weekly habit pace (where those still ship), focus end.

### 4.2 What counts toward the 64
Every **pending** request Daysera has registered with iOS (`UNUserNotificationCenter.pendingNotificationRequests`), one each, whether
one-off or repeating. Delivered notifications in Notification Center do not count. Live Activities do not count.

- A repeating request (`UNCalendarNotificationTrigger(repeats: true)`) counts **once** for all its occurrences. Use it only when every
  occurrence has the same content and no exceptions: Weekly review (Fri 4:30 PM) and Call Mom (Sun 5:50 PM) in the demo. A repeating task
  with a skipped or moved occurrence falls back to one-off requests.
- The Morning brief's text changes daily, so it is one-off requests for the **next two mornings**, rewritten on every run.

### 4.3 The rule
1. Build the wanted list (4.1), sorted by fire time; repeating requests are placed at their next fire time.
2. Register the first **64**. If more are wanted, the 64th is the **last held** (4.5).
3. Never register anything whose fire time has passed.
4. Identifiers are stable (`task.{id}.{occurrence}`, `snooze.{id}`, `routine.{id}`, `brief.{date}`), so a refill only adds and removes the
   differences (`removePendingNotificationRequests(withIdentifiers:)` then `add`), never "remove all".

### 4.4 When Daysera refills
The app can only change pending notifications while it runs. It refills on: every launch and every return to the foreground; any change
to a task, routine or setting; a notification action (Mark done and Snooze run Daysera in the background briefly); a widget or App Intent
run; `BGAppRefreshTask` when iOS grants one (best effort, never relied on); `NSSystemTimeZoneDidChange`, `NSSystemClockDidChange` and
`significantTimeChange` while running.

### 4.5 More than 64
- Settings › Notifications shows the count in the Upcoming row's subtitle ("24 set. iPhone holds all of them."). Above 64 it becomes the
  one honest line, also at the top of Upcoming: **"Notifications set: 71. iPhone holds the next 64 at a time; Daysera refills them when you
  open the app."**
- Upcoming then shows "Held by iPhone · 64" (Next, Last held) and "Waiting · 7" (First waiting, "Set when earlier ones have been sent and
  you open Daysera or act on a notification.").
- The **last held** notification carries a second body line: "Open Daysera to set your next 7 notifications." (the number is the waiting
  count when it was scheduled, capped at "next 64"). This is the only notification that is not something the person asked for word for word;
  it exists only to keep what they asked for coming.
- **Not sent**: on each run Daysera compares what it wanted with what iOS held. Anything whose fire time passed while it was not held is
  "not sent". On the next open, once, the floating slot says "2 notifications weren't sent · Show" (a receipt-kind pill, 4 s, lower than
  anything running); Show opens Upcoming at a "Not sent" group listing them with their times. The tasks themselves are on Plan as usual.

### 4.6 Time zones
- A task's time is **wall-clock** by default ("3:00 PM" means 3:00 PM wherever the iPhone is): `UNCalendarNotificationTrigger` with date
  components and no time zone. After a time-zone change it fires at 3:00 PM local; Plan shows 3:00 PM.
- A notification set as a duration ("in 20 minutes") or a snooze is an **absolute moment**: date components with the time zone set (or
  `UNTimeIntervalNotificationTrigger`). It fires 20 minutes after it was set, whatever the zone; Plan shows the local clock time.
- Calendar events keep their own zone (EventKit); a task notification relative to a task follows the task.
- Daylight saving: wall-clock times stay at their clock time; a time that does not exist (2:30 AM on the spring-forward night) fires at
  3:00 AM; a repeated hour (fall back) fires the first time.
- On a zone change Daysera refills at the next run; until then iOS already fires wall-clock requests at the new local time.

### 4.7 Restart, force quit, deleting
- Pending notifications survive a restart; iOS keeps and delivers them without Daysera running, also after a force quit.
- If the iPhone is off at the fire time, iOS may deliver late or not at all. Daysera cannot tell which; nothing is lost on Plan. Device test
  required (section 12).
- Deleting the app removes its pending notifications (iOS).

---

## 5. Permission states

| iOS state | Daysera does |
|---|---|
| `notDetermined` | At the first notification set (a timed task created, a Notify choice, or Add on a "remind me" capture): save the task, show the primer (kit template: "Get notified / when you ask", three facts, one Continue), then `requestAuthorization([.alert, .sound, .badge])`. Never at launch. Badges are never used. |
| `denied` | Wherever a notification would be set: "Notifications are off for Daysera" + Open iPhone Settings (`openNotificationSettingsURLString`). Saved choices are kept and dimmed. Settings › Notifications shows the kit's state card. Nothing is scheduled. |
| `authorized`, but alerts, Lock Screen and Notification Center all off | Treated as denied, with the line "Notifications from Daysera are hidden in iPhone Settings." |
| `provisional` | Not used: a person who asked to be reminded must hear it. |
| `timeSensitiveSetting == .disabled` | Upcoming shows "Time sensitive · Off in iPhone Settings"; the per-task switch's subtitle says "Off for Daysera in iPhone Settings". |
| `scheduledDeliverySetting == .enabled` | Upcoming opens with the state card "Daysera is in your Scheduled Summary. Notifications wait for the summary unless they are Time sensitive." and Open iPhone Settings; On this iPhone shows "Scheduled Summary · Used" (frame `a4-summary`). Nothing is changed for the person. |
| A Focus is on | iOS delivers quietly and shows it when the Focus ends (frames `a4-focus-quiet` at 3:00 PM, nothing on the Lock Screen; `a4-focus-after` at 6:00 PM, the 3:00 PM notification shown); Time sensitive breaks through (`a4-focus`). Daysera says this in the Time sensitive subtitle ("Can show during a Focus") and does not try to detect the Focus. |

Upcoming notifications (Settings › Notifications › Upcoming notifications; the pushed title is the full glossary name, “Upcoming notifications”): the count line; **Send a test notification** (a one-off in
1 second, title "Test notification", body "This is how Daysera notifications look on this iPhone.", delivered as a banner even while the
app is open: `willPresent` returns `.banner, .sound`); "On this iPhone" (Notifications, Time sensitive, Scheduled Summary as iOS reports
them); then the list by day (Today, Tomorrow, "Later this week" with a count), each row the title, its rule ("10 min before 10:15 AM",
"Custom", "Every day", "At its start time · weekly") and the fire time. At 8:47 AM in the demo: 24 set (6 today, 4 tomorrow, 14 later);
Review the homepage is absent because its focus session started at 8:47.

---

### 5.1 Settings › Notifications, as drawn (`a4-settings`)
1. Upcoming notifications ("24 set. iPhone holds all of them."; above 64, the honest line).
2. **Tasks**: A task with a time · Notify by default · 10 min before; A task without a time · Notify by default · None; Time sensitive
   (switch, off) · "Default for new tasks. Can show during a Focus." Footnote: "Each task can change these in its Notify row."
3. **When you say "in the morning"**: Morning 8 AM · Afternoon 1 PM · Evening 6 PM (each a time picker). Footnote: "The time a
   notification uses for “remind me in the morning”. When the parts of your day start is set in Parts of the day."
4. Morning brief; Your day (Routines, Evening wrap, Waiting in Inbox, Focus end); Live Activities; Sounds and banners; "Daysera never sends
   offers or news."

## 6. Deadlines

- **When** = the planned day (and time). **Due** = the deadline. **Notify** = when the iPhone speaks. Three rows, three facts.
- **Left over** (kit v2.13; was “From earlier”) stays about the planned day (a task whose planned day has passed). A passed **Due** does not move a task anywhere.
- Meta line: "Due today", "Due tomorrow", "Due yesterday", the short weekday within six days either way ("Due Wed", "Due Fri"), otherwise
  "Due Dec 18". **Red means late** (rules §3, kit v2.13), text only, in two cases: a passed due date and a left-over task’s count and day word.
- Task sheet: Due row with the one date format ("Today", "Fri, Dec 11"); red when passed.
- Search: the meta line carries the planned day and the due day ("Work · Wed, Dec 9 · Due Fri"). Inbox items keep their reason ("Due Wednesday").
- Due never notifies by itself. Setting a Due on a task with no Notify does not offer anything.

---

## 7. Move the rest of today

- **What moves**: today's tasks that are not done. Routines, habits, events and Left over never move (Left over has its own
  Reschedule left over).
- **Where it is offered**: (1) the floating slot, as its **lowest kind** (after focus/habit timers, a running routine, a receipt and Back to
  today), from **Evening's start** (Parts of the day; 5:00 PM) while at least one such task remains, on today only: "Move N to tomorrow"
  (glass, the move glyph, white text: offered, not a primary action) with a small × (“Not today”); dismissed, it does not return that day
  (frame `a6-dismissed`), while the date's touch-and-hold menu still offers it. (2) The date's
  **touch and hold** menu, at any time of day: "Move the rest of today" (with "N tasks") and "This week". Tapping the date still opens the month.
  (3) Slate: "move the rest of today to tomorrow" opens the same sheet.
- **Never automatic.** A tap opens the review sheet: header "Move the rest" (small line: the weekday); the line "Routines, habits and events
  stay. Tap a day to change it, or a circle to keep that task today."; each task with a selected disc, its title and meta, and its destination chip **on its own line under them** (Tomorrow by
  default; a tap gives Tomorrow, This weekend, Next week, Pick a day); the primary button "Move N to tomorrow" (or "Move N" when the
  destinations differ).
- **After**: the receipt "3 moved to tomorrow · Undo" (4 s); one record entry per task ("You, 9:15 PM, from Move the rest."); the greeting
  says "No tasks left today." (not "Every task is done.": nothing was finished, and Slate does not wave). Notifications move with their tasks.
- **Nothing left**: no pill, and the menu item is disabled with "No tasks left".
- **The offer retires after three dismissals (owner, December 9, 2026; kit v2.16; frames `a5-offer-before`, `a5-offer-after` in v41-numo):**
  Daysera keeps `offerDismissedInARow` (an integer, on the iPhone). The offer's × adds 1. Using the offer, opening the Move the rest sheet
  from anywhere, or a Move from Slate resets it to 0. An evening the offer never showed (nothing left, another day on screen, Plan not
  opened) changes nothing. When the × makes it **3** (`dd.offer_retired`), that dismissal also sets Settings › Notifications › **Offer to
  move the rest** (subtitle “From 5:00 PM, while a task is left”; on by default) to off and shows the receipt **“Evening offer turned off ·
  Undo”** (4 s, the floating slot's receipt kind). Undo turns the switch back on and sets the count to 0. Turning the switch on in Settings
  also sets the count to 0. While the switch is off the pill never shows; touch and hold on the date and Slate still offer Move the rest.
  VoiceOver for the ×: “Not today”; after the third, the receipt is announced.
- The space cap is untouched: nothing is added above the list.

---

## 8. Trackers off until turned on

- New install: water, steps, habits and focus are all **off**. Plan shows no tracker row and reserves no space (the brief or the first card
  sits straight under the week, rules §1's first-run exception extended to "until a tracker is on").
- Settings › Essentials: four switches, one line each: Water "Ounces you drink, with +1 on Plan"; Steps "Read from Apple Health, which asks
  first" (the Health sheet appears when the switch is turned on, never before); Habits "How many of today's habits are done"; Focus "Minutes
  of focus today". Footnote: "Each one you turn on adds one value under the week on Plan. All four are off on a new iPhone."
- The end-of-list card, **once**: shown after the last card the first time the list is scrolled to its end on the third day of use (not on
  the first run), and never again after Not now or after any tracker is turned on. "Track water, steps, habits or focus" / "Each one you turn
  on shows as one value under the week. Off until then." / Choose in Settings (opens Essentials) · Not now. Only one end-of-list card at a
  time; the calendar card wins.
- With 1 to 3 trackers on, the row is start-aligned with a 24 pt gap; with 4, the existing row. Water follows kit v2.8: "8 oz" over "of 64".

---

## 9. R2 pieces

### 9.1 Checklist inside a task
- A "Checklist" section in the task sheet, after the When card: header "Checklist" with "{done} of {n}" at the right; items with the kit's
  to-do and done marks; "Add item". Items reorder by drag; swipe left deletes.
- Plan: "{done} of {n}" in the meta line after the bell. Nothing else on the row changes.
- Checking the last item **does nothing else**: no prompt, the task is not checked for the person. Checking the task does not check the items.
- Same item model as Lists (one table: list items with an optional parent task).

### 9.2 Replan my day
- Asked of Slate ("replan my afternoon", "replan my day"). The span is the rest of the named part, or the rest of today.
- Deterministic: fixed = events, routines and tasks with a time still ahead; movable = past-due-time tasks today and untimed tasks in the span;
  place movable tasks into free gaps in order (past-due first, then by due date, then Top three, then list order), 15 min per untimed task
  unless it has a Length, 5 min buffer around events.
- Each change shows the notification its new time sets (bell and time, `change_row(..., notify=)`); under the changes the note
  “Each now has a time, so each notifies 10 min before (your default). Undo removes those notifications too.” (`replan_note`; with the
  default None: “Your default is None, so no notification is set.”). The record entry for each change carries “Notify set: 2:10 PM” and
  its Undo restores the time and removes the notification.
- Proposal sheet: header "Replan" (small line "This afternoon"); "You said “replan my afternoon”. Nothing changes until you apply."; Changes
  (before struck → after, each with a switch, on); "Stays where it is"; the primary "Apply N changes" counts the switches that are on.
- After: the receipt "Afternoon replanned · Undo"; one record entry per change ("Slate, 2:10 PM, because you said “replan my afternoon”.").

### 9.3 Sharing in
- A share extension accepting URLs and text. Compose sheet: header X, "Daysera"; the title (editable) and the link; "Add to": **Inbox**
  (default, "Sort it later, with Slate's suggestion"), Today (Anytime card), Pick a day; the primary names the destination ("Add to Inbox").
- In Inbox: the kit's Inbox row, source "From Safari, just now" (the system's app icon at runtime), Slate's suggestion by the usual rule
  order (the demo item matches the idea Lisbon in spring).

---

## 10. First run (R1)

**Decided (owner, December 9): no extra step.** Offers appear at the moment they help (notification permission at the first timed task or
Notify choice; the trackers card once; the calendar card once). Considered and not chosen, kept on the page for the record: after the first task lands, one card under it, "What would you like help with?", "Pick any. It
only decides what Daysera offers you later; it turns nothing on.", four chips (Remembering things · Planning my day · Keeping routines · Just a
list), Done and Skip. Not built.

---

## 11. Kit status (kit v2.11) and what remains

Kit v2.10 (`v36-core/kit`, CHANGES.md "v2.10", rules §21) now owns every reminders piece this round designed: `task_sheet(notify=, due=,
time_sensitive=, checklist=)`, `notify_row`, `checklist_section`, `meta_marks` + `fit_meta` via `task_row2(marks=)`, `notify_chip`,
`choice_menu`, `notify_menu_items`, `time_wheel`, `floating('offer')`, `review_row`, `review_sheet`, `end_card('trackers')`, the 1 to 3 value
`essentials_row`, `notif_illustration`, `notification_primer`, `inapp_banner`, `upcoming_row`, `upcoming_blocks`, `state_card`,
`notification_settings_groups`, `essentials_settings_groups`, `change_row`, `compose_sheet`, `greeting2(moved=)`, the `R2` flags, and the
data `reminders` with its strings and helpers (`notify_default`, `notify_part_time`, `notify_of`, `notify_label`, `due_of`, `due_label`,
`item_marks`, `upcoming`, `notify_count_line`, `last_held_line`, `notification_body`, `snooze_options`, `tasks_left`, `move_offer`,
`trackers_on`, `essentials_for`). `reminders.html` is rebuilt from it; this folder's copies (`base40` marks and sheets, `v40.css` for those
pieces, `data40.json`) are deleted.

### 11.1 The six differences, checked in kit v2.11
| # | Kit piece | Status in this round’s frames (kit v2.11) |
|---|---|---|
| 1 | `task_sheet(top=None)` with `notify` | **Fixed.** Opens at 88 px; bodies stop 76 px above the pinned buttons and scroll under a fade (a1-sheet, a1-untimed, a5-sheet; a4-denied scrolls Start focus under the fade, as designed). |
| 2 | `review_sheet(clock, top=None)` | **Fixed.** Rises with its rows (a6-review, three tasks; the kit’s r-review, four tasks): every chip and the card’s edge above the button. |
| 3 | `notification_settings_groups()` | **Fixed.** Your day, Live Activities and Sounds and banners are back (a4-settings); this page no longer adds them. |
| 4 | `snooze_options(clock, task_time)` | **Fixed.** Tomorrow shows “3:00 PM” (a3-expanded); `snooze_voiceover()` says it moves the task. |
| 5 | `upcoming_blocks(clock, summary, variant)` | **Fixed.** a4-summary and a4-upcoming71 are the kit’s own blocks now; the hand-built versions are deleted. The 64 line’s count is bold again (kit v2.12), as on the normal page. |
| 6 | `essentials_settings_groups('none')` | **Fixed.** b-settings is the kit’s all-off page; the data swap that faked a new install is deleted. |

Also new in v2.11 and consistent with the design: the multi-item capture (`r-capture-two`) shows a Notify chip for every timed item (the default “Notify at 1:50 PM”) and the part notify time for “remind me … friday morning” (8:00 AM).

### 11.1b Found in v2.13, fixed in v2.14 and v2.15
- `replan_sheet()` titles each change by its task (“Book the dentist”); `c2-proposal` is the kit’s sheet again.
- Long centred titles step down to 15 px in `title_block`; “Upcoming notifications” fits; this page’s `.fit40` workaround is deleted.
- The “remind me” item uses the kit’s one Inbox item sheet, `inbox_item_sheet(x)` (“Spoken yesterday · Home”, the week with Wednesday, the reason, Tag, Notify “Pick a time to be notified”, Add to Wednesday and Save as idea).
- Every Inbox count comes from `inbox_count_tokens()` and starts “You have” (after the share-in: “You have 8 things to sort. Slate suggests a place for 7.”); the Left over card is `left_over_card()`.

### 11.2 What remains here (true gaps, not for the kit’s app pieces)
| Piece | Where | Why it stays |
|---|---|---|
| Lock Screen, Home Screen, banners, the expanded notification, the Focus pill, the Time Sensitive label | `frames_out.py` on v35-refresh-c’s shells + `out40.css` (`.sn40 .ts40 .fp40 .pair40`) | outside the app; the kit keeps device shells in the outside-the-app page sets |
| Safari page and the iOS share sheet | `frames_app.safari_page`, `c3_share`, `v40.css` (`.sf40 .ss40 .ap40`) | system UI, drawn for context |
| The date lifted above the touch-and-hold dim | `.lift40` | page composition (the kit has `hold_preview` for rows only); suggest `hold_preview_title()` |
| The first-run question card | `.q40`, `FIRST_RUN_Q`; shown only in the page's appendix “Not built (owner, Dec 9)” | considered and not chosen; never to be built |
| The 3:02 PM and 9:15 PM variant states, the dentist placed into Monday | `base40.scenario(dentist, evening_b)` | the kit has the data (`reminders.states`, `reminders.dentist`) but no helper that applies it; suggest `dd.scenario(name)` |
| R2 frames | rendered with the kit’s `R2` flags on (`base40.r2()`) and labeled “(R2)” | R2 stays off by default in the kit |

## 12. Device tests before shipping
1. The number of notification actions shown on a long press (two are used; the expanded snooze grid is custom content).
2. An interactive notification content extension on iOS 26 (the snooze grid) on a locked iPhone (it asks for Face ID first).
3. Delivery after the iPhone was off at the fire time.
4. Which requests survive when more than 64 are added (we never add more than 64, so this should not arise).
5. Time Sensitive breakthrough in a custom Focus with Daysera not allowed.
6. Background run time for Mark done and Snooze from a locked iPhone (both write to the store and refill).

## 13. Data
All of this round’s data now lives in the kit (`demo-data.json` → `reminders`, kit v2.10): defaults, part notify times, per-task notify and
due, the dentist scenario, the capture examples, the 3:02 PM and 9:15 PM states, the checklist, Replan, the shared item, the 71 variant, the
limit and every string. `tools/data40.json` is deleted. The kit changed three times while this round was drawn (v2.8: water in ounces, “This
morning”, “overlaps”; v2.9: Lists and US English; v2.10: this design folded in, a new unselected Lists glyph; v2.11: the six fixes and the multi-item capture). Every frame renders from one
v2.15 snapshot (`kit-snap/SNAPSHOT.txt`); `python -B demo_data.py` there: all checks pass (v1 to v2.15). v2.12: the bold 64 count,
bounded capture bodies; v2.13: Left over, red means late, the offer's ×, Remind me in Inbox, Replan's notifications, the full screen title; v2.14–v2.15: Replan titles, long-title step, one Inbox item sheet, “You have” counts, the middle dot.

## 14. Glossary strings

| Where | String |
|---|---|
| Task sheet row | Notify · Due |
| Notify options | None · At time · 5 min before · 10 min before · 30 min before · 1 hr before · Custom · Time sensitive |
| Notify, no time | Pick a time to be notified |
| Notify, not allowed | Notifications are off for Daysera · Open iPhone Settings |
| Custom sheet | title "Notify" (small line: the task); Today · Tomorrow · Pick a day; "Time sensitive" / "Can show during a Focus"; Set |
| Capture chip | Notify at 3:00 PM · Notifications off · Pick a time to be notified |
| Capture note, part of day | “In the morning” notifies at 8:00 AM, set in Settings › Notifications. Tap the chip to pick another time. |
| Capture note, denied | **Notifications are off for Daysera.** The task will be saved, but it can't notify you until they're on. |
| The retired offer (v2.16) | receipt “Evening offer turned off · Undo”; Settings › Notifications › “Offer to move the rest” · “From 5:00 PM, while a task is left” |
| Capture note, no time | You said remind me, but no time. Pick one, or it won't notify. |
| Plan meta | Snoozed to 3:10 PM · Due Fri · Due yesterday (red) · 2 of 5 |
| Notification body | `{time}` / `{time} · {tag}`; last held: + "Open Daysera to set your next {n} notifications." |
| Notification actions | Mark done · Snooze 10 min |
| Expanded content | Snooze until: 30 min · 1 hr · This evening · Tomorrow (each with its time) |
| Primer | Get notified / when you ask · **A task with a time** notifies 10 min before. Change it for one task, or for all in Settings. · **Done or snooze** right from the notification. · **Never offers or news.** You can turn each kind off in Settings. · Continue |
| Settings › Notifications | Upcoming notifications / "{n} set. iPhone holds all of them." · Tasks: A task with a time / Notify by default / 10 min before; A task without a time / Notify by default / None; Time sensitive / "Default for new tasks. Can show during a Focus." · "Each task can change these in its Notify row." · When you say “in the morning”: Morning 8 AM, Afternoon 1 PM, Evening 6 PM |
| 64 line | Notifications set: 71. iPhone holds the next 64 at a time; Daysera refills them when you open the app. |
| Upcoming notifications (title) | "{n} set. iPhone holds all of them. They arrive even when Daysera is closed." · Send a test notification · On this iPhone: Notifications, Time sensitive, Scheduled Summary · Held by iPhone · Waiting · First waiting · Not sent |
| Scheduled Summary card | Daysera is in your Scheduled Summary. Notifications wait for the summary unless they are Time sensitive. · Open iPhone Settings |
| Test notification | Test notification / This is how Daysera notifications look on this iPhone. |
| Not sent pill | 2 notifications weren't sent · Show |
| Move the rest | Move 3 to tomorrow (pill and button) · Move the rest (sheet) · Move the rest of today (menu) · "3 moved to tomorrow · Undo" · No tasks left today. |
| Essentials card | Track water, steps, habits or focus · Each one you turn on shows as one value under the week. Off until then. · Choose in Settings · Not now |
| Replan | Replan · This afternoon · Changes · Stays where it is · Apply 4 changes · Afternoon replanned · Undo |
| Share | Add to · Inbox / Sort it later, with Slate's suggestion · Today · Pick a day · Add to Inbox |
| First-run option 1 | What would you like help with? · Pick any. It only decides what Daysera offers you later; it turns nothing on. · Remembering things · Planning my day · Keeping routines · Just a list · Done · Skip |

Words kept out: "Reminders" as a screen or setting name (glossary), "missed", "late", "overdue", "Snooze" for days. App wording is US English (Organize, Checked, Notification Center, canceled).

## 15. Rule changes this round asks of the kit
- rules §6 (floating slot): add a fifth, lowest kind, **the offer** ("Move N to tomorrow"), and the once-only "not sent" pill as a receipt kind.
- rules §7 (gestures): the date gets **touch and hold** (shortcuts: Move the rest of today, This week); its tap is unchanged.
- rules §1: the essentials exception becomes "not shown until a tracker is on" (not only on the first run).
- glossary: the strings in section 14; `notifications.rules.task` becomes a default plus per-task choices.

## 16. Owner decisions (December 9) and what is still open
Decided: timed tasks default to 10 min before and untimed to None (editable); part-of-day notify times 8 AM / 1 PM / 6 PM, separate from
when the parts start; Time sensitive per task, off by default; "Upcoming notifications"; Move the rest in the floating slot from 5:00 PM plus
touch and hold on the date; no first-run question.
Still open (recommended first): keep the last held notification's extra line; keep "Tomorrow" under "Snooze until" as a Reschedule.

**Owner decision, December 9, 2026 (the Numo round, `refresh/v41-numo`):** the evening offer retires after three evenings dismissed in a
row, with the one receipt and the Settings switch (§7). Release 1. Assumed: the count resets on any use of Move the rest; the switch is on
by default and lives in Settings › Notifications.
