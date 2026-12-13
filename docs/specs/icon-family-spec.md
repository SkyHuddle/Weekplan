# Daysera icon family: spec (round 32, December 8, 2026)

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. The rendered icons and their sources are not in the repository: the page (`icon-family.html`), the assets, the Blender scene and the owner's reference images stay in the design working folder; see [the specs index](index.md). Section 8 replaces earlier decisions (green done marks instead of cobalt ticks, purple retired for events), which conflicts with the cobalt-tick and kind-colour rules in [`../../AGENTS.md`](../../AGENTS.md) and [`../decisions.md`](../decisions.md); ask the owner before building from it.


The decided set. The page is `icon-family.html` next to this file; the assets are in
`Daysera icons/final/` in the design working folder (see its README).

## 1. Style

One style for every pictorial icon: soft, softly lit, dimensional, like the owner's calendar, stopwatch and shoe images.
Soft rounded masses, matte surfaces, light from the upper left (Slate is the reference), a darker lower edge, two or three tones,
no outlines, no glow.

- Rendered in Blender 5.2.4 (Cycles, OptiX), original geometry: the task coin, the routine arrows, the habits sprout (green and pale),
  the Inbox tray, the Ideas note, the water drop. Scene: `tools/blender/soft.py`.
- The owner's images, cleaned: the calendar page (red band), the stopwatch (face cleaned), the shoe (S6, S7).
- Rendered glass (round 29) for large water moments.
- Vectors: the done mark (CK3), the to-do mark, the small water glass, the mug and the bottle.

Not in this style, on purpose: the tab bar icons (bold monochrome template glyphs), the system glyphs (chevrons, plus, search, gear,
close), the outline marks inside text rows (the overlap mark, the free-stretch mark, the clock for times of day). Slate is unchanged.

## 2. Sizes

| Use | Size | Notes |
|---|---|---|
| Greeting, summary sentences, Inbox and Ideas headers | 22 px in the mock = 27.5 pt, sized in em with the text | Grows with Dynamic Type |
| Four-up strip | 22 px (27.5 pt); the shoe 36 pt wide | |
| Event rows, all-day line, brief lines | 15 to 17 px in the mock (19 to 21 pt) | |
| Folded summaries, week cards, tokens | 13 to 17 px (16 to 21 pt) | |
| Sheets and widgets | 20 to 30 pt; large moments 64 pt and up | |

Exports: 16, 22 and 64 pt at @1x, @2x, @3x for the rendered and owner icons; SVG on the 24 grid for the vectors.

## 3. The done and to-do marks

- **To do:** an empty rounded square, white at 55%, 1.8 stroke on the 24 grid (18 px in a 20 px slot in the mock), corner 4.4.
- **Done:** CK3, a green rounded square with a white tick: `#22A447` under the tick (white 3.25:1), a lit top `#62DC84` that stays above
  the tick, a lower edge `#0D6A2E`. Corner radius 0.28 of the width.
- **16 pt and below:** `done-mark-16.svg` (no lip, no tick shadow).
- **Motion** (motion-spec section 1, numbers unchanged): press 0.97 and the box 0.9; fill grows from half size (Tap); the tick draws
  from its short leg (0.2 s, after 0.05 s); title to 48% and the strikethrough draws in (0.2 s, after 0.08 s). Reduce Motion: opacity only.
