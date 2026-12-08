# Daysera Search and Settings: hand-off

> Copied into the repository on 8 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/search-settings/`](frames/search-settings/). The live mock page (`search-settings.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). Where this spec and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.


The app is now called **Daysera** (owner decision, December 8, 2026). Code names below (`WeekplanScreen.swift`, `weekplanGlass`, the bundle id) are today's and are not renamed here; the project still says Weekplan on screen.

Decided on December 8, 2026: **S3** for Search, and **G1** for Settings as pages you go back from, not a sheet you close. Drawings and the live demo are in `search-settings.html` next to this file; every frame is also a PNG in `frames/` (codes `D-…` for Settings pages, `S3-…` for Search). Data in every drawing is the approved Today at 8:42 on Monday, December 7, 2026: 11 tasks and 1 routine, nothing overdue.

Items marked **assumed** were not answered by the owner; change them freely.

## 1. Decisions

| Area | Decision |
|---|---|
| Settings presentation | Pushed onto the current tab's navigation stack from the gear. Slides in from the right; back is a round glass chevron at top left or the system edge swipe. No sheet, no close button anywhere in Settings. Each sub-screen pushes further with its own back. |
| Header | The app's centred two-line title block. Small line: where back goes (Plan, Ideas, Inbox, Settings, Routines, Your data). Bold line: this page, in Archivo ExtraBold width 112. |
| Right side of the header | Empty unless the page has one main action: plus on Routines, more (…) on one routine. Changes apply at once, so there is no Save or Done. |
| Tab bar | Hidden while Settings is pushed; it leaves with the tab's page and returns on back. |
| Slate | Leaves with the tab bar. Shown at the top of the main Settings page (with "Daysera" and the version), on the Slate page (happy), and on Delete everything (worried). Lit V8f finish from 28 pt up. |
| Surface | Plain black pages (v17: pages pushed inside a tab are black). Cards `#141416`, controls `#212124`. Scrolled content passes under a soft black edge below the header row. |
| Summary sentence | Centred, two-tone, only where it states a fact the rows do not: Routines, Tags, Notifications, Sources, Your data. Icons in summary sentences stay as they are and will follow the greeting badge redesign. |
| Ideas and Inbox headers | **Assumed:** the gear shares one glass capsule with the tab's own action: `[+ │ gear]` on Ideas, `[Select │ gear]` on Inbox. |
| Search scope | **Assumed:** from Ideas or Inbox, search starts with a removable token for that tab; from Plan it searches everything. |
| Morning start | **Assumed:** kept. Sets when "Good morning" and the morning plan begin. |
| Slate voice | **Assumed:** "Read answers aloud" (off by default). Separately, "Tap Slate to: Speak / Type / The way I used it last". |
| Email and forwarding | **Assumed:** shown, labelled "Coming later", with the plain-language trust lines. |
| Data | **Assumed:** Export first; iCloud sync labelled "Coming later". |
| Delete everything | **Assumed:** its own pushed page with Export a copy first and Hold to delete (grey, never red). |

## 2. What exists today (read from the repo)

**Search** (`EntryDirectory` in `EntryEditor.swift`, opened as a sheet from the Plan header): titles of active tasks only (dated and Inbox), case-insensitive contains, honours the tag filter ("Search · Work"). Before typing: Inbox and History buttons. Result: title and date or "Inbox"; tap opens the editor. Not searched: ideas, routines, events, notes, finished items. History (`HistoryScreen.swift`) has its own search with kind, status, tag and date-range filters, Reopen and Restore. Jump to date: long-press the Plan title, then the system graphical date picker.

