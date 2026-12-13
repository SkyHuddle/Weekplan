# Daysera Lists, version 1: spec (round v39-lists, rebuilt on kit v2.15)

> Copied into the repository on 12 December 2026 from the design working folder, unchanged except for links. No frames are kept in the repository: the mock page (`lists.html`), its frames (`frames/`), the kit (`v36-core/kit`) and the tools named below stay in the design working folder; see [the specs index](index.md). It is newer than [`../decisions.md`](../decisions.md); where they disagree, follow this spec and ask the owner.


The owner approved Lists (“Add the lists, I like it”). The kit owns them now: `v36-core/kit` v2.9 to v2.15 (CHANGES.md, rules.md §20,
glossary, `demo-data.json` and `demo_data.py`). This file is the feature spec in one place; where it and the kit differ, **the kit wins**.
Frames: `lists.html` and `frames/` (46). App wording is US English.

## 1. Decisions (final)

| # | Decision |
|---|---|
| 1 | The middle tab is **Lists**: Plan · Lists · Inbox. Lists ship in the first release. |
| 2 | **Layout L1**: the count box, the lists (last changed first), **New list**, then the label **Ideas**, **New idea** and the idea cards, unchanged. L2 (a switch) and L3 (a shelf) are in the page's appendix, not chosen. |
| 3 | **Tab glyph B**: three round bullets and lines of three lengths in the family's soft square: outlined when unselected (kit v2.10, matching Plan and Inbox), filled with the rows cut out when selected (`icons.tab('lists')`, drawn by `tab_bar2`). A, C and D are in the appendix, not chosen. |
| 4 | **A pinned list is a list row, not a task.** It is not in the greeting's task count, the week's task total or Search's task counts. Saturday, Dec 12 reads “In 5 days: No tasks.”; the week stays at 36 tasks and 12 events. |
| 5 | **US English** in app strings: Checked, Uncheck all, All 9 checked, the Settings group **Organize**, Mom, color, gray, Customize. |
| 6 | The **Lists count icon** is the kit's Tier A `list` (and `list-mono`). |

## 2. Rules

### The Lists tab
1. **Count box (G0):** `You have 3 lists and 9 ideas.` (`dd.lists_tab_tokens`). The ideas' “ready to plan” is on each idea card and is not
   repeated. One kind: `You have 1 list.` / `No ideas yet.`; none: `No lists or ideas yet.`
2. **List card** (`C.list_card`): the list's glyph (Tier B, white 72%), the name, the one count phrase trailing, one line of the items still
   to get (as typed, truncated with an ellipsis; none when all are checked). A tap pushes the list. No color, no progress bar, no badge.
3. **One count phrase everywhere** (`dd.list_count`): `9 items`, `7 of 9 left`, `All 9 checked`, `No items yet`. Short form
   (`list_short_count`): `7 left`, `All checked`, `9 items`.
4. **Scrolled band:** `3 lists · 9 ideas`. **Empty tab:** the kit's ONE Lists empty state (`C.lists_empty_body`, `lists_empty_tokens`):
   the `list` object on plain black, New list, New idea, one line `Or tell Slate: “Make me a grocery list.”`. The idea cards are the kit's
   (`C.ideas_block`). **Large text:** names wrap, the count drops under the name, the preview keeps two lines.
   **Reduce Transparency:** the kit's solid controls and opaque band.

### A list (pushed; the tab bar stays)
1. Header: back, `Lists` over the name, ⋯. Fact line: the count phrase, then `Pinned Sat, Dec 12` (or `Pinned today`).
2. Items to get: kit rows with no meta and no time (the box centered on the title). A tap on the square checks it.
3. **Checked** card at the bottom: newest first, the green done mark, struck; header `Checked 2` with **Uncheck all**. A tap unchecks.
4. **All checked:** `All 9 checked`; Uncheck all is the page's one cobalt button; the Checked header drops its count.
5. **Uncheck all:** every item back in its place; receipt `Groceries · 9 unchecked · Undo` (4 s).
6. **Add item:** a row with the caret and the keyboard; above it **Recent** chips (this list's checked items first, then items it had
   before). A chip adds, or unchecks a checked one; Return adds and keeps the keyboard. A name already on the list is not added twice.
7. **Reorder:** touch and hold, then move; the visible way is ⋯ › **Reorder**.
8. **Swipe left:** the kit's one swipe, a gray **Delete** with its label (rules §16; the owner kept the label). The row narrows for it
   (`list_item_row(swipe='delete')`, kit v2.14) and a long name ends in “…”, never cut mid-word; no full swipe. Receipt `Bread flour · deleted · Undo`.
