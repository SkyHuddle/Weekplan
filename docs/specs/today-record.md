# Today: the Decided record (version 13)

> Transcribed on 8 December 2026 from the Today design page (`weekplan-today-direction.html`, version 13), which is about 8 MB and is kept outside the repository. Only the decided parts are transcribed: the record, the rules behind it, the glass map and the greeting icons. Option rounds, scorecards and reference comparisons are left out. "Screen N" refers to the numbering on that page; the decided frames in [`frames/today/`](frames/today/) are named by state (see [the specs index](index.md)). Sizes in px are drawn at the page's 0.8 scale (35 px = 44 pt). Where this record and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.

## The C4 header, on every screen

The app name and the large one-line date are gone. The top row is a round glass search button, a centred title block with “Monday” small above “December 7” in Archivo extra bold, and a round glass settings button. The block looks the same on every day. The greeting follows directly, then the week strip, then the cards. Long dates shrink to no less than 90%, then the weekday shortens; the longest, “Wednesday, September 30”, fits at full size.

**One change from the v12 drawing.** The weekday was 70% white. On the bright cobalt that measures 3.43:1, under the 4.5:1 that 11 px text needs, so it is white (5.41:1). Size and weight still set it below the date.

## Everything decided: the record

| Code | Improvement | Decision | As built |
|---|---|---|---|
| R1 | **Greeting as the one hero** | Dropped | You kept the greeting as it was: 18 px, the blue-tinted style, “Good morning. You have 11 tasks and 1 routine today.”, the longer bleed, and no extra clause. |
| R2 | **Segmented routine progress** | Kept | One segment per step, done ones green, the routine’s colour (NB6), in place of “2 of 4 done”. “Next: Make the bed” stays. Empty segments stay as drawn. Also on the Live Activity. |
| R3 | **Summary on folded cards** | Kept | A folded card’s header gives its count and first time, in one form for every card: “2 tasks and 1 event, from 1:00 PM”, “1 task, from 7:00 PM”. Nothing when open. With the greeting icons it shows a small icon and the number for each kind instead of the words. |
| R4 | **Three surface levels** | Kept | Page `#000000`, card `#141416`, control inside a card `#212124`, with a faint lighter top edge. Sheets sit at page level. |
| R5 | **Past items dimmed** | Kept | An item whose time has passed and is not done stays in place, dimmed, its circle unchanged. Never red. |
| R5 | **Now line** | Dropped | No cobalt line between past and next items. |
| R6 | **Dashed “Nothing after” row** | Kept | A quiet dashed row at the end of the day’s last timed card: “Nothing after 7:00 PM”. Where it shows is set out below. |
| R7 | **Two tones in sentences** | Kept | Grey joining words and white facts in Slate’s transcript, sheets, folded summaries, hints and the dashed row. The Today greeting keeps its blue-tinted style. |
| R8 | **Motion: rolling numbers and the tick** | Open | Described only, not drawn. Not answered yet. |
| W4 | **Week strip with no container** | Kept | The days sit straight on the header band; only the selected day has its rounded square; Monday and Sunday line up with the card edges; busy days brighter; no dots. The day text colours were lifted for contrast on blue. When scrolled the strip is not shown (see below). |
| D4 | **Way back to today** | Kept | The title block is the same on every day. On another day a floating glass “Back to today” pill sits above the tab bar. Today’s column keeps its cobalt tint. The title is also tappable to go back, with no visual hint. |
| G2 | **Guided routine as a timeline** | Kept | A rail that fills cobalt as steps are done, the current step opened into a card, Slate as the last node. The finished sheet stays open until Close. |
| V8f | **The finish on Slate** | Kept | Lit from the upper left with a deeper lower right, a faint bounce light along the bottom, a little volume in the eyes, and light on the lower edge of the mouth cut. Gradients and strokes only. From 28 pt up; smaller, Slate stays flat with eyes only. |
| Slate | **The assistant** | Kept | Named Slate, formerly Pebble. Copy is unchanged: the all-done line stays “Everything is done.”, because “A clean slate” reads as a fresh start rather than a finished day. A solid cobalt soft tile with two white eyes, a short mouth cut through it, and brows only for some moods. It replaces the glass orb everywhere. Glass is for controls; solid cobalt is for meaning. Dock size (65 pt) and the 70 pt capture sheet are approved as drawn. |
| W4 | **Scrolled header: the top row only** | Kept | When scrolled the pinned header is the top row on solid cobalt from the top of the screen to a clean edge just below it. No fade in the band, no blue below it; the page bleed folds into the band. The list gains 44 pt, about one more row. |
| W4 | **Week strip pinned when scrolled** | Dropped | The strip scrolls away with the greeting. It leaves as a whole, fading over the 24 pt before its top reaches the band’s edge, so the edge never cuts it. |
| D4 | **Room for the pill** | Kept | While the pill shows, the list’s bottom inset grows by the pill’s height and a gap, so the last row always comes to rest clear of it (screen 5b). |
| R6 | **The dashed row is tappable** | Kept | The whole row is a 44 pt button that adds a task to the evening, with a small grey plus at its right end. VoiceOver: label “Add a task this evening”, value “Nothing after 7:00 PM”, a button. |
| X3 | **Tab bar icons** | Kept | Plan is a soft tile holding the day’s rows, Ideas a note with a folded corner, Inbox a full tray. Bold 2.25 stroke, one solid part each when not selected; the selected tab is filled with its details cut out. |
| L1 | **Greeting centred** | Kept | Centred under the title block, same size and line breaks; the first card does not move. L0 (left), L2 (rebalanced lines) and L3 (one composed stack) were not chosen. |
| Q1 | **Colour in the greeting** | Kept | Coloured badges, as in your reference. Q0 and Q2 to Q5 were not chosen. |
| NB6 | **Greeting icons, no background** | Applied | BD1’s colours as small objects with no circle: an orange coin with a white tick for tasks, two green arrows for routines, a white calendar page with a purple band and one purple bar for events. 22 px at the 18 px greeting, centred on the cap height, lit like Slate. The same icons small in the list, summaries, result rows, widgets and search. Overdue stays a red word. For you to confirm. |
| BD12 | **Greeting badges, refined** | Dropped | Replaced by NB6. Circles 19 px at the 18 px greeting, centred on the cap height, flat: amber `#FFB340` with a ring for tasks, mint `#3EDB9A` with repeat arrows for routines, violet `#B99BFF` with a calendar for events, a dark glyph `#10131C`. Events are counted. Overdue stays a red word. |
| Colour | **What colour means** | Applied | Cobalt is the brand and the action colour; orange, green and purple mark kinds where they are counted or sit together; red is only overdue. The rule is in the first section. |
| Others | **The other v14 options** | Dropped | W1 to W3, D1 to D3, D5, D6, G1, G3 and G4 are not built. |

