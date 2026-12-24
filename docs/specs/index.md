# Design specs

The agreed design specs, copied on 8 December 2026 out of a temporary working folder so they survive, and brought up to date on 12 December 2026 (eight specs added; the essentials, task, tabs and first-run specs updated). They are the source for every UI package. Read the spec for your package before you write code, and name the frames you cover in your pull request.

- Decisions and their status, across all specs: [`../decisions.md`](../decisions.md). It is newer than the specs copied on 8 December and lists where they disagree; the specs added or updated on 12 December are newer than it in places (each says so at the top).
- Every spec uses the shared motion tokens from [`motion-spec.md`](motion-spec.md) (Tap, Settle, Glide, Out, In, Count up, Hold, Slate body, Reduced).
- Frames are PNG renders from the design pages, drawn at 0.8 of the phone (35 px = 44 pt, a 402 pt wide phone). Only the decided frames are kept, and only for the specs copied on 8 December; the specs added on 12 December have no frames here (their pages and frames stay outside the repository, see below). The motion and borrowed-motion film strips are stored at half size with a 256-colour palette; the full-size originals stay outside the repository.
- Sample data in every frame is fictional: Monday, 7 December 2026, 8:42 AM, 11 tasks and 1 routine.
- Specs were written for "iOS 26". The floor stays iOS 26, but iOS 27 has shipped since; re-check any API marked unverified.

## Specs

