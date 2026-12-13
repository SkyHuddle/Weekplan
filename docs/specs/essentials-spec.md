# Daysera Essentials: hand-off (decided)

> Copied into the repository on 8 December 2026 as a draft, and replaced on 12 December 2026 with the decided version from the design working folder, unchanged except for links. No frames are kept in the repository: the mock page (`essentials.html`), its frames (`frames/`) and the tools named below stay in the design working folder; see [the specs index](index.md). This spec is newer than the essentials entry in [`../decisions.md`](../decisions.md).


Decided by the owner on December 8, 2026: **E2** (icons that fill) + **C3** (aqua water, sand steps), **W1** (the glass), **P2** (the bar), with these changes: a tap on the strip opens the tracker's sheet; a **pace line** replaces Slate's walk suggestion, for water and for steps; goals and servings are **each person's own**; habits keep the routines' green and focus keeps cobalt.

iOS 26, dark only, cobalt `#085FF6`. Drawings and the live prototype are in `essentials.html` (section Decided; every option is kept under All options). Every frame is a PNG in `frames/` (decided frames start with `D-`). Items marked **assumed** are my choices, not the owner's.

Units: the drawings are at 0.8 of the phone, so **1 pt = 0.8 px**. Values are in pt with the mock px in brackets. Timing names are the shared tokens in [`motion-spec.md`](motion-spec.md) (Tap, Settle, Glide, Out, In, Count up, Slate body, Reduced).

## 1. The essentials strip: rules for every tracker

