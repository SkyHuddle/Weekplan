# Outside the app: notifications, widgets, Live Activity, controls (version 21)

> Transcribed on 8 December 2026 from the design page `outside-the-app.html` (version 21), which is kept outside the repository. The page has no separate spec file, so its recommendation, policy, wording and decisions are kept here. Picture-only parts (the drawn widgets and system chrome) are summarised in one line each. Decided frames: [`frames/outside/`](frames/outside/). Where this page and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.

All drawings use Monday, December 7, 8:42 AM unless a caption says otherwise: 11 tasks, 1 routine (Morning reset, 2 of 4 steps done), next task Review the homepage at 9:00 AM. System parts (Lock Screen, notification platter, widget container, Dynamic Island, Control Center) are neutral approximations of iOS 26, drawn by hand.

## Status

The Release 1 set below is the set the engineering plan builds in R1-12 (notifications), R1-15 (widgets), R1-16 (Live Activity A1) and R1-14 (controls and the Action button). The defaults D1 to D8 at the end are **still open**: the owner has not answered them. The evening time also disagrees with the Settings spec (8:30 PM here, 9:00 PM there).

## The Release 1 set (recommended)

### Notifications

- **N5** morning summary, silent, with the overdue count.
- **N1** one alert per timed task, 10 minutes before.
- **N3** routine start, with Start Routine.
- **N6** evening wrap as an opt-in.
- Neutral wording. The policy below.

### Widgets

- **W5** Today's list, medium, tickable: the main one.
- **W1** Next up, small; also StandBy (**E1**).
- **W3** Routine, small, with Done.
- **L5** Next task and **L2** Tasks left on the Lock Screen.

### Live and controls

- **A1** the guided routine, started by you, ended at the last step.
- **E2** Talk to Slate and New Task controls, and **E3** the Action button, from one App Intent.
- Later: **A2** focus, large widgets (**W11** is the best), custom long-press views, **N7**.

Why this set: each piece answers one question without opening the app. What is next (N1, W1, L5), how much is left (W5, L2, N5), where am I in my routine (W3, A1), and add something (E2, E3). No two surfaces you would see together say the same thing; F1 and F2 show them in place.

## Notifications: the set the app sends, and no more

**Frequency policy.**

- **Only things with a time.** A timed task or a routine with a start time can alert. Anytime tasks never do.
- **One alert per task.** 10 minutes before, by default; or at the time, if you prefer (N2). Never both. Snooze is the only second alert, and only because you tapped it.
- **A routine alerts once,** at its start time. Starting it removes the alert.
- **One summary in the morning,** silent, at 7:30 AM. Skipped on an empty day. It carries the overdue count.
- **Overdue is mentioned once.** In the morning summary. If the summary is off, one quiet alert the morning after (N4). Never again for the same task.
- **The evening wrap is off by default.** When on: once, at 8:30 PM, only if something is still open.
- **Never for done, moved or deleted things.** Their pending alerts are cancelled and delivered ones are cleared from Notification Center.
- **Quiet hours 9:30 PM to 7:00 AM.** Nothing arrives then. A task timed inside quiet hours appears in the morning summary instead.
- **Close alerts merge.** Two alerts within 5 minutes become one: "Call the printer and 1 more".
- **At most 10 a day.** Past that, later task alerts are not sent; the widgets still show them. (Whether the cap covers alerts for tasks you timed yourself is an open owner question.)
- **Nothing while the app is open.** Today already shows it.
- **No number on the app icon.** Apple keeps badges for unread notifications, not for tasks left.
- **Not time-sensitive in the first release.** Focus and the scheduled summary decide what breaks through (D3).

On Monday this is 8 alerts: the 7:30 summary, Morning reset at 8:00, and one each before Review the homepage, Call the printer, Email the designer, Pick up the prescription, School pickup and Plan weekend trip. **Grouping:** one thread per day, so a day stacks as one pile. The summary carries the highest relevance score so a scheduled summary features it.

### Wording

Slate's voice is plain: the thing, the time, nothing to decode. Titles name the thing; bodies give the clock time, never "in N min". The app name is never in the text, because the system shows the icon. Hidden-preview text is what shows when previews are off.