| Spec | What it covers | Decision codes | Status | Frames |
|---|---|---|---|---|
| [`today-record.md`](today-record.md) | The Today screen: the C4 header, greeting, week strip, folded cards, surfaces, the dashed "Nothing after" row, the way back to today, the guided routine, calendar events, Slate's moods per screen, the glass map, the greeting icons and the kind-colour rule. Transcribed from the version 13 design page. | C4, R1 to R8, W4, D4, G2, L1, Q1, NB6, BD12, V8f, X3, Decision 1, busy days (a) | Decided, except NB6 (applied, to confirm) and R8 (open) | [`frames/today/`](frames/today/) |
| [`motion-spec.md`](motion-spec.md) | Every motion on Today: shared tokens, haptics, ticking a task, routine steps and the guided routine, folding, changing day, scrolling, the last task, small things, the E1 count-up on the first open of the day, Slate's finish and SwiftUI snippets. | E1, W4, D4, G2, X3, V8f, Tap, Settle, Glide, Out, In, Hold, Reduced | Decided; section 6 is replaced by the celebrate spec | [`frames/motion/`](frames/motion/) |
| [`pebble-spec.md`](pebble-spec.md) | Slate (named Pebble in code): geometry, the twelve moods, posture, motion, the small-size rule, Reduce Motion, VoiceOver, the SwiftUI approach and the V8f finish. | face C4, brows B1, V8f | Decided | [`frames/slate/`](frames/slate/) |
| [`task-spec.md`](task-spec.md) | Adding and editing tasks: typing to Slate, the day and time picker, the task sheet, the reschedule menu, gestures, states, parser additions. | A3, B1, C1, D1, E; T01 to T13, S1 to S7 | Decided; six points assumed | [`frames/task/`](frames/task/) |
| [`tabs-spec.md`](tabs-spec.md) | Inbox and Ideas: headers, Inbox rows with Slate's suggestions, gestures, Select, Inbox zero, Ideas cards, the idea page, the plan sheet, model changes, connected sources (future). | M1, N4, N2, Z1, D1, T3 | Decided; some assumed; connected sources future | [`frames/tabs/`](frames/tabs/) |
| [`search-settings-spec.md`](search-settings-spec.md) | Search as a full screen with tokens, and Settings as pushed pages: navigation structure, every page, APIs checked and not. | S3, G1 | Decided; several assumed | [`frames/search-settings/`](frames/search-settings/) |
| [`first-run-spec.md`](first-run-spec.md) | The first launch: Slate's hello, the hand-over to Today, the first question card, permissions, the first tip, day two. | O1, I6, C1, H2, P1 | O1 decided; I6 recommended; C1 and H2 assumed | [`frames/first-run/`](frames/first-run/) |
| [`outside-the-app.md`](outside-the-app.md) | Notifications (policy, wording, actions), widgets, Lock Screen widgets, the Live Activity, StandBy, controls and the Action button. Transcribed from the version 21 design page. | N1 to N7, FA1 to FA6, W1 to W11, L1 to L9, A1 to A4, E1 to E3, BG1, BG2, D1 to D8 | The R1 set is in scope; D1 to D8 open | [`frames/outside/`](frames/outside/) |
| [`celebrate-spec.md`](celebrate-spec.md) | Slate's celebrations: Y3 Wave every day, Y6 Takeover for the week and the first task, the Celebrations setting and the frequency rule; replacement text for motion spec section 6. | Y3, Y6, Y5 | Decided; Small (Y5) assumed | [`frames/celebrate/`](frames/celebrate/) |
| [`borrowed-1-spec.md`](borrowed-1-spec.md) | Six accepted motion pieces: the result lands in the sentence, the running routine chip, the popover from the plus (and when to use a sheet), pull down for the month, the tick press squash, row swipes with physics and Undo receipts. | M2 to M7 (M1 not chosen) | Decided | [`frames/borrowed-1/`](frames/borrowed-1/) |
| [`borrowed-2-spec.md`](borrowed-2-spec.md) | Seven accepted motion pieces: the task sheet that fills in, the weekly wrap, collapsing into Slate, the bar riding the keyboard, the idea card zoom, the connect pill, hold to delete. | M8 to M14, H5 | Decided | [`frames/borrowed-2/`](frames/borrowed-2/) |
| [`essentials-spec.md`](essentials-spec.md) | Release 2 essentials strip on Today (water, steps and later trackers): placement, size, icons that fill, captions with "as of" times, colours, the pace line, at most four items, tap behaviour, order, the water and steps sheets. | E2, C3, W1, P2, E5 | Decided (8 December); some points assumed. Replaces the draft copied earlier | none in the repository |
| [`habits-focus-spec.md`](habits-focus-spec.md) | Release 2 habits on Today, the habit sheets, the weekly pace line, focus started from a task, the session, rounds and breaks, the strip items for habits and focus; yesterday stays tickable (9 December). | H1, HI1, GR3, C1 to C5, N1 to N3, S1 to S3, F2, P1, P2, B1, B2, D1 to D4, O1 to O5 | Decided (8 December); some points assumed | none in the repository |
| [`calendar-week-spec.md`](calendar-week-spec.md) | Connecting the calendar, how events read, overlaps and their warnings, the week view. | K1, K4 to K12, KA2, KM1, X3, XM1 to XM3, V2, VN1, VN2 | Decided (8 December); some points settled by the coordinator for the owner | none in the repository |
| [`brief-record-spec.md`](brief-record-spec.md) | "Why this happened" (the change record opened from every Undo receipt) and the morning brief. | Y1, Y2, Y4, Y6, Y8 to Y17, Y19 to Y21; B1, B11, B16 to B21 (Y3 dropped) | Decided (8 December); some points settled by the coordinator for the owner | none in the repository |
| [`icon-family-spec.md`](icon-family-spec.md) | One soft, rendered style for pictorial icons; sizes; the done and to-do marks; the calendar date rule; colours. | CK3, round 32 | Decided set (8 December), but section 8 conflicts with the cobalt-tick and kind-colour rules; ask the owner | none in the repository |
| [`rules.md`](rules.md) | Kit-wide rules from round v36-core and later (kit v2.16): space above the list, the brief, hues, marks, rows, gestures, dates, Slate, privacy, top three, swipes and chips, Lists, Reminders, the Numo round (9 December). | S1 to S7 and the round's numbered decisions | Owner-approved rules; assumptions marked | none in the repository |
| [`lists-spec.md`](lists-spec.md) | Lists, version 1: Lists as the middle tab (Plan, Lists, Inbox) with Ideas on the same page, list pages, capture into lists, data model. | L1 | Approved by the owner | none in the repository |
| [`reminders-spec.md`](reminders-spec.md) | Reminders you can trust: Notify, the notification, the 64-request budget and refills, permission states, deadlines, moving the rest of today, trackers off until turned on, device tests. | round v40 | Decided by the owner on 9 December; open items in section 16 | none in the repository |
| [`routines-and-recognised-lists-spec.md`](routines-and-recognised-lists-spec.md) | Routines for medicine and care (steps by time, amounts, notify modes, follow-ups, private text) and the six types Slate recognises for lists and routines. | owner decisions 1 to 5 | Approved 12 December; partly built on `wp/routine-logic` (not merged) | none (no mockups yet) |
| [`redesign-round65-spec.md`](redesign-round65-spec.md) | The redesign as of round 65 (23 December 2026): four tabs (Plan, Lists, Track, Inbox), sticky-note routines, the Track page with habit grids, the Lists board with stickers, widgets, talking to Slate, the motion table and accessibility. Text only. Newer than every spec above where they disagree. | 37 numbered decisions in its section 1 | Plan, Track, Inbox and the Slate flow reviewed; Lists and Widgets fixes not yet reviewed; Slate's look and the "done" color open; not built | none in the repository |