9. **Touch and hold an item:** Make this a task / Edit / Delete (alone, gray).
10. **⋯ menu:** Rename, Reorder, Pin to a day / Send as text, Add to Home Screen / Delete list (alone, gray like every Delete in `menu2`, with Undo).
11. **Send as text:** the system share sheet with plain text: the name, then `– {item}` for each item still to get (`list_share_text`).
12. **Add to Home Screen:** a help sheet: three widget steps, the Lock Screen (“Customize”), and the Siri line (§2, Siri).
13. **Empty list:** `No items yet`, Add item, one line `Or tell Slate: “Add turkey and sprouts to Christmas dinner.”`

### A list item and a task
| | Task | List item |
|---|---|---|
| Day or time | Yes | No (the list can be pinned to a day) |
| Notifies | Timed tasks, 10 min before | Never in v1 |
| Done | Goes to Done today | Checked, kept for next time |
| Counted on Plan | Yes | No (and a pinned list is not a task) |

**Make this a task:** the Tide Line opens with the item as a task for Today, Anytime, keyboard up; **Add 1** creates the task and takes the
item off the list (`Coffee → Today · Undo`).

### Making and adding with Slate (the Tide Line; `C.capture_list*`, `dd.parse_list`)
1. **Create** (“Make me a grocery list. I need milk, eggs and bread.”): label **New list**, the glyph and name, one row per item (each with
   ✕), Add item; one primary `Make list · 3 items`. Filler (“Make me a”, “I need”) is gray and never becomes a name or item.
2. **Names:** an alias table (`grocery`, `groceries`, `shopping` → Groceries); otherwise the words as said. The glyph follows the name.
3. **No commas** (“milk eggs bread”): split by the on-device lexicon, multi-word entries first (`dd.split_items`). Do not rely on the
   transcriber adding commas.
4. **Add** (“Add bananas to groceries”): **Ready to add**, the list line with its count, each row's fact `new`, `checked, goes back on` or
   `already on it` (dimmed, not counted; `dd.list_item_fact`). Primary `Add 1 to Groceries`.
