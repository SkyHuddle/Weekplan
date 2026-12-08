# Daysera Essentials: hand-off (draft, rules first)

> Copied into the repository on 8 December 2026 while it was still a draft: only the strip rules were written, and the owner has not decided them. No frames are kept yet. The latest version, its drawings and tools are in the design working folder; see [the specs index](index.md).


Status: the strip rules below are written first so other Release 2 work (habits, focus) can follow them. The rest of this file is filled in when the drawings are verified.

## 1. The essentials strip: rules for every tracker

Mock units: the drawings are at 0.8 of the phone, so 1 pt = 0.8 px. Values are given in pt with the mock px in brackets.

| Rule | Value |
|---|---|
| Where | Today only, between the week strip and the first card. No container: it sits on the page like the week strip. Off until the user turns a tracker on. Never on another day. |
| Slot | One row, 44 pt (35 px) tall. 5 pt (4 px) under the week strip box, 15 pt (12 px) above the first card. |
| Item | One button per tracker, 44 pt tall: an icon at left, then a two-line text block. Items sit in one centred group. |
| Icon | 27.5 pt (22 px) on a 24 grid, no background shape. Drawn as an object that fills to show progress: a clear body (white at 16%), a white outline (78%, 1.4 to 1.5 on the grid), the fill in the tracker's own colour with a lighter top. Water: a tumbler that fills bottom to top. Steps: a sneaker that fills heel to toe. At the goal the object is full and carries a small tick. |
| Value | Line 1: 17 pt semibold white, tabular figures. Counts read "5 of 8"; steps read "5,200". |
| Caption | Line 2: 13 pt regular, 62% white. Water "glasses"; steps always its "as of" time ("as of 2:10 PM"); "No data yet" when Health returns nothing. A caption never repeats the value. |
| Colour | Each tracker's icon fill has its own hue. Taken: orange (tasks), green (routines), purple (events), red (overdue), cobalt (brand and actions), aqua (water), sand (steps). New trackers pick a hue outside these, or white. Text is never coloured. |
| Count | 1 to 4 items. With 1 to 3, 18 pt gaps and full captions. With 4, 8 pt gaps and short captions ("as of 2:10"). A fifth cannot be added: Settings says "The strip holds four. Turn one off first." |
| Tap | Water: tap adds one serving (with a receipt and Undo); touch and hold opens the sizes popover. Steps: tap opens the steps sheet. A tracker may act on tap only if the action is small and undoable; otherwise tap opens its sheet. |
| Scrolled | The strip scrolls away with the greeting and the week strip. Nothing is added to the solid cobalt band. |
| Order | Set in Settings, Essentials (drag). Default order: water, steps, then others in the order they were turned on. |
