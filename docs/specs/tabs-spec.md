# Weekplan Inbox and Ideas: build hand-off

> Copied into the repository on 8 December 2026 and updated on 12 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/tabs/`](frames/tabs/). The live mock page (`inbox-ideas.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). The sections dated 9 December 2026 (kit v2.16, the `refresh/v41-numo` round) are newer than [`../decisions.md`](../decisions.md) and have no frames in the repository; elsewhere, where this spec and the decisions list disagree, the decisions list is newer.


Decided design: `inbox-ideas.html` (section "Decided"), frames in `frames/`. Dark only, cobalt `#085FF6`, iOS 26 Liquid Glass.
Sizes below are in points (the mock-ups are drawn at 0.8: 35 px = 44 pt). Motion tokens are the ones in [`motion-spec.md`](motion-spec.md).

## Decisions

| Area | Decision | Status |
|---|---|---|
| Model | M1: Slate speaks from any tab; Inbox holds what has no place yet; Ideas keeps and grows thoughts, and a longer talk about an idea is saved inside it | decided |
| Inbox | N4: Slate suggests a place for each item with a short reason; accept one, or Accept all; nothing moves on its own. N2's swipe. Empty state Z1 | decided |
| Ideas | D1's solid cards, numbered step cards and plan sheet; top page T3 (hybrid with D4's top) | decided |
| Accept all | Offered | assumed |
| Bleed | Shorter on Inbox and Ideas than on Plan | assumed |
| Categories | The four fixed ones stay (Places, Projects, Learn, Home) | assumed |
| Sharing in | Comes with connected sources | assumed |
| Connected sources | Email, calendar, phone feeding the Inbox | Future |
| Reading connected mail | On the iPhone: Foundation Models where supported, the rule-based parser otherwise; a cloud model only later, with its own consent screen naming the provider | planned, not final |

## What exists in the app now

- Inbox: active tasks with no day (`plannedDay == nil`), tag filter, Today's task row (tick, swipe Done or Delete, edit), "Add a task", "waiting for review".
- Ideas: `Entry` of kind idea with title, note, one of four `Category` values, tags; "…" menu (Make a task, Mark done, Archive); Completed today. Make a task opens capture with the idea as source; tasks keep `sourceIdea`.
- Capture and Review: voice or typed; Review keeps what was said in `ReviewSession`; items do not keep it.
- Header on these tabs: the Weekplan wordmark, search, settings; graphite page.

## What changes

- Header on Inbox and Ideas: Today's C4 block. Round glass search at left, the centred two-line title (weekday small, tab name in Archivo extra bold wide), a tab action at right (Select on Inbox, plus on Ideas). Cobalt bleed, shorter than Plan's. Scrolled: the top row only on solid cobalt to a clean edge, the count joins the small line ("Monday · 7 to sort", "Monday · 9 ideas"). No week strip.
- Summary sentence under it, centred, Today's greeting style: joining words in the blue-tinted grey, facts white, an inline X3 icon before the count. Inbox: "You have 7 things to sort. Slate suggests a place for each." Ideas: "You have 9 ideas. You talked over 2 this week."
- Tab bar icons: set X3 (the X3 build; final files in [`assets/tab-icons/`](assets/tab-icons/)), outline when not selected, filled when selected.
- Pages pushed inside a tab (an idea) are plain black.

## What is new

### Inbox row (N4)
- Title: typed text; for a spoken item, the words Slate heard, understood words white, joining words grey (no separate title, nothing said twice).
- Source line: a tiny Slate (eyes only, under 28 pt) for spoken; the app icon and name for shared; nothing extra for typed. Then age and tag.
- Suggestion: a chip with the place (a day, Today, Tomorrow, or an idea) and a grey reason. Reasons only from facts the app holds: words said ("this week"), a due day, day load (the lightest weekday), an idea title match. No good reason: the chip reads "Pick a day" with no reason.
- A round 44 pt accept button. Accept all as a glass pill above the tab bar.

### Inbox gestures

| Gesture | Inbox row |
|---|---|
| Swipe right | Accept the suggestion, cobalt, labelled with the place; with no suggestion: Today |
| Full swipe right | Accept |
| Swipe left | Pick a day (grey `#48484D`), Delete (grey `#2E2E32`) |
| Full swipe left | Opens Pick a day; never deletes |
| Tap | Item sheet: what was said, Slate's suggestion on a week row, a matching idea to link, Idea and "Add to <day>"; v2.16: a **Kind** row (see below) |
| Long press | Menu including Mark done (not drawn) |

Accepting: the button fills (Tap), the row holds 0.6 s for undo (Hold), fades (Out), the list closes (Settle), the count rolls. Accept all: the same on each row, 40 ms apart. The last item plays the success haptic and Slate's proud hop once.