| Code | Neutral (recommended) | Warm | Brief | Hidden preview |
|---|---|---|---|---|
| N1 | **Review the homepage** At 9:00 AM. Huddle. | **Review the homepage** Coming up at 9:00 AM. | **Review the homepage** 9:00 AM | Task |
| N2 | **Review the homepage** Starts now. Huddle. | **Review the homepage** It's time for this one. | **Review the homepage** Now | Task |
| N3 | **Morning reset** 4 steps. First: Open the blinds. | **Morning reset** Ready when you are. First, open the blinds. | **Morning reset** 4 steps | Routine |
| N4 | **2 tasks from earlier** Pay the water bill and Return the parcel. | **2 tasks from earlier** Pay the water bill and Return the parcel are still waiting. | **2 from earlier** Pay the water bill, Return the parcel | Tasks from earlier |
| N5 | **Plan** 11 tasks and 1 routine today. First at 9:00 AM. | **Good morning** 11 tasks and 1 routine today. The first is at 9:00 AM. | no title, the app name shows 11 tasks, 1 routine. First at 9:00 AM. | Your day |
| N6 | **11 of 12 done today** Plan weekend trip is still open. | **Nice day: 11 of 12 done** Plan weekend trip is still open. Move it to tomorrow? | **11 of 12 done** 1 open: Plan weekend trip | Your day |
| N7 | **Design sync moved to 10:00 AM** Now 10:00–10:30 AM. It overlaps Call the printer at 10:15 AM. | **Design sync moved to 10:00 AM** Heads up: it now runs over Call the printer at 10:15 AM. | **Design sync now 10:00 AM** Overlaps Call the printer. | Calendar change |

| Notification | When | Actions | Tap opens | Interruption level |
|---|---|---|---|---|
| N1 A task due soon | 10 minutes before a timed task (the default). | Done · Snooze 10 Min · Reschedule… | Today, scrolled to the row, which glows cobalt once. | Active |
| N2 A task now | At the task's time, for people who choose "At the time" instead of N1. Never both. | Done · Snooze 10 Min · Reschedule… | Today, at the row. | Active (time-sensitive only if you allow it, see D3) |
| N3 A routine starting | At the routine's start time, if it has one. A routine with only a part of day gets none. | Start Routine · Snooze 10 Min · Skip Today | The guided routine (G2), at the first open step. | Active |
| N4 Overdue, once | Only when the morning summary is off: one alert the morning after, at the summary time. Several overdue tasks share it. | Move to Today · Reschedule… | Today, at From earlier. | Passive |
| N5 Morning summary | Once, at 7:30 AM by default. Skipped on an empty day. On a day with overdue tasks it adds "and 2 overdue", so N4 is not needed. | None. A tap is enough. | Today. | Passive (silent) |
| N6 Evening wrap | Off by default. Once, at 8:30 PM, only if something is still open. | Move to Tomorrow · Plan Tomorrow | Tomorrow, Tuesday, December 8. | Active |
| N7 A meeting changed | Future, with connected calendars: when an event moves onto a timed task. | Move Task to 10:30 AM · Keep Both | Today, at the event. | Active |

### On the Lock Screen, as a banner, and on long press

| Code | What it shows |
|---|---|
| FA1 | N5 at 7:30 AM, neutral wording. Passive: it arrives without sound or lighting the screen and waits on the Lock Screen. |
| FA2 | N1 at 8:50 AM as a banner. Title is the task, body is the clock time and the tag. No "in 10 min" in the text: a notification stays in Notification Center, and relative times go stale there. |
| FA3 | Long press on N1 (needs a notification content extension, later): the task as a Today row and what comes after it. Done and Snooze work without opening the app; Reschedule… opens the reschedule menu on that row. |
| FA4 | Long press on N3 (later): the routine's steps as the guided timeline. Start Routine opens the guided sheet and starts the Live Activity A1. |
| FA5 | All of a day's alerts share one thread, so they stack as one pile, newest on top. |
| FA6 | Long press on N7. Future, needs connected calendars. |

## Widgets

Every widget is drawn in full colour and as approximations of the tinted and clear appearances. In those, the system removes the background and tints the content white. Two choices make that work: Slate becomes one shape with the face cut through (white eyes on a white tile would vanish), and the cobalt Done becomes an 18% white fill, so its label stays readable. Text is 11 pt or larger throughout; 13 pt for secondary lines.

