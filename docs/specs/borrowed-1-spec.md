# Borrowed Motion 1: hand-off for the accepted six

> Copied into the repository on 8 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/borrowed-1/`](frames/borrowed-1/) (film strips at half size). The live mock page (`borrowed-motion-1.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). Where this spec and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.


Weekplan, iOS 26, dark only, cobalt `#085FF6`. The live prototypes are in `borrowed-motion-1.html`; every number below is the number running there. Distances are in points. Timing names are the v11 tokens ([`motion-spec.md`](motion-spec.md), "Shared tokens"), repeated at the end with the new ones. SwiftUI names marked *(verified)* were checked against Apple's documentation on 8 December 2026; *(unverified)* could not be confirmed. The snippets are sketches and have not been compiled.

## Accepted

- **M2 The result lands in the sentence.** Now on the three-line greeting with the coloured icons; the count pops and rolls as each row lands.
- **M3 A running routine becomes a chip.** Resolved: a small × on the chip asks "End Morning reset?" in place (Keep, End); the chip shares one row with Back to today on Plan and with Accept all on Inbox.
- **M4 A popover grows out of the plus.** Resolved: the rule for popover or sheet is stated under it.
- **M5 Pull down for the month.** Resolved: tapping the date on Today opens the month too, a one-time tip says so, and the months page sideways from December to March with real grids.
- **M6 The tick with a press squash.** Resolved: the squash and rebound are adopted; the decided fill stays, because a fill from the centre could not land the check at the decided moment.
- **M7 Row swipes with real physics.** Resolved: every swiped action shows a receipt with Undo for 4 s, so a flick is as safe as a tap; the tilt is removed.

Not chosen: M1 Week strip scrub.

All phones use the current greeting (v13 NB6): centred, three lines when there are tasks, routines and events ("Good morning. You have / 11 tasks, 1 routine / and 2 events today."), two lines otherwise; standalone coloured icons before each count (an orange coin for tasks, green arrows for routines, a white and purple page for events), the same icons in the list. The strip sits 14 pt below the greeting's last line and the list 16 pt below the strip, so a change between two and three lines moves both by 22 pt on Settle.

## M2. The result lands in the sentence

When you add tasks, each new row settles into its card and, at the moment it arrives, the count in the greeting pops a little and rolls on by one. It comes from item 12, where the invited person’s avatar slid into the cluster inside the sentence instead of flying across the screen.

### What moves

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Capture panel and keyboard | slide down together | `.spring(duration: 0.42)` (the sheet dismissal used in v11) | the A3 capture, unchanged | fade | none |
| New rows | inserted 120 ms apart, starting 0.18 s after Done; each fades in and rises 8 pt; rows below open the gap | gap on Settle; row In after 0.1 s, so the gap is open before the text arrives | `withAnimation(.smooth(duration: 0.42))` per insertion; `.transition(.opacity.combined(with: .offset(y: 8)))` *(verified)*; the stagger from a `Task` with `Task.sleep` | rows appear with a fade, the gap closes on Reduced | none (adding stays silent, as decided) |
| New row | a cobalt tint (22%) that fades out | 1.6 s ease-out after 0.5 s | a background colour animated with `.easeOut(duration: 1.6)` | no tint | none |
| The task count in the greeting (second line, after the orange coin) | rolls on by one, in step with each row | Settle, 0.12 s after the row starts (when it is half way in) | `.contentTransition(.numericText(value:))` *(verified)* | the number changes with a fade | none |
| The same count | pops: scale 1 to 1.12 and back | up on Tap, back on Settle after 0.14 s | `.keyframeAnimator(initialValue:trigger:content:keyframes:)` *(verified)* with a `SpringKeyframe` *(verified)* up and back | no pop | none |
| The line around it | re-centres when the number changes width (9 to 10) | Settle | one `Text` per line, centred; the layout change animates with the count | instant | none |
| Strip and list | move by 22 pt only when the greeting changes its number of lines (two or three) | Settle | the greeting’s height drives the layout | instant | none |
| Count in the compact title | the same pop and roll when the greeting has scrolled away | as above | the same view | as above | none |
| Receipt ("2 tasks added", Undo) | rises 18 pt and fades in above the tab bar; leaves after 4.2 s | Glide in, Out | as decided in v16 (T12) | fade | none |

