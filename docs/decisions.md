# Decisions

One list of the product and design decisions the owner has made, with the code each spec uses. Every item here was recorded on **8 December 2026** (the design rounds ran on 7 and 8 December; the files carry 8 December). Add new decisions at the end with their own date.

Sources: the approved product and engineering plans (kept outside the repository) and the specs in [`specs/`](specs/index.md). Status words:

- **Decided**: the owner chose it.
- **Applied, to confirm**: drawn and applied by the designer, waiting for the owner's yes.
- **Assumed**: the designer's default; the owner has not answered. Change freely if the owner disagrees.
- **Open**: not decided. Do not build it without asking.

Where a spec and this list disagree, this list wins. Known disagreements are listed at the end.

## Product

| Topic | Decision | Code | Status |
|---|---|---|---|
| Name | The app is called **Daysera** to users. The assistant is called **Slate** (formerly Pebble). The name lives in one constant (`AppInfo.name`, planned in F22; Slate is `PebbleCharacter.displayName` today), so a later change stays cheap. | | Decided |
| Codename | "Weekplan" stays the internal codename for the repository, targets, schemes, folders and the bundle id `app.weekplan.ios`, which is kept permanently. The App Group (`group.app.weekplan.ios`) and URL scheme (`weekplan://`) will use the codename too. New packages use brand-free names (`PlannerCore`, `PlannerStore`). | | Decided (engineering plan section 7) |
| Positioning | A calm day planner for iPhone. Tell Slate what's on your mind; it suggests where everything fits, and nothing changes until you say yes. Planning first, with Slate as the trustworthy helper; AI is a capability, not the headline. Not "a personal operating system" and not "AI Life Planner". | | Decided |
| Tabs | Three tabs, **Plan**, **Ideas** and **Inbox**, with Slate as an action beside the tab bar, and search and settings in every header. Nothing gets a tab or a permanent card just because it exists. Habits live in the day, focus is a mode started from a task, goals live in Ideas, insights live in the weekly plan. Never a chat tab. | M1 | Decided |
| Release 1 scope | "The reliable planner that listens": the planner with calendar events (read only), notifications, widgets, the routine Live Activity, App Intents, export and delete, and Slate proposing through the review flow with on-device understanding. Not in R1: cloud AI, rules, focus, HealthKit, app blocking, email, Watch. | | Decided |
| Release 2 scope | The essentials: habits on the routine engine, timers and focus from a task, water and steps in one optional strip, then planning extras (week overview, conflicts, replan, subtasks, month view, ideas with steps, evening plan, share extension, alternate icons). | | Decided |
| Paywall | No paywall in R1 or R2. | | Decided |
| Streaks | No streak counter. Rolling consistency ("4 of the last 7") and weekly targets, free pause and rest days. Nothing ever resets to zero, and there is never a broken-streak message. | | Decided |
| Completion colour | Task ticks are **cobalt** everywhere. Green means "routine". The old green `#12D779` outside Today changes to cobalt in F16. | | Decided |
| Appearance | **Dark only** for R1 and R2. The colour token pass (F16) keeps light mode possible later. No in-app appearance switch. | C1 (light mode, later) | Decided |
| Minimum iOS | **iOS 26.** 26.0 is the recommended floor; raising it to 26.4 (to guarantee the newer on-device model and `contextSize`) is still an owner option. Nothing in R1 or R2 requires iOS 27; iOS 27 features sit behind `#available`. | | Decided (26.0 versus 26.4 open) |
| AI | The app never depends on AI. Every feature works with the rule-based parser alone, and CI always runs that path. The on-device model is staged A0 to A4 behind a flag and a Settings switch. | | Decided |
| Trust | Slate proposes and the user approves. Nothing changes without a card, every change has Undo and a plain "why", and nothing reshuffles in the background. | S3 | Decided |
| Health data | Health data never leaves the phone. No Health-derived data in iCloud. Apple's cloud model counts as a third party for Health data. | | Decided |
| Backend | No backend, accounts or third-party AI in R1 to R3. | | Decided with the plan |
| Data model | Habits and trackers are built on the routine engine (the audit's option B); repeating tasks move onto the same rule engine later (R1-11). | | Decided with the plan |
| App blocking | Not before focus ships. Request Family Controls only after R2-05 shows use (R2-21). | | Decided |
| Sharing | Deferred until after R2. The Today screens for sharing stay marked Future. | | Open |

## Design: Today

Full record: [`specs/today-record.md`](specs/today-record.md). Motion: [`specs/motion-spec.md`](specs/motion-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Header | The C4 header: a round glass search button, a centred two-line title block (weekday small above the date in Archivo ExtraBold at width 112), a round glass settings button. The block looks the same on every day. No app name, no large date. | C4 | Decided |
| Greeting | Kept as it was (18 pt, blue-tinted style, no extra clause), centred under the title block with the same line breaks. | R1 (dropped), L1 | Decided |
| Greeting icons | Small objects with no background, in the kind colours: an orange ticked coin for tasks, two green arrows for routines, a white calendar page with a purple band for events. Events are counted in the greeting. Overdue stays a red word with no icon. | NB6 | Applied, to confirm |
| Kind colours | Colour names the kind: orange is a task, green a routine, purple an event. Colour appears only where kinds are counted or sit together (greeting, folded summaries, Slate's result rows, widgets, search tokens, and the small routine and event icons in rows). Task circles, titles, times, tags, the title block, buttons and backgrounds never take a kind colour. Things to sort and ideas use white and pale cobalt. | Colour, Q1 | Decided (Q1); the NB6 drawings are to confirm |
| Accent | Cobalt `#085FF6` is the brand and action colour: the top band, the next time (light cobalt `#7FB2FF`), the checks, the main buttons, Slate. | | Decided |
| Red | iOS red `#FF453A` only for overdue: the overdue day in From earlier and the overdue count in the greeting. A past item from today is dimmed, never red. Delete is therefore grey (task spec assumption 2; hold to delete M14 is grey too). | R5, Colour | Decided |
| Week strip | No container. Days sit on the cobalt band; only the selected day has a rounded square; Monday and Sunday line up with the card edges. Busy days (6 or more tasks) brighter, empty days dimmer, today light cobalt when another day is selected. No dots or lines under dates. | W4, busy days option (a) | Decided |
| Scrolled header | Only the top row stays, on solid cobalt to a clean edge just below it. The strip and greeting scroll away. The header snaps open or closed on release. | W4 | Decided |
| Way back to today | The title block never changes. On another day a glass "Back to today" pill rises from the tab bar; tapping the title also goes back. While the pill shows, the list leaves room so the last row is never covered. | D4 | Decided |
| Folded cards | A folded part-of-day card states its count and first time ("2 tasks and 1 event, from 1:00 PM"). | R3 | Decided |
| Surfaces | Page `#000000`, card `#141416`, control inside a card `#212124`, each with a faint lighter top edge. | R4 | Decided |
| Past items | Dimmed in place. No "now" line. | R5 | Decided |
| End of the day | A quiet dashed "Nothing after 7:00 PM" row ends the last timed card; the whole row is a 44 pt button that adds a task to the evening. | R6 | Decided |
| Two tones | Grey joining words and white facts in Slate's transcript, sheets, summaries, hints and the dashed row. | R7 | Decided |
| Routine progress | One segment per step in place of "2 of 4 done". | R2 | Decided (segment colour: see disagreements) |
| Guided routine | A timeline sheet: the rail fills cobalt, the current step opens as a card, Slate is the last node; it stays open until Close. | G2 | Decided |
| Calendar events | Read from the phone's calendar, shown in time order inside their part of the day with a calendar glyph, shorter and dimmer than a task. Hidden under a filter. Without access, one quiet card offers it. | Decision 1 | Decided (counting in the greeting: see disagreements) |
| Glass | Liquid Glass only on floating controls (header buttons, the tab bar, the Back to today pill, the filter chip, sheet close buttons). Content (cards, rows, Slate) is solid. Solid fallback with Reduce Transparency and Increase Contrast. | Glass map | Decided |
| Motion, Today | Ticking draws a strikethrough; the routine circle ticks and empties; the day list slides 15 pt; the first open of the day counts up (E1); the header snaps; tab icons fill out of their solid part with no bounce; the shared tokens Tap, Settle, Glide, Out, In, Count up, Hold, Slate body, Reduced. | Motion spec "Decided" | Decided |
| Motion, R8 | "Rolling numbers and the tick" was left open in the Today record. The motion spec has since decided the tick and the count-up, but the engineering plan still lists R8 as open. | R8 | Open (owner should close it) |
| Copy | The all-done line stays "Everything is done." | | Decided |

## Design: Slate

Spec: [`specs/pebble-spec.md`](specs/pebble-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Character | A solid cobalt soft tile (superellipse) with two white eyes, a mouth that is a real cut through the tile, and brows only when a mood needs them. Glass is for controls; solid cobalt is for meaning. Vector SwiftUI, no Metal. | face C4, brows B1 | Decided |
| Moods | Twelve moods in the spec (neutral, listening, thinking, speaking, happy, proud, focused, worried, confused, apologetic, sleepy, asleep) plus the glance reaction. | | Decided (see disagreements) |
| Small sizes | 44 pt and up: full face. 28 to 43 pt: no brows. Below 28 pt: eyes only. | | Decided |
| Finish | V8f: lit from the upper left, deeper lower right, faint bounce light, eyes with a little volume, light on the lower edge of the cut. From 28 pt up; flat below. | V8f | Decided |
| Reactions | A glance and a nod on a tick, at most once every 12 s; proud on the day's last tick; worried while overdue; sleepy late at night; confused then apologetic when capture fails, always with text. | | Decided |
| Dock | 65 pt, bare beside the glass tab bar with a faint shadow. | | Decided |

## Design: icons

| Topic | Decision | Code | Status |
|---|---|---|---|
| Tab icons | Plan is a soft tile with the day's rows, Ideas a note with a folded corner, Inbox a full tray. 2.25 pt stroke; one solid part when not selected; filled with details cut out when selected. Sources: [`specs/assets/tab-icons/`](specs/assets/tab-icons/). | X3 | Decided (shipped) |
| App icon | Slate himself as the icon: V8 with the V8f finish, with dark and tinted variants. The flat K1b set is a backup outside the repository. Layer sources: [`specs/assets/app-icon/`](specs/assets/app-icon/). | V8, V8f | Decided (shipped) |
| Launch screen | Cobalt `LaunchCobalt` with Slate's flat face `LaunchFace`. | | Decided (shipped) |

## Design: adding and editing tasks

Spec: [`specs/task-spec.md`](specs/task-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Typing to Slate | One sheet for speaking and typing; Add task and the dashed row open it in typing mode with the day and part of day as context; the keyboard is up in the same transition; Return adds. | A3 | Decided |
| Day and time picker | Chips and a compact wheel in the keyboard's place. | B1 | Decided |
| Task sheet | A sheet with medium and large heights. | C1 | Decided |
| Reschedule | One small glass menu with a date beside each choice, everywhere. | D1 | Decided |
| Gestures | Swipe right: Done on cobalt. Swipe left: Reschedule and Delete. Long press: one menu for every task. Drag between parts of the day. | E | Decided |
| Assumptions 1 to 6 | A task added from a part-of-day card with no time stays in that part; Delete is grey with a trash glyph; Delete has no dialog, Undo stays on screen; a full swipe left opens Reschedule, never delete; Add task stays on the first card plus the dashed row; on a full Top Three day a quiet line offers the three to swap out. | | Assumed |

## Design: Inbox and Ideas

Spec: [`specs/tabs-spec.md`](specs/tabs-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Model | Slate speaks from any tab; Inbox holds what has no place yet; Ideas keeps and grows thoughts. | M1 | Decided |
| Inbox | Slate suggests a place for each item with a short, fact-based reason; accept one or Accept all; nothing moves on its own. Swipes as N2. Empty state Z1, "Nothing to sort. Everything has a place." | N4, N2, Z1 | Decided |
| Ideas | Solid cards, numbered step cards and a plan sheet; the top page is T3. | D1, T3 | Decided |
| Headers | Today's C4 header on Inbox and Ideas, with a shorter bleed and a centred summary sentence. | | Decided (shorter bleed assumed) |
| Accept all, categories, sharing in | Accept all is offered; the four idea categories stay; sharing in comes with connected sources. | | Assumed |
| Connected sources | Email, calendar and phone feeding the Inbox; read on the iPhone. | | Future, not final |

## Design: Search and Settings

Spec: [`specs/search-settings-spec.md`](specs/search-settings-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Search | Full screen, the field at the bottom, tokens from plain words, grouped results with actions in place, recents and Try rows, a month view for dates (the system picker first). | S3 | Decided |
| Settings | Pages pushed onto the current tab's stack from the gear, with back and the edge swipe. No sheet and no close button. The tab bar and Slate hide while Settings is pushed. Changes apply at once. | G1 | Decided |
| Settings details | The gear shares a capsule with the tab's action on Ideas and Inbox; search from Ideas or Inbox starts with a scope token; Morning start kept; "Read answers aloud" off by default and "Tap Slate to" Speak, Type or last used; email, forwarding and iCloud shown as "Coming later"; Export first; Delete everything on its own page with Hold to delete, grey. | | Assumed |

## Design: first run

Spec: [`specs/first-run-spec.md`](specs/first-run-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| First question | One card from Slate on the first Today: "What's one thing you need to do today?" with Say it, Type it and Not now. | O1 | Decided |
| Intro | Slate's hello, "Hi, I'm Slate. Let's plan your day.", on the launch field. | I6 | Recommended, waiting for the owner's pick |
| Hand-over | The launch field draws up into the header and the face drops into the dock. | C1 (first run) | Assumed |
| Tip | One inline TipKit tip under the first task. | H2 | Assumed |
| Permissions | Ask only on the first Say it: one explanation with Continue, then the microphone, then speech recognition. | P1 | Part of the decided flow |
| Reminders and calendar in first run | Not in the flow. | P2, P3 | Not decided |

## Design: outside the app

Page: [`specs/outside-the-app.md`](specs/outside-the-app.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Notifications, R1 set | N1 (10 minutes before a timed task), N3 (routine start), N5 (morning summary at 7:30 AM, silent, with the overdue count), N6 (evening wrap, opt-in). Neutral wording. Quiet hours 9:30 PM to 7:00 AM, merging within 5 minutes, at most 10 a day, nothing while the app is open, no badge, not time-sensitive. | X1 | Decided as the R1 scope |
| Defaults D1 to D8 | Alerts for every timed task, timing, time-sensitive, wording, widget background, light Home Screen, evening wrap default, morning summary time. | D1 to D8 | Open (recommendations on the page) |
| 10-a-day cap | Whether the cap covers alerts for tasks the user timed, or only summaries and suggestions. | | Open |
| Widgets, R1 set | W5 Today's list, W1 Next up (also StandBy E1), W3 Routine, L5 Next task, L2 Tasks left. | X2 | Decided as the R1 scope |
| Live Activity | A1 for a guided routine only, started by the user, ended at the last step or after 60 minutes idle. A2 (focus) in R2. | X3 | Decided as the R1 scope |
| Controls | E2 Talk to Slate and New Task controls, E3 the Action button, from one App Intent. | X4 | Decided as the R1 scope |

## Design: celebrations

Spec: [`specs/celebrate-spec.md`](specs/celebrate-spec.md).

| Topic | Decision | Code | Status |
|---|---|---|---|
| Everyday | **Y3 Wave** on the tick that finishes the day: Slate hops in the dock and a wave lifts Today part by part; 1.96 s; never blocks a tap. Replaces the 9 pt hop in motion spec section 6. | Y3 | Decided |
| Rare | **Y6 Takeover** when the week is done (5 or more tasks, finished on Friday or later) and for the first task ever. Modal, one tap to skip. | Y6 | Decided |
| Setting | Settings, Slate, "Celebrations: Full / Small / Off", default Full. | | Decided |
| Small | Small plays Y5, a hop in the dock. | Y5 | Assumed |
| Frequency | One celebration per moment, one Full a day, one takeover a week; never two within 15 minutes; only for a tick made by hand on Today; earned once; switch to Small after three skipped Full celebrations; Low Power Mode plays Small. | | Decided with Y3 and Y6 (the 15-minute and three-skips rules are untested proposals) |
| Rules | No confetti, no glow, no sparkles. Only Slate's body bounces. | | Decided |

## Design: accepted motion pieces

| Topic | Decision | Code | Status |
|---|---|---|---|
| Task sheet | The sheet fills in line by line as it is pulled up. | M8 | Decided |
| Weekly wrap | A once-a-week screen (a Sunday evening notification or the first open of the week), never a tab. | M9 | Decided |
| Closing capture | The listening and typing screen collapses back into Slate's tile on close. Opening keeps the approved rise and melt. | M10 | Decided |
| Capture bar | The bar rides the keyboard as one object; the round button melts into the wide one. | M11 | Decided |
| Idea card | The idea card zooms into its page (the system zoom transition recommended). | M12 | Decided |
| Connect pill | One pill for connect, working and done. | M13 | Decided |
| Hold to delete | H5, "the page braces": rows sink toward the button, a white band fills it, Slate's eyes widen at each quarter. No red. | M14, H5 | Decided |
| Result lands in the sentence | When tasks are added, each new row settles into its card and the greeting's count pops and rolls on by one as it arrives. | M2 | Decided |
| Routine chip | A running routine you leave becomes a small chip above the tab bar; a small × asks "End Morning reset?" in place (Keep, End). The chip shares one row with Back to today on Plan and with Accept all on Inbox. | M3 | Decided |
| Popover from the plus | A short form (new idea, new routine) grows as a popover out of the plus; the spec states when it must be a sheet instead. | M4 | Decided |
| Month | Pull down at the top of Today, or tap the date on Today, and the week strip unfolds into the month; months page sideways. The B1 calendar button stays the visible route. | M5 | Decided (see disagreement 11) |
| Tick press squash | The tick circle squashes while pressed and rebounds; the decided fill and check timing stay. | M6 | Decided |
| Row swipes | Swipes follow the finger with real physics; every swiped action shows a receipt with Undo for 4 s; no tilt. | M7 | Decided |
| Week strip scrub | Dragging along the week strip to preview days. | M1 | Not chosen |

Specs: [`specs/borrowed-1-spec.md`](specs/borrowed-1-spec.md) (M2 to M7) and [`specs/borrowed-2-spec.md`](specs/borrowed-2-spec.md) (M8 to M14).

## Design: essentials (Release 2)

| Topic | Decision | Code | Status |
|---|---|---|---|
| Essentials strip | One optional strip on Today only, off until a tracker is turned on; one 44 pt row between the week strip and the first card; water and steps first; at most four items. Rules in [`specs/essentials-spec.md`](specs/essentials-spec.md). | E5; E2, C3, W1, P2 | Decided (the spec copied on 12 December 2026 records the owner's choice; this row first said "Open") |

## Known disagreements

Each needs one answer; until then, follow the newer source named here and ask the owner.

1. **Routine segment colour.** The motion spec (section 2) fills the next segment cobalt. The Today record (R2, with NB6) makes done segments green. NB6 is still to confirm; the code today draws cobalt.
2. **Events in the greeting.** Decision 1 says events are not counted in the greeting. NB6 counts them ("and 2 events"). Follows NB6 if the owner confirms it (R1-02).
3. **Slate's moods.** The pebble spec has twelve moods and the motion spec wakes Slate from sleepy on the first open of the day. The Today record shows ten moods and says sleepy and asleep are not used. The app already uses asleep late at night (`PebbleCharacter`), and the Settings spec has a "sleepy after 11 PM" reaction. Treat the pebble spec as the source.
4. **The last task of the day.** Motion spec section 6 (one 9 pt hop) is replaced by the celebrate spec (Y3 Wave). The celebrate spec section 4 has the replacement text; pebble spec section 3 "Hop" needs the same update.
5. **The task sheet at medium height.** Task spec C1 puts title, When, Tag, Repeat and note at medium. Accepted M8 moves Repeat and the note out of medium (only title, When, Tag and Mark done).
6. **The tick.** Resolved: M6 adds the press squash and rebound, and the motion spec's fill and check timing stay. (An earlier version of the M6 page showed a centre-out fill; it was dropped.) The press squash replaces the plain 0.9 circle press in motion spec section 1.
7. **Two weekly moments.** Y6 Takeover (the week is done) and the M9 weekly wrap are both once a week. Decide whether one replaces the other or how they share a week.
8. **Evening wrap time.** 8:30 PM on the outside-the-app page, "evening check-in (9:00 PM)" in the Settings spec.
9. **iOS version wording.** The specs say "iOS 26"; iOS 27 shipped in September 2026. The floor stays iOS 26 (see Product), but re-read any "current iOS" statement in a spec before relying on it.
10. **Purpose strings and copy.** The first-run spec's proposed purpose strings and the M14 result text say "Weekplan". User-facing text says Daysera (F22).
11. **What tapping the title does.** D4 and motion spec section 4 say the title block stays plain and "never becomes a button"; tapping it on another day returns to today. M5 makes the title on Today a button that opens the month (on another day it still returns to today). The borrowed-motion part 1 spec accepts the two meanings and asks to watch for confusion in testing. The current code also uses touch and hold on the title for week, filter and routine shortcuts.
12. **New routine.** The Settings spec creates routines with the existing editor; M4 creates a new routine from a popover with the minimum, and the routine's own page offers the rest (M4's bridge rule). Follow M4.
13. **DESIGN.md** (in the repository root) predates these decisions in places: it still describes green completion outside Today, red for destructive actions, the graphite fallback on older iOS and the old Pebble. The specs and this list are newer.

## Added 12 December 2026

Specs copied into [`specs/`](specs/index.md) on 12 December 2026 record decisions made after this list was written. They have not been folded into the tables above; until they are, follow the spec for its topic and ask the owner where it contradicts a row here.

- **Routines and recognised types** ([`specs/routines-and-recognised-lists-spec.md`](specs/routines-and-recognised-lists-spec.md)): on 12 December 2026 the owner approved all five decisions as recommended. Medicine routines notify at every time by default; medicine notifications are private by default; types are not tags; Before bed notifies at 9:30 PM and Anytime has no default time; six types in Release 1 (Shopping, Packing, Medicine, Personal care, Workout, Chores), Watch and read in Release 2. Decided.
- **Lists** ([`specs/lists-spec.md`](specs/lists-spec.md)): the middle tab becomes Lists (Plan, Lists, Inbox), with Ideas on the same page. This changes the M1 tabs row above. Approved by the owner.
- **Reminders** ([`specs/reminders-spec.md`](specs/reminders-spec.md)), **habits and focus**, **calendar and week**, **the record and the morning brief**, and the kit-wide **rules** ([`specs/rules.md`](specs/rules.md)): decided on 8 and 9 December 2026; each spec lists its own assumed and open points.
- **Icon family** ([`specs/icon-family-spec.md`](specs/icon-family-spec.md)): green done marks and a red-banded calendar page with purple retired. This conflicts with the Completion colour and Kind colours rows above. Open until the owner says which wins.