## Design sources

| Folder | What it is |
|---|---|
| [`assets/tab-icons/`](assets/tab-icons/) | The X3 tab icons: [`final/`](assets/tab-icons/final/) drawn with strokes and masks, [`final-outlined/`](assets/tab-icons/final-outlined/) as filled compound paths for import, and the [README](assets/tab-icons/README.md) with grid, motion and import steps. The app ships them as `TabPlan`, `TabIdeas`, `TabInbox` and their `Fill` variants. |
| [`assets/greeting-icons/`](assets/greeting-icons/) | The NB6 greeting icons as 24 × 24 SVGs: task, routine, event, inbox, idea. Applied, waiting for the owner to confirm. Not in the app yet. |
| [`assets/app-icon/`](assets/app-icon/) | The V8f app icon: seven Icon Composer [layer SVGs](assets/app-icon/layers/) with their [README](assets/app-icon/layers/README.md), and the [export notes](assets/app-icon/README.md). The PNGs ship in `Weekplan/Assets.xcassets`. |

## Frames

Folder by folder. File names keep the design page's codes.

### [`frames/today/`](frames/today/)

`01-morning` the Morning screen at 8:42. `02-scrolled` the scrolled header. `03-afternoon`. `04-another-day` Wednesday with the Back to today pill. `05-empty-day`. `06-all-done`. `07-real-life` overdue and From earlier. `08-filtered` the Work filter. `09-large-text` AX2. `11-events-off`, `12-events-on`, `23-no-calendar` calendar events (Decision 1). `13-busy-a` busy days option (a). `14-slate-states`, `15-slate-large` Slate's moods. `16-meeting-next` a meeting carries the next time. `17-reduce-transparency` the solid fallback. `18-routine-guided`, `28-routine-done`, `29-routine-large` the G2 timeline. `19-live-activity`. `20-slate-capture`, `21-slate-error` talking to Slate and "I didn't catch that". `24-voiceover` reading order. `25-folded` folded cards. `26-header-long-today` the longest date. `27-mid-scroll`. `NB6-top`, `NB6-full`, `NB6-list`, `NB6-overdue`, `NB6-zoom` the NB6 greeting icons (to confirm). Screens 10 and 22 (sharing, Future) are left out.

### [`frames/motion/`](frames/motion/)

Film strips, one per motion: `1-tick`, `1-untick-hold`, `1-minute` (section 1); `2-routine`, `2-sheet` (section 2); `3-fold` (3); `4-day`, `4-day-drag`, `4-pill`, `4-bottom` (4); `5-scroll-scrub`, `5-scroll-release` (5); `6-done` (6, superseded by the celebrate spec); `7-tab`, `7-tab-phone`, `7-tab-zoom`, `7-blink`, `7-free`, `7-small`, `p-press`, `p-tick` (7); `8-E1-open`, `8-E1-change` (8); `s-tick`, `s-hop`, `s-big` (Slate); `rm-*` the same moments under Reduce Motion.