### SwiftUI approach

```swift
// The count arrives with the row: insert, then roll and pop the count 0.12 s later.
@MainActor func land(_ titles: [String]) async {
    for (i, title) in titles.enumerated() {
        if i > 0 { try? await Task.sleep(for: .milliseconds(120)) }
        withAnimation(.wpSettle) { day.insert(TaskItem(title), in: .morning) }   // row: .transition(.opacity.combined(with: .offset(y: 8)))
        try? await Task.sleep(for: .milliseconds(120))
        withAnimation(.wpSettle) { shownTaskCount += 1 }                          // Text(...).contentTransition(.numericText(value:))
        popTrigger += 1                                                           // drives the keyframes below
    }
}
// on the number in the greeting
Text("\(shownTaskCount)")
    .contentTransition(.numericText(value: Double(shownTaskCount)))
    .keyframeAnimator(initialValue: 1.0, trigger: popTrigger) { v, s in v.scaleEffect(reduceMotion ? 1 : s) } keyframes: { _ in
        SpringKeyframe(1.12, duration: 0.14, spring: .snappy(duration: 0.3))
        SpringKeyframe(1.0, duration: 0.42, spring: .smooth(duration: 0.42))
    }
```
The greeting keeps one model value it shows (`shownTaskCount`) that trails the real count, so the sentence changes when the row arrives, not when the model changes. The greeting’s line count (two or three) drives the strip and list position on Settle.

**Cost:** small. The roll already exists (numericText). New work is the stagger, the pop keyframes and timing the count to the insertion instead of to the model change. About a day.

**Risk:**

- **Discoverability:** nothing to discover; it plays on every add.
- **Conflicts:** none. If the greeting is off screen (inline add far down the list), the same pop plays on the count in the compact title.
- **How often seen:** every add. That is why it stays this small.

## M3. A running routine becomes a chip

Leave the guided routine before it is finished and the sheet shrinks into a small glass chip above the tab bar, with Slate, the step bar and "2 of 4". It comes from item 5, where the recording pill shrank into a floating chip when the page was left.

### What moves

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Sheet content | fades out over the glass | 0.1 s ease-in | the custom G2 sheet view | fade | none |
| Sheet glass to chip | one shape: frame and corner radius travel from the sheet (42 pt corners) to the 44 pt tall chip (22 pt corners) above the tab bar | Glide, after 0.08 s | a custom overlay (not `.sheet`) with `matchedGeometryEffect(id:in:properties:anchor:isSource:)` *(verified)* or `glassEffectID(_:in:)` *(verified)* inside a `GlassEffectContainer` *(verified)* | cross-fade, no travel | none |
| Dim | fades out | 0.24 s ease-in | `.opacity` | same | none |
| Chip content | Slate, name, step bar (green, as on the routine row), count, × build in | 0.2 s ease-out once the shape has landed | `.transition(.opacity)` | same | none |
| Chip and its partner pill | one centred row, 10 pt apart: Back to today on Plan (another day), Accept all on Inbox. The chip folds its name away; both glide into place | Glide; the name folds on Settle; a tab switch places them at once | `GlassEffectContainer(spacing:)` *(verified)* for the row | jump into place | none |
| × on the chip | the chip widens to "End Morning reset?" with Keep and End; its partner pill fades out of the row | Settle; the question fades in from half way; reverts after 4 s | a state on the chip view; widths from the layout | cross-fade, no widening | none |
| End | the chip blurs (5 pt), grows 6% and fades; Slate stays neutral | 0.3 s ease-in | `.blur(radius:opaque:)` *(verified)*, `.scaleEffect`, `.opacity` | fade only | `.impact(weight: .light, intensity: 0.5)` *(verified)* (the untick haptic: something undone) |
| Chip to sheet | the reverse: content clears, the shape grows to the sheet, a dim rises with it, the sheet content fades in at the same step | Glide; dim 0.28 s; content In | same views, reversed | cross-fade | none |
| Step bar and count in the chip | a segment fills, the number rolls | Settle | `.contentTransition(.numericText(value:))` *(verified)* | instant | `.impact(weight: .light)` *(verified)* from the tick, as decided |
| Chip on finish | Slate turns happy, then the chip dissolves as for End | happy at once; dissolve 0.36 s ease-in after 0.65 s | as above | fade only | the decided finish haptic |

