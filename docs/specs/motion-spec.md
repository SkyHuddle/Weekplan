# Weekplan Today: motion spec

> Copied into the repository on 8 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/motion/`](frames/motion/). The live mock page (`motion.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). Where this spec and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.


Hand-off for the SwiftUI build of the Today screen (iOS 26, dark only, cobalt `#085FF6`). The live prototypes are in `motion.html`; every number below is the number running there. Distances are in points. Timing names refer to the shared tokens (section "Shared tokens"). APIs were checked against Apple's documentation on 8 December 2026; anything marked *(unverified)* could not be confirmed.

## Decided

- Greeting: centred under the title block, same size and line breaks; every greeting animation (count-up, roll, re-count, collapse) works centred.
- Name: the assistant is called Slate. Files and sections such as `pebble-spec.md` keep their names.
- Scrolled header: only the top row stays (search, the title with its count, settings) on one solid cobalt band ending in a clean edge just below it; the week strip scrolls away under it and returns at the top.
- The dashed "Nothing after 7:00 PM" row is tappable and opens the inline add field for the evening.
- While Back to today is shown, the list leaves bottom room so the pill never covers the last row.
- Slate: the solid cobalt tile with two white eyes, a mouth cut through it and brows on demand (`pebble-spec.md`), on every phone. The name is one constant while a new one is chosen.
- Slate's finish: V8f, lit from the upper left with a deeper lower right, a faint bounce light along the bottom, a little volume in the eyes and light catching the lower edge of the mouth cut; the light shifts a little as he leans and hops and stays still under Reduce Motion. Below 28 pt the body stays flat.
- Week strip (W4): no container; only the selected day has its square.
- Way back to today (D4): the title block never changes; a glass Back to today pill rises from the tab bar on another day, and the title also returns.
- Guided routine (G2): a timeline sheet whose rail fills cobalt, the current step open as a card, Slate as the last node; it stays open when finished until Close.
- First open of the day: E1 Count up, the counts count up from 0 like an odometer; chosen over word by word, lines masking up, a cobalt pour and a Slate-led entrance. A day change re-counts in a shorter form.
- Ticking a task: the title gets a strikethrough that draws in, not only a dim.
- Routine step: the circle ticks and then empties again, not a progress ring.
- Changing day: the list moves a short 15 pt slide, not a full-width push.
- Tab bar icons: the X3 set (Plan: a soft tile with the day's rows; Ideas: a note with a folded corner; Inbox: a full tray), 2.25 pt stroke, one solid part when not selected, filled with cut-outs when selected; on a tap the fill grows out of the solid part, with no bounce.
- Scrolling: the header snaps open or closed when you let go; it only differs from no snapping if you lift your finger halfway through the collapse.

## Slate

Slate (formerly Pebble) is the solid cobalt tile specified in [`pebble-spec.md`](pebble-spec.md): geometry, the twelve moods, the small-size rule, Reduce Motion and the SwiftUI approach live there. This spec covers only when Today makes it react: a glance and a happy nod on a tick (at most once every 12 s, section 1), a short glance at the Back to today pill (section 4), proud with one hop when the day is done (section 6) and on the guided routine's last node (section 2), eyes widening on a press (section 7), and waking from sleepy on the first open of the day (section 8). Posture uses the Slate body spring, `.spring(duration: 0.44, bounce: 0.28)` (response 0.44 s, damping 0.72), the one value both specs state; eyes, mouth and brows use Tap. The name is one constant (`NAME` in the build, `assistantName` in code) while a new name is chosen.

Its surface is the V8f finish from `v18-icon` (approved 8 December 2026): still one cobalt body, now lit. The prototype draws it on every Slate from 28 pt up (the 65 pt dock tile, the 150 pt tile in section 7, the 34 pt last node of the guided routine).

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Finish (V8f), 28 pt and up | lit from the upper left: the body is a radial light (centre −23.7, −29.1 and radius 99.5 in tile units, the tile being 100 wide; stops #3F88FF 0, #1868F9 0.36, #085FF6 0.6, #0338A6 1), deeper on the lower right; a faint bounce light along the bottom (#5E9BFF at 34% fading out from the bottom edge to 25 units below the centre); the lower edge of the mouth cut catches light (the cut stroked 0.4 lower and 0.8 wider in #9CC2FF at 30%, seen only on the body). From 44 pt the eyes have a little volume: white falling to #D3E2FF low down, with a soft shadow (#001237 at 18%, 0.5 right, 1.6 down, blur 1). The light moves with him only a little: its centre shifts against his lean (80% of the shear) and his hop or nod (half the lift), so it stays roughly where it is in the room | follows the posture (Slate body spring); the hop and nod keyframes | — | a `RadialGradient` fill on `PebbleTile` with an animatable centre, a clipped `LinearGradient` overlay, one extra stroked mouth path in the same compositing group as the cut, a `LinearGradient` on the eye strokes (snippet 15) | the finish stays; the light does not move | — |
| Finish below 28 pt | flat cobalt #085FF6, eyes only, as before: at that size the light reads as noise | — | — | the same view; `SlateFinish` falls back to the flat fill below 28 pt (snippet 15) | same | — |

## Shared tokens

| Token | SwiftUI | Response and damping | Used for |
|---|---|---|---|
| Tap | `.snappy(duration: 0.3)` | response 0.30 s, damping ratio 0.85 (bounce 0.15) | presses, check fill, a tab icon's fill, chevron, the leading edge of the day square, nodes in the guided routine, Slate's eyes |
| Settle | `.smooth(duration: 0.42)` | response 0.42 s, damping ratio 1.0 (no bounce) | every layout change: closing a gap, folding, inserting, the day list and title text, digit rolls, the scroll snap |
| Glide | `.snappy(duration: 0.46)` | response 0.46 s, damping ratio 0.85 | things that travel: the trailing edge of the day square, the Back to today pill rising from the tab bar, the tab bar's selection capsule |
| Out | `.easeIn(duration: 0.14)` (0.12 s on a day change) | cubic-bezier(0.42, 0, 1, 1) | content leaving: a ticked row, old words, an old day, the fill of the tab you leave |
| In | `.timingCurve(0.16, 1, 0.3, 1, duration: 0.24)` | a strong ease-out | content arriving: new words, the blue time, a returning row, sheet content |
| Count up | lines `.timingCurve(0.16, 1, 0.3, 1, duration: 0.42)`, 80 ms apart; numbers count 0 → value over 0.78 s on the same curve, 100 ms apart | a strong ease-out | the greeting on the first open of the day (0.5 s versions on a day change); lines move 20 pt |
| Hold | 0.6 s | — | how long a ticked row stays, dimmed, before it leaves (the undo window) |
| Slate body | `.spring(duration: 0.44, bounce: 0.28)` | response 0.44 s, damping ratio 0.72 | Slate's posture only (tile shape, scale, lean, lift); its eyes, mouth and brows use Tap. The same value is in `pebble-spec.md` |
| Reduced | `.easeInOut(duration: 0.25)` | cubic-bezier(0.42, 0, 0.58, 1) | replaces every spring when Reduce Motion is on; slides become fades; blurs, scaling and cascades are dropped |
| Scroll | none | driven by the offset | the header collapse, the strip, the band, the count joining the title; only the release snap uses Settle |

### Haptics

| When | Feedback |
|---|---|
| Tick a task or a routine step (also Done in the routine sheet) | `.impact(weight: .light)` |
| Untick | `.impact(weight: .light, intensity: 0.5)` |
| The tick that empties the day | `.success` (instead of the light impact) |
| Change day (tap, or each day crossed while dragging) | `.selection` |
| Presses, folding, scrolling, adding a task, the first-open count-up | none |

Reduce Motion: read `@Environment(\.accessibilityReduceMotion)`. Replace every spring with Reduced, every slide with a fade, drop blurs and scale changes, stop Slate's breathing and blinking. Scroll-driven changes stay, because they follow the finger (Apple: "track animations directly with people's gestures").

## 1. Ticking a task

The row answers the finger: it shrinks 3% and lightens on touch, then the circle fills cobalt, the check draws and the count in the greeting rolls from 11 to 10. The row waits 0.6 s, dimmed, so a mis-tap can be undone where it happened, then fades and the list closes over it, and Design sync moves up with the blue time.

**Tried:** fading the row while the gap closes, and fading first then closing (0.14 s, then 0.42 s). Fading while closing let the next row slide under text that was still about 40% visible. **Kept:** fade first, then close. Moving the blue time at the tick made two layout moves in a row, so it moves with the gap. **Decided:** the title gets a strikethrough that draws in from the left, rather than only dimming.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Row, touch down | row scale 1 → 0.97 and fill +5% white; circle 1 → 0.9; back on release | Tap | 0 | a `ButtonStyle` reading `configuration.isPressed` (snippet 2) | same (no travel) | — |
| Circle fill | cobalt disc: opacity 0 → 1, scale 0.5 → 1 from the centre | Tap | 0 | `Circle().fill(.wpCobalt).scaleEffect(done ? 1 : 0.5).opacity(done ? 1 : 0)` | opacity only, Reduced | `.impact(weight: .light)` at touch-up |
| Check mark | stroke drawn from the short leg: trim 0 → 1 | easeOut 0.2 s | 0.05 s | `CheckShape().trim(from: 0, to: done ? 1 : 0)` (snippet 4), or the SF Symbol with `.symbolEffect(.drawOn, isActive: !done)` (iOS 26) | appears with the fill, Reduced | — |
| Title, tag, time | opacity 1 → 0.48; the time drops its blue | In | 0.04 s | `.opacity(done ? 0.48 : 1)` | same | — |
| Strikethrough | 1 pt line grows from the leading edge, scaleX 0 → 1 | easeInOut 0.2 s | 0.08 s | `.overlay(alignment: .leading) { Rectangle().frame(height: 1).scaleEffect(x: done ? 1 : 0, anchor: .leading) }` | appears, Reduced | — |
| Greeting count | 11 → 10: only the changed digit rolls down half its height, with a 2 pt blur | Settle | 0.1 s | one `Text` with `.contentTransition(.numericText(value: Double(tasksLeft)))` (snippet 5) | `.contentTransition(.opacity)`, no blur | — |
| Greeting words | "today." becomes "left."; "tasks" becomes "task" at 1; words that leave go first, the rest wait 0.12 s | Out, then In | 0.1 s | part of the same `Text`; SwiftUI cross-fades changed glyphs *(unverified)* | opacity only | — |
| Greeting, centred | each line is centred under the title block; when a number or word changes width the line re-centres: the other words slide by half the difference with Settle, after the leaving words have gone | Settle | with the roll | `Text(greeting).multilineTextAlignment(.center)`; the layout change animates inside the same transaction | Reduced | — |
| Row, hold | nothing moves for 0.6 s; tap again to undo | Hold | — | `try? await Task.sleep(for: .seconds(0.6))`, then check the task is still done (snippet 3) | same | — |
| Row leaves | opacity 1 → 0, drops 6 pt toward Done today | Out | 0.6 s | `withAnimation(.wpOut) { leaving.insert(id) } completion: { … }` | opacity only | — |
| List closes the gap | every row and card below moves up 50 pt; the card shortens | Settle | 0.73 s | `withAnimation(.wpSettle) { day.moveToDone(task) }` in that completion | Reduced | — |
| Next item | Design sync: time to light cobalt, "in 48 min" appears, row 45 → 50 pt | In (colour), Settle (height) | with the gap | `.foregroundStyle(isNext ? .wpNext : .secondary)`; `if isNext { Text(until).transition(.opacity) }` | same, Reduced | — |
| "in N min" and the clock | each minute the changed digits roll down: 8:42 → 8:43, "in 18 min" → "in 17 min" | Settle | on the minute | `TimelineView(.everyMinute)` + `.contentTransition(.numericText(countsDown: true))` | opacity | — |
| Done today | count rolls up (or the row appears, the first time) | Settle | with the gap | `.contentTransition(.numericText(value:))`; the row `.transition(.opacity)` | opacity | — |
| Slate | glances at the ticked row (gaze up and toward it, leaning 0.06) for 0.38 s, then happy with a nod (2.6 units down and back over 0.5 s) for 0.9 s, then neutral; at most once every 12 s, and inside that window only the glance | eyes Tap; posture the Slate body spring | 0 | `pebble-spec.md` section 3 (reactions) | face cross-fades, no lean or nod | — |
| Untick (in the hold) | check un-draws, fill shrinks, dim and strike clear, count rolls back up | easeIn 0.12 s, then Tap | 0 | the same state flipped inside `withAnimation(.wpTap)` | Reduced | `.impact(weight: .light, intensity: 0.5)` |
| Untick (from Done today) | check un-draws; the row leaves Done today and slides back into its part of the day; the blue returns if it is next | Out, then Settle | 0.22 s | the same two steps as completing, reversed | Reduced | `.impact(weight: .light, intensity: 0.5)` |

## 2. Ticking a routine step, and the guided routine

The routine circle ticks the current step: it fills and checks like a task, then empties 0.6 s later, while the next segment of the Today bar fills and "Make the bed" pushes up into "Stretch". The round arrow opens the guided routine (G2): a timeline sheet that lands, then draws its rail and steps top-down. Done fills the node, the card closes into a done row as the next step opens below it, and the cobalt rail flows down to it; at the end the rail reaches Slate, which reacts once, and the sheet waits for Close.

**Tried:** the closing card fading out before the next one opened (the sheet sat empty for a moment), then the two overlapping without clipping (the old card showed through the new one). **Kept:** each step clips its own card, the old card fades in 0.16 s while the new one opens from 0.04 s, and a row's label returns only once its card has mostly gone. **Decided:** the circle ticks and empties; the guided routine is the G2 timeline.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Circle on Today | fill and check as a task; then the check un-draws and the fill fades | Tap in; easeIn 0.16 s out | 0 in; 0.62 s out | the same `CheckShape`, driven by a `stepJustDone` flag reset after 0.6 s | Reduced | `.impact(weight: .light)` |
| Segment bar on Today | the next of the four segments fills cobalt from its left edge, whether the step was ticked on the row or in the sheet | Settle | 0.1 s | four `Capsule()`s; the filled one `.scaleEffect(x: done ? 1 : 0, anchor: .leading)` | cross-fade | — |
| Next step name | "Make the bed" exits up 9 pt and fades; "Stretch" enters from 9 pt below (down again when you go back) | Settle (move), In / Out (opacity) | 0.1 s | `Text(step).id(step).transition(.push(from: .bottom))` on a clipped line | opacity only | — |
| Sheet, present | dim fades in; the sheet rises from the bottom (top edge at 328 pt mid-routine) | system sheet spring (prototype: spring 0.5 s, no bounce) | 0 | `.sheet(isPresented:)` with `.presentationDetents([.height(…)])` | system | — |
| Sheet, build | title and close at 0.3 s; the grey rail draws down from the first node and the cobalt fill flows to the current step over 0.5 s; the step rows rise 10 pt and fade in, 60 ms apart, as the rail reaches them | In 0.3 s; rail `.timingCurve(0.16, 1, 0.3, 1, duration: 0.5)` | 0.3 s, + 0.06 s each | a `built` flag set 0.3 s after appearing; rail `.frame(height:)`; rows `.animation(.wpIn.delay(0.06 * i), value: built)` (snippet 11) | one 0.25 s fade | — |
| Done, tap | the button shrinks 5%; the node fills cobalt and its check draws; the open card folds into a done row (the step clips it as it shortens from 230 to 50 pt) while the next step opens into a card; the cobalt rail flows down to the new node; the Today bar fills a segment | node Tap; heights Settle; old card fades easeIn 0.16 s; new card strong ease-out 0.28 s from 0.04 s; rail Settle | 0 | steps in a `VStack` animated with `.wpSettle`; the open card `.transition(.opacity.combined(with: .offset(y: -6)))`, each step `.clipped()`; the rail `.frame(height: railFill)` | cross-fades, no height animation | `.impact(weight: .light)` |
| Skip | the card folds into a row marked "Skipped" with a hollow node; the next step opens; the rail passes it; the Today bar does not fill | as Done | 0 | the same | cross-fades | — |
| Back | tap a skipped step: its row opens into the card again, the card below folds back into a row, the rail draws back up | as Done | 0 | the same | cross-fades | — |
| Finish | the last Done: the rail flows on to the end; Slate arrives as the last node (34 pt, eyes and mouth, no brows; scale 0.6 → 1) with a content face, hops once with the proud face, then stays happy; "All done, Finished in 11 minutes" rises in; then Up next and Close; the sheet grows 28 pt to fit. The routine completes on Today behind the dim | node Tap; text In 0.3 s; hop 0.95 s | rail 0, Slate 0.36 s, hop 0.62 s, Up next 0.62 s, Close 0.7 s | Slate's moods and hop per `pebble-spec.md`; the rest `.transition(.opacity.combined(with: .offset(y: 8)))` | no hop; the face cross-fades | `.impact(weight: .light)` (or `.success` if it empties the day) |
| Close | the sheet slides down and the dim fades; it never closes by itself | system | — | `dismiss()` | system | — |

## 3. Folding a part of the day

Tapping a card header folds it to one line: the header lightens under the finger, the chevron turns to point right, and the card closes over its rows like a blind while the cards below rise with it. Unfolding grows the card down from its header and the rows follow one after another, 40 ms apart; the folded header keeps "3 tasks and 1 event, from 9:00 AM" so what is inside stays visible.

**Tried:** rows fading together, and a 25 ms and a 40 ms cascade when unfolding; rows fading out in 0.12 s against 0.26 s when folding. At 0.12 s the card showed an empty dark box while it was still closing; at 0.26 s the rows are covered as they fade. **Kept:** the 40 ms cascade (the reference the owner liked) and the slower fade-out.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Header, touch down | header fill +5% white, scale 0.98 | Tap | 0 | the press style | same | — |
| Chevron | rotation 0° → −90° (points right when folded) | Tap | 0 | `.rotationEffect(.degrees(folded ? -90 : 0))` | same (no travel) | — |
| Card | height to the 50 pt header, closing from the bottom; corners stay 25 pt | Settle | 0 | `.clipShape(.rect(cornerRadius: 25, style: .continuous))`, `withAnimation(.wpSettle) { folded.toggle() }` | Reduced | — |
| Rows, folding | stay in place, covered by the closing card, fade out and lift 10 pt | easeIn 0.26 s; Settle | 0 | `.transition(.asymmetric(insertion: …, removal: .opacity.animation(.easeIn(duration: 0.26))))` (snippet 9) | opacity only | — |
| Rows, unfolding | fade in from 10 pt above, one after another, as the card grows down | In | 0.07 s + 0.04 s per row | `.transition(.opacity.combined(with: .offset(y: -10)).animation(.wpIn.delay(0.07 + 0.04 * i)))` | one fade, no cascade | — |
| Cards below | move by the height removed or added | Settle | 0 | the same transaction; nothing extra | Reduced | — |
| Summary | the v13 two-tone summary, "3 tasks and 1 event, from 9:00 AM" (counts and time white, words grey), fades in and slides 10 pt from the chevron side | In, Settle | 0.1 s | `if folded { Text(summary).transition(.opacity.combined(with: .offset(x: 10))) }` | opacity only | — |
| Done today | opens the same way, chevron 0° → 90° | as above | — | the same component | Reduced | — |

## 4. Changing day

The selected square slides to the new day like a drop of glass, its leading edge first, and the title block simply changes its words; it never becomes a button. While you are on another day a glass "Back to today" pill separates from the top of the tab bar like a drop and rises into place near your thumb; tapping it, or the title, sends everything back and the pill sinks into the bar again.

**Tried:** one spring for the whole square and two edges with different speeds; old and new content cross-fading together against the old content clearing first (cross-fading together doubled every line of text). For the pill: fading in place against growing from the tab bar; growing from the bar tells you where it came from and where it goes when you return. **Decided:** the title block stays plain (D4) and the list moves a short 15 pt.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Day, touch down | the day shrinks 8% and lightens | Tap | 0 | the press style with `scale: 0.92` | same | — |
| Day square | leading edge moves first, trailing edge follows: it stretches, then settles. It is the only fill in the strip (W4, no container) | leading Tap, trailing Glide | 0 | two `@State` edges, each set in its own `withAnimation` (snippet 6) | cross-fades at the new day, Reduced | `.selection` |
| Square, dragged | follows the finger (edges 0.13 s and 0.2 s, no bounce), grows 2.5 pt and brightens while held; snaps to the nearest day on release | spring(duration: 0.13 / 0.2) | 0 | `DragGesture(minimumDistance: 6)` on the strip | follows the finger, no lift | `.selection` for every day crossed |
| Day letters | turn white as the square passes over them; today's column keeps its light cobalt when not selected | follows the square | — | colour from the square's overlap with each day | cross-fade | — |
| Title block | stays a plain title: the old weekday and date fade out in 0.12 s moving 12 pt against the travel; the new ones arrive from 12 pt on the travel side at 0.1 s | Out 0.12 s; In; Settle | 0.1 s | `.id(day)` with an asymmetric offset + opacity transition | opacity only | — |
| Back to today, appears | a small glass drop separates from the top edge of the tab bar (a thin glass neck joins them for the first 0.2 s), rises 40 pt to 107 pt above the bottom edge and widens into the 44 pt pill; its label fades in over the last third | Glide (`.snappy(duration: 0.46)`) | with the day tap | `TabView { … }.tabViewBottomAccessory(isEnabled: !isToday) { BackToToday() }` (iOS 26.1) [verify that the system shows it as a drop from the bar and allows a compact centred pill]; or an overlay pill in a `GlassEffectContainer` with the tab bar, `.glassEffectID("back", in: ns)` and `.glassEffectTransition(.matchedGeometry)` | fades in place | — |
| Back to today, between other days | stays where it is; nothing moves | — | — | — | — | — |
| Back to today, tap (or tap the title) | the pill shrinks 5% and brightens; everything runs backwards; the pill narrows and sinks back into the tab bar | Settle (no bounce) | 0 | `select(today)` | fades out | `.selection` |
| Bottom room | while the pill is shown the list scrolls 65 pt further, so its last row ends above the pill and is never covered | — | — | `.safeAreaInset(edge: .bottom) { if !isToday { BackToTodayPill() } }` gives the room automatically; the tab bar accessory should adjust insets itself [verify on device] | unchanged | — |
| Greeting | the old greeting fades out in 0.12 s; the new one re-counts in the E1 day-change form (section 8): lines rise 10 pt, numbers count up from 0 over 0.5 s | section 8 | 0.1 s | `.id(day)` + the count-up | one fade | — |
| List | old list fades out in 0.12 s moving 15 pt away; new list from 15 pt on the other side | Settle; Out 0.12 s / In at 0.1 s | 0 | `.id(day)` with the asymmetric offset + opacity transition | opacity only | — |
| Scroll position | days are picked while the strip is visible, so the header is open; the new day's list starts at its top | Settle | 0 | `proxy.scrollTo(top)` | Reduced | — |

## 5. Scrolling

The title block never moves; everything under it is a function of the scroll offset, not a timed animation. The greeting slides up and fades while its count joins the title ("Monday · 11 tasks left"), the week strip scrolls up and fades out as it passes under the header, and the tall fading bleed contracts into one solid cobalt band that ends in a clean edge just under the top row.

If you let go halfway the header settles open or closed, so the strip is never left half under the band. Pulling down at the top, or scrolling back to the top, brings the strip and greeting back; the cobalt stretches with the pull, so there is never a gap above it.

**Tried:** fading the greeting out by 70% of the collapse: a ghost of its count line sat under the title next to the same count. **Kept:** a fade by 58%, and the count joining from 28% to 85%. **Decided:** the header snaps open or closed when you let go; snapping and not snapping only differ if you lift your finger halfway through the collapse.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Title block | fixed; nothing about it moves | — | — | in the toolbar or a fixed overlay, outside the scroll content | unchanged | — |
| Greeting | scrolls 1:1 and fades out by 58% of the collapse under a soft mask below the top row | scroll-driven | — | `.opacity(1 - smoothstep(0, 0.58, progress))` | unchanged (it follows the finger) | — |
| Count joins the title | " · 11 tasks left" fades in after the weekday between 28% and 85%; the weekday line stays centred, so "Monday" slides left as it grows | scroll-driven | — | `Text(weekday) + Text(" · \(left) tasks left").foregroundColor(...opacity(join))` (snippet 8) | unchanged | — |
| Count while collapsed | ticking a task rolls the count in the title as it does in the greeting | Settle | 0.1 s | `.contentTransition(.numericText(value:))` | opacity | — |
| Week strip | not pinned: it scrolls up 1:1 with the content and fades out as it passes under the band (fully visible until its top is 38 pt below the band's edge, gone 12 pt before it reaches it); it comes back the same way on pull-down or scroll to top | scroll-driven | — | part of the scroll content, `.opacity(clamp((stripTop - (edge - 12)) / 50))` from `onScrollGeometryChange` | unchanged | — |
| Cobalt band | the tall bleed (375 pt, fading to black) contracts as the header collapses; from 35% a solid cobalt band fades in over it and is fully opaque at the end: one flat cobalt from the top of the screen to a clean edge 10 pt under the top row (111 pt from the top). No fade to black inside it, no blue below it; it grows by the overscroll when pulled down | scroll-driven | — | the bleed `.frame(height: 111 + 264 * (1 - progress) + max(0, -offset))` under a solid `Rectangle().fill(.wpCobalt).frame(height: 111).opacity(smoothstep(0.35, 1, progress))` | unchanged | — |
| Content under the band | cards scroll beneath the band and are cut by its clean edge; nothing else pins | scroll-driven | — | the band in the header overlay above the scroll view | unchanged | — |
| Release in the collapse zone (A) | the collapse is 135 pt (until the strip is fully under the band); if a fling would stop between 0 and 135 pt it ends at whichever is nearer, so the strip is never left half under the band | Settle, with the finger's velocity | 0 | a custom `ScrollTargetBehavior` (snippet 8) | same | — |
| Pull down at the top | rubber band (system); the greeting and strip move down with the content and the cobalt stretches | system | — | the system scroll view; the bleed adds `max(0, -offset)` | unchanged | — |

## 6. The last task of the day

The last tick plays the success haptic instead of the light tap, the greeting becomes "Everything is done." and the emptied Anytime header folds away as the row leaves. Then, once, Slate turns proud and hops: a small crouch, a 14-unit jump (9 pt on the 65 pt dock tile) and a soft landing, then settles into a happy face. No confetti, no glow; the moment belongs to Slate.

**Tried:** a hop against a quieter face change with no body movement; the face change alone is easy to miss at dock size. **Kept** the hop, which is now the proud mood's one-shot in `pebble-spec.md`. The hop is tied to the day being empty, so it happens at most once a day, and unticking from Done today brings everything back.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Haptic | the last task of the day plays success instead of the light impact | — | at touch-up | `.sensoryFeedback(trigger: doneCount) { isDayComplete ? .success : .impact(weight: .light) }` | unchanged | `.success` |
| Press, circle, hold, row | as section 1 | as section 1 | as section 1 | as section 1 | as section 1 | — |
| Greeting | "Good evening. You have / 1 task left today." becomes "Good evening. / Everything is done."; the old words leave first | Out, then In with a 3 pt blur (blur replace) | 0.1 s | `.transition(.blurReplace)` on the second line, `.id(isDayComplete)` | opacity only, no blur | — |
| Anytime header | fades out and its 50 pt closes up; Add task takes its place | Out; Settle | with the gap | a header shown only while the card has tasks | Reduced | — |
| Done today | 11 → 12 rolls up as the row arrives | Settle | with the gap | `.contentTransition(.numericText(value:))` | opacity | — |
| Slate face | proud (raised short brows, wider cut) for the hop, then happy; it stays happy while the day is empty | Tap (eyes, mouth, brows); Slate body spring (posture) | 0.26 s after the gap starts | moods per `pebble-spec.md` section 2 | cross-fade | — |
| Slate hop (once) | crouch 0.09 s (sy 0.94) → rise 14 units in 0.2 s → fall 0.18 s → land with a 0.95 squash → settle 0.4 s, anchored at the bottom centre | keyframes, 0.95 s | with the face | `keyframeAnimator(trigger:)` (snippet 12; `pebble-spec.md` section 3) | none | — (success already played) |
| Untick from Done today | Done today opens like a card; untick: the task returns, the header returns, Slate goes back to neutral | as section 1 | — | the same model; nothing special | Reduced | `.impact(weight: .light, intensity: 0.5)` |

## 7. Small things

Everything you can tap answers the finger: glass buttons and tabs shrink 8% and brighten, rows 3%, days 8%, with a soft light where you touch the glass, and the related number reacts after; a tapped tab fills its icon out of the part that is already solid while the glass capsule glides to it. Add task turns into a field in place (the plus turns into the empty circle), and so does the dashed "Nothing after 7:00 PM" row at the end of the evening; the keyboard rises and each Return adds a task above the field so you can keep typing.

Slate, now the cobalt tile from `pebble-spec.md`, breathes (about 1% over 4.8 s) and blinks at uneven gaps with a quick double blink; pressed, its eyes widen and the tile squashes slightly; when you tick something it glances at the row and gives a happy nod, at most once every 12 seconds so a run of ticks does not make it busy.

**Tried:** a 1.08 swell on glass (the iOS 26 system look) against a shrink to 0.92 with a brightness lift; the owner's reference shrinks everything, so the app now does it everywhere for one feel. Slate reacting to every tick against a 12 s cooldown; every tick was tiring by the fourth. **Kept:** the shrink, the cooldown. If `.interactive()` glass already scales on device, use the system response there and not both.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| Glass button or tab, press | scale 1 → 0.92, brightness +30%, a soft light at the touch point; springs back on release | Tap | 0 | `.glassEffect(.regular.interactive())`; if the system already scales, do not add the press style on top [unverified on device] | brightness only | none (keep haptics for results) |
| Rows, headers, days | rows 0.97 and +5% white; headers 0.98; days 0.92 | Tap | 0 | the press style (snippet 2) with a per-element scale | lighten only | none |
| Tab, tap: icon | the new X3 icon fills out of its solid part: Plan from its row dots and Ideas from the folded corner (the filled icon scales 0.5 → 1 with opacity 0 → 1 in 0.12 s), Inbox rises from the well to the rim (a mask from y 12.4 of 24 to the top); the outline underneath fades out from 0.08 s to 0.18 s, while the fill is at about 90% of its size, so its dots and lines never fill the cut-outs (a later fade made the icon a plain white tile for 0.1 s). No bounce: Tap settles under 0.1 pt past its size at tab scale | Tap; opacity easeOut 0.12 s; outline easeInOut 0.1 s | 0; outline 0.08 s | snippet 14: the outline and `.fill` custom symbols stacked; the fill with `.scaleEffect(…, anchor:)` or a bottom-anchored mask, `.animation(.wpTap, value: isSelected)` | outline and fill cross-fade, Reduced | none (as the system tab bar) |
| Tab, tap: capsule and label | the selection capsule travels to the tapped tab and shrinks with it while pressed; the label goes from 72% to full white (Tap) | Glide | 0 | the capsule behind the selected tab with `matchedGeometryEffect(id: "tabCapsule", in:)`; `withAnimation(.wpGlide) { selected = tab }` (snippet 14) | the capsule cross-fades in place, Reduced | — |
| The tab you leave | its fill shrinks back toward 0.5 (Inbox: sinks to the well) and fades; the outline returns; the label dims to 72% | Out | 0 | the same `isSelected` flipped; `.wpOut` when it turns false | Reduced | — |
| Add task, tap | the plus turns 90° and fades; the empty circle scales 0.6 → 1; the label dims to a placeholder and a caret appears | Tap | 0 | `TextField("Add task", text: $draft)` with `@FocusState`; the icon swap in one `withAnimation(.wpTap)` | cross-fade | — |
| Keyboard | rises with the system curve; the list scrolls so the field sits 15 pt above it (the header may collapse) | system; scroll Settle | 0 | automatic keyboard avoidance; `proxy.scrollTo("add", anchor: .bottom)` if needed | system | — |
| Return | the typed text stays where it is and becomes a task; the field moves down one row; the greeting count rolls up | Settle | 0 | insert before the field inside `withAnimation(.wpSettle)`; keep focus | Reduced | — (keyboard click) |
| Dismiss | tap outside: the keyboard goes, the circle turns back into the plus | Tap | 0 | `focused = false` | cross-fade | — |
| "Nothing after" row, tap | the dashed row shrinks 3% and lightens under the finger; then its dashed outline fades into a solid one, "Nothing after 7:00 PM" fades out and the placeholder "Add to the evening" fades in with a caret; the keyboard rises and the list scrolls the row above it. Return adds the task to Evening above the field (the count rolls up) and the field stays for another; dismiss turns it back into the dashed row | Tap (press, outline); Settle (insert, scroll) | 0 | a `TextField` with `@FocusState` in the same row; `RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))` cross-fading to a solid border | cross-fade | — (keyboard click) |
| Slate, breathing | the tile's height ± 1.1% on a 4.8 s sine, its width the opposite way at 45%, anchored at the bottom centre | continuous | — | one `TimelineView(.animation(minimumInterval: 1/30, paused: !isActive))` (`pebble-spec.md` section 7) | off | — |
| Slate, blink | 9.7 s cycle with closes at 2.30, 5.98 and 6.42 s (a quick double); close 70 ms ease-in, open 120 ms ease-out; eyes to 8% height; not in moods without blinks (happy, proud, focused) | keyframes | — | the same `TimelineView` drives the eye scale | off | — |
| Slate, reacts to a tick | glance at the row 0.38 s, then happy with a nod 0.9 s; at most every 12 s (otherwise only the glance) | eyes Tap; posture Slate body spring | 0 | a mood schedule on the tile (`pebble-spec.md` section 3) | face cross-fades | — |
| Slate, press | eyes widen 30% and the tile squashes slightly (height −5%, width +3.5%); back on release | Tap | 0 | a `ButtonStyle` feeding `configuration.isPressed` into the tile's posture | eyes only | none |

## 8. First open of the day: E1 Count up

On the first open of each day the greeting counts itself in: its two lines rise 20 pt and fade in, then 11 and 1 count up from 0 like an odometer while the circle strokes on and the repeat arrows turn into place. It finishes in about 1.0 s, the list is there and usable from the first frame, a tick later rolls the same digits, and a day change re-counts in a shorter form; under Reduce Motion it is one plain fade.

**Chosen by the owner** over four other entrances (word by word, lines masking up, a cobalt pour, Slate-led). It animates the thing the greeting exists for, the counts, and its odometer is the same roll every number uses all day.

| What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|---|
| When | the first time Today becomes active on a new local calendar day; never again that day (coming back from the background, switching tabs, rotating); a day change in the strip uses the short form below | — | — | `@Environment(\.scenePhase)` + `@AppStorage("lastCountUp")` holding the day (snippet 10) | one 0.25 s fade | — |
| Chrome and list | status bar, title block, week strip, cards, dock and Slate are there from the first frame and can be tapped at once; a tap never waits for the count-up | — | — | no `.allowsHitTesting(false)` anywhere | — | — |
| Slate wakes | on the first open the dock tile starts sleepy (eyes low, slightly melted) and wakes to neutral as the counts start; subtle, one posture settle | Slate body spring | 0.44 s | the tile's mood from `sleepy` to `neutral` (`pebble-spec.md`) | cross-fade | — |
| Greeting lines | line 1 then line 2 rise 20 pt and fade in, 80 ms apart | rise `.timingCurve(0.16, 1, 0.3, 1, duration: 0.42)`, fade the same curve over 0.3 s | 0 / 0.08 s | per line `.offset(y: shown ? 0 : 20).opacity(shown ? 1 : 0)` with `.animation(.wpCountLines.delay(0.08 * i), value: shown)` | one 0.25 s fade for the whole greeting | — |
| Centred while counting | the greeting is centred, so each line is laid out at its final width before the count starts and the counting digits sit where the final digits sit; the line never drifts as 0 → 11 changes width (the last digit keeps its right edge, the others are centred in their place) | — | — | reserve the width: `Text(String(target)).hidden().overlay { OdometerText(value:…) }` (snippet 10) | — | — |
| Numbers | "11" and "1" count up from 0 like an odometer: each column rolls through the digits, the units fastest, with up to 2 pt of motion blur while fast; leading zeros stay blank so 11 rolls in from "0" with the tens appearing as it passes 10. The final glyphs sit exactly where the static greeting has them | value = target × curve(t), curve (0.16, 1, 0.3, 1), 0.78 s | 0.14 s (tasks), 0.24 s (routines) | an `OdometerText` view whose value is `Animatable` (snippet 10), animated with `.timingCurve(0.16, 1, 0.3, 1, duration: 0.78)` [verify on device]; a stepped `.numericText()` is the fallback | final numbers, no count | — |
| Task circle icon | the circle strokes on from 12 o'clock | trim 0 → 1, `.timingCurve(0.16, 1, 0.3, 1, duration: 0.6)` | 0.12 s | `Circle().trim(from: 0, to: drawn ? 1 : 0).stroke(...)` rotated −90° (exact) | appears with the fade | — |
| Routine arrows icon | the repeat arrows draw on while turning from −140° into place | draw as the circle; turn `.spring(duration: 0.62, bounce: 0)` | 0.22 s | SF Symbol with `.symbolEffect(.drawOn, options: .speed(…), isActive: !drawn)` (iOS 26) plus `.rotationEffect` [verify the draw speed on device], or a custom path with `.trim` | appears with the fade | — |
| Done by | the routine count lands at 1.02 s; everything is still by about 1.05 s | — | — | — | 0.25 s | — |
| A tick later | the changed digit rolls down (the everyday odometer), as in section 1 | Settle | 0.1 s | `.contentTransition(.numericText(value:))` | opacity | `.impact(weight: .light)` |
| A day change | the old greeting clears in 0.12 s; the new one: lines rise 10 pt (0.32 s), numbers count up over 0.5 s, icons draw over 0.4 s, the arrows turn with a 0.45 s spring | as above, shorter | 0.1 s | the same view keyed by `.id(day)` | clear, then a 0.25 s fade | `.selection` (from the day tap) |
| Verify on a device | 1) an odometer count from 0 at 0.78 s reads as one smooth count on a 120 Hz screen and is not too busy for the 11 to 99 range; 2) `.numericText()` cannot count through intermediate values by itself; 3) `.drawOn` speed and direction on the repeat symbol; 4) VoiceOver announces only the final sentence (hide the counting digits from accessibility and set the label to the final text) | — | — | — | — | — |