**Settings** (a `Form` in a sheet in `WeekplanScreen.swift`): Week starts on (Monday, Sunday, Saturday; `@AppStorage("weekStartsOn")`), Tags (`TagManager`: filter, add, rename, aliases, pin to filter bar, parent tag, delete), Planning preferences (`PlanningPreferences.swift`: preferred time of day with activity and tag, keep weekends lighter, weekly reset day), History. Routines are managed from the Plan title menu ("Manage routines", `RoutineViews.swift`): Active, Paused, Archived, create, Weekly Reset template, per-routine overview with the last 7 days, edit future occurrences, pause, pause until, resume, restore, archive, delete; the editor has name, days, times (part of day, exact time, context), steps (add, move earlier or later, remove), notes, minutes, start and end, icon, colour; `@AppStorage("routinePlannerDisplay")` sets routine groups.

**Not in the app:** notifications, calendar access (no EventKit, although the Today design draws events), iCloud (local SwiftData store), export, delete everything, any setting for Slate, adjustable parts of the day (fixed in `daypartLabel`: before 12:00 Morning, to 17:00 Afternoon, then Evening), any in-app debug UI (only DEBUG launch arguments). Version 0.1.0 (1); deployment target iOS 17.0. The tab bar is the app's own overlay (`bottomBar`), not a `TabView`, and the planner is not in a `NavigationStack` today (History is a ZStack swap).

## 3. What changes and what is new

| Piece | Status | Notes |
|---|---|---|
| Search sheet → S3 full-screen search | changes | Field at the bottom, tokens, grouped results across tasks, routines, events, ideas, Inbox and done, actions in place. |
| Search across ideas, routines, events, notes, done | new | Same queries Today and History use. |
| Tokens from plain words | new | Day, range, tag (name or alias), state (today, overdue, done), kind (ideas, inbox, routines). Reuse the capture parser that already reads days, times and `#tags`. |
| Recents (words as typed), Try suggestions with counts | new | Overdue appears only when something is overdue. |
| Month view for a date | new | No dots or lines; busy days (6 or more tasks) brighter, empty days dimmer, today light cobalt, chosen day on cobalt. The system graphical picker can ship first. |
| Ask Slate card in search | new, later | Only when the words read as a question; nothing is sent until tapped. Answers are a sentence plus real rows. Depends on Slate answering questions. |
| Settings sheet → pushed pages | changes | All existing settings keep their behaviour. |
| Routines management in Settings | moves | From the Plan menu into Settings; drag to reorder steps (today: move earlier or later). |
| Tags | moves + new | Pinned order by drag needs an order field on `WeekTag` (model migration). |
| Planning preferences | moves | Under Parts of the day. |
| Slate settings | new | Tap mode, read aloud, four reactions (tick, finished day, overdue, late night), Inbox suggestions, link to iPhone Settings for microphone and speech. |
| Parts of the day | new | Morning, Afternoon, Evening starts in minutes; every grouping reads them instead of the constants. |
| Notifications | new | Morning plan (7:30 AM), task reminders, Time Sensitive (timed tasks only, off), routines, evening check-in (9:00 PM), waiting in Inbox. |
| Calendar | new | Read only; choose calendars; events on Plan. |
| Export a copy | new | One file with tasks, ideas, routines, tags and history. |
| Delete everything | new | Own page; hold to delete. |
| About | new | How Daysera works, what's new, feedback, privacy, acknowledgements (Archivo, SIL OFL). |
| Email, forwarding, iCloud | coming later | Rows shown with "Coming later"; not tappable. |

Rough cost: search everything, tokens, parts of the day: medium. Actions in results, recents, export, delete, settings pages: small to medium. Notifications, calendar: medium to large. iCloud, Ask Slate: large.

## 4. Navigation structure