5. **No list named, more than one list** (“Add milk”): **Which list?**, one row per list with the fact that says what a tap does
   (`dd.which_list_fact`: `Milk · checked, goes back on`, or the list's count); the kit puts the fact under the name, never cut (v2.14);
   a tap adds and closes; nothing pre-chosen; secondary `Add as a task instead`.
6. **An existing name** (“make me a grocery list” with Groceries there): it adds to Groceries; the list line says
   `already a list, so these go on it`. No duplicates.
7. **Landed:** the capture closes where it was opened; on the Lists tab the card is washed for a moment. Receipts: `Groceries · 3 items`,
   `Bananas → Groceries`, `2 added → Groceries` (+ Undo). Slate stays neutral after an add (rules §11).
8. **Typed:** the same reading on the same screen.

### Pinned to a day
1. ⋯ › Pin to a day: a sheet (`Groceries` over `Pin to a day`), the week picker, the day's facts, a part of the day (Anytime by default),
   one button `Pin to Saturday`.
2. On Plan: **ONE row** (`C.pinned_list_row`, class `lr`, kit v2.13) in that part: no square (it is not a task); the list's glyph leads
   (18 pt), the name, `List · 7 of 9 left`, a chevron; no time. A tap opens the list. **It is a list, not a task** (decision 4).
3. When the last item is checked (app or widget) the row shows the done mark (`List · All 9 checked`). It adds nothing above the list:
   Saturday's first card is at 268.8 pt (cap 400 pt), measured in `plan-sat` and `plan-sat-done`.

### Widgets (one kind, **List**, configured per list): `kit/widgets.py`, the only source
- `KW.list_widget(l, size, mode, checked_now)`, `KW.list_lock_rect(l)`, `KW.list_lock_circle(l)`, `KW.slate_identity(pt, mode)`. This folder
  draws only the shells around them (wallpaper strip, Lock Screen panel, Home Screen, the edit popover marked “System UI, drawn for context”).
- **Small:** glyph and name, Slate's small blue tile top right (as every Daysera widget), the count, the first four items to get.
- **Medium:** name and count on one line, Slate's tile top right, two columns of four, and one way to add: the row **Add to Groceries**
  (opens the Tide Line with the list chosen). No “+” badge.
- **Large:** every item to get, then **Checked**, then **Add to Groceries**.
- **Checking needs no app launch:** each square is `Button(intent: ToggleListItemIntent)` in the widget, writing to the App Group store; a
  checked item stays in place, struck, until the next reload (a second tap unchecks it); the count updates at once (`6 of 9 left`).
- **All checked:** one layout at every size: the done mark, `All 9 checked`, one **Uncheck all** (`ResetListIntent`).
- **Lock Screen:** rectangular `Groceries · 7 left`, the next two items, Slate's one-color silhouette top right; circular `7` over `left`,
  Slate's 10 pt silhouette above it, ring segments lit for the checked items. Buttons work after unlock.
- **Modes:** full color, tinted, clear (one color: Slate as the tile silhouette). **Choosing the list:** `AppIntentConfiguration` with a
  `ListEntity` (“List”); one widget per list.

### Search, Settings, Siri
- Search: `dd.search()` indexes lists by name and their items by name, and `C.search_list_results(q)` is the ONE layout for them
  (`Lists · 1`, the item with its list as the meta; kit v2.13). “bread” → Lists · 1 (Bread flour, Groceries), Ideas · 1 (Salt bread), and
  the Inbox item under Outside Lists. Try adds `Lists · 3 lists`; from the Lists tab the scope token is **Lists** (lists, items, ideas), the rest
  under **Outside Lists**; items show their list as the meta and check in place. This week stays `36 tasks and 12 events`.
- Settings: the group “Lists” is now **Organize**. No new page or switch. `set-main` is re-rendered from the current Settings builder
  (`v35-refresh-b/tools/settings35.main_groups`: Essentials “On Plan”, Notifications “Tasks 10 min before · Morning brief at 7:30 AM”).
- Siri: a phrase can carry one entity, never free words. “Add to Groceries in Daysera” works, then Siri asks what to add; the limit is
  said in Settings › Slate (“With Siri”) and in the help sheet: `Then Siri asks what to add. Siri can’t take the items in the same sentence.`

## 3. Strings
The kit's glossary (v2.9 to v2.15) holds the strings. The ones this round added: count phrases, `Checked`, `Uncheck all`, `All 9 checked`, the
receipts, `New list` / `Ready to add` / `Which list?`, the row facts, `already a list, so these go on it`, `Make list · 3 items`,
`Add 1 to Groceries`, `Add as a task instead`, `Pin to Saturday`, `One row on Plan that day.`, the menus, `Organize`, the Siri line, the
empty states. Never: Ticked, Got it, Reset, Remove, Organise.

## 4. Data model
In the kit's data: `lists` (Groceries 9 items, 7 left, pinned Sat, Dec 12, Morning; Hardware store 3 of 4 left; Packing for Lisbon 12
items), items with `checked` timestamps, `recents`, `list_states` (`sat-1014`, `sat-1031`), `list_captures`, `list_lexicon`,
`list_fillers`, `list_rules`, Saturday's `pin-groceries` of kind `list`, and the Saturday clock state `states_other['2026-12-12 10:14']`
(`dd.state_other`, used by the mid-shop frame). The glossary's Delete everything and Export sentences include lists (v2.10). App side (sketch): `ItemList {id, name, glyph, aliases,
items[ListItem], recents, pinned: Pin?, created, updated}`, `ListItem {id, title, checkedAt?, position}`, `Pin {date, part?}` (a list row,
not a task); intents `ToggleListItemIntent`, `ResetListIntent`, `AddToListIntent`, `ListEntity`.

## 5. Version 1 and later
| v1 | Later |
|---|---|
| The tab (L1), the list page, check/uncheck, Uncheck all, recents, reorder, delete, rename | Live sharing |
| Make and add by voice and typing, the lexicon, Which list?, existing-list merge | Aisles and categories |
| Pin to a day (one pin, one row) | Prices, quantities as numbers, recipes |
| Send as text | Location reminders |
| List widget small, medium, large; Lock Screen pair; checks in place | Apple Watch |
| Search; Organize; the Siri line | Checklists inside a task; Clear checked; more than one pin |

## 6. Kit gaps kept in this folder (everything else is the kit's)
1. `lk.tab_root`: the Lists tab root composed from kit pieces with the round-35 tab-root header (`lib37.root_header`).
2. The **Pin to a day** sheet body (week picker from `lib37`, `.seg` part choice).
3. The **Add to Home Screen** help sheet body (the kit owns the `.hlp` CSS, not a function).
4. The **system share sheet**, drawn for context and labelled so.
5. The **widget shells** (`tools/list_widgets.py`, on `v35-refresh-c/tools`): the wallpaper strip with mode labels, the Lock Screen panel,
   the Home Screen, the edit-widget popover (labelled). The widgets inside are `kit/widgets.py`.
6. The **appendix** only: tab glyphs A, C, D, the L2 switch and the L3 shelf.

Removed from this folder because the kit owns them: the list card, page pieces, capture-a-list screen, pinned row, tab bar and glyphs,
count icon, list glyphs, the empty state, the Search layout for lists, the idea cards (“Talked today / Sat / Thu”, v2.15), the widgets and
Lock Screen widgets, the Which list? fact under the name and the narrowing swipe row (v2.14), and the data.

## 7. Checks run
`demo_data.py` (all checks pass, v1 to v2.15; `validate_v214()` and `validate_v215()` return no errors); `icons.py`; the kit renderer's layout check on all 38 app frames (only intended ellipses and
sideways scrolls); the round-35 widget check (0 issues); `tools/measure.js` (Saturday's first card 268.8 pt); a word scan of every frame
and the page (no Ticked, Organise, Mum, colour, “18:05”, “Milk is on it”, “37 tasks”); status bars are 12-hour (`6:05`); every PNG in `frames/` is on the page.