## SwiftUI snippets for the non-obvious parts

These are sketches against iOS 26 SwiftUI, written to show the shape of each piece. The APIs named were checked against Apple's documentation; the snippets themselves have not been compiled. Values are in points.

### 1. Tokens

```swift
import SwiftUI

extension Animation {
    static let wpTap     = Animation.snappy(duration: 0.3)                          // response 0.30, damping 0.85
    static let wpSettle  = Animation.smooth(duration: 0.42)                         // response 0.42, damping 1.0
    static let wpGlide   = Animation.snappy(duration: 0.46)                         // response 0.46, damping 0.85
    static let wpOut     = Animation.easeIn(duration: 0.14)
    static let wpIn      = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.24)  // strong ease-out
    static let wpCountLines = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.42)   // E1: the greeting lines
    static let wpCountUp    = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.78)   // E1: the numbers
    static let wpReduced = Animation.easeInOut(duration: 0.25)
}

/// Every motion goes through this, so Reduce Motion is handled in one place.
func wp(_ animation: Animation, _ reduceMotion: Bool) -> Animation { reduceMotion ? .wpReduced : animation }
// in a view: @Environment(\.accessibilityReduceMotion) private var reduceMotion
```

### 2. Press: shrink a little and lighten

```swift
struct WPPress: ButtonStyle {
    var scale: CGFloat = 0.97          // rows 0.97, headers 0.98, days and small buttons 0.92
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .background(.white.opacity(configuration.isPressed ? 0.05 : 0))
            .animation(.wpTap, value: configuration.isPressed)
    }
}
```