## Where the dashed row shows

The row reads “Nothing after” and the later of two times: the last task’s start and the last event’s end. On Monday that is Plan weekend trip at 7:00 PM, later than Physio’s 5:15 PM end. It says “Nothing after”, not “Free after”, because a task has a start but no end, and Anytime tasks are still open.

| Situation | The row | Why | Drawn on |
|---|---|---|---|
| Today, Evening open | At the end of Evening: “Nothing after 7:00 PM” | Evening is the last card with a time. Anytime has no times, so the row never goes there. | Screens 2 and 4 |
| Evening folded | Folds away with the card | The folded header already gives “1 task, from 7:00 PM”. | Screen 17 |
| Another day | The same rule: “Nothing after 6:00 PM” on Wednesday | Useful when planning ahead. At the end of the scroll it rests clear of the “Back to today” pill. | Screens 5 and 5b |
| Filter on | Hidden | Under the Work filter the last item is 10:15 AM, and “Nothing after 10:15 AM” would be false for the day. | Screen 9 |
| All done | None | Nothing is left to come after. | Screen 7 |
| Empty day | None | Nothing is planned; the Slate hint already sits there. | Screen 6 |

**Tapping it.** The whole row is one 44 pt button that adds a task to the evening; a small grey plus at its right end is the only hint, so the row stays quiet. VoiceOver reads it as a button: label “Add a task this evening”, value “Nothing after 7:00 PM”. **Text and contrast.** Grey joining words and the white time, as R7 sets out. The grey and the plus measure 5.64:1 on the card.

## The week strip with no container

The seven days sit straight on the header band. Monday lines up with the left card edge and Sunday with the right. Only the selected day has its rounded square. Busy days are brighter, empty days dimmer, today light cobalt when another day is selected. No dots, no lines. Once you scroll, the strip is not shown: it scrolls away with the greeting, fading over the 24 pt before it reaches the header’s edge. The pinned header is the top row only, on solid cobalt from the top of the screen to a clean edge just below it. That shows 44 pt more of the list, about one more row.