```
WeekplanScreen
├─ Plan   NavigationStack(path: $planPath)
├─ Ideas  NavigationStack(path: $ideasPath)
├─ Inbox  NavigationStack(path: $inboxPath)
│   root: the tab page; header = search (left) · title block · gear, or [action │ gear] (right)
│   push .settings ─ SettingsPage
│        ├─ .slate ─ SlatePage
│        ├─ .dayParts ─ DayPartsPage ─ .planningPreference(id?) ─ existing editor
│        ├─ .routines ─ RoutinesPage ─ .routine(id) ─ RoutineStepsPage
│        ├─ .tags ─ TagsPage ─ .tag(id) ─ existing TagSettings
│        ├─ .history ─ HistoryScreen (existing)
│        ├─ .notifications ─ NotificationsPage
│        ├─ .sources ─ SourcesPage ─ .calendars
│        ├─ .data ─ DataPage ─ .deleteEverything
│        └─ .about ─ AboutPage ─ .acknowledgements
├─ custom tab bar + Slate dock: hidden while the visible tab's path is not empty
└─ Search (S3): presented over the whole app from the search button; closes back to the same tab and scroll position
```

One `enum SettingsRoute: Hashable` drives `navigationDestination(for:)`. Settings opened from Ideas pushes onto the Ideas path, so back returns to Ideas.

## 5. Per-screen SwiftUI notes