### 3. Tick: fill now, leave after the hold, close the gap

```swift
@MainActor func toggle(_ task: TaskItem) {
    if task.isDone {                                         // undo inside the hold
        withAnimation(.wpTap) { task.isDone = false }
        return
    }
    withAnimation(.wpTap) { task.isDone = true }             // fill, check, dim; the greeting count rolls
    Task {
        try? await Task.sleep(for: .seconds(0.6))            // Hold
        guard task.isDone else { return }
        withAnimation(.wpOut) { leaving.insert(task.id) } completion: {
            withAnimation(.wpSettle) { day.moveToDone(task) }    // gap closes; next item; Done today rolls
        }
    }
}
```

### 4. The check mark draws

```swift
struct CheckShape: Shape {                 // the v9 check: (3.2, 6.2) → (5.1, 8.1) → (8.9, 4.0) in a 12 pt box
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.width * 0.267, y: r.height * 0.517))
            p.addLine(to: CGPoint(x: r.width * 0.425, y: r.height * 0.675))
            p.addLine(to: CGPoint(x: r.width * 0.742, y: r.height * 0.333))
        }
    }
}

ZStack {
    Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
    Circle().fill(Color.wpCobalt).scaleEffect(done ? 1 : 0.5).opacity(done ? 1 : 0)
        .animation(wp(.wpTap, reduceMotion), value: done)
    CheckShape().trim(from: 0, to: done ? 1 : 0)
        .stroke(.white, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
        .frame(width: 15, height: 15)
        .animation(reduceMotion ? .wpReduced : .easeOut(duration: 0.2).delay(0.05), value: done)
}
.frame(width: 25, height: 25)
```

