# Daysera Habits and Focus: hand-off for the decided set

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. No frames are kept in the repository: the mock page (`habits-focus.html`), its frames (`frames/`) and the tools named below stay in the design working folder; see [the specs index](index.md). It is newer than [`../decisions.md`](../decisions.md); where they disagree, follow this spec and ask the owner.


iOS 26, dark only, cobalt `#085FF6`. Decided by the owner on December 8, 2026. Drawings, the live prototype and the record of every option are in `habits-focus.html` next to this file (the "Decided" section first, the rest under "All options"); every frame is a PNG in `frames/` under its code; prototype stills are `frames/proto-*.png`. Items marked **assumed** are my choices, not the owner's.

Units: drawings are at 0.8 of the phone, so **1 pt = 0.8 px**. Values are in pt with the mock px in brackets. Timing names are the shared tokens in [`motion-spec.md`](motion-spec.md) (Tap, Settle, Glide, Out, In, Hold, Slate body, Reduced).

**Decided:** H1 rows; HI1 sprout in the routines' green (K1); GR3 (GR1 when the strip is off); C4 + C1 in the sheet, C3 when pulled up, C2 for weekly targets, C5 rules; N1, N2, N3; SE1; the weekly pace line (PACE) in place of SG1; v27's strip E2 with habits green and focus cobalt, a tap opening the item's sheet; S1 as the main way in, with S2 and S3; **One stretch** by default with **Rounds** as a visible, remembered choice; F2; P1 + P2; B1 and B2 for Rounds, B4 off by default; D1 to D4; O1 to O5.

## 1. One data set (the essentials round's day)

Monday, December 7, 2026. 11 tasks, 1 routine (Morning reset, 2 of 4 steps done), 2 events. Next task Review the homepage, 9:00 AM, Huddle, **Takes 45 min** (assumed).

| Time | Water | Steps | Habits item | Focus item | Today |
|---|---|---|---|---|---|
| 8:42 | 1 of 8 | 1,240 as of 8:40 | 0 of 2 | 0 min | as approved |
| 8:47 | 1 of 8 | 1,240 as of 8:40 | 0 of 2 | 0 min | long press, session starts |
| 9:18 | 1 of 8 | 1,240 as of 8:40 | 0 of 2 | 31 min, running | the pill, 11:00 left |
| 9:29 | 1 of 8 | 1,240 as of 8:40 | 0 of 2 | 42 min | Mark done: 10 tasks left |
| 2:10 PM | 3 of 8, on pace | 2,880 as of 2:10, on pace | 0 of 2 (Stretch 2 of 3) | 42 min | 8 tasks and 1 event left; Done today 4 |
| 6:00 PM | 4 of 8, behind | 3,000 as of 6:00, behind | 0 of 2 | 42 min | 4 tasks left; v27's pace line; Done today 8 |
| 9:15 PM | 8 of 8 | 8,140 as of 9:15 | 0 of 2 (Read timing since 9:03) | 42 min | 4 tasks left; the Read pill, 8:00 left |

Between 8:47 and 9:29 the water and steps readings stay at 8:42's, because Health is read when the app comes to the front and the app stayed open through the session (**assumed**, following v27's freshness rule).

Habits: Stretch (count, 3 a day, Anytime, rest Fri and Sat); Read (20 min, every evening); Gym (4 a week, any day: done Tue and Thu); Make the bed (daily, inside Morning reset); Call Mum (Sundays 6:00 PM); Meditate (paused until Monday, Dec 14). Read's last 7 days: Mon, Tue, Thu, Sun (4 of 7). Saturday, Dec 12, 9:00 AM is drawn for the pace line, with water 2 of 8 and 860 steps as of 8:58 (**assumed** for that frame only).

The focus session: Review the homepage, **one stretch**, 8:47 to 9:29, **42 min**, ending one minute before Design sync. Rounds path (alternative): 8:47 to 9:12, a 5 min break, 9:17 to 9:29, 37 min.

## 2. Habits on Today (H1)