### SwiftUI approach

```swift
enum RoutineSurface { case sheet, chip, none }
@State private var surface: RoutineSurface = .none
@Namespace private var glass

// one shape, two places: the custom G2 sheet overlay and the chip in the bottom row
GlassEffectContainer(spacing: 10) {
    HStack(spacing: 10) {
        if surface == .chip { RoutineChip(run).glassEffect(.regular, in: .capsule).glassEffectID("routine", in: glass) }
        if let pill = screenPill { pill }        // Back to today (Plan, another day) or Accept all (Inbox)
    }
}
// dismissing the sheet mid-run
withAnimation(.easeIn(duration: 0.1)) { sheetContentVisible = false }
withAnimation(.wpGlide.delay(0.08)) { surface = .chip }
```
The chip shows its name alone and folds it away when it shares the row. Its × sets `confirmingEnd = true`: the chip widens on Settle to "End Morning reset?" with Keep and End, the partner pill fades, and a 4 s timer sets it back. End stops the run, keeps done steps, plays `.impact(weight: .light, intensity: 0.5)` and dissolves the chip (blur 5 pt, scale 1.06, fade, 0.3 s ease-in). The run state lives above the tab view so it survives tab and day changes; every list adds a 65 pt bottom inset while the chip shows.

**Cost:** large. The G2 sheet has to become a custom overlay, because a system sheet cannot be morphed into another view (my reading of the docs; [unverified]). The chip needs app-level state that survives tab and day changes, its own bottom inset on every list, and the shared-row logic. Expect a week.

**Risk:**

- **Space:** the chip covers list content; every list needs the 65 pt bottom inset the pill already has.
- **Three pills:** if a receipt (M7) arrives while the chip is up, the receipt takes the partner’s place for its 4 s; the chip stays.
- **Platform:** iOS 26 has a native slot, `tabViewBottomAccessory(content:)` [verified], but it spans the bar and expects the system tab bar; the custom tab bar with Slate likely rules it out.
- **How often seen:** by people who use guided routines and get interrupted, which is exactly when it matters.

## M4. A popover grows out of the plus

The round glass plus grows into a small glass panel with a name field and one choice; Cancel or a tap outside shrinks it back into the button, and Create shrinks it back while the new item arrives where it belongs. It comes from item 2, where "New space" grew straight out of the plus instead of opening a sheet.

### When a popover, when a sheet

- **A popover** when the thing can be created from one short text field and at most one single choice of no more than four options, all of it fits above the keyboard without scrolling, and nothing on it is destructive. New idea and New routine qualify.
- **A sheet** as soon as any of these is needed: a second field, a date or time, a list (steps, tags), a toggle that changes what else is shown, anything that scrolls, or editing something that already exists. Task capture (A3) and the routine editor stay sheets.
- **The bridge:** when a popover creates something that usually needs more (a routine needs steps), it creates it with the minimum and the new item’s own page offers the rest. The popover never grows into a sheet.