**Contrast on blue.** On the header band the day text is lifted and the rule kept: regular days 74% white 9.27:1, empty days 64% 7.23:1, the selected day on its square 10.18:1, today light cobalt `#A9CBFF` 9.76:1. When scrolled only the title block sits on the solid band: “Monday · 11 tasks left” 5.28:1 and “Wednesday · 3 tasks planned” 5.28:1 (11 px, needs 4.5:1), “December 7” 5.28:1 (large and bold, needs 3:1).

## The way back to today

The title block is identical on every day: no capsule, no arrow. While another day is selected, a floating Liquid Glass pill, “Back to today” with a return arrow, sits above the tab bar near your thumb and clear of Slate. Today’s column in the strip keeps its cobalt tint. Tapping the title also goes back, with no visual hint; it is a shortcut, not the way people are expected to find.

**A day in a different week.** The strip shows that week, so no column carries today’s cobalt tint. The pill is then the only visible way back, and it shows the same way. Tapping it, or the title, returns to today and the strip slides back to this week. The pill label measures 4.67:1 at its lightest, with a row passing under the glass.

## The guided routine as a timeline

The round arrow on the routine row opens a sheet. A rail joins the steps and fills cobalt as they are done. The current step opens into a card with Start timer, Skip and Done. Slate is the last node. When the last step is done, the sheet shows All done and stays open until you tap Close.

## Your five earlier decisions, still in place

| Decision | What changed | Where |
|---|---|---|
| Overdue in red | In From earlier, the overdue day (“Yesterday”, “Friday”) is iOS red, `#FF453A`. The title stays white and Reschedule stays neutral. The greeting keeps “11 tasks” for today and adds “2 overdue” as its own phrase, with only those words in red. | Screen 8 |
| Display face for the date | Archivo, wide and extra bold, now sets “December 7” in the C4 title block. Everything else stays in the system face. | Every screen |
| Busy days | Option (a), the brighter number. | Week strip on every screen |
| iOS 17 and 18 | Every glass control is solid charcoal with a hairline, as DESIGN.md says. | Screen 12, glass map |
| Sharing | Still your call. Screens 18 and 19 stay, marked Future. | Screens 18 and 19, scorecard |

**Colours and their jobs.** Red marks overdue and nothing else; a past item from today is dimmed, never red. Cobalt stays the brand and action colour: the top band, the next time, the checks, the main buttons and Slate. Since the greeting icons, orange, green and purple mark kinds, so the routine segments are green. Red on the card measures 5.40:1 (needs 4.5:1). In the greeting it measures 3.70:1, where large text needs 3:1.

## Archivo, now in the title block

The one-line date and its four face options are gone with the old header. Archivo at width 112 and extra bold sets “December 7” at 17 px (15 px in the capsule). The weekday above it and the greeting below stay in the system face. Inter stands in for San Francisco in these drawings.

| Face | Licence | Copyright | Checked |
|---|---|---|---|
| Archivo | SIL Open Font License 1.1 | Copyright 2020 The Archivo Project Authors (Omnibus-Type) | OFL.txt in google/fonts |

**Shipping it.** The OFL lets a font be bundled inside an app as long as the font is not sold on its own. Keep the licence text in the app, for example on an Acknowledgements screen. The title block sits in the top bar, so it keeps its size at large text and offers the Large Content Viewer, as bar titles do; screen 10 shows that. Ship either the variable font with the width set in code, or one instance exported at width 112.

## Busy days: the brighter number

Option (a): the day number is brighter on days with 6 or more tasks, dimmer on days with nothing planned, and muted grey in between.

## Calendar events, with and without

Events come from the phone's calendar. They cannot be ticked, so they get a calendar glyph where the circle would be. The row is shorter and the text dimmer than a task. Events sit in time order inside their part of the day. They are not counted in the greeting. When a meeting is the next thing to start, it carries the blue time, as in screen 11. With a filter on, they hide. Without calendar access, one quiet card offers access (C).

## Slate: a solid cobalt tile with a face

Slate is no longer a glass orb. It is a solid cobalt soft square that leans a little, with two white eyes, a short mouth that is a real cut through the tile, and brows that appear only for some moods. Glass is for controls; solid cobalt is for meaning. In the dock it stands bare beside the glass tab bar, with a crisp edge and a faint shadow. Drawn from the approved spec: face C4, brows on demand. It now has the approved V8f finish: light from the upper left, a deeper lower right, a faint bounce along the bottom edge, a little volume in the eyes, and light catching the lower edge of the mouth cut. Below 28 pt it stays flat with eyes only.