| Part | Spec |
|---|---|
| Row | 50 pt (40 px), the routine row's grid. |
| Circle | Ordinary. A tick adds one: fill and check (Tap), then empties after Hold (0.6 s), as a routine step does, until the last, which behaves like a task: strikethrough, dim, Hold, leave for Done today, gap closes. |
| Title | 17 pt white, then the sprout at 17.5 pt (14 px), bound to the last word at large text. |
| Meta | 13 pt, 62% white. Count: one green segment per unit (11.25 x 5 pt, empty `#212124`, done `#30D158`), then "3 a day". Duration: a 45 x 5 pt bar once started, then "20 min" (or "8 min left" in white while running; "Timing" in light cobalt when its pill is up). |
| Control | Duration habits: a 35 pt play button on `#212124`. |
| Place | Untimed habits lead their part of the day. A timed habit shows its time like a task. Weekly targets have no row until placed on a day. A habit inside a routine has no row; the step carries the sprout, and the routine's Stretch step counts for Stretch. |
| Done, skipped | Done: Done today. Skipped: a dashed circle and "Skipped today". Skip is in the swipe left (instead of Reschedule) and the long press. |
| Greeting | GR3: unchanged; habits are counted on the strip. Strip off: GR1, "11 tasks, 1 routine, 2 habits and 2 events." |

## 3. The habit sheet, and the habits sheet