### What moves

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Plus button to panel | one shape grows from the 45 pt button, anchored at its top-right corner, to a 348 pt wide panel; corner radius 22 to 30 pt; the glass darkens as it grows | Glide | `glassEffectID(_:in:)` *(verified)* on the button and the panel in one `GlassEffectContainer` *(verified)*, switched with `withAnimation`; a system popover from a glass button may give this for free in iOS 26 *(unverified)* | cross-fade in place | none |
| Plus glyph | turns 45 degrees and fades as the panel covers it | Tap | `.rotationEffect(_:anchor:)` *(verified)* | fade only | none |
| Panel content | title, field, choice, buttons fade in and rise 8 pt, 30 ms apart, once the shape has mostly landed | 0.24 s strong ease-out from 0.2 s | `.transition(.opacity.combined(with: .offset(y: 8)))` with a stagger | fade, no rise | none |
| Keyboard | rises as the field takes focus | system | `@FocusState` *(verified)* | system | none |
| Panel back into the plus | content clears (0.1 s), then the shape shrinks back | Glide after 0.06 s | the same glass ID, reversed | cross-fade | none |
| New item | arrives in place: fades in, rises 10 pt, a cobalt tint fades out; items below move down | In after 0.1 s; Settle; tint 1.4 s | `.transition` plus the list’s layout animation | fade | none |
| Count in the summary sentence | rolls by one and pops (as M2) | Settle; pop Tap then Settle | `.contentTransition(.numericText(value:))` *(verified)* | instant | none |

### SwiftUI approach

```swift
GlassEffectContainer {
    if creating {
        NewItemPanel(kind: .idea, onCreate: create, onCancel: { withAnimation(.wpGlide) { creating = false } })
            .glassEffect(.regular, in: .rect(cornerRadius: 30))
            .glassEffectID("plus", in: glass)
    } else {
        Button { withAnimation(.wpGlide) { creating = true } } label: { Image(systemName: "plus") }
            .glassEffect(.regular.interactive(), in: .circle)
            .glassEffectID("plus", in: glass)
    }
}
```
Panel content appears 0.2 s after the shape starts (opacity and an 8 pt rise, 30 ms apart, 0.24 s strong ease-out); the field takes focus with `@FocusState`. Create closes the panel the same way, then inserts the item (In after 0.1 s, rise 10 pt, a cobalt tint fading over 1.4 s) and rolls the summary count with the M2 pop. The popover-or-sheet rule is in the table above it.

**Cost:** medium. A reusable "glass popover from a button" component used in two places, plus insertion animations in two lists. Three to four days. Less if the iOS 26 popover morph does this on its own; that needs a quick test on a device.

**Risk:**

- **Keyboard:** on the smallest iPhones the keyboard and a 250 pt panel leave little of the list visible; fine for a quick add.
- **How often seen:** each time something is created on these two screens. Low frequency, high clarity.

## M5. Pull down for the month

At the top of Today, pull down, or tap the date: the week strip unfolds into the whole month around the selected week. Months page sideways; pick a date to go there, or push up to fold it back into that date’s week. It comes from item 3, where pulling the header down revealed what sat behind it.

### What moves

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Way in: the date | on Today the title block (weekday over date) is a button; tapping it opens the month with the same unfold as the pull; on another day it still returns to today, as decided | Settle | a `Button` around the title block | fade | none |
| Way in: the tip, once | a glass tip under the title with an arrow up to it; fades in and rises 8 pt; goes when the month is first opened (by any way) or on × | In after 0.6 s; Settle rise; Out | TipKit: a `Tip` *(verified)* shown with `popoverTip(_:arrowEdge:action:)` *(verified)*, invalidated on first use | fade | none |
| List and everything below the strip | follows the finger 1:1 down to the month’s height (178 to 262 pt, by its number of weeks), then rubber-bands | none while dragging; on release Settle to open or closed | month rows as real scroll content above the list; `scrollTargetBehavior(_:)` *(verified)* with a custom behaviour that rests at two positions; `onScrollGeometryChange(for:of:action:)` *(verified)* for the fold amount | the same: it follows the finger | none |
| Month rows | unfold from the selected week: spacing grows from 0 to 42 pt with the pull; the other weeks fade in as they separate (from 15 pt apart); days of the next or last month dim only as the month opens | driven by the offset | `.offset` and `.opacity` from the fold amount | same (it follows the finger) | none |
| Month header | "January 2027" and two arrows fade in above the weekday letters, which move down 32 pt | driven by the offset (from 60% open) | part of the month content | same | none |
| Paging months | the grid follows the finger sideways; past 112 pt or a flick faster than 625 pt/s it pages; the next month slides in, the last out; the list moves to the new month’s height | Glide (with the finger’s speed); list on Settle | a paged `ScrollView` with `.scrollTargetBehavior(.paging)` *(verified)* | cross-fade, no slide | `.selection` *(verified)* |
| Threshold line | crossing it while pulling | at 120 pt | `.sensoryFeedback(_:trigger:)` *(verified)* | same | `.impact(weight: .light, intensity: 0.7)` *(verified)*, a new meaning: a line crossed |
| Selected-day square | keeps its date; 45 to 38 pt tall as it stops covering the letter; moves whole to another week, with the decided leading and trailing edges inside a week | Glide | as the v11 strip | jumps | `.selection` on a new day |
| Picking a date | square goes to it; after 0.2 s the month folds into that week; the decided day change plays | Glide, then Settle | scroll to the closed position with `withAnimation(.smooth(duration: 0.42))` | fade | `.selection` *(verified)* |