**All Settings pages**
- `ScrollView` with a `LazyVStack` of the app's own cards (Form cannot draw the icon tiles, values and two-tone summary as drawn). Rows are buttons with `accessibilityElement(children: .combine)` and the value as `accessibilityValue`.
- Back and swipe-back: prefer the system navigation bar so the interactive pop gesture is kept. Put the title block in `ToolbarItem(placement: .principal)` and the page action in `.topBarTrailing`; on iOS 26 the system back button is already a glass circle (check on device that it matches the header buttons). Hiding the navigation bar or its back button in SwiftUI is known to disable the edge swipe; if a fully custom header is needed, re-enable `interactivePopGestureRecognizer` (not verified on iOS 26).
- Hide the custom tab bar and Slate when the path is not empty (the app's own overlay; `.toolbar(.hidden, for: .tabBar)` only applies to a system `TabView`).
- Motion: system push and pop, unchanged. The gear uses the spec's press (Tap). Reduce Motion: leave it to the system.

**SettingsPage**: top block (Slate 56 px drawn = 70 pt, "Daysera" in Archivo ExtraBold width 112 at 27.5 pt with −0.25 pt tracking, `Bundle.main` version and build; the name comes from one constant, for example `AppInfo.name`, not the bundle display name, until the rename ships). Groups: Slate · Your day · Lists · Notifications · Sources · Look (facts only, no appearance switch, per HIG) · Your data, About.

**SlatePage**: `@AppStorage("slateTapMode")` = `speak | type | last` (default `speak`; dock tap reads it; touch and hold offers the other). `@AppStorage("slateReadAloud")` (default off; `AVSpeechSynthesizer`). Reactions: four `Bool`s read by the dock character (tick nod, proud on a finished day, worried while overdue, sleepy after 11 PM). Inbox suggestions `Bool`. "Microphone and speech" opens `UIApplication.openSettingsURLString`. No rename: the name stays `PebbleCharacter.displayName`.

**DayPartsPage**: three minute values (defaults 300, 720, 1020), stored in `@AppStorage`; replace the constants in `daypartLabel(minutes:)` and anything that groups by part of day. The band is a custom `Canvas` or shapes with three draggable handles (snap to 15 minutes, each handle limited by its neighbours) plus the three rows for exact entry. Week starts on: segmented `Picker`, existing key.

**RoutinesPage / RoutineStepsPage**: reuse `RoutineStore`, `RoutineOverview` and the editor. Steps: `List` with `.onMove` or a drag in a `LazyVStack`; edits apply to future occurrences as today ("Changes start today"). Pause, Archive, Delete as today.

**TagsPage**: reuse `TagManager` and `TagSettings`; pinned order needs a stored order (migration).

**NotificationsPage**: `UNUserNotificationCenter`; ask for permission when the first switch is turned on, not at launch. Time Sensitive uses `interruptionLevel = .timeSensitive` and needs the Time Sensitive Notifications capability (not re-checked today). The morning plan's text depends on the day, so it has to be scheduled with that day's content (refresh after changes, or schedule a few days ahead). Footer links to iPhone Settings for sounds and banners.

**SourcesPage**: EventKit read access to show events on Plan; reading needs full access on iOS 17 and later (`requestFullAccessToEvents`, not re-checked today). Calendar picker lists `EKCalendar`s. Email and forwarding rows are inert, "Coming later".

**DataPage / DeleteEverythingPage**: Export with `fileExporter` (a JSON `FileDocument`) or `ShareLink`. Hold to delete: `onLongPressGesture(minimumDuration: 1.2, perform:, onPressingChanged:)` drives the fill; success haptic on completion; VoiceOver gets a default action that shows a `confirmationDialog`. Delete every model in one transaction, then reset `AppStorage` keys.

**Search (S3)**
- Presentation: full screen over the app from the header button, closing back to the same place. The drawn opening (the button flying down into the field) is a matched transition: `.matchedTransitionSource(id:in:)` on the button and `.navigationTransition(.zoom(sourceID:in:))` on the presented view (iOS 18; not re-checked today, and the zoom grows from the button rather than flying to the bottom). A plain fade is acceptable.
- Field at the bottom: `.searchable(text:tokens:placement:prompt:token:)` (iOS 16+, verified) on the `NavigationStack`, with `DefaultToolbarItem(kind: .search, placement: .bottomBar)` (iOS 26, verified) so it sits at the bottom. `searchToolbarBehavior(.minimized)` (iOS 26, verified name) is not wanted here, since the field should be ready at once. On iOS 17 to 25 the same `searchable` gives a top field; acceptable fallback.
- Focus: open with the keyboard up (`searchFocused`, not re-checked today; or `isPresented: true`).
- Tokens: an `enum SearchToken: Identifiable { day(Date), range(DateInterval), tag(UUID), state(.today, .overdue, .done), kind(.ideas, .inbox, .routines), scope(.ideas, .inbox) }`. Parse on every change; recognised words leave the text and become tokens. Try rows add a token; scope from Ideas or Inbox is a `scope` token.
- Results: grouped sections (Tasks, Routines, Events, Ideas, Inbox, Done) using Today's row views, with the same tick, reschedule menu and task sheet. A ticked row stays in place until search closes.
- Recents: the last 5 queries as typed, `@AppStorage` JSON, Clear button.
- Counts in Try are the row counts the token would give and say what they count ("11 tasks · 1 routine", "35 tasks").
- Ask Slate: a separate card above results when the text reads as a question; later.

## 6. APIs: verified and not

Verified on Apple's pages on December 8, 2026: `DefaultToolbarItem(kind: .search, placement:)` with `ToolbarDefaultItemKind.search` (iOS 26; bottom bar on all platforms, top bar on iOS); `searchToolbarBehavior(_:)` (iOS 26; Apple's example uses `.minimized`); `searchable(text:tokens:placement:prompt:token:)` (iOS 16); `TabRole.search` (iOS 18); HIG Search fields (bottom placement, start searching as people type, recents, tokens with suggestions, scope bars), HIG Settings (minimise settings, don't duplicate system settings, link to Settings), HIG Managing notifications (in-app notification settings, Time Sensitive only for now or within an hour), HIG Dark Mode (avoid an app-specific appearance setting, via a search summary).

Not verified today: `searchSuggestions`, `searchCompletion`, `searchScopes`, `searchFocused`; `matchedTransitionSource` and `navigationTransition(.zoom)`; the iOS 26 look of `Tab(role: .search)` (third-party article only); the behaviour of `.minimize` and `.minimized`; the interactive pop gesture with a hidden navigation bar on iOS 26; the Time Sensitive capability; EventKit's full-access requirement for reading; CloudKit's model requirements for SwiftData (every property optional or with a default).
