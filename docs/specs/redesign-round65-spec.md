# Daysera redesign, round 65: spec

> Written from the design working folder on 23 December 2026. The frames and review pages stay outside the repository; this file is
> the text record of them. Where this spec and an older spec in `docs/specs` disagree, this one is newer: ask the owner before building
> either. All sample data (the name Sam, the lists, the tasks, the times) is fictional.
>
> Units: sizes are iOS points (pt) on a 400 × 870 pt reference phone (screen corner 55). Type is written `weight size/line height`, for
> example `600 15/20`. "Inter" and "Archivo" are the type faces the frames use; see section 12 on the system font. Colors are sRGB hex.
> "Not specified" means the frames do not define the value: do not guess it, ask.

---

## 1. Decisions

Who: **Owner** = decided by the owner. **Designer** = decided in the design rounds and not overruled; the owner may still change it.
**Open** = not decided.

| # | Decision | Who |
|---|---|---|
| 1 | The app is always dark. There is no light mode. | Owner |
| 2 | One accent: cobalt. No other accent colors. | Owner |
| 3 | The tab bar is Liquid Glass. | Owner |
| 4 | No glow anywhere: no colored halos, no outer light. A dark drop shadow is allowed and is not glow. | Owner |
| 5 | Four tabs: Plan, Lists, Track, Inbox. | Owner |
| 6 | Slate sits beside the tab bar, uncontained: no pill, no circle, no button shape behind him. | Owner |
| 7 | Slate is always the full cobalt tile, everywhere he appears. Never only his face, never white. | Owner |
| 8 | The selected tab's icon is filled; the other tabs' icons are outlines of the same shape. | Owner |
| 9 | Plan tab icon: option A (a page of checkboxes). | Owner |
| 10 | Routines are drawn as sticky notes. A routine is never a row in the schedule. | Owner |
| 11 | No free-time labels ("1 hr free" and the like). | Owner |
| 12 | No streak counter anywhere. | Owner |
| 13 | Routine preview: option A (the note grows into a larger note with its steps). | Owner |
| 14 | A finished routine note: Done A (full paper color, an ink check, the name struck). Done B is kept only as an option. | Owner |
| 15 | Track layout: option A (section 5). | Owner |
| 16 | Lists board: option B (two columns, each tile as tall as its writing). | Owner |
| 17 | Two tile styles only: Sticky note and Solid block. | Owner |
| 18 | The list title is the first thing on a tile, top left. No container or chip for an emoji. | Owner |
| 19 | Stickers (emoji, app icons, Slate) can be placed anywhere on a tile, with a clear zone around the writing. | Owner |
| 20 | A sticker keeps 8 pt clear of the writing. | Designer |
| 21 | Sticker before paper: a sticker first looks for free paper beside the writing; the tile grows only when there is none. | Designer |
| 22 | The count ("7 left") is a quiet line under the title, on tiles and on the open list. | Designer |
| 23 | An idea's second line says only what is useful ("Sat", "4 steps"), never "Idea ·". | Designer |
| 24 | The Customize preview is the board tile itself at 1.5×, not a square. | Designer |
| 25 | Size on board B is Width (Half / Full); the height follows the writing. | Designer |
| 26 | The sticker selection follows the turned sticker: one handle per corner, × outside the top-left corner, the turn knob below. | Designer |
| 27 | The no-drag position picker shows the cell the sticker is really in, and VoiceOver says the same. | Designer |
| 28 | Faint ruled lines on sticky notes. | Owner (requested, not withdrawn) |
| 29 | Rejected and not to come back: a folded corner, light mode, confetti, XP or points, Slate in a pill, extra accent colors. | Owner |
| 30 | Plan part-of-day sections (Morning, Afternoon, Evening, Anytime today) and the order in section 4. | Designer |
| 31 | The bottom-edge rule (section 2.6). | Designer |
| 32 | One toast component with Undo for every reversible change. | Designer |
| 33 | Reduce Motion turns every motion into a 150 ms cross-fade; haptics stay. | Designer |
| 34 | A new list gets one suggested sticker from its type. | Designer |
| 35 | Slate's sticker keeps its cobalt in Tinted and Clear widgets. | Designer (needs owner check) |
| 36 | Slate's look: today, A, B or C. C is the designer's recommendation; none is applied. | **Open** |
| 37 | The color that means "done" (section 12). | **Open** |

---

## 2. Shared system

### 2.1 Colors

| Role | Value | Increase Contrast |
|---|---|---|
| Ground (page background) | `#17191F` | same |
| Card | `#22262E` | same |
| Sheet | `#1E2128` | same |
| Sheet group / surface 1 | `#262A33` | same |
| Surface 2 | `#323641` | same |
| Surface 3 | `#3E434F` | same |
| Menu / popover | `#2C3039` | same |
| Toast | `#2A2D35` | same |
| Text 1 | `#F3F5F9` | same |
| Text 2 | `#AEB4C0` | `#C9CED8` |
| Text 3 | `#8E95A3` | `#AEB4C0` |
| Hairline / separator | `#2A2D35` | `#3A3F4A` |
| Link and text actions | `#8AB4FF` | same |
| Action cobalt (rings, underline, focus) | `#2F6BFF` | same |
| Primary button fill | `#1A6BFA` | same |
| Selected tab label | `#9EC1FF` | labels `#FFFFFF` |
| Ink on a white selected chip (week strip, primary band pill) | `#0B4FD0` | same |
| Slate tile | `#085FF6`; body gradient `#3F88FF` → `#1868F9` → `#085FF6` → `#0338A6` | same |
| Late, "Left over" | `#FF7F76` | same |
| Destructive swipe (Delete) | `#FF453A` | same |
| Done grey (checked box, done habit) | `#5D6576` | same |
| Checkbox stroke | `#848C9B` | `#A3AAB8` |
| Habit ring (open) | `#666D7C` | `#8A91A0` |
| Data fill (water, steps, focus, habit done) | `#3D7BFF`; just logged / counting `#8AB4FF` | same |

Label colors (a 6 pt dot before the meta text): Work `#5CC8B9`, Personal `#F28FB3`, Home `#F2B25C`, Huddle `#B39DFF`, Habit `#8E95A3`.

### 2.2 Cards