| Screen | Mood | Why |
|---|---|---|
| Most screens | Neutral | At rest. The next timed task is 13 minutes or more away on every screen drawn, so focused (a task within 10 minutes) does not apply. |
| All done (screen 7) | Proud | The tick that empties the day: one hop, then proud. |
| Real life (screen 8) | Worried | First open of the day with overdue tasks. |
| Talking to Slate (screen 16) | Listening | It moves from the dock into the sheet; the dock place is empty. |
| Didn’t catch that | Apologetic | After confused. Always with the text. |
| Routine finished (screen 14) | Happy, as the last node | The end node hops once, then happy. The dock behind the sheet is neutral. |
| Another day (screens 5 and 6) | Neutral | The spec adds a short glance toward the “Back to today” pill when it appears; a still frame shows the rest after it. |

**Sizes and contrast.** The small-size rule: 44 pt and up draws eyes, the mouth cut and brows when the mood asks (dock 65 pt, sheets 70 pt, Live Activity 47 pt); 28 to 43 pt drops the brows (routine end node, 37 pt); below 28 pt draws eyes only. The white face on cobalt measures 5.28:1, and 3.01:1 against the tile’s lightest edge; graphics need 3:1. The mouth cut against the dark behind it measures 3.22:1. In the capture sheet Slate is drawn at 70 pt; the spec page shows it at 88 pt.

## Outside the list

A running routine shows on the Lock Screen and in the Dynamic Island. VoiceOver reads each row as one element, in screen order, with the next item called out.

## Glass map: what is glass, and how it is built

Glass is for controls that float over content, never for the content itself. Every card and every button inside a card is solid, on the three surface levels (R4). On iOS 17 and 18, every glass control is solid charcoal with a hairline. Screen 12 shows that look.

| Element | Glass or solid | iOS 26 SwiftUI | iOS 17 and 18 |
|---|---|---|---|
| Search and settings buttons | Glass, interactive | `.glassEffect(.regular.interactive(), in: .circle)` on each button, all header glass inside one `GlassEffectContainer(spacing:)`. `.buttonStyle(.glass)` also works. | Solid charcoal circle with a hairline |
| “Back to today” pill (D4) | Glass, interactive | A `Button` with `.glassEffect(.regular.interactive(), in: .capsule)`, shown above the tab bar only while another day is selected, in the dock’s `GlassEffectContainer` so it can morph in and out. | Solid charcoal capsule with a hairline |
| Title block, every day and scrolled | Neither. Plain text | The bar is registered with `safeAreaBar(edge: .top)` so the list gets the system scroll edge effect. On another day it is also a plain button back to today, with no visual hint. | `safeAreaInset(edge: .top)` with the app's own black fade |
| Week strip (W4) | Neither. No container | Seven plain day buttons in an `HStack` laid on the cobalt band, inside the header so it pins when scrolled. Nothing is glass. | Same: there is no container to fall back |
| Selected day | Solid fill | `RoundedRectangle(cornerRadius: 8.75)` filled white at 16%, on the selected day only. | Same |
| Filter chip | Glass, interactive | `.glassEffect(.regular.interactive(), in: .capsule)`, 44 pt tall, in the strip's container. | Solid charcoal capsule with a hairline |
| Tab capsule | Glass | A custom `HStack` with `weekplanGlass(in: Capsule(), interactive: false)`. A system `TabView` has no place for Slate as an action. | Solid charcoal capsule with a hairline |
| Tab icons, set X3 | Neither. Glyphs on the glass | Custom symbols exported from the X3 drawings at 24 pt with a 2.25 stroke: `weekplan.plan`, `weekplan.ideas`, `weekplan.inbox`, each with a `.fill` variant for the selected tab (the shape filled, details cut out). `Image(systemName:)` is not used. | Same |
| Greeting icons (NB6) | Neither. Full-colour images in the text | The exported SVGs in an asset catalog with Preserve Vector Data, rendered with `.renderingMode(.original)` and interpolated into the greeting’s `Text`, so each icon keeps its colours and wraps with its number. The size follows Dynamic Type through `@ScaledMetric` (an image inside `Text` does not scale by itself), and `.baselineOffset` centres it on the cap height. The widget’s clear and tinted modes use a one-tone variant through `.widgetAccentedRenderingMode`. Not verified on a device. | Same |
| Slate | Solid, not glass. Rule: glass for controls, solid cobalt for meaning | Vector SwiftUI, no Metal: a `SlateTile` superellipse filled with the V8f light model (a radial gradient, a faint bounce gradient, light on the cut’s lower edge, eyes stroked with a soft white-to-cool gradient; spec section 9), white `SlateMark` strokes for eyes and brows, and the mouth stroked with `.blendMode(.destinationOut)` in a `.compositingGroup()` so it cuts through. A plain `Button` beside the dock, with a faint shadow and no glass behind it. The orb’s glass shell and shaders are removed. | Same |
| Sheets (routine, Slate, task) | System sheet at page level | `.sheet` with `.presentationDetents([.medium, .large])`. With R4 the sheet background is set near black so its groups read as cards. The routine sheet (G2) holds the timeline; its current-step card is solid `#141416`. Close is a glass circle; confirm is cobalt. | Standard sheet |
| Cards, rows, the dashed row, Reschedule, routine arrow, segments | Solid | Card `#141416`, control `#212124` (R4). The dashed row is a 1 pt dashed outline at 20% white, no fill. | Same |
| Cobalt band | Content layer | A gradient behind everything, under the bars, with `.ignoresSafeArea()` | Same |

