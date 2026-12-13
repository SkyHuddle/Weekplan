# Daysera "Why this happened" and the morning brief: hand-off for the decided set

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. No frames are kept in the repository: the mock page (`brief-record.html`), its frames (`frames/`) and the tools named below stay in the design working folder; see [the specs index](index.md). It is newer than [`../decisions.md`](../decisions.md); where they disagree, follow this spec and ask the owner.


Pictures: `brief-record.html` (Decided, end to end, the brief, the record, accessibility, prototype, notes; every option folded under All options). Every frame is a PNG in `frames/`. Status: **decided.** The owner accepted the recommended set on December 8. Items marked **on the owner's behalf** were settled by the coordinator and can still change; items marked **assumed** are my choices.

iOS 26, dark only, cobalt `#085FF6`. Mock scale 0.8: **1 pt = 0.8 px**; values below are pt with the mock px in brackets. Motion uses the tokens in [`motion-spec.md`](motion-spec.md) (Tap, Settle, Glide, Out, In, Count up, Hold, Slate body, Reduced) and the receipt from [`borrowed-1-spec.md`](borrowed-1-spec.md) (M7).

Decided set: **Y4** the single list, opened from every Undo receipt and from Slate; **Y2** a task's slice in its sheet; a **row in Done and archived** (Y1, row form) opening the same sheet; **Y3 dropped**; **Y6** with the user's own words as the reason line, **Y8** for multi-change requests; **Y9 to Y12**; **Y13**; **Y14, Y15**; **Y16** for moves, **Y17** for deletes and deadline changes; **Y19 to Y21**. The brief: **B1**, look **B11**, with **B16 to B21** around it.

On the owner's behalf (coordinator, change if you disagree): (1) while open, the brief holds the From earlier tasks, the overlap line and the pace line, and hands them back when it folds; (2) a tap on the greeting brings a folded brief back, and the first time it folds a one-time quiet tip in the inline tip style says "Tap the greeting to see this again"; (3) only consequential edits are recorded; (4) the record is kept 90 days and spoken or typed words 30 days, both adjustable in Settings; (5) the evening wrap is at 8:30 PM (quiet hours start at 9:30 PM), off by default; (6) Review the homepage keeps its 45 minute length, so the normal Monday brief carries "Review the homepage runs 15 min into Design sync." with the calendar round's menu behind its more button.

## 1. The day used

The week is the calendar round's ([`calendar-week-spec.md`](calendar-week-spec.md), section 1). Monday, December 7, 2026, 8:42: 11 tasks, 1 routine, 2 events (Design sync 9:30 to 10:00 AM, Physio 4:30 to 5:15 PM); Review the homepage, 9:00 AM, takes 45 min, so it runs 15 min into Design sync. Tuesday: Submit the expense report 9:00 AM, Client call: Northwind brand refresh, first round of feedback 10:00 to 10:30 AM, all-day Rent due. Thursday to Sunday: all-day Mum visiting (Saturday is day 3 of 4).