- Used for: tasks in the list, Done today, routine steps (the timeline's nodes and rail turn green), habits, the widget, Slate's result
  rows, the celebration's last tick.

## 4. The calendar date rule (assumed reading)

The owner asked for "month and day" and agreed to the size rule; this is the reading applied, marked as assumed.

- Next to a count (the greeting, folded summaries, week cards, tokens, event rows, the brief): a **blank page** at every size.
- Standing alone, **20 to 39 pt**: the **day only**, Archivo Extra Bold wide, ink `#10131C`, 0.574 of the icon (two-digit days 86%).
- Standing alone, **40 pt and up**: **month and day**: the month in SF Pro heavy, white capitals, 0.213 of the icon, centred in the band;
  the day at 0.515. Long local abbreviations shrink to fit the band and drop out below 0.16 of the icon.
- **Below 20 pt:** blank.
- **Which date:** today's date where it stands alone. If it is ever dated in the greeting: the day on screen.
- **Red:** the band is the owner's red (`#F62D4B`). Overdue stays red text only (`#FF453A`). The calendar never sits touching red
  overdue text: in the greeting the overdue phrase comes last, after "N events and"; an event row never carries an overdue label.

## 5. Live parts the app draws

- Calendar: the date (section 4).
- Stopwatch: a wedge from 12 o'clock, `#1F6FF8`, hub `#0A4FD0`, on the blank face (geometry in the README). Today's share of the
  focus goal, or of the running session. No goal: no wedge. Focus only; never for time of day or events.
- Habits: the green sprout revealed from the bottom over the pale one (42%) by the share of today's habits done; all done adds the
  done mark at 45% at the lower right.
- Water: the level in the small glass (top of water at y = 19.0 − 15.2 × share on the 24 grid); the large glass fills its cavity.
  The pace mark is a white dashed line at the expected level.
- Steps: the shoe never fills. The steps sheet shows a neutral light bar `#DCE3EE` on `#2A2A2E`, with the pace mark as a white dashed
  tick on the bar.

## 6. Colour

| Colour | Values | Means |
|---|---|---|
| Orange | `#FFA51F` (coin) | Tasks: the task count icon |
| Green | `#34C759` rendered; `#22A447` under the done tick | Routines, habits, and done |
| Red | `#FF453A` text; `#F62D4B` band | Overdue (text only); the calendar page's band |
| Purple | `#BF5AF2` | Retired: nothing uses it |
| Cobalt | `#085FF6` | Brand, actions, Slate, focus |
| Aqua | `#3DB8F5`, light `#9BE7FF`, deep `#1C7FC0` | Water |
| The shoe's palette | charcoal, white, cobalt accents | Steps (the shoe only) |
| Neutral light | `#DCE3EE` on `#2A2A2E` | The steps bar and week dots |
| White and pale cobalt | `#F4F7FC`, `#8DB6FF`, `#A9CBFF` | Inbox and Ideas |

## 7. Small-size simplifications

- Calendar: blank below 20 pt; no month below 40 pt.
- Done mark: the 16 pt version.
- Stopwatch: the blank face has no ticks to lose; below 14 px the wedge alone carries it.
- Shoe: S7 (flattened from the owner's image) in the strip and rows; S6 from about 72 pt wide.
- Rendered icons: one render, resampled; no separate small drawing.

## 8. What this replaces in earlier specs

| Before | Now | Earlier spec |
|---|---|---|
| Cobalt done tick (a filled cobalt circle) | The green rounded square, CK3 | motion-spec section 1; task-spec |
| The to-do circle | An empty rounded square | task-spec; Today frames |
| Routine timeline rail and finished steps in cobalt | Green, like the routine bar on Today | motion-spec section 2 (G2) |
| Events purple, the drawn calendar page | The owner's red-banded page, the date by the rule above; purple retired | greeting icons (NB6); calendar-week-spec |
| Steps in sand: the drawn sneaker that fills | The owner's shoe (S6, S7) and a neutral light bar | essentials-spec (C3, P2) |
| The focus dial | The owner's stopwatch with a live wedge | habits-focus-spec |
| The flat-lit drawn coin, arrows, sprout, tray, note, glass and drop (NB6 and essentials icons) | Soft rendered icons; a drawn small glass that echoes the rendered glass | greeting icons; essentials-spec; habits-focus-spec |

## 9. Known limits

- The Blender icons are cleaner and more geometric than the owner's images (simple bevelled shapes, flat arrowheads); at 22 pt the
  difference is small, at 64 pt it shows.
- The pale sprout reads as a ghost of the green one.
- The small glass, mug and bottle are vectors and look a little flatter than the rendered icons beside them.
- Not checked on an iPhone or in an Xcode asset catalog; the live parts are drawn in SVG in the mocks, not in SwiftUI.