### [`frames/slate/`](frames/slate/)

`00-hero`; `05-moods-held` all moods; `06-big-00-neutral` to `06-big-11-asleep` each mood large, plus `06-big-mid-happy-to-proud` and `06-big-proud-hop`; `04-small-rule`, `04-small-sizes` the small-size rule; `07-voice-a`, `07-voice-b` speaking; `10-tide-strip` the Tide Line; `11-icons`, `11-widget-la` Slate in the icon, a widget and the Live Activity. These predate the V8f finish; the finish is drawn in [`frames/app-icon/`](frames/app-icon/).

### [`frames/task/`](frames/task/)

`T01` to `T13` the typed sheet (A3) from Add task to the landed rows; `B1-2-pick-a-day` the picker; `C1-1` to `C1-4` the task sheet; `D1-1`, `D1-2` the reschedule menu; `E1` to `E4` gestures; `S1` to `S7` states.

### [`frames/tabs/`](frames/tabs/)

`N4-*` the Inbox (top, scrolled, detail, select, empty, large text, tab bar); `Z1` Inbox zero; `T3-*` the Ideas top page; `D1-*` the idea cards, idea page and plan sheet.

### [`frames/search-settings/`](frames/search-settings/)

`S3-*` Search (open, typing, tokens, tasks, ideas, Inbox, done, a date, ticking in place, actions, Ask Slate (later), empty, none, large text, VoiceOver). `D-*` Settings pages (main, scrolled, from Ideas and Inbox, Slate, parts of the day, routines, one routine, tags, notifications, sources, data, delete everything, about, the wordmark).

### [`frames/first-run/`](frames/first-run/)

`I6-*` the hello (recommended); `C-*` the hand-over (assumed); `O1-*` the first question (decided); `D-08`, `D-09`, `D-12`, `D-13`, `D-14`, `D-16` steps from the Decided sequence; `H2-*` the tip (assumed); `P1-*` the microphone and speech explanation and alerts. The spec names frames D-01 to D-16; the others were not exported as PNGs and exist only on the design page.

### [`frames/outside/`](frames/outside/)

The Release 1 set: `N1`, `N3`, `N5`, `N6` wording; `FA1` to `FA5` on the Lock Screen, as a banner and on long press; `W1`, `W3`, `W5` widgets; `L2`, `L5` Lock Screen widgets; `A1` the Live Activity; `E1-standby`, `E2-controls`, `E3-action`; `BG-skins` the widget backgrounds; `F1-lock-dark`, `F2-home-dark` the set in place.

### [`frames/celebrate/`](frames/celebrate/)

`Y3-sheet`, `Y3-greet` and `Y3D-*` the Y3 Wave (the `Y3D` frames are the strengthened version decided after the pick); `Y6-sheet` the Y6 Takeover; `*-rm-sheet` the Reduce Motion versions.

### [`frames/borrowed-1/`](frames/borrowed-1/)

Film strips at half size. `m2-*` the result lands in the sentence; `m3-*` the routine chip; `m4-*` the popover from the plus (Ideas and Routines); `m5-*` pull down for the month; `m6-*` the tick press squash; `m7-*` row swipes and Undo receipts; `rm-m2` to `rm-m7` the Reduce Motion versions. M1 (not chosen) is left out.

### [`frames/borrowed-2/`](frames/borrowed-2/)

Film strips at half size. `M8-*` the task sheet filling in; `M9-*` the weekly wrap; `M10-*` collapsing into Slate (closing only); `M11r-*` the bar riding the keyboard; `M12-*` the idea card zoom; `M13-*` the connect pill (success, failure, fast); `M14-H5*` hold to delete.