1. Fill `#22262E`, an inset 1 px ring `rgba(255,255,255,.07)`, corner radius 20. No outer shadow on the ground.
2. Padding 14 top, 16 left, right and bottom (14 bottom on Track's lead and half cards).
3. Card header: label `600 15/20 #AEB4C0`, a 16 pt icon before it, gap 6.
4. Card pill (top-right action, for example "+ 8 oz"): 9 from the top and right, 30 tall, radius 15, padding 0 12, `600 15`, an inset 1.5
   ring `rgba(255,255,255,.38)`.
5. Card numbers: Archivo 800, width 108%. Lead card 44/46; half card 28/34; the line under it `500 13/16` text 2.
6. Dividers inside a card: 1 px `rgba(255,255,255,.08)`.
7. Sheet groups: radius 16 on `#262A33`.
8. Sticky notes are not cards: 2 pt corners (section 3).

### 2.3 Type

Letter spacing −0.012 em throughout. Display type (Archivo) at width 112%; numbers at 108%.

| Use | Style |
|---|---|
| Plan date title (band) | Archivo `800 22/28` |
| Tab title in the band (Lists, Track, Inbox) | Archivo `800 28/34` |
| Band subtitle | `600 15/20` white |
| Collapsed band title / line | Archivo `800 17/22` / `600 13/18` |
| Band sentence | `500 17/24` white; the greeting and the facts `700`. Large text `22/30` |
| Next line (in the band) | `600 15/20`; Large `19/26`; AX3 `23/28` |
| Section name / count / action | `700 17/22` / `600 17/22 #8E95A3` / `600 13/20 #8AB4FF` |
| Row title | `500 16/20` (`600` in the next block) |
| Row meta, row time | `500 13/16` text 2; times use tabular figures |
| Sticky note line 1 / line 2 | `600 15/20 #17191F` / `600 12/16 #2E3139` |
| Pills | `600 13` |
| Toast | `600 13/16` |
| Sheet title / subtitle | `700 17` / `600 12` text 2 |
| Sheet rows / row values | `16/20` / `15` text 2 |

### 2.4 Header band

1. A cobalt band at the top of every tab: a 180° gradient `#1660EE` → `#0E52D8`, bottom corners 32. Increase Contrast: `#0D4BCB` → `#0A44BA`.
2. Heights: Plan 218 (week strip and a two-line sentence), 244 with a Next line, 194 with a one-line sentence, 208 at Large and AX3 (no
   week strip); collapsed 112 with bottom corners 24. Lists and Inbox 126. Track 166.
3. Plan's rule: band height = sentence top + sentence height + 14. A Next line adds 6 + 20 (26 at Large, 56 at AX3). Page content starts
   16 below the band.
4. Round buttons: 36 pt circles, top 55, 16 from the screen edges, fill `rgba(255,255,255,.16)`, an inset 1 px ring at .24 and a .18 top
   highlight. Glyphs: search 18, gear 19, stroke 1.75.
5. Text pills in the band (Edit, Select, Today, Done): 36 tall, padding 0 14, radius 18, `600 15` white. The primary variant is a white pill
   with `#0B4FD0` text.
6. Plan date title: top 60, inset 64 from each side, a 15 pt chevron after it.
7. Week strip: top 100, inset 16, 44 tall, cell gap 4, cell radius 12. Letter `600 11/12`; date `700 17/19`. Dots under the date: 4 pt, 3
   apart, 3 below, `rgba(255,255,255,.78)`. The selected day is a white cell with `#0B4FD0` ink.
8. Sentence: top 156 (104 at Large), inset 24, centered, lines balanced. Inline icons 15 pt white, stroke 2.2.

### 2.5 Tab bar and Slate

1. Bar: x 20, y 789, 288 × 60, radius 30, padding 4. Collapsed (on scroll): 60 × 60. Inbox Select replaces it with a 360 wide action bar.
2. Tabs: 70 × 52, radius 26. Icons 24, stroke 1.75; filled when selected. Labels `600 11/13`: unselected `rgba(243,245,249,.94)`, selected
   `#9EC1FF`. Tab labels do not scale with text size.
3. Selected pill: `rgba(255,255,255,.13)` with an inset ring at .07.
4. Inbox badge: a 7 pt `#8AB4FF` dot with a 2 pt ring.
5. Glass: `rgba(48,52,62,.50)`, background blur 10, saturation 1.0, brightness 1.05. Shadows `0 6 20 rgba(0,0,0,.38)` and
   `0 1 3 rgba(0,0,0,.30)`. Rim: a 1 px 165° gradient at .42 / .10 / .04 / .16 white. Sheen: 180° white .07 → 0 at 45%.
   On a device, use the system Liquid Glass material and match these values only where it lets you.
6. Increase Contrast: glass `rgba(43,47,56,.96)`, no blur. Reduce Transparency: solid `#2B2F38`.
7. Slate: a 74 × 74 box at x 314.5, y 783 (a 6.5 gap after the bar); the drawn tile is about 59 pt; idle lean −3°. No shape behind him.
8. Home indicator: 135 × 5, centered, bottom 8.75, radius 3.75, white.
9. Stacking order, back to front: bottom edge 35, toast 39, tab bar 40, Slate 41, home indicator 70.
10. On a 375 pt wide phone the bar is 263 wide and Slate's box starts at x 289.5.

### 2.6 The bottom edge

Content scrolls under the bar. The edge zone is 129 pt tall (y 741–870):

1. A 48 pt ramp from 741 to 789 dims the content toward `#17191F`, reaching 80% at about 779 and holding 80% below that: under the bar,
   in the gap and behind Slate.
2. A light blur of 1.5 pt with saturation 0, eased in by smoothstep from 741 to 777.
3. A heavy blur of 10 pt only from 779 to 789.
4. Reduce Transparency: no blur. The ground eases in by smoothstep and is solid from 789 down.

### 2.7 Toast

1. One component everywhere. Wrapper x 20–380, top 745 (8 above the bar). The page's bottom inset grows by 44 while a toast shows.
2. Pill: up to 360 wide, 36 tall, radius 18, `#2A2D35`, a 1 px outer ring at .08 white; padding 0 14 0 16, gap 10, `600 13/16 #F3F5F9`.
3. Undo: `#8AB4FF`, after a 1 × 16 divider at .16 white; 44 pt target. When space runs out only the item's name shortens.
4. AX3: top 725, 56 tall, radius 28, type 20/24.
5. Stays 5 s. In: 200 ms ease-out, rising 8 pt. Out: 250 ms ease-in. Reduce Motion: fade only.

---

## 3. Sticky notes

Used for routines (Plan and Track) and for list and idea tiles in the Sticky note style (Lists).

### 3.1 Construction

1. Paper: one opaque color. Corner radius 2.
2. Adhesive strip at the top: 0–8 pt, the color mixed 7.5% toward ink. Under it a light band (5% toward white) at 8 pt that fades out by
   13 pt. Flat color down to 74% of the height, then a foot shade (6% toward ink) at the bottom edge.
3. Shadow (the lifted lower edge): `0 .5 0 rgba(0,0,0,.30)`, `0 2 3 rgba(0,0,0,.30)`, `0 9 9 −6 rgba(0,0,0,.72)`. Pressed: scale 0.98 and
   the lower-edge shadow drops from 9 to 1 pt.
4. Ruled lines: 1 pt, the note color mixed 10% toward ink, 1 pt under each written line's baseline, edge to edge, behind the text. No rule
   above the first line.
5. No folded corner.

### 3.2 Colors

| Note | Paper | Strip | Light band | Foot | Rule |
|---|---|---|---|---|---|
| Butter | `#F2CD5C` | `#E2C057` | `#F3D064` | `#E5C258` | `#DCBB56` |
| Apricot | `#F4A462` | `#E39A5D` | `#F5A96A` | `#E79C5E` | `#DE965B` |
| Blush | `#F2A0BC` | `#E296B0` | `#F3A5BF` | `#E598B3` | `#DC92AC` |
| Mint | `#86D3A8` | `#7EC59E` | `#8CD5AC` | `#7FC8A0` | `#7BC09A` |
| Sky | `#8DBEF2` | `#84B2E2` | `#93C1F3` | `#86B4E5` | `#81AEDD` |
| Lilac | `#BBA6F2` | `#AF9BE2` | `#BEAAF3` | `#B19EE5` | `#AB98DD` |

Ink: line 1 `#17191F`, line 2 `#2E3139`; list tile count line `#3A3E48`. Contrast on the six papers: `#17191F` 8.24–11.43:1;
`#2E3139` 6.10–8.46:1; rules against paper 1.19–1.21:1 (meant to be faint); a descender over a rule 5.12:1.

### 3.3 Routine note states

Notes on Plan are 164 × 64, padding 12.75 top, 10 sides, 12.25 bottom. Each state is told apart without color:

| State | Line 2 | Mark at the right | How it reads without color |
|---|---|---|---|
| Not started | the time ("7:30 AM") | hollow dots, one per step | empty dots |
| In progress | "Step 3 of 4" / "Tablet 2 of 2" | dots filled up to the current step | filled and empty dots, the words |
| Done (A) | "7:30 AM · Done" | an 18 pt ink check, stroke 3.1 | the check, the name struck (2 pt `#17191F`), the word Done |
| Missed | "Missed · 1 of 3" | a plain 16 pt ring, stroke 2.5 | the word Missed and the ring |
| Skipped | "Skipped today" | a ring with a bar through it | the word Skipped and the barred ring |
| One step | the time | no mark | — |
| Hidden (Track only) | an eye-off icon + "Hidden from Plan" | none | the icon and the words |

1. Step dots: 8 pt on a 12 pt pitch; filled `#17191F`, or a 1.5 pt ring (radius 3.25). 10 pt at Large, 12 pt at AX3.
2. Finished notes keep their full paper color and move to the end of the row. The paper never turns see-through.
3. Done B (option only, not applied): the paper mixed 55% toward `#A4A8B0`, same check, name not struck.
4. Notes for other days are plain paper in their own color, with no marks.

---

## 4. Plan

### 4.1 Band sentence

1. "Good morning, Sam." / "Good afternoon, Sam." / "Good evening, Sam." The time-of-day boundaries are **not specified**.
2. "You have 4 tasks, 2 routines and 1 event today." Once anything is done it reads "… left today."
3. A finished day: "That's everything, Sam. 6 tasks done."
4. Another day: "Thursday has …", with "First task · 9:00 AM · title".
5. A past day: "Friday is behind you: 5 of 6 tasks done."
6. The Next line shows in the band only when less than 50% of the next block is visible on screen.

### 4.2 Layout

1. Column inset 16. Header text at x 32, checkbox at x 32, row title at x 64, the time's right edge at x 368.
2. Section order: Left over, Routines, Morning, Afternoon, Evening, Anytime today, Done, Tomorrow.
3. Section header: 30 tall, padding 4 16 0; 8 above (4 after a folded section), 2 below. Fold chevron 15 `#8E95A3`.
4. Header actions: "Edit" on Routines, "Move to today" on Left over.

### 4.3 Task row

1. Grid `20 | 1fr | auto`, gap 12, minimum height 48 (a one-line row with no meta is 44). The title wraps to 2 lines, then "…".
   Hairline from x 64 to the right edge.
2. Checkbox: 20 pt, radius 6, stroke 1.75 `#848C9B`. Checked: `#5D6576` fill with a 12 pt `#17191F` check.
3. Meta: the label dot (6 pt), items 12 apart.
4. Countdown "in 18 min" and the next time: `600 #F3F5F9`. A late date: `600 #FF7F76`.
5. Done rows: text `#8E95A3`, struck through in `rgba(255,255,255,.28)`.
6. Events show an 18 pt video glyph where a checkbox would be; habits show a 20 pt ring, stroke 2.5.

### 4.4 Next block

The next thing to do: fill `#1E2A40`, radius 20, padding 8 top and bottom, 16 sides, an inset 1.5 ring `#2F6BFF`, title `600`.
Increase Contrast: fill `#253452` with a 2 pt `#5B8CFF` border. Buttons: Focus (`#1A6BFA`) and Reschedule (outlined), 32 tall, radius 16.

### 4.5 Routines row

1. Sticky notes 164 × 64, gap 8, scrolling sideways; the third note peeks about 40 pt. At 375 pt wide the notes are 155 wide.
2. Edit mode: notes jiggle ±1.2°, out of phase; a minus badge on each; a ghost "New routine" note ends the row; Edit becomes Done.

### 4.6 Done fold, Move row, Show more

1. Done fold: its count counts tasks only.
2. Move row at the end of the day: "Move 4 tasks and 2 left over to tomorrow", `600 15/20 #8AB4FF`, minimum 48 tall.
3. "Show N more": 44 tall, `600 15 #8AB4FF`.

### 4.7 Swipe

Leading: Done, `#1F7A4D`, 170 wide. Trailing: Reschedule `#3A3F4A` and Delete `#FF453A`, 84 wide each. Past 60% of the row the action
fills it.

### 4.8 Routine preview (touch and hold a note, option A)

1. The ground dims to `rgba(6,8,13,.55)` with a 6 pt blur. The note grows to x 24–376, top 150.
2. Header `700 22/28`. Progress line "Step 3 of 4 · about 6 min left".
3. Steps on a 42 pt pitch, `500 17/22`, 16 pt marks. The current step is `700` on a 41 pt band (Butter band `#E3C058` on a Butter note).
4. Done button: 52 tall, radius 12, `#17191F` with the note's color as text, `700 17`.
5. Menu under it: 250 wide, top 521.5, radius 16, 44 pt rows: Skip step, Customize, Hide from Plan.

### 4.9 Customize a routine

A sheet: top 40, corners 32, grabber 36 × 5. The "When" group: Time (7:30 AM ›), Repeats (Weekdays ›), Show on Plan (a switch, 51 × 31,
on `#30C26B`). No part-of-day picker: a routine is not placed in a section.

### 4.10 Finished day

1. Today's notes at 176.5 wide, then the Done section (11 tasks in the sample).
2. Three columns of 112: Archivo `800 44/48` numbers, `600 13/16` words, dividers at .08 white — "4 routines · 45 min focus · 64 oz water".
3. Tomorrow: a 2 × 2 grid of notes (176.5 wide, gap 15), then two rows.

### 4.11 Large text and AX3

| | Large | AX3 |
|---|---|---|
| Row title | 21.5/27 | 28/34 |
| Meta | 17.5/22 | 22/28, stacked; the time moves under the title |
| Row minimum height | 60 | 72 |
| Checkbox | 24 | 28 |
| Section header | 22/28, 38 tall | 28/34, 42 tall |
| Pills | 40 tall | 48 tall, full width |
| Routine notes | 212 × 78, type 20/26 and 16/22, dots 10 | 368 × 96, type 26/32 and 21/28, dots 12; stacked, the first two, then "Show N more" |
| Band date title | not specified | not specified |

---

## 5. Track (layout A)

### 5.1 Band and order

1. Band 166. "Track" at top 56. An Edit pill (Done while editing).
2. Sentence at top 98, `17/24`; "So far today," in `700`, the facts bold with 15 pt icons: "So far today, 8 of 64 oz of water, 1,240
   steps and 2 habits left." The focus fact appears only when focus time is above 0. Empty: "Nothing to track yet."
3. The column starts at y 182. Sections in order: Today, Habits (with its legend at the right of the header), Routines today, Other days.
   24 above each section header; grid gap 12.

### 5.2 Water (lead card)

1. 368 × 112. Pill "+ 8 oz". Number 44/46 with the unit `600 15` text 2.
2. Goal line "of 64 oz · on pace" or "of 64 oz · 8 oz ahead". Pace runs from 7 AM to 9 PM; within 4 oz of pace it reads "on pace",
   otherwise the difference rounded to 8 oz.
3. Bar: 8 segments, gap 4, 8 tall, radius 2. Empty `#363B46`, logged `#3D7BFF`, just logged `#8AB4FF`.
4. At the goal: a cobalt check and "Goal reached".
5. The pace tick is drawn only in the widget, not on this card.

### 5.3 Steps and Focus (half cards)

1. Steps: 178 × 98. Number 28/34, "of 8,000". Bar 6 tall, radius 3, `#363B46` / `#3D7BFF`. Without Health access: "Needs Health access"
   and "Open Settings" in `#8AB4FF`.
2. Focus: "0 min", "of 60", a Start pill. No gauge on the Track card.
3. Focus gauge (Focus screen and widget): 60 ticks, every 5th longer. Lit `#3D7BFF`, counting `#8AB4FF`, unlit `#4B5263`; the start tick
   `#C9CED8` at 0 min. On the Focus screen it is 272 pt, ticks 11 and 17 long, stroke 3.2; in a widget 88 pt, ticks 5 and 8, stroke 2.
4. Focus screen: "Focusing" `600 13/16`; the task `700 24/30`; the center number Archivo 84/88; "min today" `15/20 #C9CED8`; "41 min left
   in this session" `17/22`; Pause and Done buttons 54 tall, radius 27.

### 5.4 Habit cards

1. Two side by side, 178 wide each, about 165 tall, padding 6 top, 0 sides, 12 bottom.
2. Row: padding 6 8 6 15.5. Title `16/20`. Meta "Habit · 0 of 3 sets" with a 6 pt `#8E95A3` dot. Chevron 7 × 12 opens the detail sheet.
3. Ring: open 20 pt, stroke 2.5, `#666D7C`. Done: a 22 pt `#5D6576` disc with a `#17191F` check; the title turns `#8E95A3` and is struck.
   Skipped: a `#5D6576` ring with a dash; meta "Habit · Skipped".
4. The month count sits at the right of the grid, stacked: "Dec" `600 12/16` text 2, "3 of 6" `700 17/20`, "days" `500 12/16`.
   There is no streak.

### 5.5 Habit grid

1. 6 weeks. Columns are weeks (Monday first), rows are Monday to Sunday.
2. Square 11, gap 3 (pitch 14), radius 2.42.
3. Row letters M, W, F: `600 9.5 #8E95A3`. No month labels in the half card.
4. Shades: done `#3D7BFF`, part `#3456A6`, none `#313641`. Skipped: a none square with a `#8E95A3` diagonal, stroke 1.22. Today, not yet
   done: inset 0.75 with a 1.5 `#C9CED8` stroke. Future days are not drawn.
5. Legend in the section header: `600 11/14` text 2 with 10 pt squares — None · Part · Done · Skipped.
6. Large text: one habit card per row, full width, 17 weeks with month labels (10 pt); the count at 21/26.
7. A habit started today: "Started today" and "One square a day".

### 5.6 Habit detail sheet

1. Sheet top 74, `#1E2128`, radius 32. One left edge at 16 for everything.
2. Title tile 44, radius 12, `#2C3140`. "Stretch" `700 22/28`. "Every day · 3 sets".
3. "December" `700 17/22` and "3 of 6 days" `600 15/20 #C9CED8`. Weekday letters `11/14`.
4. Month view: squares 47, gap 6.5, radius 6. Date `13`, `700` on done days and today. Date color on done `#FFFFFF`; on none and
   skipped `#C9CED8`. Future days: the date only, `#5D6576`. A skipped day: a short slash across one corner, stroke 2.2.
5. Legend with 12 pt squares: None · Part · Done · Skipped · Today.
6. History: "Last 25 weeks · days done each month", 25 weeks of 11 pt squares with a 3 pt gap; month counts `600 11/16 #C9CED8` on one
   baseline ("Jul 17 of 31" … "Nov 22 of 30").
7. Action: "Today · 0 of 3 sets" and "Log a set", 50 tall, radius 25, `#1A6BFA`, `700 17`.

### 5.7 Routines today and Other days

1. Routines today: notes 176.5 wide, gap 15, two a row (one a row, 368 wide, at Large). The header reads "2 left" while notes are
   unfinished.
2. Other days: notes for routines that are not on today, for example Mint "Weekly review", "Sundays · 3 steps".

### 5.8 Edit mode

Cards jiggle ±1.2°. Remove badge 24, `#5B606C`. A lifted card: scale 1.04, −2°, shadow `0 18 34 rgba(0,0,0,.55)`. Its slot: a dashed
1.5 pt line in `rgba(255,255,255,.32)`, radius 20.

### 5.9 Water detail sheet

Top 168. "8 oz" 44/50. A Week / Month switch. Bars: plain `#3A4150`, at goal `#3D7BFF`, today `#8AB4FF`; a 2 pt `#F3F5F9` goal line
labelled "Goal 64 oz"; "3 of the last 7 days at goal". Quick-add chips +8, +12, +16 oz, 44 tall. Month view squares 36, gap 5.

Large text on Track: cards are at least 136 tall; the metric type sizes at Large and AX3 are **not specified**.

---

## 6. Lists

### 6.1 Band and board B

1. Band 126: "Lists", the subtitle counts ("4 lists · 4 ideas"), Search at the left, Edit at the right. Collapsed band 112.
2. Two sections: Lists and Ideas, each ending in a "New list" / "New idea" tile (176 × 64).
3. One tile width, 176, in two columns (16 + 176 + 16 + 176 + 16). Masonry: each tile goes into the shorter column.
4. Empty board: "New list", "New idea" and the line "Or tell Slate: “Make me a grocery list.”" (`15/20` text 2, centered); band subtitle
   "No lists or ideas yet".
5. Edit: the band reads "Drag to move · tap to customize" with Done; tiles jiggle with a remove badge and a grip; a lifted tile leaves a
   dashed slot of its own height, radius 20.

### 6.2 Tile anatomy

1. Padding: 12 at the sides on a sticky note, 14 on a solid block. The title line starts 19.5 pt from the top.
2. Title: bold `17/22`, two lines at most, then "…". Nothing above it or beside it.
3. Count line under the title: 18 pt tall, `600 13/18 #3A3E48` ("7 left", "All 5 checked"). Ruled like every written line.
4. Items: `15/22` on a 24 pt pitch, each with its checkbox; up to 6 lines, then "+N more". When there is room and something is checked,
   the last line is "Last checked: Screws".
5. Foot padding 10.
6. Height = 19.5 + title (22 or 44) + 18 + 2.75 + 24 × lines + 10, at least 96, rounded to 0.5. The tile grows further only for a sticker
   (6.4).
7. Ideas: the same object. Second line: only what is useful ("Today", "4 steps", "Sat", "Thu", "Just now"). The note text `500 15/22`.
8. Checked items are struck through on tiles and in the open list.

### 6.3 The two styles

| | Sticky note | Solid block |
|---|---|---|
| Paper | the six note colors (section 3.2) | one deep tone, flat |
| Corner | 2 | 20 (continuous) |
| Strip, rules, lift | yes | none |
| Writing | ink `#17191F`, count `#3A3E48` | white; secondary at .88; white checkboxes. Butter uses dark ink |

Deep tones for blocks: Butter `#F2B705`, Apricot `#B8501A`, Blush `#B42D62`, Mint `#1E7A50`, Sky `#2F64B0`, Lilac `#6A4FBF`.

### 6.4 Stickers

1. Kinds: an emoji, an icon from the app's set (drawn in ink, stroke 2.1), or Slate in any mood (one Slate a tile). No container, no
   background. Emoji carry a small drop shadow `0 .6 .7 rgba(23,25,31,.28)`.
2. Up to 3 a tile. Size 20–56 pt on a tile. Turn −20° to 20°, snapping to 0 within 3°.
3. Each sticker is kept from its nearest corner (its offset from that corner), so it stays put when the tile changes height. The open
   list draws it from the same corner at 1.5× offset and size.
4. Clear zone: the title, the count line, each checkbox and the written part of each line. A sticker keeps 8 pt off the clear zone,
   10 pt off the tile's sides, 8 pt off the top and 6 pt off the foot.
5. Placement: the free spot nearest where it was put. If none fits, it shrinks (to 85%, then 72%, then 22 pt) before it is left off the
   board; it always stays on the open list.
6. Sticker before paper (board B): the first sticker must reach down to one of the last two written lines, so it sits beside or under
   the writing, never up by the title. If no line leaves room, the paper grows 2 pt at a time, up to 80 pt, until it fits.
7. On the board a sticker is never a button: taps go through it to the tile or the checkbox.
8. A new list gets one suggested sticker from its type, bottom right, 34 pt, turned −8°: Shopping 🛒, Packing 🧳, Medicine 💊,
   Chores 🧺, anything else 📝.

### 6.5 Open list

The note itself, 368 wide. Title `800 28/40` (AX3 36/46). Under it the count and the pin, `600 15/28`: "7 left · Pinned to Sat, Dec 12".
Rows 44 pt (60 at AX3), item type 17. An "Add item" row ends the list. A "Checked" section follows with "Uncheck all"; checked rows are
struck. When everything is checked: "Uncheck all to use it again". Padding 12 top, 16 sides, 24 bottom.

### 6.6 Customize sheet

1. Sheet top 48. Header: Cancel, "Customize" with the list's name under it, Done.
2. Stage: 330 tall on `#15171C`. The preview is the board tile at 1.5× (176 wide, as tall as its writing), centered (left 68).
3. Under the stage, a hint line: "Drag a sticker onto the note · 1 of 3". While a sticker is selected the line holds its actions instead:
   Turn, Bring to front, Copy, Remove (`600 13/16`, a 36 tall pill, radius 18, `#2C313B`; Remove in `#FF8A80`), with "Drag to move · pinch
   to resize · twist to turn".
4. Tray: Emoji · Icons · Slate tabs and a Search button; 24 items in 3 rows of 8, 44 pt cells, radius 10. Line under the tabs:
   "Suggested for this list" / "The app’s icons, drawn in ink on the tile" / "Slate, in any mood: one Slate a tile". Search opens every
   emoji ("Results for “plant”", Cancel). With a sticker selected the tray shows 2 rows so the action line fits.
5. Options group: Style (Sticky note / Solid block), Color (six swatches; deep tones when Solid block; corner 3 on a note swatch, 9 on a
   block swatch; a check on the chosen one), Width (Half / Full).
6. Selection: an outline around the turned sticker's box, a handle at each of its four corners, × (Remove sticker) outside the top-left
   corner, a turn knob on a stem below.
7. Dragging over the writing shows the clear zone as a faint ink wash (`rgba(23,25,31,.10)`, inset ring .22, radius 4) and a dashed ghost
   where it will land; release slides it there.
8. Removing (×, Remove, or dragging it off the note, where it dims and shows a red × badge): the hint line says "Sticker removed · Undo"
   for 5 s, inside the sheet. Undo puts it back with the same size and turn.

### 6.7 Customize without dragging

A panel for the selected sticker in which every move has a button ("No dragging needed: every move has a button"). When this panel
replaces the drag controls (always, or only with VoiceOver or another assistive setting on) is **not specified**.

1. Header "Slate sticker" with "2 of 3 stickers on this note".
2. Place: a 3 × 3 picker; the selected cell is the cell the sticker is really in.
3. Nudge: up, left, right, down. The nudge distance is **not specified**.
4. Size: − "30 pt" +. Turn: ↺ "6°" ↻. The step sizes are **not specified**.
5. "Remove sticker".
6. VoiceOver on a cell: "Bottom left. Selected. Button. The sticker is at the bottom left corner, clear of the writing. 7 of 9."

---

## 7. Inbox

### 7.1 Band

Band 126: "Inbox", the subtitle "Slate has a place for 6", Search at the left, Select at the right. Empty states: "All sorted" (no
Select) and "Nothing here yet". Section header "To sort 7" with "Accept all" (`600 13/20 #8AB4FF`) at its right.

### 7.2 Row

1. Rows sit on the ground, not in a card. Grid `20 / 1fr / auto`, gap 12, padding 3 16, minimum 48.
2. Leading mark: a 20 pt Slate tile for things said to Slate; an 18 pt mail, share or keyboard icon (`#AEB4C0`, stroke 1.75) otherwise.
3. Title `500 16/20`, up to 2 lines, at x 64. Meta `500 13/16` text 2: the label dot, then the source ("Personal · Said to Slate").
   The time `13/16` text 2, right edge 368.
4. Suggestion chip: 28 tall, radius 16, padding 0 14 0 12, `600 14 #E9ECF2`, an inset 1.5 ring `rgba(255,255,255,.22)`, a 14 pt icon, and a
   chevron part behind a divider. Tapping the chip accepts; the chevron changes it.
5. Reason after the chip: `500 13 #8E95A3` — "You said “this week”", "Lightest weekday", "Due Friday", "Matches an idea", "Sounds like
   groceries".
6. Notify line, when a reminder needs a time: "Pick a time to be notified", `600 13 #F3F5F9`, a 13 pt bell.
7. Separators 1 px `#2A2D35` from x 48. Row heights in the sample: 78 and 120.2. Seven whole rows fit above the bar.

### 7.3 Actions

1. Accept: the toast "Pay the printer’s invoice → Fri, Dec 11 | Undo".
2. Change: a "Put it on" sheet, top 210, with A day, A list, Ideas.
3. Delete: a toast with Undo. Swipe: Pick a day `#3A3F4A`, Delete `#FF453A`, 92 wide each.
4. Item sheet (tap a row): top 150; the text `600 22/28`; a week strip with the chosen day in `#1A6BFA`; Kind, Label and Notify rows;
   "Add to Wednesday" (filled) and "Save as an idea" (outlined).
5. Select: the band shows Cancel and All, "2 selected". 20 pt circles in the mark slot; selected `#1A6BFA` with a white check. A 360 wide
   action bar takes the tab bar's place: Accept (`#9EC1FF`), Today, Pick a day, Idea, Delete.

### 7.4 Inbox zero

A pleased Slate, 84 pt, at top 246. "Nothing to sort" `700 17/22`. "Everything has a place." Then "Sorted 7 today · 4 to Plan · 1 to
Groceries · 2 ideas", `600 13/18 #8E95A3` with the places as `#8AB4FF` links.

### 7.5 Large text

AX3: title 28/34; meta 22/28, stacked; reason 22/28 at about x 72. The chip's height at AX3 is not confirmed (the frames disagree between
28 and 48 pt). The Large (not AX3) layout of Inbox is **not specified**.