| Code | Size | What it is | Status |
|---|---|---|---|
| BG1 · BG2 | all | BG1 uses the Today card colour `#141416` with its faint top edge; BG2 borrows the Today header (cobalt fading to black). Both become system glass in tinted and clear. | BG1 recommended (D5) |
| W1 Next up | small | The next timed task: title, clock time in light cobalt, then "in 18 min" and the tag. Tap opens Today at the row. The relative time is system date text, so it counts down without using refresh budget. | First release |
| W2 Slate, one line | small | Slate at 44 pt with the day in the greeting's two tones. | Not chosen |
| W3 Routine | small | The segmented bar and the next step. Done ticks the step (App Intent). Before the routine starts, the button reads Start and opens the guided sheet. | First release |
| W4 Capture | small | Two links into Slate's sheet: speak or type. Widget buttons cannot record, so both open the app. | Not chosen |
| W5 Today's list | medium | Today's Morning card in miniature: the routine with its bar, the next task with its cobalt time, the next event. Circles tick from the Home Screen; the routine circle ticks its next step. Plus opens typing to Slate. | First release |
| W6 to W10 | medium, large | Next then; week strip; routine step; Today full; week and day. | Not chosen |
| W11 Slate's briefing | large | The greeting, the routine step with Done, the next task, and Speak or Type. | Later |
| L2 Tasks left | circular, 72 × 72 pt | How many tasks are left today. It counts down as you tick. | First release |
| L5 Next task | rectangular, 160 × 72 pt | Time and countdown, then the title, then the tag. | First release |
| L1, L3, L4, L6 to L9 | Lock Screen | Next time; routine ring; Slate; routine; the day with Slate; next inline; counts inline. | Not chosen |

**Lock Screen.** The Lock Screen draws widgets in vibrant greys over the wallpaper; colour is not available, so the next time is set apart by weight and position, not cobalt. Slate appears only at the eyes-only size (under 28 pt). Buttons in Lock Screen widgets do nothing until the phone is unlocked, so these are glances; a tap opens Today.

**Contrast, measured on the drawings.** Full colour on `#141416`: light cobalt time 8.51:1, grey `#A1A1A6` 7.15:1, white on the cobalt Done 5.28:1. Tinted (amber shown): white 8.44:1, 66% white 4.73:1, white on the 18% Done fill 5.22:1. Clear on the dark wallpaper: white 13.3:1, 70% white 7.36:1. Lock Screen vibrant: dark wallpaper 16.2:1 and 8.58:1, light wallpaper 10.9:1 and 4.51:1. These are approximations; the system's own tint and glass decide the real numbers.

**Refresh.** A widget gets roughly 40 to 70 reloads a day. The app needs few: a timeline with an entry at each task time and each part-of-day change, written whenever the data changes. Countdowns use system date text that updates itself. Ticks from the widget run App Intents, which do not count against the budget.

## Live Activity and Dynamic Island: only for something you started

Apple: an activity with a defined start and end, usually under eight hours. The system ends any Live Activity after 8 hours; it can stay on the Lock Screen up to 4 more, 12 at most. Apple asks for one action, a prompt end, and no surprise starts. A guided routine fits exactly. A whole day does not.

| Code | What it is | Status |
|---|---|---|
| A1 Guided routine | Starts only when you tap Start (in the app, from N3, or from W3). Shows the current step, the bar and one Done button (a Live Activity Intent, so it works from the Lock Screen after unlock). Ends the moment the last step is done. If nothing is ticked for 60 minutes it ends itself. | First release |
| A2 Focus on one task | Focus for 25 minutes from a task's long-press menu, with a system countdown and Done. | Later (R2 focus) |
| A3 Next-up countdown, all day | Not recommended: a day has no end the system can see, it runs into the 8-hour limit, it would start without being asked, and it repeats the widget and N1. | No |
| A4 Meeting countdown | The meeting lives in the calendar app, which already alerts. | No |

## StandBy, controls, Action button

| Code | What it is |
|---|---|
| E1 StandBy | W1 with its background marked removable. In StandBy the system scales it up beside the clock. A running A1 also shows here. |
| E2 Controls | Two control buttons (iOS 18 and later): Talk to Slate opens capture listening; New Task opens typing. The symbol is Slate as one shape with the face cut through. The same Talk to Slate control can sit on the Lock Screen and on the Action button. |
| E3 Action button | Assign the E2 control to the Action button. Pressing shows Slate in the Dynamic Island with the hint; holding opens Slate listening. |