### [`frames/tab-icons/`](frames/tab-icons/) and [`frames/app-icon/`](frames/app-icon/)

`X3-*` the tab icons in the tab bar, with and without labels, and the row fix; `_sheet-x3-final`. `decided` the V8f app icon; `finish-today`, `finish-moods`, `finish-large` the finish on Slate in the app.

## Kept outside the repository

These stay in the design working folder and are not committed: they are large, they are working files, or they are not meant to be public. Ask the owner if you need one.

| File | Size | Why it is not here |
|---|---|---|
| `v13/weekplan-today-direction.html` (Today, version 13, with the Decided record) | 8.3 MB | Too large; the decided parts are in [`today-record.md`](today-record.md) |
| `v13/k.html` | 0.9 MB | Working page |
| `v11-motion/motion.html` (live motion prototypes) | 0.3 MB | Live prototype; the numbers are in [`motion-spec.md`](motion-spec.md) |
| `pebble-char/pebble-character.html`, `pebble-redesign.html`, `pebble-finalists.html`, `pebble-final.html` | 0.1 to 0.2 MB each | Rounds of the character; the final is in [`pebble-spec.md`](pebble-spec.md) |
| `v14-options/options.html` | 0.3 MB | Option round; the picks are in the Today record |
| `v15-icons/tab-icons.html` and five proof pages | 1.7 MB and 0.05 to 0.4 MB | Option rounds; the final icons are in [`assets/tab-icons/`](assets/tab-icons/) |
| `v16-task/task-flows.html` | 1.4 MB | Mock page for [`task-spec.md`](task-spec.md) |
| `v17-tabs/inbox-ideas.html` | 2.7 MB | Mock page for [`tabs-spec.md`](tabs-spec.md) |
| `v18-icon/app-icon.html` and the export tools | 2.1 MB | Option round and tools; the decision and layers are in [`assets/app-icon/`](assets/app-icon/) |
| `v19-firstrun/first-run.html` | 2.5 MB | Mock page for [`first-run-spec.md`](first-run-spec.md) |
| `v20-search-settings/search-settings.html` | 6.3 MB | Mock page for [`search-settings-spec.md`](search-settings-spec.md) |
| `v21-outside/outside-the-app.html` | 0.4 MB | Transcribed into [`outside-the-app.md`](outside-the-app.md) |
| `v23-celebrate/celebrate.html` | 0.2 MB | Live prototype for [`celebrate-spec.md`](celebrate-spec.md) |
| `v24-borrowed-a/borrowed-motion-1.html` | 0.4 MB | Live prototype for [`borrowed-1-spec.md`](borrowed-1-spec.md) |
| `v25-borrowed-b/borrowed-motion-2.html` | 0.4 MB | Live prototype for [`borrowed-2-spec.md`](borrowed-2-spec.md) |
| `v27-essentials/essentials.html` | 3.8 MB | Mock page for [`essentials-spec.md`](essentials-spec.md) |
| `v28-habits-focus/habits-focus.html` | 2.4 MB | Mock page for [`habits-focus-spec.md`](habits-focus-spec.md) |
| `v30-calendar-week/calendar-week.html` | 2.4 MB | Mock page for [`calendar-week-spec.md`](calendar-week-spec.md) |
| `v31-brief-record/brief-record.html` | 2.1 MB | Mock page for [`brief-record-spec.md`](brief-record-spec.md) |
| `icon-family.html`, the rendered icons, the Blender scene and the owner's reference images | | Working files; the rules are in [`icon-family-spec.md`](icon-family-spec.md) |
| The kit (`v36-core/kit`, its data, tools and snapshots) and the later rounds (`lists.html`, `reminders.html`, the Numo round) with their frames | | Working files; the rules are in [`rules.md`](rules.md) and the specs above |
| The product plan page (`v26-plan/`), the engineering plan, the scope audit, market and competitor research, name research | | Not for the public repository |
| Every other frame (option rounds, explorations) | about 1 GB | Not decided |