### SwiftUI approach

```swift
ScrollView {
    VStack(spacing: 0) {
        Greeting()
        MonthStrip(fold: fold, month: $shownMonth, selected: $day)   // the strip is the folded month
        DayList()
    }
}
.onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
    fold = min(1, max(0, -y / monthHeight))                        // 0 folded, 1 open; rows unfold around the selected week
    if -y >= 120, !pastLine { pastLine = true; lineCrossed += 1 } else if -y < 120 { pastLine = false }
}
.scrollTargetBehavior(MonthRest(open: monthHeight))               // rests at 0 or at the open height
.sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: lineCrossed)
```
`MonthRest` is a custom `ScrollTargetBehavior` that, for a target above the top, picks the open height if the projected end passes 120 pt (or 50 pt short of open when it started open) and 0 otherwise. The month itself is a horizontal paged `ScrollView` (`.scrollTargetBehavior(.paging)`), one page per month with its own number of weeks; a page change animates the open height on Settle. On Today the title block is a `Button` that sets the open offset with `withAnimation(.wpSettle)`; a TipKit `Tip` shown with `.popoverTip(_:arrowEdge:action:)` teaches both ways once.

**Cost:** large. A scroll view that rests at a second, negative position is not something SwiftUI offers directly. The month has to live in the scroll content with a custom target behaviour, the strip becomes a folded month, and the months page inside it. A week or more.

**Risk:**

- **Two meanings for the title:** on Today it opens the month; on another day it returns to today. Both are reached from the same spot and both are undone by tapping it again or by Back to today, so it should not confuse; watch for it in testing.
- **Conflicts:** none with Today itself (it has no pull to refresh). Starting the pull on the status bar opens Notification Center instead.
- **Scope:** December to March are drawn; dates after this week borrow this week’s plans so every date has something on it.
- **How often seen:** by people who plan ahead; a few times a week.

## M6. The tick with a press squash

The decided tick, with one addition: while your finger is on the circle it squashes, and on release it springs back with a small rebound before the decided fill, check, strikethrough and count roll play. It comes from item 6, where the checkbox squashed under the finger (its dot burst is left out).

### What moves

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Circle, while pressed | squash: x 1.07, y 0.83 (replaces the decided 0.9 shrink) | Tap | a `ButtonStyle` reading `isPressed` *(verified)*, `scaleEffect(x:y:anchor:)` *(verified)* | the decided 0.9 press, no squash | none |
| Circle, on release | springs back with a small overshoot (about 1.04 tall) | **Rebound** (new): `.spring(duration: 0.34, bounce: 0.32)` | `Spring(duration:bounce:)` *(verified)* | none | `.impact(weight: .light)` *(verified)* at the tick, as decided |
| Fill, check, strikethrough, count, hold, leave | as decided (fill from half size on Tap; check draws 0.2 s after 0.05 s) | as decided | unchanged (v11 snippets 3 and 4) | as decided | as decided |

### SwiftUI approach

```swift
struct TickButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(x: squash(configuration.isPressed).x, y: squash(configuration.isPressed).y)
            .animation(configuration.isPressed ? .wpTap : .spring(duration: 0.34, bounce: 0.32), value: configuration.isPressed)
    }
    private func squash(_ pressed: Bool) -> (x: CGFloat, y: CGFloat) {
        guard pressed else { return (1, 1) }
        return reduceMotion ? (0.9, 0.9) : (1.07, 0.83)
    }
}
```
Everything after the release is the decided tick (v11 snippets 3 and 4): the fill from half size on Tap, the check drawing for 0.2 s after 0.05 s, the strikethrough, the count roll and the 0.6 s hold.