## Build cost and order (as given on the page)

| Surface | What it needs | Targets or entitlements | Size | Order |
|---|---|---|---|---|
| Shared data (prerequisite) | App Group; move the SwiftData store to the group container, with a one-time move of the existing file; a small read model for extensions | New capability | M | 1 |
| Notifications | UserNotifications in the app: permission, categories and actions, a scheduler that re-plans on every change (and respects the 64 pending limit) | None | M | 2 |
| Custom long-press views | Notification content extension (FA3, FA4, FA6) | New target | S to M | 6 |
| Notification service extension | Only for remote pushes, so only for N7 from a server. Local alerts need none | New target, later | S | Later |
| Time-sensitive alerts | Time Sensitive Notifications capability | Entitlement | S | Not in v1 |
| Widgets | Widget extension (WidgetKit), timeline from the shared store, entries at each task time and part-of-day change | New target | M | 3 |
| Interactive widgets | App Intents: tick a task, tick a routine step; shared by widgets, A1 and Shortcuts | None (framework) | S to M | 3 |
| Lock Screen widgets | Accessory families in the same extension; vibrant greys | None | S | 3 |
| StandBy | Removable background on W1 | None | S | 3 |
| Live Activity | ActivityKit, Live Activities key in the app's Info.plist, LiveActivityIntent for Done; views live in the widget extension | Info.plist key | M | 4 |
| Controls and Action button | ControlWidget buttons with App Intents | None | S | 5 |
| Tinted and clear support | widgetRenderingMode, widgetAccentable, the one-shape Slate | None | S | 3 |
| Apple Watch | A1 appears in the Smart Stack by itself; widget relevance later | None | S | Later |

The page's own estimate: "S is a few days, M about a week or two, for one person who knows the code". The engineering plan uses relative sizes only. The engineering plan's order is the same in spirit: F17 (App Group) and F18 (scheduler) first, then R1-12, R1-14, R1-15 and R1-16.

## Decisions still open (D1 to D8)

- **D1** Task alerts on for every timed task (8 alerts on Monday), or only for tasks you mark. Recommended: on for timed tasks, with a per-task switch to turn one off.
- **D2** Default timing: 10 minutes before (N1) or at the time (N2). Recommended: 10 minutes before.
- **D3** Time-sensitive: none in the first release, or an opt-in per task (needs the entitlement). Recommended: none.
- **D4** Wording: neutral, warm or brief. Recommended: neutral.
- **D5** Widget background: BG1 dark card or BG2 cobalt top. Recommended: BG1.
- **D6** Widgets on a light Home Screen: stay dark (F4) or offer a light version. Recommended: dark, matching the app.
- **D7** Evening wrap N6: off by default, or on.
- **D8** Morning summary time: fixed at 7:30 AM, or learned from when you first open the app.

## Not verified

- **402 pt sizes.** Apple's tables stop at 393 and 430 pt wide screens. Widgets are drawn at the 393 pt sizes (small 158, medium 338 × 158, large 338 × 354; circular 72, rectangular 160 × 72, inline 234 × 26). The Live Activity width of 380 pt is inferred.
- **System chrome** is drawn from memory as neutral approximations of iOS 26.
- **Tinted and clear** are approximations from Apple's description.
- **Countdown wording.** The system date text that keeps "in 18 min" current may print another form depending on the style chosen; check on a device.
- **Limits from memory:** the widget corner radius; whether an App Intent may start a Live Activity in the background (A1 starts from a foreground tap, which is certain to work); whether an audio-recording intent could let the Action button listen without opening the app. (The 64 pending notification cap was later confirmed; see the engineering plan.)
- **Not on a device.** Nothing here ran on an iPhone.
- **Assumed data.** Morning reset starts at 8:00 AM (the Today design shows it with no time).

## Sources named on the page

Apple HIG: Widgets, Live Activities, Notifications, Managing notifications, Controls, Action button. WidgetKit: Keeping a widget up to date, Adding interactivity, Optimizing for accented rendering mode and Liquid Glass, Adding StandBy and CarPlay support, Creating controls. ActivityKit: Displaying live data with Live Activities. UserNotifications: `timeSensitive`, `relevanceScore`, Declaring your actionable notification types. UserNotificationsUI: Customizing the appearance of notifications.
