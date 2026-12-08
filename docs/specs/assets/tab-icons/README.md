# Weekplan tab icons: X3 (decided)

> Design source, copied into the repository on 8 December 2026. The app already ships these as `TabPlan`, `TabIdeas`, `TabInbox` and their `Fill` variants in `Weekplan/Assets.xcassets`.

Three custom symbols for the tab bar, each in two states.

| Tab | Not selected | Selected | VoiceOver label |
|---|---|---|---|
| Plan | `weekplan.plan.svg` | `weekplan.plan.fill.svg` | "Plan" |
| Ideas | `weekplan.ideas.svg` | `weekplan.ideas.fill.svg` | "Ideas" |
| Inbox | `weekplan.inbox.svg` | `weekplan.inbox.fill.svg` | "Inbox" |

The files in this folder are drawn with strokes, and with masks for the cuts. The same six, with every stroke converted to a filled shape and every cut merged into one compound path (fill rule even-odd), are in `../final-outlined/`. Use those for import.

## Grid and drawing

- 24 × 24 pt grid. All three share one ink box, from 2.625 to 21.375 on both axes (18.75 pt), so they have the same optical size.
- One stroke: **2.25 pt**, round caps, round joins.
- One outer shape: a soft square, the superellipse |x/8.25|^5 + |y/8.25|^5 = 1 around (12, 12), on the stroke's centre line.
  - Plan is that square.
  - Ideas is that square with the bottom-right corner folded: a 6.1 pt diagonal and a 2.0 pt inner radius on the fold.
  - Inbox uses the square's lower half under a soft trapezoid (side slope 2.7 in 7, top corners about 1.6 pt). The rim is at y 12.4, and the notch is 7.2 pt wide and 2.5 pt deep.
- Inner details:
  - Plan's rows and the note's lines sit on the same two lines, y 9.35 and 14.65.
  - Plan's dots are 1.3 pt radius at x 8.5; its lines start at x 11.85.
  - The note's lines start at x 8.5.

## Not selected and selected

- **Not selected:** an outline with one solid part. Plan's two row dots, the note's folded corner, the tray's well.
- **Selected:** the whole shape filled, with the inner details cut out at a 2.0 pt cut width. Plan's dots and lines, the note's fold and lines, and the tray's notch are cut.

## Tap motion

The fill grows out of the part that is already solid. Tokens are from [`motion-spec.md`](../../motion-spec.md).

- **Plan:** grows from its row dots. Scale 0.5 to 1 with opacity, on Tap (`.snappy(duration: 0.3)`).
- **Ideas:** grows from the folded corner, the same way.
- **Inbox:** the fill rises from the well to the rim, on Tap.
- The selection capsule moves on Glide (`.snappy(duration: 0.46)`). The tab you leave clears on Out (0.14 s ease-in). There is no bounce.
- **Reduce Motion:** a 0.25 s cross-fade (Reduced).

## Accessibility

- VoiceOver labels stay "Plan", "Ideas" and "Inbox", with the selected trait. The icons are decorative.
- **Large Content Viewer:** use `Label(title, image: glyph)` in place of `Label(title, systemImage: glyph)`.
- **Dynamic Type:** symbols made from the SF Symbols template scale with `.font(.body)` like system symbols. The existing cap at xxxLarge still applies.

## SF Symbol fallbacks

These names are checked against the SF Symbols 7 catalogue (iOS 26). The shapes described are from memory.

- **Plan:** `list.bullet.rectangle` / `list.bullet.rectangle.fill`. Square corners, three rows.
- **Ideas:** `text.document` / `text.document.fill`, a tall page folded at the top right. `note.text` is deprecated in iOS 26 (renamed `text.pad.header`, a notepad with no fold and no fill).
- **Inbox:** `tray.full` / `tray.full.fill`. Lines in the tray, not a solid well.

## Importing as custom symbols

These are the usual SF Symbols app steps. I did not try them here.

1. In the SF Symbols app, export a template from a similar symbol, for example `list.bullet.rectangle`: File > Export Symbol, template version 7 (or the newest offered).
2. Open the template in a vector editor. Paste the outlined path from `../final-outlined/` into the Regular-M layer. Scale it from the 24 pt grid so it sits between the template's cap-height and baseline guides, centred between the margin guides. For a variable template, also make the Ultralight-S and Black-S layers, with the same point structure.
3. Save the template. Drag it into the SF Symbols app, check it there, then export the `.symbolset` and drag it into the asset catalogue with the names above.
4. In `WeekplanScreen.tabButton`, replace `Image(systemName: glyph)` with `Image(glyph)`. Pass `icon: "weekplan.plan", selectedIcon: "weekplan.plan.fill"`, and the same pattern for Ideas and Inbox.

The outlined curves are flattened to short segments (0.02 pt tolerance). They import as they are, but the point count is higher than hand-drawn Béziers. Redraw them as Béziers if you want lighter files or matched interpolation across weights.