**Cost:** small. A change to the existing checkbox button style and one spring. Half a day.

**Risk:**

- **Bounce:** the rebound is the only bounce on Today besides Slate. If it starts to feel playful after a week, drop the overshoot and keep the squash.
- **How often seen:** constantly; every tick. That is the reason to keep it this small.

## M7. Row swipes with real physics

Rows follow the finger 1:1, the action area resists past its line, a flick completes using the finger’s speed, and a slow drag that stops short springs back. Every swiped action can be undone from a receipt. It comes from item 8, where a card followed the finger and a fling carried its speed off screen.

### What moves

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Row | x follows the finger 1:1 | none while dragging | `DragGesture(minimumDistance:coordinateSpace:)` *(verified)* with a direction lock (10 pt, horizontal 1.2 times vertical) | same | none |
| Row past the line | rubber band: past 120 pt right or 245 pt left, each extra point moves less (the iOS scroll curve) | none while dragging | computed from the translation | same | `.impact(weight: .light, intensity: 0.7)` *(verified)* when the line is crossed |
| Done area (right) | cobalt grows with the row; its label stays centred in the first 100 pt, then rides the row’s edge; past the line it pops to 1.18 and back | pop on Tap | a background behind the row, sized from the offset | no pop | none |
| Release right | commits past the line, or on a flick faster than 475 pt/s; the row carries on off screen at the finger’s speed; the count rolls; the gap closes | **Throw** (new): a 0.36 s spring that starts with the finger’s velocity; gap Out then Settle | `DragGesture.Value.velocity` *(verified)*; `.interpolatingSpring(duration:bounce:initialVelocity:)` *(verified)* | eases out on Reduced, no carried speed | `.impact(weight: .light)` *(verified)* (`.success` if it empties the day) |
| Receipt | "Call the printer done", "Deleted", "Moved to tomorrow", "Added to Wed, Dec 9" with Undo; rises 18 pt above the tab bar 0.3 to 0.45 s after the action; stays 4 s; a new action replaces it; on Inbox it takes the place of Accept all | Glide in, Out | the M2 receipt view, one per screen | fade | none |
| Undo | the row fades back in its place (no slide), the gap opens on Settle, counts roll back | In after 0.1 s; Settle | the reverse of the model change, animated | same | `.impact(weight: .light, intensity: 0.5)` *(verified)* (the untick) |
| Release left | rests open at 160 pt (two 80 pt actions); a flick left opens it; a strong flick or a drag past the line opens the menu | Throw | as above | Reduced | none |
| Reschedule (left greys) | past the full-swipe line it takes the whole width; Delete narrows to nothing | Tap | widths from the offset and a flag | instant | the threshold haptic |
| Release short | springs back, keeping its speed | Throw | as above | Reduced | none |
| Reschedule menu | scales from 0.9 and fades in by the row | Tap | `Menu` *(verified)*, or `.popover(isPresented:attachmentAnchor:arrowEdge:content:)` *(verified)* with `.presentationCompactAdaptation(_:)` *(verified)* | fade | none |

### SwiftUI approach

```swift
.gesture(
    DragGesture(minimumDistance: 10)
        .onChanged { v in guard isHorizontal(v) else { return }; offset = rubberBand(v.translation.width) }
        .onEnded { v in
            let vx = v.velocity.width
            let target: CGFloat = commitsRight(offset, vx) ? rowWidth + 30 : opensLeft(offset, vx) ? -160 : 0
            let rel = target == offset ? 0 : vx / (target - offset)          // initialVelocity is relative to the distance
            withAnimation(reduceMotion ? .wpReduced : .interpolatingSpring(duration: 0.36, bounce: 0, initialVelocity: rel)) { offset = target }
            if target > 0 { complete(task); receipt.show("\(task.title) done", undo: { restore(task) }) }
        }
)
```
`commitsRight` is offset >= 120 pt or a flick faster than 475 pt/s after 30 pt; the rubber band past a line is `(1 - 1 / (u * 0.55 / w + 1)) * w`. The receipt is the M2 receipt view, one per screen: it rises 18 pt on Glide, stays 4 s, and a new action replaces it. Undo fades the row back in its place (In after 0.1 s) and reverses the model change on Settle.