**Colour.** Cobalt is the brand colour; orange, green and purple mark kinds in the greeting, and wherever kinds are counted or sit together; red is only overdue. None of them is glass.

> Transcription notes. The week strip row says the strip "pins when scrolled"; the later W4 decision above drops that, and the strip scrolls away. The "iOS 17 and 18" column becomes the Reduce Transparency and Increase Contrast fallback once the iOS 26 floor (F05) lands.

## Greeting icons (NB6: applied, waiting for the owner to confirm)

**Recommended and applied: NB6.** Each icon is 22 px at the greeting’s 18 px, 1.45 times the cap height (the drawing fills about 20 px of it), centred on the cap height, with 0.26 em before the number. It is drawn in em, so it grows with Dynamic Type. Tasks: an orange coin `#FF9F0A`, lit from `#FFC766` at the top, with a `#C46A00` lip and a white tick. Routines: two green arrows `#30D158` chasing round a loop, lit from `#8CEFA8`, lip `#1A8C38`. Events: a white calendar page (white to `#E9E4F2`) with a purple band `#DDAAFF` to `#BF5AF2`, binder tabs and one event bar in dark purple `#7A2BAE`. Measured on the renders against the lightest pixel of their line: the coin 4.90:1, the arrows 4.98:1, the page 9.98:1, and the page 8.08:1 on line 2 at 1:42 PM. Every main shape passes 3:1 anywhere on the bleed and on the black cards.

### The rule

Colour names the kind: orange is a task, green a routine, purple an event, each drawn as its own small object with no background. Colour appears only where kinds are counted or sit together: as icons in the greeting, folded summaries, Slate’s result rows, widgets and search tokens; and in rows, where the routine’s and the event’s icons are the same drawings, small, and the routine’s done segments are green. Task circles, titles, times, tags, the title block, buttons and backgrounds never take a kind colour. Cobalt is the brand and the action colour; red is only overdue, so no red bands or dots in any icon. Inside one routine’s own sheet nothing needs telling apart, so its rail stays cobalt. Things to sort and ideas are not plan kinds: their icons are white and pale cobalt.

**Hard cases.** The empty day and all done have no counts, so no icons. Reduce Transparency changes nothing; the icons are content. Increase Contrast keeps the colours and gives each icon a hairline navy edge, and lifts the joining words. In the clear and tinted widget modes iOS draws them in one tone; the shapes still tell the kinds apart. With deuteranopia and protanopia the orange and green move toward yellow and khaki, but a coin, a loop and a page do not need colour. The overdue red moves toward olive, close to the coin’s orange, so overdue stays a red word with no icon: the different form does the work.

### Motion of the icons

The icons join the E1 count-up. Each icon pops in 60 ms before its number starts: from 50% to full size with a small overshoot, `.spring(duration: 0.36, bounce: 0.35)`, fading in over the first 0.12 s, so tasks at 0.08 s, routines at 0.18 s, events at 0.28 s, then the numbers count up over 0.78 s as before. Inside the icon, one small touch: the tick draws on, the arrows turn a quarter into place, the calendar page drops 2 pt onto its line. Colour never animates. A tick later only the number rolls; the icon stays still. Under Reduce Motion it is one plain fade.

**For the app build.** Every icon of every set is exported as a 24 × 24 SVG. The applied set is in [`assets/greeting-icons/`](assets/greeting-icons/): `nb6-task.svg`, `nb6-routine.svg`, `nb6-event.svg`, `nb6-inbox.svg`, `nb6-idea.svg`.