---

## 8. Widgets and system appearances

1. Sizes on the 400 pt reference phone: small 154 × 154, medium 338 × 154, large 338 × 342. Corner 22, no lift. On a device use the system
   widget sizes; widget edges line up with the app icon grid (icons 62 pt, a 92 pt pitch).
2. Widgets draw the same tiles as the board: sticky notes and solid blocks, title first, the count under it, stickers placed by the same
   rules. A large Groceries widget sets its writing larger so the list fills it; checked items are struck at the end.
3. Tinted appearance: the tile is `rgba(26,46,104,.78)` over a blur; text `#B4CAFF`, secondary `#7F9BE0`.
4. Clear appearance: `rgba(255,255,255,.035)` over a blur; secondary text `rgba(255,255,255,.72)`.
5. In Tinted and Clear, emoji stickers turn greyscale; Slate's sticker keeps his full cobalt (full-color accented rendering).
6. App icon: in Tinted, Slate is drawn as a mono mark, `#A9C1FA` on the tint, `#F3F5F9` on Clear.
7. Lock Screen: a rectangular widget ("Groceries 7 left"), a circular ring ("2/4 reset", a routine's steps), and a mono Slate. The Lock
   Screen widget sizes are **not specified**.
8. The widget gallery label is "Daysera".
9. Water widget: the bar with the pace tick (section 5.2). Focus widget: the 88 pt gauge.

---

## 9. Talking to Slate

### 9.1 Sheet and controls

1. Sheet `#1E2128`, radius 32, a top hairline at .08 white. The ground dims to `rgba(6,8,13,.72)`.
2. Slate rides on the sheet's top edge at 80 pt (his top 40 above the edge).
3. Sheets that fit their content have 110 pt of bottom padding for the bar.
4. Bottom bar: 16 from the sides, 34 from the bottom, 56 tall, gap 12. × is 44 pt on `rgba(255,255,255,.10)` with the label "Close"
   (`600 11/13` text 2). Type is 44 pt. Done is 56 tall, radius 28, `700 17/22` on `#1A6BFA` with an 18 pt check. The bar's center line is
   about y 808. Controls keep a 16 pt inset; reading text keeps 24.

### 9.2 Transcript, chips and the level meter

1. Transcript `600 22/30`. Filler words `#6F7686`. Understood words: white with a 2 pt `#2F6BFF` underline.
2. Status line `600 13/16` text 2.
3. Chips (the things Slate heard): 32 tall, radius 16, `600 13`, an inset 1.5 ring at .24. A chip still forming: opacity .55, ring
   `rgba(138,180,255,.6)`, scale .94.
4. Level meter: 33 bars, 4 wide, gap 4, `#5B8CFF`, in a 32 tall row, 48 below the transcript. Bar height = 7 + (h / 56) × 23 × level,
   where h is the bar's own shape value (8–56). At level 1.0 the bars run 10.3–30 pt; at 0.4, 8.3–16.2.

### 9.3 The beats

| Beat | Sheet top | What shows |
|---|---|---|
| Tap Slate | — | He squashes to 1.06 × 0.9, then the sheet rises from his corner |
| Open | 572 | A large meter (8–56 pt bars); "Say what’s on your mind" `700 20/26`; an example line `15/20` |
| Listening, loud | fits content | Meter at level 1.0 |
| Listening, quiet | fits content | Meter at level 0.4 |
| Thinking | fits content | "Sorting 4 things…" |
| Review | 404 | "Ready to add 4", "Tap any row to change where it goes", "What you said ▾"; × 50, mic 50, "Add 4" 50 tall |
| Change a place | — | Popover at top 372, `#2C3039`, radius 16: "Put them on", Groceries ✓, Hardware store, New list…, Make them tasks, Save as an idea |
| Landed on Plan | — | Receipt toast "Added 4 · Call Mom → Tonight │ Undo │ View" |
| Undo | — | "Undone · nothing was added" |

The sheet tops above are the layout values; the frames draw the Open and Review sheets 11.25 pt lower (583.25 and 415.25). Which is
intended is open (section 12).

### 9.4 Side paths

1. Typed: sheet top 270; a field with radius 16 on `#2A2E37`, `17/24`; × Close and a mic labelled Speak; primary "Add to Thursday"; the
   keyboard is 291 tall.
2. One question: "One question" / "Which Thursday?" with answer chips 44 tall, radius 22.

| Error | Sheet top | Slate | Title | Primary |
|---|---|---|---|---|
| Nothing heard | 630 | apologetic | "I didn’t catch that" | Try again |
| Microphone off | 630 | apologetic | "The microphone is off" | Open Settings |
| Offline | 600 | sleepy | "No connection" | Keep it (× reads Discard) |

Error sheets are 226 tall (256 with "What you said"). The bottom bar keeps × and Type; the way on takes Done's place.

3. From the Lock Screen (hold the Action button): Dynamic Island compact 180 × 40, expanded 168 tall with radius 44; the Live Activity card
   at top 560, radius 24; then review, a notification and Plan, all as the system draws them.

### 9.5 Slate's states

| State | Look and timing |
|---|---|
| Idle | Breathing 1.00 → 1.02 → 1.00 every 4 s; lean −3° on the bar |
| Blink | 120 ms, every 5–9 s (see section 12) |
| Glance | 400 ms, now and then |
| Noticing | Eyes turn toward what changed |
| Listening (quiet, loud) | Follows the level |
| Thinking (three frames) | Eyes move between three positions |
| Sorting | Eyes follow each place as it flies to its tab |
| Pleased | Eyes as arcs, a 1.04 hop, 300 ms |
| Unsure | Used by the one-question path |
| Apologetic | Eyes narrow, a 6 pt head shake, 2 swings |
| Sleepy | Lids at .22, a slow 6 s breath |

Slate's look options (none applied): today's (a 72-segment body, a radial gloss); A (smooth corners, a made finish, eyes 4% larger);
B (a 3-unit base in `#0436A6`, the face centered and 10% larger, an ink smile); C (A's body with a 1-unit base, B's face, the lean only
when idle, moods shown in the eyes).

---

## 10. Motion

Reduce Motion rule: whatever moves becomes a 150 ms cross-fade or appears at once. Haptics are kept. Springs are written
`spring(response, damping)`.

| Motion | Trigger | What moves | Duration | Curve | Haptic | Reduce Motion |
|---|---|---|---|---|---|---|
| Switch tab | Tap a tab | The selection pill slides; the icon fills; the page cross-fades | 240 ms | spring(0.24, 0.9) | `.selection` | Pill jumps; 150 ms cross-fade |
| Change day | Tap a day in the week strip | The white day tile slides; the sentence cross-fades; the day's rows slide in 24 pt from that side | 280 ms | spring(0.28, 0.9) · ease-out | `.selection` | Tile jumps; 150 ms cross-fade |
| Fold a section | Tap a part-of-day header | Rows fade (120 ms) and close up; the chevron turns 90°; what follows rises | 260 ms | spring(0.30, 1.0) | none | Instant height; 150 ms fade |
| Check a task | Tap a box | Press, fill and pop, the strike, 4 flat dots, the count rolls, the toast rises | 0–850 ms | spring(0.28, 0.55) pop · ease-out strike | `.impact(.light)` at 90 ms | 150 ms cross-fade, no scale |
| The last task of the day | The last open box | The same; the band answers; Done rolls | 0–900 ms | as Check · 300 ms cross-fade | `.success` (once a day) | 150 ms cross-fade; haptic kept |
| Left over → today | Tap Move to today | The Left over header folds away, the band's count rolls, the toast rises | 420 ms | spring(0.35, 0.85) | `.impact(.light)` | 150 ms fade |
| Reschedule | Reschedule on a row | The sheet rises; a choice slides the row out to the right; the toast names the day | 300 + 250 ms | spring(0.35, 1.0) · ease-in 220 ms | `.impact(.light)` on the choice | Sheet and row cross-fade 150 ms |
| Swipe a row | Drag a row sideways | The row follows the finger 1:1; actions reveal; past 60% the action fills the row | follows the finger | release: spring(0.30, 0.8) | `.impact(.medium)` at 60% | Tracks the finger; no overshoot |
| Routine note ↔ preview | Touch and hold a note | The note presses flat (0.98×, shadow 9 → 1 pt, 120 ms), then grows into the preview; the blur and the menu come in; back on Done it shrinks onto the note | 650 + 200 ms · back 280 ms | spring(0.40, 0.85) · ease-out | `.impact(.medium)` at 500 ms | 150 ms cross-fade, no growth |
| Tick a step in the preview | Tap a step | The mark fills, the strike draws, the band moves to the next step, the dots fill | 180 + 220 ms | ease-out · spring(0.25, 0.9) | `.impact(.light)` | 150 ms cross-fade |
| A routine note is finished | The last step ticked | The note presses flat (120 ms); the ink check draws left to right (220 ms); the strike follows (Done A); the note lifts back (180 ms) and slides to the end of the row | 520 ms | ease-out · spring(0.30, 0.85) for the slide | `.impact(.light)` as the check lands | Check, strike and new order cross-fade 150 ms |
| Open a list | Tap a list tile | The tile grows into the list page; back: it shrinks into its place | 380 ms · back 320 ms | spring(0.38, 0.9) | none | 150 ms cross-fade |
| Check a list item, it settles | Tap a box in a list | The same check; 1.5 s after the toast it slides into Checked | 850 ms · 350 ms | as Check · ease-in-out | `.impact(.light)` | 150 ms fade into Checked |
| Sort an Inbox item | Tap a suggestion | The row lifts and flies to its tab; the tab bumps; the gap closes; the count rolls; the last one shows All sorted | 320 + 260 ms | ease-in · spring(0.25, 0.6) | `.impact(.light)`; Inbox zero `.success` | Fade out 150 ms; no flight |
| Log water | Tap + 8 oz | A copy arcs to the number; it rolls; the bar extends | 900 ms | ease-in-out · spring(0.30, 1.0) | `.impact(.light)` | 150 ms cross-fade |
| Tick a habit | Tap a habit ring | The ring fills a step; today's square fills to match | 420 ms | spring(0.28, 0.7) · ease-out 240 ms | `.impact(.light)` | 150 ms cross-fade |
| Start Focus · the gauge counts | Tap Start · open Track | The card grows into the Focus screen; ticks light one by one as the number counts up | 380 ms · up to 600 ms | spring(0.38, 0.9) · decelerating | `.impact(.medium)` on Start | Value shown at once; no count-up |
| Toast in and out, Undo | Any change with Undo | Rises 8 pt as it fades in; stays 5 s; falls 8 pt as it fades; Undo reverses the change | 200 / 250 ms · 5 s | ease-out · ease-in | none; `.light` on Undo | 150 ms fade, no rise |
| Numbers change | Any count | Only the digits that change roll | 400 ms | ease-out | none | 150 ms cross-fade |
| Pull to search | Pull the page down | The search field grows out of the band; past 64 pt it locks; release opens search | follows the finger · 300 ms | spring(0.30, 1.0) | `.impact(.light)` at 64 pt | The field fades in 150 ms |
| Slate rises from the bar | Tap or hold Slate | He squashes, the sheet rises from his corner, he hops onto its edge and listens | 90 + 380 ms | ease-out · spring(0.35, 0.8) | `.impact(.soft)` | The sheet fades in 150 ms with him on it |
| Talk to done | Hold Slate, speak, Done, Add | Listening, understood words underlined, chips form, thinking, review, the places fly, Plan | about 9.5 s (the speech) | as each step | `.soft`; `.success` on Add | Every step a 150 ms fade |
| Slate sorts into the tabs | Add 4 | The sheet drops; each place flies to its tab; his eyes follow each one; tabs bump; counts roll | 0–1000 ms | ease-in-out 380 ms each · spring | `.success` on release | The sheet fades 150 ms; the receipt names the places |
| Slate from the Lock Screen | Hold the Action button | Island, Live Activity, review, notification, Plan | as the system | system | system | system |
| Drag to reorder | Touch and hold a list tile or a Track card, then drag | It peels up (1.04×, a 2° tilt, the lower-edge shadow deepens to 14 pt); the others jiggle and slide aside; a dashed slot shows where it lands; release presses it into the slot | lift 200 ms · follows the finger · drop 300 ms | spring(0.30, 0.85) · neighbours spring(0.35, 1.0) | `.impact(.medium)` on lift · `.selection` per slot · `.light` on drop | Drawn flat: no lift, tilt or jiggle; slot and drop cross-fade 150 ms |
| Routines Edit mode | Edit on the Routines row | The notes jiggle 1.2°, out of phase; a minus fades in on each; Edit becomes Done; the ghost New routine note fades in | 250 ms in · 260 ms jiggle loop · 200 ms out | ease-out · ease-in-out loop | `.selection` | No jiggle: badges and New routine cross-fade 150 ms |
| Inbox Select · Accept all | Select · Accept all | Circles slide into the mark slot; the action bar replaces the tab bar. Accept all: rows leave top to bottom, 40 ms apart; then All sorted | 280 ms · 260 ms + 40 ms a row | spring(0.30, 1.0) · ease-in | `.selection` on Select · `.success` at Inbox zero | Circles and bar cross-fade 150 ms; rows fade out together |
| Uncheck all | Uncheck all on a list | Each checked item loses its strike and slides back to its old place, 30 ms apart; Checked folds away | 350 ms + 30 ms an item | spring(0.35, 0.9) | `.impact(.light)` | Items cross-fade into the list, 150 ms |
| Sheets open and close | Customize, Reschedule, Settings, the date picker | The system sheet rises over a dimming ground; drag down or Done closes it | system | system sheet presentation | none | System: the sheet cross-fades |
| Slate at rest | While he sits by the bar | Breathing (1.00 → 1.02 → 1.00); a blink every 5–9 s; now and then a glance aside | breath 4 s · blink 120 ms · glance 400 ms | ease-in-out | none | Still: no breathing or glances; expressions change by a 150 ms cross-fade |
| Slate cannot help | No network · microphone off · nothing heard | The sheet settles to its content; Slate turns apologetic (a 6 pt head shake, 2 swings); the sentence cross-fades in; the bar offers the way on where Done was | shake 300 ms · message 200 ms | spring(0.30, 0.5) · ease-out | `.warning` (once) | No shake or resize; sheet and sentence cross-fade 150 ms |

Sticker motions (Customize):

| Motion | What moves | Duration and curve | Haptic | Reduce Motion |
|---|---|---|---|---|
| Place | Hold or drag from the tray: it lifts 1.12× with a dark shadow and follows the finger; on release it presses in (0.94×, then 1.0) and stays selected | lift 120 ms spring(0.3, 0.8) · stick 220 ms spring(0.35, 0.65) | light, on release | No lift or spring: it fades in where it lands; the drag still follows the finger |
| Move | Follows the finger 1:1; pinch and twist follow the fingers; over the writing a dashed outline shows the free spot; release slides it there with no bounce | 200 ms spring(0.3, 0.85) | light, when the turn snaps to 0° | Fades out and in at the free spot |
| Remove | Shrinks to 0.7 and fades | 180 ms ease-in | light | 150 ms fade; Undo the same |

Check-a-task detail: press 0–90 ms to scale 0.92; fill 90–330 ms spring(0.28, 0.55); the strike runs to the end of the title (it stops
8 pt before the time); 4 flat dots; the mark settles to grey `#5D6576` at 850–1100 ms; numbers roll 400 ms.

---

## 11. Accessibility

### 11.1 Large text

1. Plan's sizes are in section 4.11; the Plan band at Large and AX3 is 208 tall with no week strip, and the Next line grows to 19/26 and
   23/28.
2. AX3 layouts stack meta under the title, move times under the title, and make pills full width.
3. Track at Large: habit cards full width with 17 weeks and month labels; notes one a row.
4. Lists: the open list at AX3 uses 60 pt rows and a 36/46 title.
5. Tab bar labels do not scale.
6. Not specified: Track metric sizes at Large and AX3, Inbox at Large, the Plan band date title at Large.

### 11.2 VoiceOver

1. Slate in the bar: "Talk to Slate". In the sheet: Close, Discard (offline only), Type, Speak, "Listening level", "Stop".
2. Inbox source: "Said to Slate".
3. Routine notes: the name, line 2 and the state word (Done, Missed, Skipped) are read; the marks are not the only signal.
4. Sticker picker: "Bottom left. Selected. Button. The sticker is at the bottom left corner, clear of the writing. 7 of 9."
   The sticker selection's × is "Remove sticker"; its knob is "Turn".
5. Placing a sticker has a path with no dragging (section 6.7).
6. Minimum touch target 44 pt.

### 11.3 Reduce Motion

Section 10: every motion has its Reduce Motion version; haptics are kept.

### 11.4 Reduce Transparency

Tab bar and glass controls turn solid `#2B2F38`. The bottom edge drops its blurs and eases the ground to solid from y 789 (section 2.6).
Widgets in Tinted and Clear follow the system.

### 11.5 Increase Contrast

Text 2 `#C9CED8`, text 3 `#AEB4C0`, hairlines `#3A3F4A`, checkbox stroke `#A3AAB8`, habit ring `#8A91A0`, band `#0D4BCB` → `#0A44BA`,
glass `rgba(43,47,56,.96)` with no blur, tab labels white, next block `#253452` with a 2 pt `#5B8CFF` border.

### 11.6 Without color

Every state is also told by a shape or a word: checked boxes are struck, note states carry words and distinct marks (section 3.3),
skipped habit squares carry a diagonal, a skipped day in the month view a corner slash, and the selected tab is filled as well as tinted.

---

## 12. Open items and status

### 12.1 Status

1. Plan, Track, Inbox and the Slate flow passed an independent design review at rounds 62 to 64.
2. Lists and Widgets were below the bar at round 64. Their round 65 fixes (sections 6 and 8) have **not** been independently reviewed.
3. Slate's look (today, A, B or C) is not chosen, and none is applied.
4. **Nothing in this spec is built in the app yet.**
5. Liquid Glass, every motion, the haptics and the system font must be checked on a real device. The frames use Inter and Archivo; whether
   the app uses them or the system font is not decided here, and every size in this spec should be checked against the font the app ships.
6. The frames were checked by automated layout checks (positions, overlaps, clear zones, the edge rule). Those checks are not part of this
   repository.

### 12.2 Open questions

| # | Question |
|---|---|
| 1 | The color that means "done". Today checked boxes and done habit rings are a neutral grey (`#5D6576`) while finished routine notes keep their paper color (Done A). Whether done should stay grey or take a color is open. |
| 2 | Slate's look: today, A, B or C. |
| 3 | Slate's blink interval: the motion table says every 5–9 s; an earlier state note says 3–6 s. |
| 4 | The Slate sheet tops: the layout values (572, 404) or the drawn positions 11.25 pt lower. |
| 5 | The Review beat's × and mic have no visible labels; the Close label is shown elsewhere. Add labels or keep them icon-only? |
| 6 | The one-question beat still draws the older level meter. |
| 7 | On "Landed on Plan" the Slate in the bar is drawn idle; should he be pleased for the beat? |
| 8 | Offline: the × reads "Discard" while the primary is "Keep it". Confirm the wording. |
| 9 | Slate's sticker keeps its cobalt in Tinted and Clear widgets (designer's choice). Confirm with the owner and on a device. |
| 10 | The Customize preview stays at 1.5× on every phone width; check on a 375 pt phone. |
| 11 | At the rest frame of "Move a sticker", the selection × overlaps the word "Plasters" on the sample list. |
| 12 | Inbox chip height at AX3: 28 or 48 pt. |
| 13 | US English in the frames: the Customize sheet says "Colour" and the position picker "Top centre", "Centre", "Bottom centre"; the app should say "Color", "Top center", "Center", "Bottom center". |

### 12.3 Not specified

The time-of-day boundaries for the greeting · the Plan band date title at Large · Track metric type sizes at Large and AX3 · the Inbox
Large layout · pressed and highlighted fills for rows, chips and tiles · the nudge distance and the size and turn step sizes in the
no-drag panel, and when that panel shows · Lock Screen widget sizes.
