# Daysera Calendar, Overlaps and the Week: hand-off for the decided set

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. No frames are kept in the repository: the mock page (`calendar-week.html`), its frames (`frames/`) and the tools named below stay in the design working folder; see [the specs index](index.md). It is newer than [`../decisions.md`](../decisions.md); where they disagree, follow this spec and ask the owner.


Pictures: `calendar-week.html` (section Decided: frames E01 to E16 end to end, then the rest of the set, the week's data, matching the brief and record round, accessibility, the live prototype and build notes; the options not chosen are folded under All options). Every frame is a PNG in `frames/`.

**Decided on December 8, 2026.** By the owner: K1 with K4 and K5, then K6 to K10 (K11, K12 included); all-day KA2; eight meetings KM1; overlaps X3 with XM1 to XM3, XC and XF, with the rule in section 4; the week V2, opened by VN1 and VN2; no fourth tab. **By the coordinator on the owner's behalf (change if you disagree):** Review the homepage keeps its 45 minutes, so the approved Monday shows one overlap line; overlap warnings move into Release 1 beside R1-10; the week overview stays in Release 2 (R2-12), with no read-only version in Release 1; timed events count toward a busy day in the week strip; Birthdays and holidays are off by default; no pinch gesture for the week.

Motion uses the tokens in [`motion-spec.md`](motion-spec.md): Tap, Settle, Glide, Out, In, Reduced; the pill is M13 ([`borrowed-2-spec.md`](borrowed-2-spec.md)), the receipt and drag are M7 ([`borrowed-1-spec.md`](borrowed-1-spec.md)), the month is M5. The change record and its entry are `v31-brief-record` ([`brief-record-spec.md`](brief-record-spec.md), Y6). Items marked **assumed** were not answered by the owner.

## 1. The week's data (the source for other pages)

Monday, December 7, 2026, 8:42, to Sunday, December 13. **Two sample Mondays exist.** The **normal Monday** (the approved Today, nothing overdue) is used by every frame here except one. The **real-life variant** adds two overdue tasks in From earlier: Pay the water bill (Home, due Sunday, Dec 6, "Yesterday") and Return the parcel (Personal, due Friday, Dec 4). Return the parcel is therefore never a Tuesday task; Tuesday has Post the birthday card instead (6 tasks either way). Overdue tasks are not part of the week's counts.

| Day | Timed, in order | No time | All day | Tasks · events · load | Overlap |
|---|---|---|---|---|---|
| Monday 7 | Morning reset (routine, morning); Review the homepage 9:00 AM, 45 min (Huddle); Design sync 9:30–10:00 AM (event, Work, video); Call the printer 10:15 AM (Work); Email the designer 11:30 AM (Huddle); Pick up the prescription 1:00 PM (Personal); School pickup 3:15 PM (Home); Physio 4:30–5:15 PM (event, Personal, Harbour Physio); Plan weekend trip 7:00 PM (Personal) | Order birthday candles (Home), Send the revised estimate (Work), Renew the library books (Personal), Book the dentist (Home), Sort the garage shelf (Personal) | none | 11 · 2 · 13 (busy) | Review the homepage runs 15 min into Design sync. |
| Tuesday 8 | Morning reset (routine, morning); Submit the expense report 9:00 AM (Work); Client call: Northwind brand refresh, first round of feedback 10:00–10:30 AM (event, Work, video); Call the plumber 11:00 AM (Home); Lunch with Ana 12:30–1:30 PM (event, Personal, Café Lumen); Budget review 3:00–4:00 PM (event, Work, declined); Buy a gift for Alex 5:30 PM (Personal) | Post the birthday card (Personal), Order printer ink (Work), Water the plants (Home) | Rent due (Personal) | 6 · 2 · 8 (busy) | none |
| Wednesday 9 | Morning reset (routine, morning); Send the invoice 9:30 AM (Work); Sprint planning 11:00–11:45 AM (event, Work, video); Get a haircut 2:30 PM (Personal); Piano lesson 6:00 PM (Home) | none | none | 3 · 1 · 4 (normal) | none |
| Thursday 10 | Morning reset (routine, morning); Prepare the review slides 9:00 AM, 30 min (Work); Design review 10:00–11:00 AM (event, Work, video); 1:1 with Jordan 11:30 AM–12:00 PM (event, Work); Draft the Q1 plan 2:00 PM, 60 min (Work); Call the bank 2:30 PM (Personal); Collect the dry cleaning 4:00 PM (Home); Parents’ evening 6:00–7:00 PM (event, Family, Hillside School); Make up the spare bed 8:00 PM (Home) | Buy flowers for Mum (Personal), Renew the car insurance (Home), Order the new chair (Work) | Mum visiting, until Sunday (Family), Release freeze (Work) | 8 · 3 · 11 (busy) | Call the bank at 2:30 PM is during Draft the Q1 plan. |
| Friday 11 | Morning reset (routine, morning); Call with the Lisbon team 10:00–10:30 AM (event, Work, video, 3:00 PM in Lisbon); Send the weekly update 11:00 AM (Work); Team lunch 12:30–1:30 PM (event, Work, Noodle Bar); Collect the parcel 3:00 PM (Home); Weekly review 4:30 PM, 45 min (routine); Year-end drinks 5:00–7:00 PM (event, Work, maybe, The Anchor) | Clean the fridge (Home), Pay the gardener (Home), Print the boarding passes (Personal) | Mum visiting, day 2 of 4 (Family) | 5 · 3 · 8 (busy) | Weekly review runs 15 min into Year-end drinks (maybe). |
| Saturday 12 | none | none | Mum visiting, day 3 of 4 (Family) | 0 · 0 · 0 (empty) | none |
| Sunday 13 | Drive Mum to the station 3:00–3:45 PM (event, Family); Meal prep for the week 4:30 PM (Home) | Iron the shirts (Home) | Mum visiting, last day (Family) | 2 · 1 · 3 (normal) | none |

Load = tasks plus timed events (declined and all-day events do not count). 6 or more reads busy, 0 reads empty. Before the calendar is connected only tasks count. Routines are not counted in the week or the strip. Totals: **35 tasks, 12 events, 3 days with an overlap.** Calendars: iCloud Personal (#FF9500) and Family (#34C759), Google Work (#1BADF8) on; Birthdays (#A2845E) and US Holidays (#FFCC00) off. Time zone New York (**assumed**); Lisbon is five hours ahead in December. Morning reset runs on weekdays (**assumed**).

**The end-to-end story (E01 to E16).** 8:42 connect; 8:43 Shorten Review the homepage to 30 min from the overlap menu (Monday's overlap goes: 2 days have an overlap); 8:44 drag Draft the Q1 plan from Thursday to Friday, still 2:00 PM (Thursday 7 tasks, 10 load, no overlap; Friday 6 tasks, 9 load; 1 day has an overlap, Friday); 8:45 back on Today, "in 15 min". Each prototype scene starts again at 8:42 from the week as first drawn.

**Next week** (Dec 14 to 20): Mon 2 tasks, 1 event; Tue 1 task, 8 events (Standup 9:00, Design crit 9:30, Vendor call 10:30, Interview: product designer 11:00, Lunch and learn 12:00, Roadmap review 1:30 PM, 1:1 with Jordan 3:00 PM, Hiring sync 4:00 PM; Send the interview notes 5:00 PM); Wed 4 and 1; Thu 0 and 2; Fri 3 and 0, all-day Last day before break; Sat and Sun empty. 10 tasks, 12 events.

## 2. Connecting the calendar

| Step | Frame | Behaviour |
|---|---|---|
| Offer on Today | E01, K1 | From day two only, Today only. A card after the last part of the day: "See your calendar here" / "Meetings show in your day, next to your tasks. Read only." Connect (cobalt) and Not now. Not now is final. |
| Offer in Sources | K4 | Settings, Sources, Calendar: the M13 pill "Connect Calendar". Always present until connected. |
| Offer when typing | K5 | The first time the parser sees an event-shaped phrase (an appointment word plus a day or time), once: one grey line under the chips, "Meetings like this may already be in your calendar. Daysera can show them next to your tasks. Connect". The task is added as typed. |
| Explanation | E02, K6 | Full screen, black, one button Continue, no close and no Not now (first-run rule). Three lines: Reads your events (from the calendars on this iPhone, including Google and Outlook accounts added in Settings); Never changes them; Stays on this iPhone. |
| System alert | E03, K7 | `EKEventStore.requestFullAccessToEvents()` on Continue. Purpose string (`NSCalendarsFullAccessUsageDescription`), proposed: "Daysera reads your calendar events to show them in your day. It never changes your calendar." |
| Working, done | E04, E05, K8 | M13 on the card's Connect: label blurs out, pill to a 96 x 6 pt track (at mock scale) with a sliding light; on success Glide to a cobalt circle, check draws, `.success`; after 0.95 s Settle into a dark pill "Connected"; the card folds away (Out, then Settle) a moment later. No minimum loading time. |
| Events arrive | E06, K9 | Greeting re-counts to three lines ("…11 tasks, 1 routine / and 2 events today."); rows insert in their part of day (Settle, In, a cobalt wash fading over 1.6 s); the overlap line arrives last (Settle, In). |
| Choose calendars | K10 | Settings, Sources, Calendars. Grouped by account (`EKSource.title`), each calendar with its own colour as an 11 pt circle (`cgColor`) and a cobalt check. Defaults: account calendars on; subscribed and Birthdays off. Switches: All-day events (on), Declined invitations (off). Footnote: "Colours come from the Calendar app." |
| Declined | K11 | The card calms to "Calendar is off. Daysera can't read your calendar. You can turn it on in iPhone Settings." with Open Settings (grey) and Hide. Shown once more the next day, then never. |
| Removed later | K12 | Off in iPhone Settings: events leave Plan on the next foreground, Sources reads "Calendar is off in iPhone Settings." Inside Daysera, "Show events on Plan" hides without revoking. |

State: `calendarOffer = shown | dismissed | declinedOnce | declinedTwice | connected`, `calendarShowOnPlan: Bool`, `calendarIDsShown: [String]`, `showAllDay`, `showDeclined`, `hiddenEvents: [externalID + start]`, `hiddenSeries: [externalID]`.

## 3. How events read

- **Row** (approved): calendar-page icon, 13 pt 80% white title, range at right, 36 pt; 40 pt with a second line. No checkbox.
- **Second line, only when worth a glance** (KE1): a place by name (`location`), "Maybe" first for a tentative invitation (icon at 62%), another time zone as "3:00 PM in Lisbon" after your time (`timeZone` differs from the device and is not nil), "Declined" when Show declined is on (title struck through, 50%). A video link shows nothing on the row.
- **Long title**: one line, ellipsis.
- **Tap**: the details sheet (KE2), read only: title, day and time, calendar swatch and account, Video call with Join (opens the link), people and your answer, Open in Calendar, Hide in Daysera (this one, or every one in the series), and "From your calendar. Change it in Calendar." Open in Calendar: `calshow:` at the event's date if allowed, else `EKEventViewController` (both **unverified**).
- **Event versus task with a time** (KE3): a task has a circle, a white title, its tag, a start time; an event has the icon, a quieter title, a shorter row and a range.
- **All-day** (KA2): one line between the strip and the first card, 44 pt hit area: icon, "All day" (66% white), then names. One event: its full text ("Mum visiting, until Sunday"); two or more: names only, a tap opens a glass list with swatches and calendar names (KA5). Not counted in the greeting, never in an overlap.
- **Multi-day**: all-day spans show "day 3 of 4" / "last day". A timed multi-day event is a row "from 3:00 PM" on its first day, in the all-day line between, a row "until 11:00 AM" on its last day.
- **Busy days** (KM1): every meeting is a row; parts of the day fold as usual.
- **Greeting**: counts timed events (not declined, not all-day). **Nothing after** uses the latest end of anything timed: event ends, task start plus length (Friday: 7:00 PM from Year-end drinks).

## 4. Overlaps (X3)

**Rule.** Event: start to end. Task or routine with a time and a length: start to start plus length. Task with a time and no length: a point; it overlaps a span when `span.start <= point < span.end`. At least one minute shared. No buffer. Never: two points, two events, touching ends, all-day, declined, events with availability free, done items, untimed items, anything already ended.

**Line.** At the top of the part of day holding the earlier item (while v31's morning brief is open, the line lives in the brief instead and returns here when the brief folds): overlap mark (two soft squares, shared corner filled, white), then one sentence in two tones (names and amounts white, joining words `#A3A3A9`), then a more glyph. The whole line is one button. Sentences, two forms:

| When | Form | Examples |
|---|---|---|
| An overlap that exists (the X3 line, the brief, VoiceOver, the week) | Present tense, no day | "{task} runs {n} min into {other}." "{task} at {time} is during {other}." "{task} starts during {other}." A tentative event gets " (maybe)". |
| A change not made yet (the picker XC, Slate's confirmation Y16, a move about to be made) | v31's form: the day first | "On Monday, 9:45 AM is during Design sync." "On Tuesday, 10:00 AM is during Client call: Northwind brand refresh, first round of feedback." With a length: "On Tuesday, 9:00–9:45 AM overlaps {other}." A point inside it: "On Tuesday, {other} at 9:00 AM falls inside 9:00–9:45 AM." |
Two overlaps in one part: two lines. Three or more: one line "3 overlaps this morning", which opens a list.

**Menu (XM1).** Glass, from the line. Top, grey: both items with their times. Items: Move {task} (submenu: Tomorrow, This weekend, Next week, Pick a day, Change time; a date where the same time would overlap shows the mark before it); Shorten to {n} min (only when that ends it at the other's start); Keep both; set apart, Don't warn about {event}. Present with Tap (scale 0.9 to 1, fade).

**Results.** Shorten or Move: the line leaves (Out, then Settle), the receipt rises (Glide) for 4 s: "Shortened to 30 min ›" with Undo. The receipt's words are a button that opens the record at its entry (v31). Keep both: hidden until either time changes. Don't warn: mutes that event series; listed in Settings, Overlaps.

**The record.** Every choice from the overlap menu (Move, Shorten, Keep both, Don't warn) and every drag between days writes exactly one entry, in v31's Y6 design: the person mark (actor you), the item's title, Undo at the top right (`#7FB2FF`), the old value struck at 50% white, an arrow, the new value in white, then who, when and why at 62% white. Drawn (E10, E15):

| Title | Before → after | Who, when, why |
|---|---|---|
| Review the homepage | ~~9:00–9:45 AM~~ → 9:00–9:30 AM | You, 8:43 AM, to end the overlap with Design sync. |
| Draft the Q1 plan | ~~Thu 2:00 PM~~ → Fri 2:00 PM | You, 8:44 AM, by dragging it in the week. |

Keep both and Don't warn have no before and after; their entries read "Kept both: Review the homepage and Design sync." and "No overlap warnings for Design sync." with Undo. `ChangeRecord.sourceSurface`: overlap menu, picker, week.

**Elsewhere.** Picker (XC): one grey line above the wheel before saving. Folded card (XF): the mark and a count after the summary. Week (V2): the mark and count on the day card. Morning brief: see section 7. No notifications for overlaps in R1.

**Never.** Moves or shortens anything itself; proposes a time in words; uses red, a kind colour or a glow; flags two calendar events; notifies.

## 5. The week (V2)

- **Ways in:** touch and hold any day in the strip (VN1; a one-time TipKit tip "Touch and hold a day to see the whole week"; VoiceOver action "Show the week" on each day); the Week button in the M5 month header (VN2). The title and pull-down still open the month. **Back:** the glass back button or the edge swipe; tapping a day's date opens it on Today.
- **Page:** pushed onto Plan's stack, tab bar hidden (Settings rule). Header: back, "Plan" over "This week" (or "Next week", or "Dec 28 to Jan 3"). Summary: "35 tasks and 12 events this week. / 3 days have an overlap." (second line only when true).
- **Day card:** `#141416`, 18 pt corners. Line 1: weekday (14.5 pt semibold; white on busy days of 6 or more tasks, 86% otherwise, 62% when empty; today `#7FB2FF` with "Today"), date in 62%, then the task icon and count, the event icon and count, the overlap mark and count, a chevron. Line 2 (`#8E8E93`): "9:00 AM to 8:00 PM" (one time when they are the same), then all-day names; "Nothing planned" when empty.
- **Open a day:** tap the card; it grows in place (Settle, rows cascade 40 ms as in the motion spec). Rows are Today's rows: the overlap line, timed tasks and events, one row "{n} with no time".
- **Busy:** a day's name is white when tasks plus timed events are 6 or more (Monday, Tuesday, Thursday, Friday this week), 86% otherwise, 62% when empty.
- **Drag:** long press a task (events do not lift; `.impact(weight: .light, intensity: 0.7)`), the row lifts (scale 1.03, shadow), every open card folds (Settle) so all seven days are targets. The day card under the finger outlines in `#7FB2FF` with a 14% cobalt fill; a cobalt label on the row reads "{Day} · {time}" (`.selection` per day crossed). Drop: the row shrinks into the card (Settle), counts roll (numeric content transition), the summary's overlap line updates, the card holds a cobalt wash for 1.6 s, the receipt "Moved to Friday, still 2:00 PM ›" with Undo (Glide in, 4 s), and one record entry is written. The task keeps its start time and length. If the new time overlaps, the receipt stays the same and the day card gains the mark; opening the day shows the line.
- **Weeks:** horizontal paging; a glass "This week" pill returns, like Back to today. Empty week: seven quiet cards. Overdue: a From earlier card leads; only the overdue words are red.
- **Not a fourth tab, and no pinch.**

## 6. Accessibility

- **Large text (L1, L2):** the overlap line wraps beside a 24 pt mark; event times move under the title; week cards stack (date, then counts, then times). The header, strip and tab bar keep their size and use the Large Content Viewer.
- **Reduce Transparency (RT1, RT2):** menus, receipts, the tip and pills become `#1C1C1F` with a 1 pt white 16% edge.
- **Reduce Motion:** springs become Reduced (0.25 s ease in and out); slides, scaling and blurs become fades; the dragged row still follows the finger; the M13 highlight becomes a still bar.
- **VoiceOver:** see the table on the page. Highlights: the overlap line reads "Overlap. Review the homepage runs 15 minutes into Design sync. Button." with the four menu choices as actions; overlapping rows add "Overlaps Design sync"; every task in the week has "Move to Monday" to "Move to Sunday" and "Move to next week" actions; the strip's days have "Show the week"; receipts are announced and stay while focused.
- **Targets:** every control is 44 pt (35 px at mock scale) or larger; the all-day line and small close crosses get a taller hit area than they draw.
- **Contrast:** all 39 new pairs pass (table on the page). Lowest for text: the struck old value on a lit record entry 4.97:1 (v31 measured 4.98:1), white on cobalt 5.28:1, the declined title 5.30:1; for graphics, the V3 event block 3.66:1.

## 7. Matching the brief and record round (`v31-brief-record`)

| Point | Agreed |
|---|---|
| Return the parcel | One story: it exists only in the real-life variant, overdue from Friday, Dec 4. Tuesday's task is Post the birthday card. |
| Saturday, Dec 12 | This spec is the source: Saturday shows "All day · Mum visiting, day 3 of 4" above "Nothing planned yet." v31's B8 should gain the line. |
| Overlap sentences | Present tense for an overlap that exists; v31's "On Tuesday, 10:00 AM is during …" for a change not made yet (section 4). |
| Review the homepage | 45 min (decided). Monday has one overlap, and v31's Monday brief carries its line while the brief is open. |
| Where the line sits | In the brief while the brief is open; in its part of the day once the brief is folded. This page's frames assume the brief was folded before 8:42. |
| The record entry | v31's Y6, one entry per overlap-menu choice and per drag (section 4). |
| The receipt | v31's: its words are a button with a chevron that opens the record at the entry; Undo stays. |
| Brief line data | `{kind: "overlap", a, b, aStart, aEnd, bStart, bEnd, minutes, point, actions: ["move", "shorten", "keep", "mute"]}`, one per overlap today not kept or muted; its action opens XM1. |

## 8. Build notes against the plan

| Package | Release | Work |
|---|---|---|
| R1-10 Calendar, read only | R1 | Permission after K6 (purpose string: "Daysera reads your calendar events to show them in your day. It never changes your calendar."); `EventSource` fetching the visible range and the week; refetch on `EKEventStoreChanged` and on foreground; mapping in section 3; identity = external identifier + occurrence start; K10 picker (account calendars on, Birthdays and subscribed off); K1 card states; greeting counts timed events; Nothing after from event ends; strip load = tasks + timed events; keep the last-read start and end of events in view for v31's calendar entries. DEBUG seeder, as planned. |
| Overlap warnings (was R2-13) | **R1, beside R1-10** | Pure `Overlaps.compute(items:)` in PlannerCore with tests for every rule, daylight saving and floating events; `kept` pairs and `muted` series; the X3 line, XM1 menu, XC picker line in v31's form, XF folded mark; every choice through the executor (R1-07), one `ChangeRecord` each; the brief (R1-13) takes the line while open. Needs F14's `durationMinutes`. S to M. |
| R2-12 Week overview | **R2** | Pushed page; day cards reusing Today's rows; `.draggable` / `.dropDestination` on day cards with fold-on-lift; one `ChangeRecord` per drop (`sourceSurface: week`); VoiceOver move actions; strip long press and the M5 Week button. No read-only version in R1. M to L. |
| F14 | R1 | `durationMinutes` (planned) for task overlaps; mute storage. Events are not stored. |
| R2-16 | R2 | One month component with M5, so the Week button lives once. |

## 9. Not verified

- Drawn at 0.8 scale in a browser on this PC's GPU; nothing ran on a device. The system alert is a placeholder.
- `participantStatus` for Google and Exchange invitations on iOS 27; where providers put the video link (`url` or notes).
- `calshow:` availability; `EKEventViewController` as the fallback.
- Fold-on-lift during a live `.dropDestination` drag inside a scroll view.
- Haptics are named, not felt. Contrast computed, not measured on a device.

## 10. Status

Everything above is decided. The six calls marked as the coordinator's in the header stand unless the owner changes them.