### 5. Numbers roll

```swift
Text(greeting)                                   // AttributedString: grey words, white facts, inline Image runs
    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(tasksLeft)))
    .animation(wp(.wpSettle, reduceMotion), value: tasksLeft)

// the clock and "in N min": count down once a minute
TimelineView(.everyMinute) { context in
    Text("in \(minutesUntil(next, from: context.date)) min")
        .contentTransition(.numericText(countsDown: true))
        .animation(.wpSettle, value: minutesUntil(next, from: context.date))
}
```

### 6. The day square: two edges, two speeds

```swift
@State private var leftEdge: CGFloat = 0
@State private var rightEdge: CGFloat = 47

func select(_ i: Int) {
    let forward = i > selected
    let x = columnX(i), w = columnWidth                       // 47 pt columns, 3.75 pt gaps
    withAnimation(forward ? .wpGlide : .wpTap) { leftEdge = x }      // the edge in the direction of travel is quicker
    withAnimation(forward ? .wpTap : .wpGlide) { rightEdge = x + w }
    selected = i
}

RoundedRectangle(cornerRadius: 12.5, style: .continuous)
    .fill(.white.opacity(0.13))
    .frame(width: rightEdge - leftEdge, height: 45)
    .offset(x: leftEdge)
    .sensoryFeedback(.selection, trigger: selected)
```

