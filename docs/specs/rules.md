# Daysera rules settled in round v36-core

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. The kit these rules live in (`kit/`, `v36-core/kit`), its data and tools, and the pages named below stay in the design working folder; see [the specs index](index.md). It is newer than [`../decisions.md`](../decisions.md); where they disagree, follow this spec and ask the owner.


These rules close audit-core's systemic issues S1 to S7. They are written in the kit (`kit/`), where each rule is a function, a CSS
rule or a data check. Positions are in pt on the 402 × 874 pt screen (mock px = pt × 0.8). Where a rule is an assumption, it says so.

## 1. Space budget above the list (owner decision 1, F01, S1)

**Cap:** the first part-of-day card's header starts at or above **400 pt** in every state, at default text size and at AX2. The next
timed item is always fully above the tab bar (776 pt) and any floating pill, without scrolling. Nothing is ever inserted above the list
after the first frame (F17). Layout uses cached values; a refresh changes text in place and never changes height.

Priority above the list, highest first:

| # | Layer | Height | Rule |
|---|---|---|---|
| 1 | Row A: the date button, search, the gear | 50 pt (fixed) | The same y on every day and in every state. |
| 2 | Count (greeting) | 2 lines in a **fixed** box (G3: 1 line) | Never grows; the strip never moves (F10). At accessibility sizes it drops the hello and is capped at 23 pt. |
| 3 | Week strip | 55 pt (fixed) | y = 172.5 pt in G0 on every day. |
| 4 | Essentials | **36 pt**, one row | **One home** (v2.1): always directly under the strip, in every state. **Exception (v2.3, widened in v2.10): the row is not shown until a tracker is turned on.** All four are off on a new iPhone; no space is reserved, so the brief or the first card sits straight under the week. One to three trackers sit start-aligned, 24 pt apart; four use the full row. Values plus one short caption. Never a sentence. At accessibility sizes: one line of text that scales, units kept. |
| 5 | This morning (the brief) | ≤ 111 pt | At most **three facts**, one line each, the overlap with a second small line (v2.8), under the essentials. |
| 6 | All-day line | 25 pt | One line. |
| – | Everything else | – | Below the list or in its own card: Left over (at the end), the calendar card (at the end), tips (none). **One owner-approved exception:** the first-run single tip “Tap the square when it’s done”, shown once, on the first task row's line, never above the list. **v2.16:** the listening example and the typed hint (§23) live inside capture, never on Plan. |

Measured (v2.8, G0, every Today frame in `today.html`, `frames/measure.json`). The first card sits at 281 pt with essentials only,
336 pt with the brief folded, 357.2 pt with a one-fact brief, 376 pt with two facts (8:42, everything on), **394.7 pt with the heaviest
brief** (three facts: a Calendar change, its overlap with its time line, the left-over tasks; 5.3 pt of headroom), and 378.8 pt at AX2.
The next item is visible in every frame that has one. The strip is at 172.5 pt in every G0 frame. To keep that headroom, B5's lines are
15 px (the overlap's time line 11 px), its header 28 px, and the essentials sit 4 px above the brief.
The count box is always full: a short greeting puts its lead on line 1 and the facts on line 2 (“Good evening.” / “4 tasks left today.”,
“In 5 days:” / “No tasks.”).
**Bottom inset:** at the end of a scroll the last card rests 116 px (145 pt) above the bottom: tab bar + 11 pt slot + the scrim's opaque
zone + 16 pt, clear of the scrim's 0.5 line.

## 2. The morning brief (decision 1, Q11, F30, F33)

- It shows only before noon, and only when it has a change, an overlap or tasks left over. Gaps ("free between…") and "last event"
  never make a brief.
- **Name (v2.8, one rule):** the feature and its setting are **Morning brief** (Settings, the notification list); what it shows, the
  card on Plan and its sheet, is titled **This morning**. The 7:30 AM notification has no custom title (iOS shows the app name), so
  the two names never meet on one screen. “Since last night”, “Since Friday” and “Details” are retired.
- **Lines (v2.8, the owner's B5):** one fact per line, each led by its glyph, in this order: a Calendar change (calendar page,
  “**Design sync** moved to **10:00 AM**”), an overlap (the overlap mark, “**Review the homepage** and **Design sync**” with a second,
  smaller line saying when and how long: “overlap 9:30–9:45 AM · 15 min”; a task with no length: “overlap at 10:15 AM”), then the
  tasks left over (the history mark, “**2 tasks** left over from earlier days”, the count in red). Three facts at most; anything more
  stays in the sheet. Facts only, never advice. One line each, truncated with an ellipsis, never wrapped.
- **One header behaviour, like every card:** a tap on the header folds or unfolds it. Folded, the capsule says the counts:
  “This morning · 1 overlap · 2 left over” (at large text on a second line, never dropped; v2.13). **A tap on a line opens the sheet** at that item: each overlap drawn on a timeline (the
  task outlined, the event grey, the shared minutes hatched in light cobalt and labelled), then “Left over” (at most
  two rows plus “N more”) and **Reschedule left over** pinned at the bottom. The overlap's choices (Move, Shorten, Keep both, Don't
  warn) open from its timeline in the sheet. No buttons on lines.
- Each fact is said once per screen: while the brief counts the left-over tasks, the greeting does not; while the brief shows an overlap, the
  list does not draw that overlap's line.

## 3. Four semantic hues (decision 6, S2)