**Variant, labelled as such everywhere:** the real-life Monday with two overdue tasks, Pay the water bill (Yesterday) and Return the parcel (Friday). The end to end flow and the prototype use it. (In the calendar round's own week, Return the parcel is a Tuesday task.)

End to end, on the variant: 8:42 open (E1, the brief holds the overlap line and From earlier); 8:43 Reschedule Pay the water bill to Tomorrow from the brief (E2), receipt (E3), record (E4); 8:44 Undo in the record (E5); 8:46 "move call the printer to tomorrow at ten" (E6), Move (E7); 8:47 the entry (E8). Counts follow: 2 overdue, 1, 2 again; 11 tasks, then 10; Tuesday 6 tasks, then 7; minutes to 9:00 AM count down.

## 2. The record ("Why this happened")

### Where it lives (one list, three doors, one slice)

| Door | Opens | Notes |
|---|---|---|
| Any receipt (M7) | The Changes sheet at medium height, the entry it came from lit once (cobalt wash 18%, fades over 1.6 s) | The receipt's words are a button with a small chevron; Undo stays the other button |
| Slate, touch and hold | A glass menu: Speak, Type, Recent changes (Y4) | Recent changes opens the same sheet at the top |
| Settings, Done and archived | A row "Changes", "What Slate, Calendar, repeats and you moved", above the Done and Archived lists (frame Y1-row) | Opens the same sheet; no second list |
| The task sheet (C1, large) | A "History" group at the bottom with only this task's entries (Y2) | Entries are titled by what happened ("Moved"); "Added by you on Fri, Dec 4" comes from the task, not the record |

Dropped: Y3, a "Why?" mark on rows Slate touched.

### The sheet

Medium detent top at 365 pt (292 px), large at 58 pt (46 px). Title "Changes" 25 pt bold (20 px); subtitle "On this iPhone. Kept for 90 days." 14.4 pt (11.5 px) `#8E8E93`; glass close at right. Day labels (Today, Yesterday, a weekday, then dates) 15 pt semibold (12 px), 62% white. Entries sit on `#141416` cards, 25 pt corners (20 px). Large detent adds filter chips (All, Slate, You, Calendar, Repeats, This week; a horizontally scrolling row that fades at the right) and a search field that finds titles and the words you said (Y14).

### The entry (Y6 with your words)

| Part | Spec |
|---|---|
| Actor mark | 25 pt (20 px) column. Slate: his flat eyes-only tile (below the 28 pt rule). You: the person glyph, 70% white. Calendar: the calendar-page icon. Repeat: the grey repeat glyph. Rule (Later): a rule glyph |
| Title | The item, 17 pt (13.6 px) medium white, one line with ellipsis |
| Undo | Top right, text button, 16.25 pt (13 px) semibold `#7FB2FF`, 44 pt hit area. Redo (grey 80%) when undone; Open for Calendar (opens the event in Calendar); nothing for repeats and when undo is impossible |
| Before and after | 15.6 pt (12.5 px): old value 50% white, struck through; an arrow; new value white. "Added to …" when there is no before |
| Who, when, why | 15 pt (12 px) 62% white: "Slate, 8:46 AM, because you said “…”." The quoted words in 92% white. For you: where you did it ("from the morning brief"). For Slate's Inbox suggestions: "Slate's Inbox suggestion, accepted by you at 6:20 PM. Its reason: you said “this week”." For Calendar: "Changed in Calendar. Seen at 8:42 AM; last night it was at 9:30." |
| Group (Y8) | Header entry "3 changes from “plan my Friday”" with Undo all; children indented to the text column, each with its own Undo. After undoing one: header reads "2 of 3 are still in place." with Undo the other 2 |
| Undone (Y10) | Stays in place: title struck, title and new value 55% white, reason "Undone at 8:44 AM. It is back in From earlier.", Redo |
| Can't undo (Y11) | No button; an info mark and one line: "Can't undo: you changed its time again at 9:20 AM." / "Can't undo: the task was deleted at 9:31 AM." / Calendar: "Daysera didn't make this change, so it can't undo it." |

### The rule for what is recorded

- **Always:** every change Daysera makes that you did not make by hand: Slate at your request, Slate's suggestions you accepted (Inbox), a repeat creating its next occurrence, Calendar changes to events on days in view (read-only), and rules (Later).
- **From you** (on the owner's behalf): only consequential changes: those that move, reschedule, shorten or delete something, change a deadline, or change what Daysera warns you about (the calendar round's Keep both, Don't warn, connecting or disconnecting the calendar), with where you did it.
- **Never:** ticks (Done today and History hold them), title, note and tag edits, reordering, folding, and what you add yourself.
- **Failed changes** write nothing (Y19). **Partial** results record only what was applied (Y20).
- **Kept** 90 days, on the iPhone only; spoken or typed words 30 days, then the reason reads "from something you said" (on the owner's behalf). Both are rows in Settings, Your data, Record of changes, each opening a choice of lengths (Y15). **Clear record** asks once, grey, and removes the record only.

### Undo

- The 4 s receipt is unchanged (M7): Glide in 18 pt, 4 s, Out; one per screen.
- Undo in the record is a new proposal through the same validator. It restores exactly the fields that changed, only if the item's version is the one the record holds; otherwise the entry shows the can't-undo line.
- Undo of a group restores each child that can be restored and lists the ones that cannot.
- Undo of a repeat's new occurrence is not offered: skip it from its row.

### The confirmation (Y16, and Y17 for class C)

Moving, rescheduling, deleting and changing a deadline from Slate need your OK (risk classes B and C).

- **Y16 (moves, class B):** in Slate's typing sheet, label "Needs your OK" 15 pt (12 px) `#A1A1A6`. The result row as when adding: open circle, the title, then chips: the old value in a hollow chip (1 pt white 16% outline, 55% white, struck), an arrow, the new value in a normal chip (tap to change with the B1 picker). One sentence of fact, 16.25 pt (13 px) `#8E8E93` with values white, built only from the validator's results (here an overlap a change would cause, so not yet true: "On Tuesday, 10:00 AM is during Client call: Northwind brand refresh, first round of feedback." Existing overlaps always use the calendar round's present-tense sentences). Bar above the keyboard: Not now, Edit, and a cobalt Move (the verb of the change).
- **Y17 (class C: delete, deadline, external calendar):** the same sheet with a before-and-after card (Now struck, After solid), the sentence, Not now, Edit, and the verb. Never batched.
- After Move: the sheet drains into Slate (Settle), Slate nods (happy), the row leaves (Out, then Settle), the count rolls, the receipt rises ("Moved to Tue, 10:00 AM").

### Failures

- **Not applied (Y19):** the check before writing finds the item changed after Slate read it. Label "Not moved", Slate apologetic, "Not moved. It was marked done at 8:46 AM, after Slate read it. Nothing changed." One button, Close.
- **Applied in part (Y20):** label "2 of 3 changed"; done rows with cobalt checks; the other with "Not changed. You edited it at 8:56 AM, after Slate read it." and Try again.
- **Calendar unreadable (Y21):** the brief's first line, the calendar icon dimmed: "Daysera can't read your calendar right now. Events may be missing here." with Settings; no event, overlap or gap lines. The record shows "Calendar changes aren't recorded while Daysera can't read your calendar."

## 3. The morning brief

### When and where (B1)

- A card at the top of Today's list, above the first part of the day, on the **first activation of Today between your morning start and your afternoon start** (Parts of the day: 5:00 AM to 12:00 PM).
- The card's height is laid out on the first frame, so nothing below it moves and every row can be tapped at once.
- It stays until you fold it (the round fold button in its header). It folds itself at the afternoon start, on the next activation.
- Folded stays folded for the day. **A tap on the greeting** (VoiceOver hint "Double tap to show this morning's brief") opens it again until 12:00 PM (on the owner's behalf).
- **The first fold ever** shows one quiet tip in the inline tip style (the calendar round's glass tip): "**Tap the greeting** to see this again.", a small arrow up at the greeting, a close cross; it fades in (In) after the fold settles and goes on the next tap anywhere or its close. Never again (`briefTipShown`).
- Not shown on another day, after 12:00 PM, or when it would have no line.

### What it says

Rule: **a line appears only if its fact is not already on the screen.** It never repeats the greeting's counts. While open the brief holds, and on folding hands back (on the owner's behalf): **From earlier** (its rows), **the overlap line** (the calendar round's X3 line from the top of the part-of-day card), and **the weekly pace line** (v27, v28). Order: changes, overlaps, From earlier, free time, last event, pace. All-day events (the calendar round's AD2 line) stay where they are: they are already on screen and never overlap.

| Line | Words (two tones: facts white, joining words 66% white) | Icon | Action |
|---|---|---|---|
| Changes since you last looked | "Design sync moved to 10:00 AM in Calendar. Last night it was at 9:30." | Calendar page | Why (opens the record entry) |
| Overlap | v30's present-tense sentences: "{task} runs {n} min into {event}." (Monday: "Review the homepage runs 15 min into Design sync.") / "{task} at {time} is during {event}." / "{task} starts during {event}." | v30's overlap mark | More: v30's XM1 menu (Move, Shorten, Keep both, Don't warn) |
| From earlier | The rows themselves, oldest first, under a sub-header "From earlier" with Reschedule all | Row circles | Reschedule each (D1 menu); Reschedule all |
| Longest gap | "Nothing planned between 1:00 and 3:15 PM." | A small dashed outline (the "Nothing after" row's language) | None |
| Last event | "Physio, 4:30 to 5:15 PM, is the last event today." | Calendar page | None |
| Weekly pace | v28's sentence "Gym: 2 of 4 this week. Two days left." | Sprout | v28's menu |
| First thing | Only where no list is beside it: the notification and the B4 screen | | Open |
| Weather (Later) | "Rain from 3:00 PM. 9° at 8:42." | Cloud outline | None |

Days drawn: normal Monday (B1, B6: the overlap, the longest gap, the last event); light Wednesday (B5, one line); heavy, a variant (B7: Calendar moved Design sync to 10:00 to 10:30 AM, so Review no longer overlaps it and Call the printer at 10:15 AM is during it; two from earlier; the gap); empty Saturday (B8: the all-day line Mum visiting, day 3 of 4 sits under the strip as usual; the brief holds only the pace line; without habits there is no brief); Monday after a weekend away, a variant (B9: a change since Friday, the overlap, three from earlier).

### Look (B11)

`#141416` card like any other (25 pt corners). Header 50 pt (40 px): "This morning" 17 pt (13.6 px) semibold, "as of 8:42" 13.75 pt (11 px) `#8E8E93`, the fold button 35 pt (28 px) `#212124` with an up chevron. Lines: 50 pt minimum (40 px), a 27.5 pt (22 px) icon column, text 16.25 pt (13 px). Controls: 35 pt (28 px) capsules `#212124`, 14.4 pt (11.5 px) semibold, 44 pt hit area. Sub-header "From earlier" 14.4 pt (11.5 px) grey with "Reschedule all" in `#7FB2FF`. Separators as in the cards (inset to the text column).

### Motion (B16 to B18, the prototype's numbers)

| What moves | How | When | Reduce Motion |
|---|---|---|---|
| Card | Laid out at full height with its header on the first frame | 0 | Same |
| Greeting | E1 Count up (lines rise 20 pt over 0.42 s, 80 ms apart; numbers 0.78 s) | 0 | One 0.25 s fade, final numbers |
| Brief rows | Rise 10 pt (8 px) and fade in, In, 60 ms apart | From 0.45 s | Appear with the fade |
| Slate | Sleepy to neutral (Slate body), then worried while overdue (decided reaction) | 0.44 s | Cross-fade |
| A carried row you reschedule | Out, then the gap closes (Settle); the count rolls (Settle, 0.1 s later) | After the menu | Reduced |
| A line you act on | Settles to a done state: a cobalt check, words 45% white; stays until the card folds | After the choice | Fade |
| Receipt | Glide in 18 pt, 4 s | 0.3 s after | Fade |
| Fold | Contents Out (0.26 s); the card closes on Settle with a 14 pt lift toward the greeting while From earlier opens on Settle in the same place and the overlap line opens at the top of Morning; the list moves only by the difference | 0 | Reduced, no lift |
| First fold only | The tip fades in (In) under the greeting; Out on the next tap or its close | After the fold | Fade |
| Bring back | Press state on the greeting (Tap), then the same swap in reverse; rows In 40 ms apart | 0 | One fade |

### Notification, evening, Settings

- **N5** unchanged (silent, 7:30 AM, written for that day): "11 tasks and 1 routine today, and 2 overdue. First at 9:00 AM." Tap: Today with the brief open, made at that moment ("as of 7:32"), and the lines the notification named lit once (the row glow, 1.6 s). Deep link `daysera://today?brief=1&lit=overdue`.
- **Evening wrap (B20):** the same card at night, off by default, at **8:30 PM** (on the owner's behalf; quiet hours start at 9:30 PM): "This evening, as of 8:30", "Tomorrow starts at 9:00 AM with Submit the expense report.", and one control, "Move what's left to tomorrow" (receipt "4 moved to tomorrow" with Undo).
- **Settings, Morning brief (B21):** Morning brief on or off; Hours (from Parts of the day); Lines (Changes since you last looked, Overlaps, From earlier, Free time, Habits and essentials; Weather, Later); Evening wrap (from 8:30 PM, off); "Made on this iPhone from your plan and calendar when Today opens. Nothing is sent anywhere."

## 4. Accessibility

- **Large text (AX2):** the brief and the record reflow into one column; controls move under their text at 44 pt; the brief's "as of" moves under the title; record entries put Undo as a full button after the reason. Header, strip and tab bar keep their size with the Large Content Viewer.
- **Reduce Transparency:** the receipt, dock, menus, popovers and sheets become `#1C1C1F` with a hairline.
- **VoiceOver:**

| Element | Reads | Notes |
|---|---|---|
| Brief card | "This morning, as of 8:42." Heading | The fold button is last: "Fold the brief, button." |
| Overlap line in the brief | "Overlap. Review the homepage runs 15 minutes into Design sync. Button." (the calendar round's reading) | Its four menu choices as actions |
| A line | The sentence | Its control is read after it and repeated as a custom action |
| The tip | "Tap the greeting to see this again." Announced once | Close, button |
| A carried row | "Pay the water bill. From earlier, due yesterday. Home." | Reschedule, button. Actions: Mark done, Reschedule, Open |
| Reschedule all | "Reschedule all 2 from earlier, button." | |
| Greeting after folding | The sentence | Hint: "Double tap to show this morning's brief." until 12:00 PM |
| Receipt | "Moved to tomorrow. See what changed, button." then "Undo, button." | Announced; focus does not move |
| Record entry | "Call the printer. Moved from Monday 10:15 AM to Tuesday 10:00 AM. Slate, 8:46 AM, because you said: move call the printer to tomorrow at ten." | Undo, button. Undone entries read "Undone at …" first |
| Confirmation | "Needs your OK. Call the printer. From Monday 10:15 AM to Tuesday 10:00 AM. On Tuesday, 10:00 AM is during Client call…" | Not now, Edit, Move; Move is the default action |
| Slate | "Slate, button." | Custom actions: Type, Recent changes |

- **Contrast:** 38 new pairs measured on the renders, all pass. Lowest: the resolved line at 45% white 4.52:1, the struck old value 4.98:1, white on cobalt 5.28:1, the overdue red on the card 5.40:1, grey on the card 5.64:1; brief lines in the calendar round's joining grey `#A3A3A9` 7.33:1; the tip text on its glass 13.59:1. Graphics: the info mark 6.17:1, the dashed gap icon 7.54:1. The table is on the page.

## 5. Build notes

### R1-07 (proposals, risk classes, executor, change log, undo)

- `ChangeRecord` (F14: actor, action, before and after JSON, reason, source text, undo token, time) gains `groupID` (Y8), `sourceSurface` (brief, swipe, sheet, week, Slate, Inbox), `itemVersion` (for "changed since"), `undoneAt`, `redoToken`, and `seenAt` for calendar entries.
- The Executor writes one record per changed item in the same transaction as the change; a group shares `groupID`. The recording rule above is one filter at write time, so your own direct edits also go through the Executor.
- Undo and Redo are proposals through the same validator (state version check). A failed check fills the can't-undo line; nothing is written.
- Calendar entries are written by the calendar reader (actor `calendar`), with the old and new times it read and `seenAt`; no undo token; the action is Open in Calendar. This needs the reader to keep the last-read start and end of each event in view (**assumed**; EventKit is read live and events are not stored).
- Slate's confirmation is the Review card: Y16 for class B, Y17 for class C. Every sentence is a template filled from validator results and the executor's result (the product plan's rule that Slate never claims what it cannot check).
- Purge: daily, by the two Settings lengths (`recordKeepDays` 90, `wordsKeepDays` 30 by default): delete older records; blank `sourceText` after the words length.
- The receipt view gains a second button (its words) that opens the sheet at the record's id.

### R1-13 (morning brief card)

- `BriefBuilder.lines(snapshot, lastSeen, now, settings, visible) -> [BriefLine]` in PlannerCore, pure and Linux-tested. Inputs: today's items (with `durationMinutes`, so Monday's 45 minute Review overlaps), overdue items, events read now and at the last read, the calendar round's `Overlaps.compute` (so its R2-13 core moves into R1, as it recommends), pace results, and what the first screen already shows (`visible`).
- Each `BriefLine` has a kind, the two-tone text parts and one deterministic action id (reschedule, reschedule all, overlap menu, open record entry, pace menu, open).
- `@AppStorage("briefFoldedDay")` and `@AppStorage("briefTipShown")`; shown on the first activation in the window; folds itself at the afternoon start. The From earlier card, the X3 overlap line and the pace line read the brief's open state and hide while it holds them; they return in the fold's transaction.
- Layout reserves the card before the count-up; the rows animate in; the list does not move.
- N5's deep link opens the brief and lights the named lines with the existing one-time glow.
- Evening wrap: the same builder with a night line set, at 8:30 PM (one hour before quiet hours at 9:30 PM), off by default.

## 6. Reconciled with the calendar round (`v30-calendar-week`)

- **Week data:** its section 1 table is used throughout: Monday's 45 minute Review and its overlap (B1, B4, B6, B9, B16, B19, E1 to E8, the prototype); Tuesday's Client call and all-day Rent due (Y3, E6, Y16 to Y18); Saturday's all-day Mum visiting, day 3 of 4 (B8, with its AD2 line).
- **Wording:** existing overlaps use its present-tense sentences; a change not yet made uses "On Tuesday, 10:00 AM is during Client call: …" (E6, Y16 to Y18). Its overlap mark, its XM1 menu behind the more button, its calendar-off words "Daysera can't read your calendar right now." and its tip style are copied.
- **Placement:** its X3 line lives at the top of the part-of-day card; while the brief is open the brief holds it (decided), so it is never shown twice.
- **Records:** its Shorten, Move, Keep both, Don't warn, week drags and connecting or disconnecting the calendar all write records with actor you, inside the recording rule.
- **Remaining difference:** its Tuesday lists Return the parcel as a Tuesday task; here the end to end day is a labelled variant in which it is overdue from Friday.

## 7. Assumed

Hours from Parts of the day (5:00 AM to 12:00 PM); folded stays folded for the day; the tip shows once ever; failed changes are not recorded; repeat entries have no Undo; the calendar reader keeps the last-read times of events in view.

## 8. Not verified

Nothing ran on a device. Springs are CSS approximations of the SwiftUI tokens; Liquid Glass is approximated. Whether a tap on the greeting is discoverable enough without a mark. The keyboard is drawn from memory. VoiceOver wording was not tested with VoiceOver running. Prototype stills were captured on the GPU, including slow-motion runs (5x) of the first open and the fold; real-device timing at 120 Hz is unchecked.

## 9. Open

Nothing open from this round. The six coordinator calls above are marked on the owner's behalf and can still change.

## 10. Frames

64 PNGs: E1 to E8 (end to end), E-AX-brief, E-AX-record, E-RT-receipt, E-RT-record, E-VO; Y1 to Y21 (with Y1-row, Y13-rule, Y15-clear, Y15-words, Y21-brief, Y21-record); B1 to B21 (B16 in three stills, B18 in two: folded with the tip, and bringing it back; B19 with the Lock Screen). Prototype stills: `work/stills4` (real time, slow motion 4x of the fold with the tip, Reduce Motion).