### 7. Back to today: a drop of glass from the tab bar

```swift
// The native place for a control above the tab bar (iOS 26.1): the system shows and hides it.
TabView { … }
    .tabViewBottomAccessory(isEnabled: !isToday) {
        Button { select(today) } label: { Label("Back to today", systemImage: "arrow.uturn.backward") }
    }
// [verify on device] that the accessory can be a compact centred pill and that it separates from the bar like a drop.

// The custom version, if the accessory is full width: the pill and the tab bar in one glass container,
// so the system merges and separates them as liquid.
@Namespace private var ns
GlassEffectContainer(spacing: 24) {
    VStack(spacing: 10) {
        if !isToday {
            BackToTodayPill()
                .glassEffect(.regular.interactive(), in: .capsule)
                .glassEffectID("back", in: ns)
                .glassEffectTransition(.matchedGeometry)        // grows out of, and sinks back into, the bar
        }
        TabBar().glassEffect().glassEffectID("bar", in: ns)
    }
}
.animation(isToday ? .wpSettle : .wpGlide, value: isToday)     // Glide out of the bar, Settle back in
// the title block is plain text and also returns: TitleBlock().onTapGesture { if !isToday { select(today) } }
```

### 8. The header follows the scroll; only the top row stays

```swift
@State private var offset: CGFloat = 0
let collapse: CGFloat = 135                                  // until the week strip is fully under the band
let edge: CGFloat = 111                                      // the band's clean lower edge, 10 pt under the top row
var progress: CGFloat { min(max(offset / collapse, 0), 1) }
func smoothstep(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat { let k = min(max((x - a) / (b - a), 0), 1); return k * k * (3 - 2 * k) }

ScrollView { greeting; weekStrip; list }                     // the strip scrolls with the content; nothing pins
    .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in offset = y }
    .scrollTargetBehavior(HeaderSnap(collapse: collapse))   // never at rest with the strip half under the band

// derived every frame, never animated:
greeting.opacity(1 - smoothstep(0, 0.58, progress))
weekStrip.opacity(min(max((stripTop - (edge - 12)) / 50, 0), 1))   // stripTop from the same geometry
let join = smoothstep(0.28, 0.85, progress)
(Text(weekday) + Text(" · \(tasksLeft) tasks left").foregroundColor(.white.opacity(join)))
    .contentTransition(.numericText(value: Double(tasksLeft)))

// the cobalt: a tall fading bleed that contracts, under a solid band that fades in and ends in a clean edge
ZStack(alignment: .top) {
    Bleed().frame(height: edge + 264 * (1 - progress) + max(0, -offset))
    Rectangle().fill(Color.wpCobalt).frame(height: edge).opacity(smoothstep(0.35, 1, progress))
}
.ignoresSafeArea(edges: .top)

struct HeaderSnap: ScrollTargetBehavior {
    let collapse: CGFloat
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let y = target.rect.minY
        if y > 0, y < collapse { target.rect.origin.y = y < collapse / 2 ? 0 : collapse }
    }
}
```