### Kind row in the item sheet (owner, December 9, 2026; kit v2.16)
The Inbox item sheet (`components.inbox_item_sheet`) gains one row under the source line: **Kind**, its value the item's kind (Task, Idea,
On Groceries, Routine) and a chevron. A tap opens the same kind menu as the capture review (`components.kind_menu`, rules §16, task spec
*Capture review*): single choice with the cobalt check. Choosing Idea makes it an idea and the sheet becomes the idea's (it leaves Inbox, the
count rolls, receipt “Saved as an idea · Undo”); a list puts it on that list (“Added to Groceries · Undo”); a routine opens the routine
sheet with the title filled in (nothing saved until Done). Undo puts the item back in Inbox with its suggestion. Release 1. VoiceOver:
“Kind, Task, button”.

### Select
Header becomes All, "2 selected", Done (cobalt). Rows get select circles; accept buttons hide. The tab bar and Slate give way to a glass bar: Accept, Today, Pick a day, Idea, Delete. The bar takes a darker glass base (`rgba(16,16,22,.74)`) for 4.5:1 labels.

### Inbox zero (Z1, decided)
"Nothing to sort. Everything has a place." One "Add to Inbox" row. Slate proud, once. (Z2, with a recap line, was not chosen.)

### Ideas top (T3, decided)
Each idea its own solid card (`#141416`), newest talk first: bold title, when at right, the last line said (a tiny Slate when Slate said it). The latest idea opens wide: title in Archivo, numbered step tiles (`#212124`, light cobalt numerals) and a Plan tile. Other ideas with steps show "4 steps, ready to plan" in light cobalt and a Plan chip; planned ideas show "Planned Thu". No category chips; categories stay on the idea page and in search.

### Idea page
Title block: category above the idea name. The note, centred. "Talked with Slate on Saturday". Steps as bold numbered cards (drag to reorder). The talk below as a transcript, not bubbles: your words large and two-tone, Slate's smaller and indented. A solid cobalt "Plan these steps" pill.

### Plan sheet
A week row (today in light cobalt, the chosen day on cobalt), "Saturday, Dec 12 has nothing planned yet.", the steps as tasks with times, "Add 4 tasks to Saturday". Tasks link back with `sourceIdea`. After planning: "Planned for Saturday, Dec 12 · 0 of 4 done"; step cards show day, time and a circle.

### Model changes
- `Entry`: `source` (typed, spoken, shared app, connected source) and `heard` text.
- Ideas: an ordered list of steps; a stored talk (turns with speaker and time).
- Suggestion: computed, not stored; place, reason, confidence.

## Connected sources (Future)

- Inbox: a glass switch, "Yours" and "Email and calendar". Summary adds one line: "3 from email, 1 meeting changed." Rows in the N4 style with source and time, Slate's understanding in two tones, and a suggestion: add as an event, update the event on Plan ("See on Plan", reason "Was 9:30 AM"), task with a due day, or dismiss.
- "Why this is here" sheet: what was read, what is kept (facts and a link), what is not (the email). "No more bills", "Nothing from <sender>", "Turn off <source>", or tell Slate "not this kind".
- Settings, Sources: Email (Gmail "Read on this iPhone, last 7 days", Outlook, other IMAP), Calendar (this iPhone), Forward or text (forwarding address and text number, each "Goes through our server"), Kinds you turned off. Each with its own switch. "Nothing is added without your OK."
- Connect sheet, five lines: reads (last 7 days, to find meetings, bills, deliveries, requests); "Read on your iPhone. Nothing is sent to us."; keeps only what it found; adds nothing on its own; turn it off any time (what it found is deleted).
- Reading (planned, not final): on the iPhone. Check `SystemLanguageModel.default.availability` (Foundation Models, iOS 26); available on Apple Intelligence iPhones (iPhone 15 Pro and later) with Apple Intelligence on; otherwise the app's rule-based parser (dates, times, amounts). Mail content does not leave the phone. A cloud model later only with its own consent screen naming the provider (App Review 5.1.2(i)). Unverified: language limits and how much text the on-device model takes at once.
- First run: a card under Z1 offering to connect.

Feasibility (sources on the page): calendar via EventKit needs full access; Gmail read scopes are restricted (Google verification; Google ties the yearly security assessment to server storage or transmission, so reading only on the phone may avoid it, to confirm with Google; Limited Use rules); Outlook via Microsoft Graph `Mail.Read` (admin consent possible in work accounts); IMAP with passwords (iCloud needs an app-specific password); no app can read SMS, iMessage or call history (filter extensions see unknown senders only and cannot save; Call Directory identifies and blocks only).

Ship first: moved meetings and invites from the phone's calendar; then the share extension and a forwarding address; then Outlook, then Gmail after verification; a text-to number last.

## Order to build

1. Header, bleed, summary and scrolled band on Inbox and Ideas; X3 tab icons. (small)
2. `source` and `heard` on entries; spoken titles in two tones. (small)
3. Inbox rows with the chip, accept, swipes, select bar, Z1. Start with "Pick a day" chips only. (small to medium)
4. Suggestions and reasons; Accept all; undo. (medium)
5. Steps on ideas; the idea page; the plan sheet. (small to medium)
6. T3 cards. (medium)
7. Saved talks in ideas, once Slate can answer back. (large)
8. Connected sources, in the order above. (Future)