- **Habit sheet** (from a row; two detents, M8). Medium: sprout and name; "**20 min** every evening · Evening"; the sentence (C4), "**4 of the last 7 days.** Best on weekday evenings."; the last 7 days (C1): 35 pt squares, done green with a dark tick, missed an empty outline (white 38%, 1.9 pt), rest dashed, paused an outline with a pause mark; Start 20 min and Log time. Large adds Last 4 weeks (C3, "**18 of 28 days.** Most on Mon and Thu.", a 7 x 4 grid of 20 pt squares), Target, When, Remind me, History, Pause, Archive. Weekly targets show C2 (this week and last week as segmented bars). The pattern hint appears only when it held on 3 of 4 weeks (**assumed**). Pause: Until Monday, For two weeks, Until I resume it; I'm away pauses everything.
- **Habits sheet** (from the strip's habits item): "**0 of 2** done today"; Today (Stretch, Read, as rows that tick); This week (Gym, segments and "0 of 4 this week", or the pace words when behind); a row to Settings, Habits and routines.

## 4. The weekly pace line (replaces SG1)

The owner wants facts, not proposals.

- **When:** a weekly target is behind a straight line across the week (Monday to Sunday) by more than 15% of the target, the same margin v27 uses within a day. Never on the first day of the week; never for daily habits (**assumed**).
- **Where:** (1) in the pace line under the strip, joined to v27's sentence when water or steps are behind; (2) on the habit's row in the habits sheet ("**2 of 4** this week · two days left"); (3) optionally one notification, off by default, at the pace check time the person chose (6:00 PM, as in v27), at most once a week per habit, inside the notification budget, never during a meeting or a session.
- **Words:** "**Gym**: 2 of 4 this week. **Two days** left." No question, no button, no Slate, no streak words, no "behind" for habits.
- **Turning it off:** the line is one button with v27's menu: Hide for today, Don't tell me this (turns the line and the notification off for Gym, with Undo), and Open Gym. The notification's long press: Open Gym, Don't tell me this.
- **Proposals remain only where the user asked:** telling Slate to make a habit (N1, Add habit), N3 (offers to turn a task added three times this week into a habit, with Don't suggest this), and Schedule another after a session (D2).

## 5. Creating, and Settings

- **N1, Slate:** recognised parts marked; chips Habit (sprout), the amount, the schedule; one grey line; **Add habit**. Telling them apart: "N times a week" or a repeat with an amount of time or a count is a habit; an ordered list is a routine; one thing once is a task; a repeat with a deliverable gets the one question, "A task that repeats, or a habit you track?" (ignored: a repeating task).
- **N2:** the popover from the plus on Habits and routines: name, Track (Done, Count, Minutes), How much, How often, More options, Create.
- **N3:** after the same task is added three times in a week: "You've added **Stretch** as a task **three times** this week. Track it as a habit?" Make it a habit, Not now, Don't suggest this.
- **SE1, Settings, Habits and routines** (pushed; replaces Settings, Routines): "You have **5 habits** and **3 routines**. **2** are paused."; Active, Paused, Archived; groups Habits and Routines, rows 62.5 pt with a dark tile and the kind icon, a sub line, the last-7-days count. Paused tab says when each returns; I'm away row.
- **Reminders:** per habit, off by default, inside the budget, cancelled once done, never during a session.

## 6. The strip: habits and focus items in v27's E2

Follows [`essentials-spec.md`](essentials-spec.md) section 1 exactly; water and steps are v27's own items.

| Item | Value | Caption | Icon | Tap |
|---|---|---|---|---|
| Habits | done of due today, "0 of 2" | "habits" | sprout: clear body (white 16%), outline (white 78%), fills `#30D158` from the bottom by the share done; a white tick when all are done | opens the habits sheet |
| Focus | today's focus minutes, "42 min" | "focus" (or "of 2 h" with a goal) | dial: clear face; the cobalt wedge is the share of the daily goal, or of the running session; empty otherwise | opens the running session, or the focus sheet |

Four items space-between with 25 pt (20 px) icons. While a session runs the focus value is light cobalt `#A9CBFF`. VoiceOver: "Habits, 0 of 2 done today, button", "Focus today, 31 minutes, a session is running, button".

## 7. Starting focus

- **Default length:** the task's estimate, cut short to end one minute before the next fixed event (here 42 min, until 9:29); with no estimate, 25 min.
- **How it runs:** **One stretch** (one continuous timer) is the default. **Rounds** is a visible choice at every start and the last choice is remembered (`lastMode`). Siri, the control and S2 use the remembered choice.
- **S1, long press:** Focus is first ("one stretch, 42 min") and starts at once. Focus for… opens How (One stretch, ticked; Rounds, 25 + 5) and How long (42 min until 9:29, 25, 50, 90, No time limit). Log time joins the menu.
- **S1, task sheet:** a Takes row, then Focus: a segmented One stretch | Rounds, then chips 42 min (cobalt, with the dial), 25, 50, No limit; one grey note "42 min ends at 9:29, before Design sync. One stretch has no breaks."
- **S2, Slate:** "I need to focus for two hours": chips 2 hours, One stretch, Review the homepage; one question only when a fixed event is inside ("Design sync at 9:30 is inside that. Stop for it?").
- **S3, the focus sheet** (from the strip): "0 min today · 6 h 20 min last week"; One stretch | Rounds; lengths Estimate, 25, 50, 90, No limit; On: the next task (changeable, or none); Start 42 min; "Ends at 9:29, before Design sync." Also a Control Center control and the App Shortcut "Start a focus in Daysera".

## 8. The session (F2)

Black with the faint cobalt light at the top. Glass down chevron (leave) at top left, more at top right. Header: "Focus" over "One stretch · ends 9:29" (Rounds: "Rounds · round 1 of 2 · ends 9:29").

- Title 27.5 pt semibold; "Huddle · 31 min so far" in grey.
- Slate at 145 pt (116 px) on the left; the time beside him in Archivo ExtraBold width 112 at 57.5 pt (46 px), tabular; "left · ends 9:29" under it.
- Slate's eyes: the approved focused face for 15 min, narrower until 35 min, thin lines after (Tap; Reduce Motion cross-fades); soft arcs on a break (Rounds); happy with one hop at time up. The two deeper states need a pass against [`pebble-spec.md`](pebble-spec.md).
- The next fixed item, once, in a capsule on `#141416`, when it starts within 15 minutes or ends the session: "**Design sync** in 12 min".
- Controls, 70 pt round on `#212124`, the middle 90 pt cobalt: Add 5 min, Pause (Resume when paused; the time dims), End. End asks in place: "End now? **12 minutes** are saved either way." Keep going, End.

## 9. Leaving: the pill (P1, P2)

M3's motion: one shape (Glide); session content Out, pill content in with a 0.2 s ease-out. Pill 44 pt tall, centred, 108 pt from the bottom: Slate 27.5 pt, the title (truncates at 175 pt), a 30 x 5 pt progress line (elapsed share) in light cobalt, the time left in `#A9CBFF`, a 31 pt cross that asks before ending. Tap grows it back (content In from 45% of the travel). Reduce Transparency: solid `#1C1C1F` with a hairline. On Today the task row reads "Huddle · **Focusing**" and its time gives way to a 25 pt dial.

| Running at once | Above the tab bar |
|---|---|
| Focus | the focus pill |
| A routine chip, then focus | the focus pill; the routine waits on its row; its chip returns after |
| Focus, then a routine | the focus pill; the routine opens as its sheet and waits on its row when left |
| A habit timer (Read) | the same engine and pill; starting focus asks to end it first |
| On another day | the pill folds its title and shares the row with Back to today (M3) |

## 10. Rounds and breaks (off until chosen)

- **Settings, Focus:** "You focused **42 min** today and **6 h 20 min** last week."; Length (The task's estimate); **Start as** (Last used · One stretch); **Break reminder** (Off); then "When you choose Rounds": Round 25 min, Short break 5 min, Long break 15 min after 4 rounds; Daily goal (Off); Sound at the end (Soft bell); one line "Blocking other apps during a session may come later."
- **Rounds** (only when chosen): rounds of 25 min with 5 min breaks, 15 after four. The break screen (B1): deep blue to black; "Break" over "Rounds · round 2 at 9:17"; Slate resting; "3:52"; "**Stand up for a minute,** or look at something far away."; an outlined "I stretched" chip that adds one to Stretch; Start round 2 now (cobalt, the skip), End the session. The Live Activity has a break state only in Rounds.
- **Break reminder (B4), off by default:** when turned on (in Settings, or by telling Slate "give me ten minutes after ninety"), one card at 90 min in a long stretch or a session with no limit: "**90 minutes** in this session. Take ten?" Take 10 min, Not now (no more this session). Only while a session runs.

## 11. Ending

- **D1, time is up (9:29):** local notification with a soft bell and `.success` (also when closed); the Live Activity switches to Done. On screen: "Time is up" over "One stretch"; 0:00, "ended at 9:29"; Slate happy, one hop; controls go Out. After 1.3 s or a tap, the result.
- **D2, result:** "**42 minutes** on **Review the homepage.**"; Estimate 45 min (outlined bar), Actual 42 min (cobalt bar), bars grow with Settle 80 ms apart; "8:47 to 9:29 · one stretch" (Rounds: "2 rounds, 1 break", 37 min); the next event capsule; **Mark done**, Keep going, Schedule another (a proposal you asked for: "**2:00 PM** is free until School pickup. Another **25 min** then?").
- **Mark done:** the approved tick; the greeting rolls 11 to 10 and "today." becomes "left."; Hold; the row leaves; Design sync becomes next ("in 1 min"); the strip reads focus 42 min.
- **D3, log after the fact:** How long 15, 25, 40, 60, Other; Ended Just now or Earlier today; from the task sheet, the long press or Slate.
- **D4, ended early (8:59):** the same result screen with "So far 12 min" and the same choices. No apology, no score, no red.

## 12. Outside the app

- **Live Activity:** Slate at 55 pt; "Focus · ends 9:29"; the title; the time in light cobalt (`Text(timerInterval:)`); +5 and Pause. Rounds break: Play to start round 2. Done: "Done · 8:47 to 9:29", 42 min, a check to mark it done. Buttons ask for Face ID on a locked phone. Up to 8 hours.
- **Dynamic Island:** compact Slate and the time; minimal a ring; expanded Slate, "Focus · ends 9:29", the title, the time, Stop and Pause.
- **Widget (small):** Focus today, 42 min, a start button; while running, the countdown and "One stretch · ends 9:29".
- **Notifications:** the session end; habit reminders; the weekly pace notification (off by default). All inside the budget; nothing else during a session.

## 13. Motion

| What moves | Property | Timing | Reduce Motion | Haptic |
|---|---|---|---|---|
| Habit tick | fill 0.5 to 1 and check; segment fills from the left; circle empties after Hold | Tap; Settle from 0.1 s; easeIn 0.16 s after 0.62 s | fill only; cross-fade | `.impact(weight: .light)` |
| Last tick of a habit | strike, dim, Hold, leave, close the gap | Tap, In, Hold, Out, Settle | opacity only | `.impact(weight: .light)` |
| Long press | blur, row lifts, menu grows | In; Tap | fade | system |
| Row to session | one shape from the lifted row to the full screen; row content Out; session In from 45% of the travel | Glide (0.46, 0.85) after 0.04 s | 0.25 s cross-fade | none |
| Session to pill and back | one shape between full screen and pill | Glide; In 0.2 s | cross-fade | none |
| Countdown | each second, `numericText(countsDown: true)` | per second | opacity | none |
| Slate's eyes | focused, narrower, thin | Tap at 15 and 35 min | cross-fade | none |
| Time is up | header word Out/In; Slate happy, one hop; controls Out | Out, In; Slate body 0.95 s | no hop | `.success` |
| Result | In rising 12 pt; bars grow 80 ms apart | In 0.32 s; Settle | fade | none |
| Mark done on Today | the approved tick and count roll | motion-spec section 1 | as there | `.impact(weight: .light)` |
| Pace line appears | v27's rule | In | fade | none |

## 14. VoiceOver

| Element | Reads | Actions |
|---|---|---|
| Habit row, count | "Stretch, habit, 1 of 3 today. 3 a day." | Activate adds one. Skip today, Details |
| Habit row, duration | "Read, habit, 20 minutes, evening." | Activate marks done. Start 20 minute timer, Log time, Skip today |
| Strip, habits | "Habits, 0 of 2 done today, button." | Opens the habits sheet |
| Strip, focus | "Focus today, 31 minutes, a session is running, button." | Opens the session or the focus sheet |
| Pace line | "Gym: 2 of 4 this week. Two days left." | Button: Hide for today, Don't tell me this, Open Gym |
| Start choice | "One stretch, selected. Rounds." | Segmented control |
| Task row while focusing | "Review the homepage, focusing now. Huddle." | Opens the session |
| Pill | "Focus, Review the homepage, 11 minutes left." | Activate opens. Pause, End |
| Session time | "11 minutes left, one stretch, ends 9:29." | Updates once a minute |
| Next event | "Design sync starts in 12 minutes." | Static |
| Controls | "Add 5 minutes." "Pause focus." "End session." | Buttons |
| Slate | hidden | |
| Last 7 days | "Last 7 days: done Monday, Tuesday, Thursday and Sunday." | One element |
| Result | "42 minutes on Review the homepage. Estimate 45 minutes, actual 42 minutes." | Then the buttons |
| Live Activity | "Focus, Review the homepage, 11 minutes left." | Pause, Add 5 minutes |

## 15. Contrast and compactness (measured on the renders)

All 34 new pairs pass. Lowest: the estimate-bar and empty-day outlines (white 38%) 3.4 and 3.5:1, the actual bar 4.0:1, white on cobalt 5.3:1, grey `#8E8E93` on `#141416` 5.6:1. The pace lines and the strip text are 7 to 19:1. Rows fully above the tab bar (Add task not counted): approved 6; with the habits and no strip 6; with the strip 5 (8:42, 9:18, 2:10 PM, 6:00 PM). The strip costs one row; habits cost nothing in the morning; the pace line adds 14 px when it shows.

## 16. Habits, routines and tasks

| | Task | Habit | Routine |
|---|---|---|---|
| What it is | one thing to get done | a small thing you keep doing, with a target | steps done in order |
| Done when | ticked once | its target is met for the day or week: tick, count or minutes | its steps are done or skipped |
| Repeats | optional | always: daily, set days, N a week | always: daily or set days |
| On Today | circle, title, tag, time | routine-like row, sprout, progress, target | arrows, step bar, next step, guided sheet |
| Icon | orange coin | green sprout | green arrows |
| Counted in | greeting | the strip (greeting if the strip is off) | greeting |
| When behind | overdue: From earlier, red day | a weekly target behind pace: one factual line, can be turned off | nothing |
| Missed | moves to From earlier | an empty outline in its sheet | an empty mark in its history |
| Consistency | none | last 7 days, week, 4 weeks, a sentence; no streak | last 7 days |
| Pause, rest, skip | Reschedule | free: pause, rest days, skip, I'm away | free |
| Inside the others | can be focused on | can be a routine's step (shown once); a duration habit can be timed | can hold habit steps |
| Managed in | its task sheet | its sheet; the habits sheet; Settings, Habits and routines | its sheet; Settings, Habits and routines |
| Built on | `Entry` | the routine engine (R2-01) | the routine engine |

## 17. Build notes: R2-01 to R2-06, and what changed

- **R2-01 Recurring commitment engine.** Target (check, count, duration); frequency (daily, weekdays, N a week); slot; rest weekdays; pause until; away range; `containedIn: routineStepID`. Stats: last 7 days by state; this week and last week; 28 days; a pattern hint only when it held 3 of 4 weeks. No streak, no reset. **Changed:** add weekly pace (expected = target x days elapsed / 7; behind when more than 15% of the target under it; never on day 1) and a per-habit `paceNoticesOff` flag. No slot-finding for habits.
- **R2-02 Habits UI.** H1 rows and tick; the habit sheet; Done today and Skipped; Settings, Habits and routines; N2; parser ("N times a week", "every evening", "for 20 minutes", the one question). **Changed:** the habits sheet opened from the strip; the pace line (shared with v27's component) with its more menu; the optional weekly pace notification. SG1's suggestion card and Accept flow are dropped.
- **R2-03 Timer engine.** Dates, not ticks; pause, resume, +5; survives relaunch; a local notification for the end. **Changed:** `mode` (oneStretch default, rounds); break notifications only in rounds; the break reminder only when turned on.
- **R2-04 Routine step timers.** Same engine; never two timers at once. No change.
- **R2-05 Focus session.** `FocusSession` (taskID?, habitID?, startedAt, endedAt, pauses, plannedMinutes, mode, outcome); F2; the pill as a custom overlay with `glassEffectID` (as M3); the Focusing row; the result; Log time; Live Activity and Dynamic Island; control and Siri phrase. **Changed:** `lastMode` preference and the start choice in the long press, the task sheet and the focus sheet; the focus sheet from the strip; no break state in the Live Activity unless in rounds.
- **R2-06 Break prompts.** **Changed:** off by default. Break screens only in rounds; the break reminder only when turned on in Settings, Focus or by telling Slate.
- **R2-10 Essentials strip (with v27).** The habits and focus items, their sheets, and the weekly habit sentence in the shared pace line.

## 17b. Yesterday stays tickable (owner, December 9, 2026; R2; kit v2.16)

Frame `a5-yesterday` in `refresh/v41-numo`. People do a routine and log it late; Daysera lets them, for **yesterday only**.

- **Where:** tap yesterday on the week strip (or swipe back a day); yesterday's routines and habits keep their rows, and a tap opens the
  guided sheet for that day (`components.routine_day_sheet`).
- **The sheet:** small title “Routine · Yesterday”; the fact line “Yesterday, Sun, Dec 6 · 2 of 4 done” (`dd.yesterday_fact`); the step tiles
  with yesterday's ticks (their times); no step timers (nothing runs on a past day); the pinned pair **Not done** · **Done yesterday**. A
  tile tap ticks that step for yesterday; Done yesterday ticks every remaining step; Not done closes without change.
- **Counting:** ticks are stored with yesterday's date (R2-01 occurrence for that day), so the 7-day and weekly figures and the pace line
  update; Done today is unchanged (it is today's list). A receipt “Morning reset · done yesterday · Undo” (4 s); Undo clears those ticks.
- **Habits:** the habit sheet on yesterday offers the same: tick, +1 or minutes, saved for yesterday.
- **Not further back:** two days ago and earlier stay read-only (their history shows what happened). Tasks keep the Left over flow and
  never become tickable on a past day.
- **VoiceOver:** “Morning reset, yesterday, 2 of 4 done”; the primary “Done yesterday”.
- **Assumed:** yesterday only; no timers on a past day; the receipt wording above.

## 18. Not verified

Nothing ran on a device. Liquid Glass, the Lock Screen, the Dynamic Island, widgets and the keyboard are drawn approximations. Prototype springs are sampled from response and damping into CSS `linear()` curves; haptics and sounds were not played. VoiceOver wording was not tested with VoiceOver running. The row-to-session and session-to-pill morphs assume a custom overlay, as M3 does. The pattern hint needs testing on real histories. The essentials round was still in its final pass; my water and steps come from a snapshot of their code taken during this pass.