**Cost:** medium. The app already has a custom `SwipeRow`. This adds velocity on release, the rubber band, two trailing actions with a full-swipe line, the menu and the shared receipt. Three to four days, mostly tuning on a device. If the list ever becomes a `List`, `.swipeActions(edge:allowsFullSwipe:content:)` [verified] gives most of this, but not the carried speed.

**Risk:**

- **Receipts and pills:** the receipt uses the row above the tab bar for 4 s; Accept all (Inbox) and Back to today step aside for it.
- **Conflicts:** direction lock against the vertical scroll; Today and Inbox are root screens, so there is no back swipe to fight.
- **How often seen:** many times a day for people who swipe.

## Tokens

| Token | SwiftUI | Notes |
|---|---|---|
| Tap | `.snappy(duration: 0.3)` | response 0.30 s, damping 0.85 |
| Settle | `.smooth(duration: 0.42)` | response 0.42 s, damping 1.0 |
| Glide | `.snappy(duration: 0.46)` | response 0.46 s, damping 0.85 |
| Out | `.easeIn(duration: 0.14)` |  |
| In | `.timingCurve(0.16, 1, 0.3, 1, duration: 0.24)` | strong ease-out |
| Hold | 0.6 s | the tap tick's undo window |
| Reduced | `.easeInOut(duration: 0.25)` | replaces every spring under Reduce Motion |

### New in this round

| Token | SwiftUI | Used for | Why a new one |
|---|---|---|---|
| Rebound | `.spring(duration: 0.34, bounce: 0.32)` | M6: the circle springing back from its squash | The decided tokens have at most 0.15 bounce. A squash needs a visible overshoot to read as elastic; with Tap it just looks like a shrink. |
| Throw | `.interpolatingSpring(duration: 0.36, bounce: 0, initialVelocity:)` with the finger’s speed | M7: a flung or released row; M5: a released month page | Settle has the right shape but starts from rest. A released row must start at the finger’s speed, or every flick stalls for a frame. |
| Receipt | in on Glide, 4 s, out on Out | M2 and M7: the receipt with Undo above the tab bar | The same object for added, done, deleted and moved, so undo always lives in one place. |
| Threshold haptic | `.impact(weight: .light, intensity: 0.7)` | M5 and M7: a line crossed while dragging | A new meaning in the haptics table, so it is not mistaken for a tick (light, full strength) or a day change (selection). |

### Haptics

| When | Feedback |
|---|---|
| Tick, swiped Done, accept | `.impact(weight: .light)` (`.success` if it empties the day) |
| Untick, Undo, End routine | `.impact(weight: .light, intensity: 0.5)` |
| Change day, page a month | `.selection` |
| A line crossed while dragging (M5 pull, M7 full swipe) | `.impact(weight: .light, intensity: 0.7)` (new) |
| Adding, opening, folding, scrolling | none |

Reduce Motion: read `@Environment(\.accessibilityReduceMotion)`. Every spring becomes Reduced, slides become fades, blurs, scaling and squashes are dropped. Anything that follows the finger still follows it; after release it eases to its place without the carried speed.

## Checked, and not checked

- Every phone was driven by script in headless Chrome on the RTX 3080 (ANGLE, Direct3D 11) and photographed across each animation, including Reduce Motion; the stills are in `frames/`. The console was clean, and the page has no horizontal scroll at 390 px.
- SwiftUI names marked [verified] were looked up in Apple’s documentation on 8 December 2026. Marked [unverified]: that a system sheet cannot morph into another view, and that an iOS 26 popover from a glass button morphs on its own.
- Not checked on a device: how the haptics feel, the real keyboard, and whether the M5 two-position scroll can be built with `scrollTargetBehavior(_:)` alone.