### 9. Fold: close over the rows, grow down with a cascade

```swift
VStack(spacing: 0) {
    header.onTapGesture { withAnimation(wp(.wpSettle, reduceMotion)) { folded.toggle() } }
    if !folded {
        ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
            RowView(row).transition(.asymmetric(
                insertion: .opacity.combined(with: .offset(y: -10)).animation(.wpIn.delay(0.07 + 0.04 * Double(i))),
                removal: .opacity.animation(.easeIn(duration: 0.26))))
        }
    }
}
.clipShape(.rect(cornerRadius: 25, style: .continuous))       // the card closes over its rows
```

### 10. The first open of the day: E1 Count up

```swift
// Once a day: the first time Today becomes active on a new local calendar day.
@Environment(\.scenePhase) private var phase
@Environment(\.accessibilityReduceMotion) private var reduceMotion
@AppStorage("lastCountUp") private var lastCountUp = ""        // "2026-12-07"
@State private var shown = true
@State private var counted: Double = 1                         // 0 → 1 drives every number and icon

.onChange(of: phase, initial: true) { _, p in
    guard p == .active, lastCountUp != todayKey else { return }
    lastCountUp = todayKey
    countUp(short: false)
}
// a day change in the strip: countUp(short: true) inside the .id(day) view's .onAppear

func countUp(short: Bool) {
    if reduceMotion { shown = false; withAnimation(.wpReduced) { shown = true }; return }
    shown = false; counted = 0
    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: short ? 0.32 : 0.42)) { shown = true }   // lines; line 2 adds .delay(0.08)
    withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: short ? 0.5 : 0.78).delay(short ? 0.08 : 0.14)) { counted = 1 }
}

/// An odometer: each column rolls through its digits; the value is animatable, so SwiftUI interpolates it frame by frame.
struct OdometerText: View, Animatable {
    var value: Double                                          // target × counted
    var animatableData: Double { get { value } set { value = newValue } }
    let digits: Int                                            // columns of the final number
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<digits, id: \.self) { i in
                let k = digits - 1 - i, pw = pow(10, Double(k)), c = value / pw
                let fl = floor(c + 1e-9), lower = value - floor(value / pw + 1e-9) * pw
                let frac = k == 0 ? c - fl : max(0, lower - (pw - 1))
                ZStack {
                    Text(k > 0 && fl == 0 ? " " : "\(Int(fl) % 10)").offset(y: -frac * 19).opacity(1 - frac)
                    Text("\((Int(fl) + 1) % 10)").offset(y: (1 - frac) * 19).opacity(frac)
                }
                .monospacedDigit()                             // or measure each glyph to match proportional figures
            }
        }
        .accessibilityHidden(true)                             // VoiceOver reads the final sentence, not the count
    }
}
// usage, centred greeting: reserve the final width so the line never drifts while the digits count
// Text(String(tasksLeft)).hidden().overlay(alignment: .trailing) { OdometerText(value: Double(tasksLeft) * counted, digits: String(tasksLeft).count) }
// fallback: step a @State Int from 0 to the target on the same curve and let .contentTransition(.numericText()) roll each step

// the icons: the circle strokes on from 12 o'clock; the repeat arrows draw on while turning into place
Circle().trim(from: 0, to: counted).stroke(.white, lineWidth: 1.5).rotationEffect(.degrees(-90))
    .animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.6).delay(0.12), value: counted)
Image(systemName: "repeat").symbolEffect(.drawOn, isActive: counted < 1)       // iOS 26; check the speed on device
    .rotationEffect(.degrees(counted < 1 ? -140 : 0))
    .animation(.spring(duration: 0.62, bounce: 0).delay(0.22), value: counted)
```