| Hue | Means | Where | Never |
|---|---|---|---|
| **Cobalt** #085FF6 (light #7FB2FF / #A9CBFF on dark) | action and "now" | the one primary button per view, switches, selection, the next item's time, the active routine tile, the focus wedge, the bleed | decoration, icon tiles, done |
| **Green** #22A447 / #30D158 | done and progress | the done mark, swipe Done, routine and habit progress segments, routine arrows, the sprout | overdue, action |
| **Red** #FF453A | **late** (v2.13: one meaning, two cases) | **text only**: (a) a task whose planned day has passed: the left-over count (greeting, brief) and its day word in the row's trailing slot (“Yesterday”); (b) a due date that has passed: “Due yesterday”, “Due Sun” | icons in rows, buttons, badges, Delete; nothing else on screen is red except the calendar icon's band |
| **Neutral** (white, greys) | content | titles, meta, times, the calendar's band at row size, Tier B glyphs | – |

Tracker hues (aqua water, the shoe's own colours, the sprout's greens) stay **inside their icons**. The owner's
red-band calendar stays red in the greeting, when the calendar stands alone (the calendar card, primers) and in widgets. In rows and the
all-day line it uses `band='neutral'`, so red never sits beside red overdue text.

## 4. Marks

- **Tick = done only.** A tick means done and nothing else, in any colour: done is the green rounded square with a white tick. To-do
  is an empty rounded square (white 55%). **The task count icon is that same to-do box** (v2.7, the owner's T6): the greeting's
  “11 tasks” shows 11 of what the list shows undone, drawn in the family's dimensional style as a lit white frame with thickness and a
  soft inner shadow, never filled and never ticked (`icon('task')`; single colour `task-mono`; the earlier coin is `task-coin`).
- **The Plan tab** (v2.7, the owner's P2) is the family's soft square with two checkbox rows, the top box ticked, the bottom empty,
  stepped lines: the page as a to-do list. It is a tab glyph, not a status, so its tick is not a done mark.
- The finished routine list uses the done mark with a **neutral** connecting line. The guided routine uses numbered tiles: done tiles
  carry the done mark, and the active tile is the step's Done button.
- Overlap is two offset time bars. Progress has one form: segments (routines and counted habits). Timed habits say "20 min".

## 5. Rows (F21, F27, F39, build D7)

- 50 pt minimum. Titles wrap to two lines; past two lines, an ellipsis. The box and the time align with the first line.
- **Trailing slot: a time only.**

| Row | Trailing slot |
|---|---|
| Task | its time, or its range when it has a length ("9:00–9:45 AM"). The next item is light cobalt with "in 18 min" bold in the meta. |
| Task, left over | the day it was planned, in red text ("Yesterday"): late |
| Task, past and open | the time in grey; the title stays white |
| Event | its range |
| Routine | nothing (progress segments and "Next: …" in the meta; the row opens the guided sheet) |
| Habit | nothing ("20 min" or segments in the meta; "Timing" while it runs; the floating pill carries the minutes). Counted habits lead with **+1**, not a to-do box |
| Overlap line | nothing (a tap opens its menu) |
| Done today (the capsule) | the Archivo count and the chevron |
| A row inside Done today | **the time it was done**; a planned time joins the meta ("Personal · planned 7:00 PM"). Sorted newest first by that time |
| Event | its range; the title is white like every open item |

- Actions live in the leading box (done), swipes (right: Done, green; left: Reschedule), touch and hold (menu) and the sheets. A row
  never carries a capsule, a play button or a round chevron button.

## 6. The floating slot (decision 11, F15, F16)

One slot, 11 pt above the tab bar, centred. Only the highest of these shows:

1. A running focus session ("Focus · 11 min left", the stopwatch with its wedge) or a running habit timer ("Read · 8 min left")
2. A running routine ("Morning reset · 1 min left")
3. A receipt (4 s: "Pay the water bill moved to tomorrow · Undo")
4. Back to today (on another day)
5. **The offer (v2.10, the lowest kind):** “Move 4 to tomorrow”, from Evening's start (5:00 PM), today only, while a task is left; glass, white text, the move glyph (offered, never cobalt). **v2.13:** a small × at its trailing edge (44 pt hit area); a tap on it (or a swipe) dismisses the offer for the rest of that day: it does not return that day, and Move the rest stays reachable by touch and hold on the date. **v2.16 (owner, December 9):** after **three evenings dismissed in a row** the offer retires: the third × shows the receipt “Evening offer turned off · Undo” (Undo turns it back on and clears the count), and Settings › Notifications › “Offer to move the rest” (on by default) is the switch that brings it back. Using the offer or the sheet resets the count; an evening it never showed does not count. The once-only “2 notifications weren't sent · Show” is a receipt kind.

Running pills say what is running and the time **left** as a live countdown (“Focus · 11 min left”, “Read · 8 min left”, “Morning reset · 1 min left”); while a step or focus timer runs, every surface (the sheet, the pill, the Live Activity “Step 3 of 4 · Make the bed · 1 min left · then Stretch”) shows time left, never the step's length; receipts say what
changed (“Pay the water bill → Tomorrow”, “Email the designer · deleted”). **After a capture, Plan scrolls to the new row** and washes it cobalt for 600 ms (in 150 ms, out 450 ms; v2.13, motion `m-land`) so the
receipt never covers it or Add task and the eye finds it. Never two pills; Slate never appears inside a pill. Slate is always the blue tile (§11): the dock on the tabs, the Tide Line while capturing, and small identifying tiles (the Settings Slate row, spoken Inbox items); never two large Slates. A time left always reads "N min left". Pushed pages
(Week, Settings, Record) keep the tab bar and the Slate dock. The list's bottom inset includes the slot.

## 7. Gestures (decision 7, F06, F20, S3)

| Target | Gesture | Result | Visible cue |
|---|---|---|---|
| The date (Row A) | tap | opens the month | the chevron after the date |
| The date (Row A) | touch and hold (v2.10) | shortcuts: **Move the rest of today** (with “N tasks”; disabled “No tasks left” when none) and **This week**; the tap is unchanged | none needed |
| Month header | tap Week | pushes the week page | the "Week" button |
| Month | tap a day | goes to that day, closes the month | the cobalt square |
| Week strip day | tap | goes to that day | the day itself |
| Week strip day | touch and hold | the week page (**a shortcut only**; the Week button is the way) | none needed |
| Greeting | none | – | – |
| Pull down at the top | the system rubber band only | – | – |
| Back to today | tap the floating pill | today | the pill |
| Card header | tap | fold or unfold | the header chevron (down = open, right = folded) |
| Brief line | tap | This morning's sheet, at that item (v2.8) | the line (a list of facts reads as tappable in iOS) |
| Brief header | tap | fold / unfold (like every card) | the chevron |
| Row | tap / swipe right / swipe left / hold | sheet / Done / Reschedule (Delete inside it) / menu | the box; standard iOS list gestures |
| Row, touch and hold (v2.2) | hold | the row lifts as the preview (scale 1.02, 22 pt radius); the menu opens below it, or **above it when there is less room below**, always between the status bar and the tab bar, scrolling if needed. Six items in two groups (Mark done, Start focus, Reschedule ›) / (Tag ›, Top three, Move to Inbox), Delete alone; Change time lives in Reschedule's submenu (Later today, Tomorrow, Pick a time, Pick a day) | the lifted row |
| A task on the week page | tap | its sheet (Reschedule moves it); there is no drag on the week page | – |
| A task on Plan, dragged (v2.3) | touch and hold, then move into another part-of-day card | the task takes that part (“Afternoon”; a timed task keeps its time only if it falls inside that part, otherwise it becomes untimed in it) | the lifted row; the visible alternative is Reschedule › Pick a time, or the task sheet's When row |
| Reschedule (v2.3) | the swipe action or the hold menu's Reschedule › | **one list, by context**: a task today: Later today, Tomorrow, Pick a time, Pick a day; a left-over task: Today, Tomorrow, This weekend, Next week, Pick a day. Move to Inbox is only in the main menu | the menu |
| Essentials item | tap | its sheet | – |

No hidden gesture is the only way to anything.

## 8. One sheet header, one fold control, one radius

- **Sheet header:** X on the leading edge (round glass), a centred two-line title (small: context, left out when the body shows it;
  bold: the sheet's name), and an optional trailing action (more, delete, or one cobalt text action). The primary action is pinned at
  the bottom.
- **Fold control:** the card header's chevron, everywhere (part-of-day cards, the brief, Done today, Left over).
- **Card radius 25 pt** for every card. A single-row card is 50 pt tall, so it is a capsule by the same rule (folded cards, the folded
  brief, Done today, the essentials row needs no card). The routine tiles use 25 pt too.

## 9. Dates and times (decision 12, F41)

| Kind | Format |
|---|---|
| A day | Today, Tomorrow, Yesterday; otherwise "Wed, Dec 9" (`fmt_date`) |
| With a time | "Today · 10:15 AM", "Tomorrow · 10:00 AM" |
| Clock times | always with AM/PM, including "as of 2:10 PM" and "ends 9:29 AM" (no exceptions left) |
| Time left | "11 min left", "1 hr 5 min left"; never "11:00" |
| Another day's count | "In 2 days: 3 tasks, 1 routine and 1 event." (the weekday is already in the title) |

## 10. Approved cobalt exceptions to "blue only as a bleed" (decision 10, F07, Q1)

Exactly three, and they are not precedents:

1. **The scrolled title band**: solid #085FF6 to a clean edge behind Row A once the list scrolls.
2. **The Tide Line capture screen** (v2.6): a solid brand cobalt #085FF6 top with a wave edge; Slate, exactly the dock Slate, sits centred on the wave edge.
3. **The weekly takeover field** (Y6): full screen #0A63FF → #085FF6 → #0650D6. There are no drops, and one tap anywhere closes it.

Cobalt also fills the primary button and the active routine tile, because both are actions. Everything else is a bleed fading flat to black.

## 11. Slate (decision 4, F02, F36; v2.3: the owner's ruling)

**The owner: “I always want to have our blue slate mascot, not just the eyes and mouth or in white.”** Slate is always the full lit
cobalt tile with his face, at every size and on every surface: never face-only, never white, never an outline glyph. At small sizes
(under 28 pt) he simplifies to the flat cobalt tile with his eyes, still blue. The only exception is where iOS forces one colour
(Lock Screen widgets, controls, tinted and clear widgets): the whole tile silhouette with the face cut out. **v2.13: he is on every widget,
the Lock Screen's too** (`widgets.slate_identity`): the small, medium and large widgets carry the tile (or its silhouette) at the top right;
the rectangular Lock Screen widget at its trailing top corner (12 pt); the circular one inside the ring, a 10 pt silhouette above the
number and its word (“7” over “left”), which stay legible (checked at 72 pt). There is no exception. On the Tide Line (v2.6, the owner's
option D) he is **exactly the dock Slate**: the same lit tile, no rim, the dock's own shadow, 58 pt. His position rule: **centred on
the wave edge**, in ONE place in every state (his centre 144 pt from the top of the screen), his upper half on the cobalt and his lower half over
the black; the edge sags to his midline and cradles him (`components.TIDE_WAVE`). The band is brand cobalt #085FF6 (the approved
exception). Only his face changes between states. The label, the level bars and the words start at least 8 px below him at every
text size, large text included (they grow downward); while listening the wave's sides breathe and the cradle holds still.

Allowed moments, and nothing else:
- **Neutral** by default, everywhere, including Live Activities while a routine or focus runs, and the end of a routine or a focus
  session (a finished routine is neutral). There is no “focused” face.
- **Happy, briefly**, only when the day's tasks are finished (the Y3 wave) and on the weekly moment (Y6).
- **Listening / thinking** while capturing (the Tide Line).
- **Apologetic** (or worried) only for Slate's own failures: not heard, could not save.
- Never: happy after an add, proud on Inbox zero, sleepy, or any reaction to tasks left over.
- **Settings › Slate has one “Reactions” switch** (subtitle: “Slate smiles when you finish the day's tasks and when your week is done”).
- **Once per screen, for large Slates**: the dock on the tabs, or the Tide Line's tile while capturing; never two large Slates. Small
  identifying uses may share a screen with the dock: the Slate row in Settings and the small tile that marks a spoken Inbox item.

## 12. Privacy (decision 10, F09, Q6)

Tracker phrases (water, steps, habits) are parsed on the iPhone and never sent anywhere. The capture caption says so: "Understood on
this iPhone. Water, steps and habit phrases never leave it." Health readings stay on the phone.

## 13. Designing for the real renderer (decision 14, build audit sections 1 and 2)

- **Type:** SF Pro is not installed on this machine. The mocks set Inter about 7% narrower (`letter-spacing: -0.028em`, the `sf` flag),
  so line breaks match SF. Archivo is the real face. Build: SF Pro, with tracking left at the system default.
- **Rows:** 50 pt minimum (the build's 52 pt comes from padding; use `.padding(.vertical, 6)` with `.font(.body)` plus `.footnote`, and
  a `minHeight: 50`).
- **Scrim:** under the tab bar, 0 → 0.5 at 34% → 0.86 at 62% → 0.94 at the bottom, with a 7 pt blur. It extends **past the safe
  area** (`.ignoresSafeArea(edges: .bottom)`), so there is no seam (build D12) and list text cannot be read through the bar (D13).
- **Large text:** Row A's date stays at 32 pt (it is already a large title, and it is the month button's label); the strip keeps its size
  and offers the **Large Content Viewer** on long-press (“Tuesday 8, busy”, `t-ax2-lcv`). Everything the user reads in the list scales,
  times and ranges stay together (no-break spaces), the star scales.
- **No-break spaces, kit-wide (v2.2):** every time and time range a kit component renders keeps “2:10 PM” and “9:00–9:45 AM” together;
  short names in sentences (“Design sync”) never break.
- **Reduce Transparency (v2.1):** the bottom scrim becomes an opaque #000 band from 24 pt above the tab bar to the bottom, with a
  24 pt 0 → 1 fade above it; header buttons on the bleed are solid #0B3FA0 with the 1 pt white 16% edge (#1C1C1F stays for black areas).
- **Glass on the cobalt:** specified as **clear glass with a lit rim**:
  `.glassEffect(.clear.interactive(), in: .circle)` for search, the gear and the date button's hit area. It sits over the bleed with no
  dimming layer; the 1 pt rim comes from the system. On the black list area, the tab bar and the floating slot use regular glass
  (`.glassEffect(.regular.interactive())`). Under Reduce Transparency every glass control is solid #1C1C1F with a 1 pt white 16% edge.

## 14. Motion that changes with these rules (F12, F17, F22, F31)

- **Day change** (tap a strip day, the month): numbers roll from the previous value to the new one (`.contentTransition(.numericText())`).
  The count-up from 0 plays only on the first open of the day. Icons do not redraw.
- **The greeting** (v2.6: G0, centred) changes in place inside its fixed box: the numbers roll, the centred lines re-centre in the same
  200 ms, and nothing outside the box moves.
  The fixed box means a change of line count moves nothing below it.
- **Nothing above the list animates in after the first frame**: the brief, the essentials row and the all-day line are laid out from
  cached values; a refresh changes text in place (`.numericText()`), never height. A receipt or an item leaving the brief changes the
  line's text, not its height.
- **The weekly takeover** (Y6): one tap anywhere closes it at any moment (0.46 s back into the dock). No falling drops. Slate's flight
  and the count stay. Target: the card complete by 2.0 s (it was 4.0 s); the count rolls in 0.6 s.
- **The wave** (Y3): unchanged; never blocks, and a tap ends it and still does what it hit.


## 15. Top three (v2.1)

An owner-approved feature from the task-flow round. Up to three tasks a day are the day's top three. On Plan each carries a **small
star at the start of its meta line** (Tier B `star`, filled, white 70%, 11 pt of ink, set in em so it scales with the meta text at every
Dynamic Type size; SwiftUI `Image(systemName: "star.fill").font(.footnote)`); VoiceOver speaks “Top three”. **Where:** wherever a task row has a meta line (Plan, Search results), at the start of that line; in a row without a meta line (Search token rows, plan-sheet steps) **after the title**, inside the title text; not in notifications or widget rows. Nothing else changes (no
section, no colour, no reordering). Plan explains it once, where it is set: the task sheet's **Top three** switch, whose one subtitle is
“A star on Plan. Up to three a day.”. It is set there or in the long-press menu ("Add to top three" / "Remove from top three"). A fourth is
refused in place: the switch stays off and the subtitle reads “Three already today” (today) or “Three already that day” (another day; `top_three_full_text`). Data: `top_three`, `dd.is_top_three()`.

## 16. Swipes, chips and selection (v2.1, one set)

- Swipe right (leading): a task's **Done** is green #22A447; an Inbox item's **Add to its day** is cobalt (an action).
- **Why Delete is grey, not red (v2.3):** the owner keeps red for late only (§3). Delete may be grey because it is never the full-swipe
  action, it sits alone in its own group in every menu, and a receipt with Undo always follows. While Undo is pending, every count
  follows the model at once (the greeting says 10 tasks; Undo restores 11).
- A swipe-left Delete is followed by the receipt “{title} · deleted · Undo” (4 s), which is what makes a grey Delete acceptable.
- Swipe left (trailing): one grey pair, **outer #48484D, inner #2E2E32**. The outermost action is what a full swipe does: Reschedule for a
  task (Delete inside it), Pick a day for an Inbox item (Delete inside it). Labels keep 12 pt side padding. Delete is never red.
- Chips: set (white), unset (grey text, "Tag"), chosen (cobalt). Today carries the sun, Tomorrow the sunrise, other days no glyph.
  An idea as a destination: the outline note, its name and the arrow, the same in Inbox and Search.
- **v2.16 (owner, December 9): the kind button.** On the capture review (two or more items), every row leads with its **kind**, and the
  kind is a button: the to-do square (task), the idea bulb, the list's own glyph (an item going on a list), the routine arrows, each with a
  small chevron under its trailing corner (`components.kind_button`). A tap opens the **kind menu**, a single-choice menu with the cobalt
  check on the current kind: Task, Idea, On <list>, Routine, then Another list… (New list… when the person has no list). The same menu
  is the Kind row of Inbox's item sheet. In capture rows the square is never a done mark (nothing captured is done). A tracker log
  (water, steps, a habit) keeps a plain glyph, not a button.
- **v2.16: compact review rows.** From **five items** the review shows one line per item, grouped by where it lands (§23); compact rows
  never show an unset Tag chip (a set tag shows on tap). Four items or fewer keep the chip rows.
- Selection: multi-select uses the cobalt disc; a single-choice list uses the iOS trailing checkmark in cobalt (the only tick that is
  not "done").

## 17. One owner per shared piece (v2.1)

The kit owns, and every page set renders: the pushed-page header per option (`header_pushed2`, `pushed_top`, `pushed_fade`), the task
long-press menu (`task_menu`), the task sheet (`task_sheet`), the captured single item (`captured_item`), chips (`day_chip`, `time_chip`,
`tag_chip`, `idea_chip`, `place_chip`), swipes (`SWIPE`, `swipe_row`, `TASK_SWIPES`, `INBOX_SWIPES`), the Inbox row (`inbox_row`),
selection (`choice_check`, `icons.selected_svg`), the empty state (`empty_state`, no glow) and the permission primer (no glow: blue lives
only in the top bleed and the three exceptions of §10).

## 18. One truth at 8:42 on Monday (v2.1, `demo_data`)

| Question | The answer | Helper |
|---|---|---|
| Count word | "today" until something is done, then "left": the greeting, the scrolled header and widgets all say "Monday · 11 tasks today" at 8:42 | `count_word`, `widget_line` |
| Next step of Morning reset | Make the bed (the step to do now; "Next" never means the step after) | `routine_next`. The Live Activity runs only while the step timer runs, so it always shows time left: “Step 3 of 4 · Make the bed · 1 min left · then Stretch” (`live_activity_line`) |
| Is Morning reset running? | No, not at 8:42. It runs at **10:01** (Make the bed's 2-minute timer, ticked 10:02): the guided sheet is drawn at 10:01, and Plan at 10:01 shows “Morning reset · 1 min left” in the floating slot (`t-1001`), the Live Activity's in-app counterpart | `routine_running` |
| Task notification | 10 min before a timed task: the demo alert is Call the printer at 10:05 AM (none for Review the homepage, whose focus session started at 8:47) | `task_alert_at`, `settings.notifications.rules` |
| Routine notification | only routines with a start time, at that time (Weekly review, Fri 4:30 PM); Morning reset never | same |
| Record of changes | entries appear only at or after their time: "No changes yet today" at 8:42; four at 8:47 | `record_at`, `record_subtitle` |
| Done lists (Plan, Search, Settings) | newest first by completion time | `done_sorted` |
| Apple Health | "Steps come from Apple Health. Manage access in iPhone Settings." Never "Allowed" | `health_note` |
| Brief lines (Settings) | Calendar changes, Overlaps, Left over | `settings.morning_brief.lines` |
| Evening wrap | one switch, in Notifications | `settings.notifications.demo.evening_wrap` |
| Focus mode name | Single session | `focus.session.mode` |
| The tab's name in strings | Plan ("on Plan", "when Plan opens") | glossary v2.1 |


## 19. Motion, live (v2.2)

`motion.html` prototypes every motion that was a written rule, from kit phones, each with its timing, its SwiftUI mapping and its
Reduce Motion variant: brief fold and unfold (spring 0.35 / 0.86), the day-change number roll (0.3 s, numericText, never from 0), tick →
strike → Done today (150 / 200 / 600 hold / 250 ms), the essentials value change (0.4 s ease-out), the weekly takeover (card by 2.0 s,
one tap closes in 0.46 s, no drops), the capture wave while listening, the sheet rise (system spring), and the floating-slot swap
(150 ms out, 200 ms in). Every Reduce Motion variant is a 200 to 250 ms cross-fade. Nothing delays a tap; nothing above the list moves
the list after the first frame; only Slate's body bounces.

## 20. Lists (kit v2.9, the owner's approval)

**What a list is.** A list is a kept, reusable set of **items** (things to get, to pack, to buy): Groceries, Hardware store, Packing for
Lisbon. It differs from the other two kinds of thing in Daysera:

| | Task | List | Idea |
|---|---|---|---|
| Has a day or time | Yes | No (the whole list can be pinned to a day) | No |
| Notifies | Timed tasks, 10 min before | Never in v1 | Never |
| Done | Goes to Done today | Items are **checked**, kept for next time; **Uncheck all** reuses the list | Planned into tasks |
| Counted on Plan | Yes | **No** (a pinned list is a list, not a task) | No |

- **The tab.** The middle tab is **Lists**: Plan · Lists · Inbox, everywhere (the tab bar, pushed pages' small line “Lists”, Search's
  scope token and Try row “Lists · 3 lists”, Settings). Layout L1: the count box (`You have 3 lists and 9 ideas.`), the list cards
  (last changed first), **New list**, then the label **Ideas**, **New idea** and the idea cards, unchanged. The tab glyph is option B:
  three round bullets and lines of three lengths; selected, the family's soft square filled with the rows cut out.
- **A list card:** the list's glyph, the name, the one count phrase (`9 items`, `7 of 9 left`, `All 9 checked`, `No items yet`) and one
  line of the items still to get. No color, no progress bar, no badge.
- **A list page:** the fact line (count, then `Pinned Sat, Dec 12`), the items to get (kit rows with no meta and no time), Add item, then
  **Checked** (newest first, the done mark, struck) with **Uncheck all**. When every item is checked, Uncheck all is the page's one
  cobalt button. Swipe left: Delete (grey). Hold an item: Make this a task, Edit, Delete.
- **Pinned to a day (the pinned-row rule):** ONE row on Plan in that day's part (Anytime by default) that reads as a list, not a task
  (v2.13): no to-do square; the list's glyph leads (18 pt, white 70%), then the name, the meta “List · 7 of 9 left” and a chevron; no time.
  When every item is checked, the glyph gives way to the green done mark. A tap opens the list. It is a list, not a task: it is **not** in
  the greeting's task count, the week's task total or Search's task counts (Saturday: “In 5 days: no tasks.”, the week: 36 tasks).
  The row shows the done mark when the last item is checked (in the app or a widget); it has no square to tick by hand. It adds nothing above the list: Saturday's first card
  measures well under the 400 pt cap.
- **What Slate does:** on the Tide Line, “Make me a grocery list, I need milk, eggs and bread” becomes **New list** with the name and
  one row per item (each deletable) and one primary, `Make list · 3 items`; “Add bananas to groceries” is **Ready to add** with each
  row's fact (`new`, `checked, goes back on`, `already on it`); no list named and more than one list: **Which list?**, nothing
  guessed, with `Add as a task instead`. Filler (“Make me a”, “I need”) is gray and never becomes a name or an item. Runs without
  commas are split by an on-device lexicon. Slate stays neutral after an add (§11).
- **Widgets (v2.13, ONE definition, `kit/widgets.py`; the lists spec is the source):** one widget kind, List, per list. Small: Slate's tile,
  the name, the count phrase, the first four items still to get. Medium: name and count on one line, two columns of four, then an
  **“Add to Groceries” row** (it opens the Tide Line with the list chosen; no “+” badge). Large: every item still to get, Checked, then
  “Add to Groceries”. Squares check in place without opening the app, and **a checked item stays in place, struck, until the next
  reload**. One all-checked layout at every size: the done mark, “All 9 checked”, one Uncheck all. Lock Screen: rectangular
  “Groceries · 7 left” with the next two items; circular, the ring's lit segments are the checked items around **“7” over “left”**.
  Full color, tinted and clear; Slate on every one (§11).
- **Words:** US English in every app string: Checked, Uncheck all, Organize (the Settings group that was “Lists”), color, favorite,
  gray, Mom (`validate_v29`).
- **Version 1 limits:** no live sharing (Send as text instead), no aisles or categories, no prices or quantities as numbers, no
  location reminders, no Apple Watch, one pin per list, no notifications for lists.


## 21. Reminders (kit v2.10, the owner approved round v40)

The owner's test: “if somebody says for us to remind them, we need to remind them.” The word on screen is **notification**
(“Reminders” is never a screen or setting name); the check screen is **Upcoming notifications**.

- **When, Due, Notify: three facts.** *When* is the planned day (and time); *Due* is the deadline; *Notify* is when the iPhone speaks.
  Left over stays about the planned day; a passed Due moves nothing and never notifies by itself. The task sheet's first card is
  When · Notify · Due.
- **Defaults (owner):** a task with a time notifies **10 min before**; a task without a time, **None**; both editable in Settings ›
  Notifications › Tasks. **Time sensitive** is per task, off by default; Daysera never turns it on by itself. “In the morning /
  afternoon / evening” notifies at **8:00 AM / 1:00 PM / 6:00 PM** (editable), separate from when the parts start. A passed part time
  today is shown grey with a note, never silently moved to tomorrow. No first-run question.
- **On Plan (the marks):** the bell only when the notification is **not the default** (timed: the bell alone; untimed: the bell and its
  time); “Snoozed to 3:10 PM” replaces the bell until it fires; then a checklist count (R2) and the due day (“Due Fri”, red only when
  passed). **One line, always:** drop the tag first, then the due day; never the bell, its time, the snooze, “in N min” or the count.
  **The bell speaks (v2.15):** its VoiceOver label is “Notifies at 2:30 PM” (the resolved time), and a long-press shows that time, so a
  bare bell on an untagged task is never a mystery.
- **The notification:** title = the task; body `{time}` or `{time} · {tag}`; actions **Mark done** and **Snooze 10 min**; expanded:
  Snooze until 30 min · 1 hr · This evening (before 6:00 PM) · **Tomorrow, which moves the task to tomorrow** (a Reschedule, not a
  snooze; owner). A snooze never changes the task's time. Not acted on: it stays in Notification Center; never re-sent, never “missed”.
- **Scheduling and refill.** Daysera builds every future notification the person asked for, in time order, and registers the first
  **64** with iOS (stable identifiers, add and remove only the differences, never anything already passed). It refills on every launch
  and return to the foreground, any change to a task, routine or setting, a notification action, a widget or App Intent run,
  background refresh when iOS grants it, and a time-zone or clock change.
- **What counts toward 64:** every *pending* request Daysera registered, one each; a repeating request counts once; delivered
  notifications and Live Activities do not count. The Morning brief is one-off requests for the next two mornings.
- **More than 64:** Settings › Notifications says “Notifications set: 71. iPhone holds the next 64 at a time; Daysera refills them when you
  open the app.” The **last held** notification keeps a second body line (owner): “Open Daysera to set your next 7 notifications.”
  Anything that passed while not held is “not sent”: once, the slot says “2 notifications weren't sent · Show”.
- **Permission states:** never asked → at the first notification set, the task is saved, then the primer, then the iPhone alert (never
  at launch; badges never used). Denied or hidden → “Notifications are off for Daysera” and Open iPhone Settings wherever one would be
  set; choices are kept and dimmed; nothing is scheduled. Time Sensitive off, Scheduled Summary on → said on Upcoming notifications.
  A Focus delays non-Time-sensitive notifications (iOS); Daysera does not try to detect it.
- **Time zones:** a task's time is wall-clock (3:00 PM wherever the iPhone is); a duration (“in 20 minutes”) or a snooze is an absolute
  moment. Daylight saving: a missing time fires at the next valid minute; a repeated hour fires the first time.
- **Restart, force quit, delete:** pending notifications survive a restart and a force quit (iOS delivers them); an iPhone that is off at
  the fire time may deliver late or not at all; deleting the app removes them.
- **Move the rest of today:** today's tasks not done move (routines, habits, events and left-over tasks never move); offered in the floating
  slot from 5:00 PM (§6; v2.16: it retires after three evenings dismissed in a row) and by touch and hold on the date (§7); never automatic: the review sheet, then “Move N to tomorrow”; the receipt
  “3 moved to tomorrow · Undo”; the greeting then says “No tasks left today.” Notifications move with their tasks.
- **Trackers:** off until turned on (§1); Settings › Essentials has four switches; one quiet card at the end of the list, once, on the third
  day of use (the calendar card wins when both are due).
- **R2, behind flags:** the checklist inside a task, Replan (proposal rows with switches, “Apply N changes”), sharing in (the compose sheet).


## 22. Round 5 consistency (kit v2.13)

- **One name for late tasks: Left over.** The end-of-list card is “Left over” with **Reschedule left over**; the brief says “2 tasks left
  over from earlier days”; its sheet's section is “Left over”; the greeting counts “… and 2 left over.” “From earlier” is retired on screen.
- **Red means late** (§3): a left-over task's count and day word, and a passed due date. Nothing else is red except the calendar icon's band.
- **Every task sheet** starts with When · Notify · Due (`task_sheet(notify=…)`), and `measure.js` fails a task sheet without Notify.
- **Capture always shows the Notify chip for a timed task**, with the resolved time (“Notify at 1:50 PM”, `dd.notify_chip_label`); an
  untimed task shows none unless a reminder was asked for (“remind me … friday morning”). `measure.js` fails a timed capture without it.
  **v2.16:** compact review rows (§16, five items or more) keep it too, on its own line under the row; it is the only chip they show.
- **Running pills always name what runs** (“Read · 8 min left”); `measure.js` fails a running pill without a name.
- **The water caption carries its unit:** “8 oz” over “of 64 oz” on the row; the sheet says “24 of 64 oz”; AX “8 oz of 64 oz”.
- **Week page counts are words** (“11 tasks · 2 events”), never the hollow task icon beside a bare number.
- **The review sheet's discs** are the kit's multi-select disc (as in Inbox select mode), with its instruction line on top.
- **Spacing:** the tracker captions sit 14 pt above the brief card; the strip-to-tracker gap is 2 px tighter and the brief 2 px tighter
  inside to pay for it.

- **“Remind me” without a time (v2.13):** a spoken “remind me” never ends without either a set notification or a visible “no time yet”
  state. Captured to Inbox, its row and its sheet say “Pick a time to be notified”; adding it to a day opens the Notify row's Custom with
  that day chosen (the receipt says “Call the landlord → Wed, Dec 9 · Pick a time to be notified” if the person leaves without one).
- **Replan and notifications (v2.13, R2):** when Replan gives untimed tasks a time, each change shows the notification that time sets
  (bell and time), the proposal says “Each now has a time, so each notifies 10 min before (your default). Undo removes those
  notifications too.”, and Undo removes them. With the default None, it says no notification is set.
- **Words and clocks (v2.13):** the check screen's title is “Upcoming notifications” everywhere; every Delete (“Delete list” too) is gray;
  a list item going back on a list is “checked, goes back on”; every status bar uses the 12-hour clock unless the 24-hour setting is the
  subject (`status_bar(h24=True)`); one Lists empty state (`lists_empty_body`); one Lists layout in Search (`search_list_results`).
- **First run (v2.13):** a timed first task shows its Notify chip (“Notify at 10:05 AM”) in the capture, so the notification primer that
  follows explains a chip the person has just seen; the first task has no tag unless the person typed one (`first_run.task`).

- **v2.15 polish:** the middle dot always has no-break spaces on both sides (“11 tasks · 2 events”); a task sheet's title, day and time
  come from its task (`task_sheet_for`); the takeover's status bar is the Plan state's clock behind it (9:15); 14 pt from the tracker
  captions to whatever card follows (the brief or a part-of-day card); at large text the folded brief has at least 10 pt above its
  title; the offer's × has a 44 pt hit area (§6); idea cards say “Talked today / Talked Sat / Talked Dec 4” and “Planned Mon, Dec 14”;
  one Inbox item sheet (`inbox_item_sheet`, with its source line); the Inbox count always starts “You have” (`inbox_count_tokens`);
  every Left over card ends with “Reschedule left over” (`left_over_card`).


## 23. The Numo round (kit v2.16, the owner's decisions of December 9, 2026)

The owner approved every frame of `refresh/v41-numo/numo-ideas.html` (“all pretty good, add what you recommend”). Research and sources:
kept outside the repository. Thresholds and copy live in the kit's data (`capture_review`), never on a page.

**Release 1**
- **The kind button and menu (A1):** §16. Changing the kind re-files the row and its chips; the words stay as said; Add N keeps its count.
- **Where a long dump lands (A2):** from **five items**, one line above the buttons in the greeting's two tones (counts white, words grey):
  “2 for today · 6 to Inbox · 1 idea · 3 on Groceries” (`dd.land_parts`, `components.land_line`). Order: today, other days (soonest first),
  Inbox, ideas, each list, routines. **An undated task goes to Inbox, never Today**, in every capture (from the dock with no day said);
  capture opened from a day or a part-of-day card keeps that day (task spec A3). The line updates when a kind or a day changes.
- **Compact rows (B1):** §16. Grouped under small grey labels (a day, Inbox, a list's name, Ideas, Routines); the kind button leads, the
  title takes one line with an ellipsis, the time or fact trails in grey (“10:00 AM”, “Anytime”, “new”, “already on it”). A tap on a row
  expands it to its full chips in place; another tap folds it.
- **The listening example (A3):** while listening, before any word arrives, one grey line under the level meter for the person's **first
  five captures** (spoken or typed, counted once each): “Try: call the dentist tomorrow at 10, milk and eggs for Groceries, an idea for
  Mom’s birthday” (`components.listen_example`). It goes when the first word arrives and never returns after the fifth capture.
- **The typed hint (B2):** on the empty typed sheet, under “Adding to Today · Morning”, the grey line “One thing or several. Separate them
  with commas or “and”.” (`components.typed_hint`). It shows and hides with the line above it.
- **The evening offer retires (A5a):** §6.
- **Task widgets have two tap areas (A5b):** on every widget task row, the **square** ticks in place (an App Intent; struck until the next
  reload, as the List widget) and **everything else** (the title, its meta and time, the header, Slate's tile) opens Daysera at that item.
  Nothing outside the square completes anything. VoiceOver: “Mark Review the homepage done” / “Review the homepage. Opens Daysera.”
  (`widgets.task_row_areas`).
- **Messy dumps are tested:** the on-device understanding's test set gains run-ons with no commas, numbers that are not times (“measured
  12 34”), emoji-only items and mixed kinds in one breath. No number becomes a time without “at”, AM/PM or a part of the day; nothing is
  dropped.

**Release 2**
- **Suggest steps (A4), free:** in a task sheet whose checklist is empty, “Suggest steps” under Add item (Slate's small tile, grey and
  white: an offer). A tap shows Slate's three to six steps, each with a switch (all on except what Slate marks unsure), “Slate suggests ·
  3 of 4 on”, one plain note, and the pinned pair Not now · Add 3 steps. Nothing is added until the primary; the receipt “3 steps added ·
  Undo” removes them all. Not premium (premium starts in Release 3).
- **Yesterday's routine stays tickable (A5c):** a routine (or habit) opened on yesterday from the week strip shows “Routine · Yesterday”,
  “Yesterday, Sun, Dec 6 · 2 of 4 done” and the pair Not done · Done yesterday; ticks count for that day. Only yesterday; tasks keep Left over.

**Not adopted** (stands): per-item pastel cards, a “NOW” badge, streaks and points, a burst or sound on every tick, painted art and a
reacting character, light by default, a display face for typed text, an “AI” progress screen, leftovers without red. Each breaks a rule
above (§3, §5, §8, §11, §13, §22, the glossary, the celebrate spec); the reasons are in the research report and on the v41 page.