| Rule | Value |
|---|---|
| Where | Today only, between the week strip and the first card. No container. Shown only when the selected day is today and at least one tracker is on. Never on another day. |
| Slot | One row, 44 pt (35 px) tall. 5 pt (4 px) under the week strip's box, 15 pt (12 px) above the first card (or above the pace line). Cost: the list starts 43.75 pt lower; at 8:42 one fewer task row is fully visible (6 of 7). |
| Item | One button per tracker, 44 pt tall: an icon at left, a 9 pt (7 px) gap, a two-line text block. Items sit in one centred group. |
| Icon | 27.5 pt (22 px) on a 24 grid, no background shape, drawn as an object that fills: a clear body (white 16%), a white outline (78%, 1.4 to 1.5 on the grid), the fill in the tracker's colour with a lighter top. Water: a tumbler, bottom to top. Steps: a sneaker, heel to toe. Habits: a sprout, bottom to top. Focus: a dial, a wedge. At the goal: full, with a small tick. No data: outline 45%, body 8%. |
| Pace mark | While a tracker is behind pace (section 4), its icon carries a dashed white mark (1.3 on the grid, dashes 1.7 and 1.3) where a straight line would have it: across the glass, upright in the sneaker. Not shown on pace, ahead or at the goal. |
| Value | 17 pt (13.6 px) semibold white, tabular figures. Counts "4 of 8"; steps "3,000"; focus "42 min". |
| Caption | 13 pt (10.5 px), 62% white. Water "glasses" (at the goal "goal reached"); steps always "as of" its reading time; "No data yet" with "Apple Health" when Health returns nothing. Never repeats the value. |
| Colour | Each tracker's fill has its own hue: water aqua `#3DB8F5`, steps sand `#F1CE9C`, habits the routines' green `#30D158` (the routine family), focus cobalt `#085FF6` (a running session is an action). Orange (tasks), purple (events) and red (overdue) are never used. A new tracker picks a hue outside these, or white. Text is never coloured, except a running focus value in light cobalt `#A9CBFF` (habits and focus round). |
| Count | 1 to 4 items. With 1 to 3: 22.5 pt (18 px) between items. With 4: the row spans the full width, icons 25 pt (20 px), short captions ("as of 2:10"). A fifth cannot be added: "The strip holds four. Turn one off first." |
| Tap | Every item opens its sheet. Nothing is logged by a tap on the strip. (Habits open today's habits; focus opens the running session or the start popover, per [`habits-focus-spec.md`](habits-focus-spec.md).) |
| Scrolled | The strip and the pace line scroll away with the greeting. Nothing is added to the solid cobalt band. |
| Order | Water, steps, habits, focus by default; touch and hold a row in Settings, Essentials to reorder. |
| Large text | Each tracker becomes a full-width row (icon 42 pt, value and caption wrapping) inside the reflowed header. |

## 2. The day used in every frame

Monday, December 7, 2026. 11 tasks, 1 routine, 2 events. This person chose 8 glasses of 8 oz (64 oz) and 8,000 steps, and a pace day of 8:00 AM to 9:00 PM.

| Time | Water | Steps | Pace |
|---|---|---|---|
| 8:42 | 1 of 8 | 1,240 as of 8:40 AM, 0.6 mi | nothing shown |
| 2:10 PM | 3 of 8: 7:50 AM glass, 11:20 AM bottle 16 oz (24 oz) | 2,880 as of 2:10 PM, 1.3 mi | expected about 3.8 and 3,800; both inside the margin, nothing shown |
| 6:00 PM | 4 of 8 (+ 4:15 PM glass, 32 oz) | 3,000 as of 6:00 PM, 1.4 mi (before the refresh: 2,900 as of 5:10 PM) | expected about 6.2 and 6,150; both behind |
| 6:30 PM | 5 of 8 (a tap in the sheet) | 3,120 as of 6:30 PM | still behind (expected 6.5 and 6,460) |
| 8:40 PM | 8 of 8, goal reached (6:30 glass, 7:15 bottle, 8:40 glass) | 7,650 as of 8:40 PM | nothing shown |
| 9:15 PM | 8 of 8 | 8,140 as of 9:15 PM, 3.7 mi, goal reached | nothing shown |

Today's list at 6:00 PM and 9:15 PM: 4 tasks left, Done today 8 (7 tasks and the routine). Last 7 full days (Nov 30 to Dec 6): water 8, 7, 6, 8, 9, 5, 8 glasses (goal met on 4); steps 9,120, 7,450, 8,900, 10,230, 6,100, 12,480, 8,310 (met on 5, average 8,941).

## 3. Water (W1)

- **Strip:** a tap opens the water sheet. Nothing is added from the strip.
- **Sheet, medium** (358 pt, 286 px tall): title Water, close. The glass at 115 pt (92 px) is the add button: one tap adds the person's glass ("Tap the glass to add 8 oz" under it). Beside it: "4 of 8", "glasses today", "32 of 64 oz", and one pace note (section 4). Pinned 25 pt above the bottom: **Glass 8 oz** (cobalt), **Bottle 16 oz**, and a round **plus** that opens the sizes, grown out of the button (M4's rule): Glass 8 oz, Mug 12 oz, Bottle 16 oz, Other amount, Change your glass.
- **After an add:** the big glass and the strip's glass rise (Settle), the numbers roll, the hint turns over to "Added 8 oz at 6:30 PM" with **Undo**; the pace note is worked out again.
- **Pulled up** (M8, lines arrive as it rises): today's entries (tap to edit; swipe left for Edit and a grey Remove), "Goal met on 4 of the last 7 days" with seven bars and a dashed goal line, then Your goal (Daily goal, "Yours. Change it any time."; Your glass; Units oz or ml), Pace (Pace line on Today; Pace notification; the rule in one line), Apple Health (Also save to Apple Health).
- **Goal:** the eighth glass fills the big glass, a tick draws on the water, the caption reads "glasses today · goal reached". When the sheet closes the strip shows the tick and Slate turns happy. Once a day; logs from a widget, the Control or Slate do not play it. Over the goal: "9 of 8 · 1 over your goal", no comment.
- **Slate:** "log 16 ounces" or "I drank a glass of water" gives one proposal row in Slate's sheet; Log water saves it; a receipt with Undo on Today.
- **Widget and Control:** still add one glass in one tap through `LogWaterIntent`, without opening Daysera. The small widget shows the glass at today's level and "3 of 8 glasses".

## 4. Pace (replaces Slate's walk suggestion)

**Rule.** Expected by now = goal × (now − start) ÷ (end − start), clamped from 0 to the goal, where start and end are the person's pace day (this person: 8:00 AM to 9:00 PM; **assumed** to start from Parts of the day's Morning start and 9:00 PM until set). **Behind** = more than 15% of the goal under expected (1.2 glasses, 1,200 steps here). Steps are judged at the time of their reading, never at a time Daysera has no count for. **On pace** and **ahead** show nothing. **At the goal**: the tick.

**Where it shows**
- The icon's dashed mark (section 1).
- **The pace line**: one sentence centred under the strip, 15.6 pt (12.5 px) medium, grey 66% with facts in white, ending in a small "more" glyph. Shown only while something is behind; worked out again on every open and after every log; moves the list down by its height (two lines, 38 pt) with Settle and leaves the same way. On open it waits for the first Apple Health answer, up to 1 s (**assumed**), so it never changes under your eyes.
- **The sheets**: one note always: "On pace for 8 by 9:00 PM." or "Pace for 6:00 PM: about 6. You're behind." The steps bar carries the same dashed mark.
- **An optional notification** (below).

**Wording**, Slate's plain voice; the factual tone is used everywhere:

| Tone | Water | Steps | Both |
|---|---|---|---|
| Factual (recommended) | **4 glasses** to go and it's **6:00 PM**. You're behind today's pace. | **5,000 steps** to go and it's **6:00 PM**. You're behind today's pace. | **4 glasses** and **5,000 steps** to go, and it's **6:00 PM**. You're behind today's pace. |
| Warm | It's **6:00 PM** and you have **4 glasses** to go. Still time to catch up. | It's **6:00 PM** and you have **5,000 steps** to go. Still time to catch up. | It's **6:00 PM** and you have **4 glasses** and **5,000 steps** to go. Still time to catch up. |
| Brief | Behind pace: **4 glasses** to go. | Behind pace: **5,000 steps** to go. | Behind pace: **4 glasses** and **5,000 steps** to go. |

Stale steps: "**4 glasses** to go at **6:00 PM**, and **5,100 steps** as of **5:10 PM**. You're behind today's pace." (steps alone: "**5,100 steps** to go as of **5:10 PM**. You're behind today's pace.")

**Controls.** The line is one button with a menu: Hide for today; Don't tell me this (turns the line off for the trackers it names; receipt with Undo); Pace settings. Settings, Essentials, Pace: Pace line on Today (**on**), Pace notifications (**off**), Your day for pace.