### 11. The guided routine (G2): a timeline that builds after it lands

```swift
struct RoutineTimeline: View {
    @State private var built = false
    @State private var current = 2                              // the open step
    @Namespace private var ns
    var body: some View {
        ZStack(alignment: .topLeading) {
            Rail(fill: railFill(to: current))                   // grey rail; a cobalt Capsule whose height is animated
                .animation(.wpSettle, value: current)
            VStack(spacing: 0) {
                ForEach(steps.indices, id: \.self) { i in
                    StepView(step: steps[i], open: i == current, done: steps[i].isDone)
                        .clipped()                              // the closing card is clipped by its own shortening row
                        .opacity(built ? 1 : 0).offset(y: built ? 0 : 10)
                        .animation(.wpIn.delay(0.06 * Double(i)), value: built)
                }
                if allDone { EndNode().transition(.opacity.combined(with: .offset(y: 8))) }   // Slate, All done
            }
            .animation(.wpSettle, value: current)
        }
        .task { try? await Task.sleep(for: .seconds(0.3)); built = true }   // after the sheet has landed
    }
}
// StepView: the open card `.transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: -6)).animation(.timingCurve(0.16, 1, 0.3, 1, duration: 0.28).delay(0.04)),
//                                                   removal: .opacity.animation(.easeIn(duration: 0.16))))`
// the row label returns with `.animation(.wpIn.delay(0.17))`, so it never sits on top of the card's title
```

### 12. Slate: moods, the nod and the hop

The character (tile, eyes, mouth cut, brows, twelve moods, small-size rule) is specified in [`pebble-spec.md`](pebble-spec.md); this is only how Today drives it.

```swift
enum PebbleMood { case neutral, glance, happy, proud, focused, sleepy /* … the twelve in pebble-spec.md */ }
static let assistantName = "Slate"                          // one constant while a new name is chosen

@State private var mood: PebbleMood = .neutral
@State private var lastReaction = Date.distantPast

PebbleTile(mood: mood)                                       // eyes, mouth, brows animate with .wpTap
    .animation(.spring(duration: 0.44, bounce: 0.28), value: mood)   // posture: the Slate body spring (response 0.44, damping 0.72)

// a tick: glance at the row, then a happy nod; at most once every 12 s (otherwise only the glance)
func react() async {
    mood = .glance
    try? await Task.sleep(for: .seconds(0.38))
    guard Date.now.timeIntervalSince(lastReaction) > 12 else { mood = .neutral; return }
    lastReaction = .now
    mood = .happy                                            // happy carries the nod: 2.6 units down and back over 0.5 s
    try? await Task.sleep(for: .seconds(0.9))
    mood = .neutral
}

// the tick that empties the day (once a day), and the routine's last node: proud with one hop, then happy
struct Hop { var y: CGFloat = 0; var sx: CGFloat = 1; var sy: CGFloat = 1 }
PebbleTile(mood: .proud)
    .keyframeAnimator(initialValue: Hop(), trigger: dayCompletedAt) { view, h in
        view.scaleEffect(x: h.sx, y: h.sy, anchor: .bottom).offset(y: h.y * size / 100)   // y in tile units
    } keyframes: { _ in
        KeyframeTrack(\.y) {
            LinearKeyframe(0, duration: 0.09); CubicKeyframe(-14, duration: 0.2)
            CubicKeyframe(0, duration: 0.18); LinearKeyframe(0, duration: 0.48)
        }
        KeyframeTrack(\.sy) {
            CubicKeyframe(0.94, duration: 0.09); CubicKeyframe(1.03, duration: 0.2); CubicKeyframe(1, duration: 0.18)
            CubicKeyframe(0.95, duration: 0.08); SpringKeyframe(1, duration: 0.4, spring: .smooth)
        }
        KeyframeTrack(\.sx) {
            CubicKeyframe(1.04, duration: 0.09); CubicKeyframe(0.98, duration: 0.2); CubicKeyframe(1, duration: 0.18)
            CubicKeyframe(1.035, duration: 0.08); SpringKeyframe(1, duration: 0.4, spring: .smooth)
        }
    }