**Notifications** (off until turned on; at most one per tracker per day)
- At a time the person chooses (this person: 6:00 PM). Sent only if behind at that time as best known; never after the end of the pace day; never once the goal is met; never during a meeting or a focus session: it waits for the end if that is before the pace day ends, otherwise it is dropped.
- **Water:** Daysera knows the total, so the notification is scheduled for the check time whenever Daysera runs, and cancelled or rewritten after every log (app, widget, Control, Slate). Text: "4 glasses to go and it's 6:00 PM. You're behind today's pace." Water logged in other apps is not read back (**assumed**).
- **Steps:** written from the last reading before the check time; background readings arrive at best hourly and not while the phone is locked, so it states its time: "5,100 steps to go as of 5:10 PM. You're behind today's pace." It may be out of date; it is not sent if that reading is more than 2 hours old at the check time (**assumed**). Opening Daysera works the line out again from a fresh reading.
- **Numbers:** shown only if Numbers in notifications is on (off by default, the plan's Lock Screen rule). Without: "It's 6:00 PM and you're behind today's water pace." / "As of 5:10 PM you were behind today's step pace."
- **Recommendation:** in-app line on by default (quiet, only there when true); notifications off by default.

## 5. Steps (P2)

- **Strip:** a tap opens the steps sheet.
- **Sheet, medium** (332 pt, 266 px): "3,000 steps", "as of 6:00 PM", a 12.5 pt sand bar with the dashed pace mark, "5,000 to go", "Goal 8,000", the pace note, "From Apple Health". **Pulled up:** "Goal met on 5 of the last 7 days", Distance (walking and running), Daily goal ("Yours. Change it any time."), Pace, and "From Apple Health. Steps from Apple Watch can take a few minutes to show here."
- **Freshness:** read on every foreground and on intent or widget runs; hourly background delivery is a bonus. Show the cached reading with its time at once; roll to the fresh one (numeric text, Settle) and work the pace line out again.
- **No data:** a nil sum is "No data yet", never 0. If it stays empty: "Daysera can't tell whether access is off or there are no steps yet", the path in the Health app (Profile, Apps, Daysera, Steps), and Open the Health app.

## 6. First use: the person's own goals

- **Water** (from Settings, Essentials): step 1 "What do you usually drink from?" oz or ml; quick picks 6, 8, 12, 16 oz and Other, none preselected; Next. Step 2 "Your daily goal": a stepper, "Pick what suits you. You can change it any time." and "How much water people need varies. Anything here is general guidance, not medical advice."; Turn on water. The strip appears with an empty glass, "0 of 8".
- **Steps:** one explanation sheet with one button (Continue); the system alert; then "Your daily step goal" with the person's own 7-day average from Apple Health as a reference ("Your average over the last 7 days was 8,940"), a stepper, the same guidance line; Turn on steps. Then data, "No data yet", or the access note.
- No defaults are imposed and none of this is called a default. **Assumed:** the stepper starts from the chosen quick pick (water) or the rounded average (steps).

## 7. Settings, Essentials (a pushed page, G1)

Back; "Settings" above "Essentials". Summary: "**Water** and **steps** show on Today." On Today: Water, Steps, Habits, Focus time (switches; footer: the strip holds four). Water: Daily goal, Your glass, Units, Also save to Apple Health. Steps: Daily goal. Pace: Pace line on Today, Pace notifications, Your day for pace, and "Behind means more than 15% of your goal under the line. Never after 9 PM, during a meeting or during focus." Privacy: Numbers in notifications; "Health data stays on this iPhone. It is never sent to Slate's cloud model or saved to iCloud."

## 8. Motion (as in the prototype)

| What moves | Property | Timing | Reduce Motion | Haptic |
|---|---|---|---|---|
| Sheet | rises; dim In; its parts arrive 40 ms apart from 0.18 s | system sheet (prototype: 0.5 s, no bounce); In | fade | none |
| Big glass, tap | dips to 0.95 and back | Tap, 0.32 s | none | `.impact(weight: .light)` (**assumed**) |
| Water level | rises (sheet and strip together) | Settle | Reduced | |
| Numbers | roll (`.contentTransition(.numericText(value:))`) | Settle, from 0.1 s | opacity | |
| Hint to Added, pace note | old Out 0.14 s, new In from +0.1 s | Out, In | fades | |
| Steps refresh | digits roll; fill grows; caption turns over; pace mark In | Settle; Count up 0.78 s; Out and In | fades | none |
| Pace line appears | fades in, rising 6 pt; the list moves down by its height | In from +0.36 s; Settle from +0.3 s | fade; the list moves | none |
| Pace line re-worked | old text Out, new text In | Out at 0.3 s, In at 0.38 s | fades | none |
| Goal tick | draws on the water | In 0.3 s | fade | `.success`, once a day (**assumed**) |

## 9. VoiceOver

| Element | Label and value | Trait and hint | Actions |
|---|---|---|---|
| Water item | "Water, 4 of 8 glasses, behind pace" | Button. "Double tap to open water." | Add a glass |
| Steps item | "Steps, 3,000 of 8,000, as of 6:00 PM, behind pace" | Button. "Double tap to open steps." | |
| Steps, nothing yet | "Steps, no data yet" | Button | |
| Pace line | the sentence | Button. "Double tap for options." | Hide for today; Don't tell me this |
| Big glass | "Add a glass, 8 ounces" | Button | |
| Added line | announced: "Added 8 ounces. 5 of 8." | Undo is a button; focus does not move | Undo |
| Water entry | "Bottle, 16 ounces, 11:20 AM" | Button. "Double tap to edit." | Edit; Remove |
| Habits, focus | "Habits, 0 of 2 done today"; "Focus today, 42 minutes" | Buttons | |

## 10. Contrast (measured on the renders)

All 27 measured pairs pass. Lowest: popover and menu grey `#8E8E93` 5.1:1; white on cobalt 5.3:1; grey on `#141416` 5.6:1; pace line grey on the band 8.8:1; aqua 8.9:1, sand 13.3:1 and the white pace mark 18.9:1 against the band. The table is on the page.

## 11. Build notes against the plan's packages

- **R2-07 Quantity log and water.** `QuantityLog` (id, kind, ml, loggedAt, source, Health sync id and version) and one `LogWaterIntent(amount)`, used by the sheet, the widget, the Control and Slate. The strip no longer logs. Serving and goal come from setup, stored in ml.
- **R2-08 HealthKit foundation.** As planned, plus the 7-day average for the setup screen, computed on the phone from the statistics collection query.
- **R2-09 Steps.** As planned. Each reading keeps its time; the pace check uses it.
- **R2-10 Essentials strip.** Tap opens the sheet for every tracker. Adds `PaceRule`, a pure function of goal, value, reading time and pace day returning behind, ok or done (testable on Linux), the dashed icon mark, the pace line and its menu, and the pace notes in both sheets.
- **R2-11, now Pace notifications.** Replaces "water reminders in gaps". One local notification per tracker per day at the chosen time, rewritten at every wake and after every water log; skipped after the pace day, after the goal and during meetings and focus; steps state their reading time and are dropped when older than 2 hours. At most two pending a day.
- **Removed:** Slate's walk suggestion (it sat outside R2-07 to R2-11). The essentials never add anything to the plan.
- **Removed from the strip:** add on tap and the sizes popover on the strip (both now live in the sheet).

## 12. With the habits and focus round

Their items are drawn on the four-up strip as specified in [`habits-focus-spec.md`](habits-focus-spec.md) section 6: the sprout, "0 of 2", "habits"; the dial, "42 min", "focus". The colour rule in section 1 now allows green for habits and cobalt for focus. Pace applies to water and steps only.

## 13. Not verified

Nothing ran on a device. Liquid Glass, widget looks and the keyboard are approximations; springs are drawn as CSS curves. That a sheet reports its height continuously while dragged (M8) is unverified. Whether Open the Health app can land on Daysera's access page is unverified. VoiceOver wording was not tested with VoiceOver running.