// breathing and the uneven blink run from one TimelineView (pebble-spec.md section 7); Reduce Motion stops both.
```

### 13. Haptics

```swift
// sensoryFeedback(_:trigger:condition:) — each plays only in its own case
.sensoryFeedback(.impact(weight: .light), trigger: completedCount) { old, new in new > old && !isDayComplete }
.sensoryFeedback(.success, trigger: completedCount) { old, new in new > old && isDayComplete }
.sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: completedCount) { old, new in new < old }
.sensoryFeedback(.selection, trigger: selectedDay)
```

### 14. Tab bar: the X3 icons fill from their solid part

```swift
// Custom symbols "weekplan.plan" / "weekplan.plan.fill" etc. (assets/tab-icons/README.md), stacked so the fill can grow.
enum TabGrowth { case from(UnitPoint), rises }   // Plan .from(UnitPoint(x: 0.354, y: 0.5)), Ideas .from(UnitPoint(x: 0.76, y: 0.76)), Inbox .rises

struct TabGlyph: View {
    let icon: String
    let growth: TabGrowth
    let isSelected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Image(icon)                                   // outline with one solid part
                .opacity(isSelected ? 0 : 1)              // fades as the fill nearly covers it, so its details never fill the cuts
                .animation(reduceMotion ? .wpReduced : isSelected ? .easeInOut(duration: 0.1).delay(0.08) : .easeOut(duration: 0.1), value: isSelected)
            Image(icon + ".fill")                         // filled, details cut out
                .opacity(isSelected ? 1 : 0)
                .animation(reduceMotion ? .wpReduced : isSelected ? .easeOut(duration: 0.12) : .wpOut, value: isSelected)
                .scaleEffect(grows && !isSelected && !reduceMotion ? 0.5 : 1, anchor: anchor)
                .mask(alignment: .bottom) {               // Inbox: the fill rises from the well (rim at y 12.4 of 24) to the top
                    Rectangle().scaleEffect(y: rises && !isSelected && !reduceMotion ? 11.6 / 24 : 1, anchor: .bottom)
                }
                .animation(reduceMotion ? nil : isSelected ? .wpTap : .wpOut, value: isSelected)
        }
        .accessibilityHidden(true)                        // the tab keeps its "Plan" / "Ideas" / "Inbox" label and selected trait
    }
    private var grows: Bool { if case .from = growth { true } else { false } }
    private var rises: Bool { if case .rises = growth { true } else { false } }
    private var anchor: UnitPoint { if case .from(let p) = growth { p } else { .center } }
}

// The selection capsule: behind the selected tab only, matched across tabs so it travels on Glide.
// Under Reduce Motion each tab gets its own id, so nothing matches and the capsule cross-fades in place.
.background {
    if selected == tab {
        Capsule().fill(.white.opacity(0.15))
            .matchedGeometryEffect(id: reduceMotion ? AnyHashable(tab) : AnyHashable("tabCapsule"), in: tabs)
            .transition(.opacity)
    }
}
// on tap: withAnimation(reduceMotion ? .wpReduced : .wpGlide) { selected = tab }
// the glyph's own .animation(_:value:) modifiers above take over inside it; the label colour uses .wpTap; press feedback is snippet 2 at 0.92
```

### 15. Slate's finish (V8f) and the light that moves a little

```swift
// Tile units: the tile is drawn in a 100 x 100 box centred on 0 (PebbleTile), so 1 unit = size / 100.
struct SlateFinish: View {
    var size: CGFloat
    var lean: CGFloat            // the posture shear (glance -0.06, focused -0.11), driven by the Slate body spring
    var lift: CGFloat            // the hop or nod offset in tile units (negative is up)
    var mouth: PebbleMark        // the cut, already in face space
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var u: CGFloat { size / 100 }
    // the light stays roughly where it is in the room: its centre moves against the lean (80%) and the lift (half); not under Reduce Motion
    private var light: CGPoint {
        guard !reduceMotion else { return CGPoint(x: -23.69, y: -29.12) }
        return CGPoint(x: -23.69 + 0.8 * (lean / 2) * (-29.12 - 50), y: -29.12 - 0.5 * lift)
    }

    var body: some View {
        if size < 28 {
            PebbleTile().fill(Color.wpCobalt)                    // flat below 28 pt
        } else {
            ZStack {
                PebbleTile().fill(RadialGradient(stops: [
                    .init(color: Color(hex: 0x3F88FF), location: 0), .init(color: Color(hex: 0x1868F9), location: 0.36),
                    .init(color: Color(hex: 0x085FF6), location: 0.6), .init(color: Color(hex: 0x0338A6), location: 1)],
                    center: UnitPoint(x: 0.5 + light.x / 100, y: 0.5 + light.y / 100), startRadius: 0, endRadius: 99.47 * u))
                LinearGradient(colors: [Color(hex: 0x5E9BFF).opacity(0.34), Color(hex: 0x5E9BFF).opacity(0)],
                               startPoint: UnitPoint(x: 0.5, y: 1), endPoint: UnitPoint(x: 0.5, y: 0.75))   // bounce
                    .clipShape(PebbleTile())
                mouth.stroke(Color(hex: 0x9CC2FF).opacity(0.3), style: StrokeStyle(lineWidth: (mouth.width + 0.8) * u, lineCap: .round))
                    .offset(y: 0.4 * 0.92 * u)                     // the lit lower edge of the cut
                    .clipShape(PebbleTile())
                mouth.stroke(.black, style: StrokeStyle(lineWidth: mouth.width * u, lineCap: .round))
                    .blendMode(.destinationOut)                     // the cut itself, through everything above
            }
            .compositingGroup()
        }
    }
}
// Eyes from 44 pt: stroke them with LinearGradient(stops: [.init(color: .white, location: 0.5), .init(color: Color(hex: 0xD3E2FF), location: 1)],
// startPoint: .top, endPoint: .bottom) and put a copy behind in Color(hex: 0x001237).opacity(0.18), offset (0.5, 1.6) units, blur(radius: 1 * u).
// The centre is animatable, so the light follows the posture spring and the hop keyframes with no extra animation.
```

## Limits of the prototype

- Liquid Glass is a CSS approximation: the lens bend, the light that follows the finger and the way the Back to today pill separates from the tab bar cannot be reproduced exactly. The prototype draws the drop and its neck as two shapes; on iOS a `GlassEffectContainer` or the tab bar accessory merges them as real glass.
- Haptics cannot play in a browser. The line under each phone names the haptic that would play, at the moment it would play.
- Springs are SwiftUI's model computed in JavaScript (response = duration, damping ratio = 1 − bounce, mass 1). The curves match the formula; the system may add its own settling tolerances.
- numericText is imitated: changed digits roll with a blur. On iOS the exact offset, blur and the handling of changed words are the system's, so check the greeting on a device.
- The count-up is drawn as an odometer in the browser. On iOS, `.numericText()` animates from one value to the next, not through every number between, so counting 0 → 11 needs either a custom odometer view or stepping the value; which one matches the prototype has to be checked on a device (section 8).
- Scrolling uses a simple model of iOS: deceleration 0.998 per ms, a rubber band of 0.55 and a 0.5 s spring back. Real UIScrollView physics differ slightly. On a phone the page scrolls unless you start the drag inside frame 5.
- The keyboard and the sheet spring are stand-ins (0.5 s springs), not the system animations. You can type on your own keyboard after tapping Add task.
- Text is Inter standing in for San Francisco, so word widths, and the distances things slide to make room, differ slightly.
- Assumptions for the prototype: Done today opens inline (section 6); in the guided routine you can go back only to a skipped step, and a finished step stays finished.
- Tapping Ideas or Inbox changes only the tab bar; those screens are not part of this work, so Today stays underneath. The icons are the outlined X3 paths from [`assets/tab-icons/final-outlined/`](assets/tab-icons/final-outlined/), drawn 18 px wide in the 0.8-scale frame (about 22 pt).
- The page runs at the display's rate; ProMotion at 120 Hz makes the same curves look smoother.
