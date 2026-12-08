# Weekplan: borrowed motion, set 2 (M8 to M14)

> Copied into the repository on 8 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/borrowed-2/`](frames/borrowed-2/) (film strips at half size). The live mock page (`borrowed-motion-2.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). Where this spec and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.


Hand-off for the SwiftUI build. iOS 26, dark only, cobalt `#085FF6`. All seven are accepted by the owner. The live prototypes are in `borrowed-motion-2.html` (same folder); every number here is the number running there. Timing names refer to the shared tokens from the Today motion spec ([`motion-spec.md`](motion-spec.md)) and the new ones at the end. API names were checked against Apple's documentation on 8 December 2026 (copies in `research/`); anything marked *(unverified)* still needs a device.

## Decided

- **M8** the task sheet fills in as it is pulled up.
- **M9** the weekly wrap, as a once-a-week screen only (a Sunday evening notification or the first open of the week), never a tab.
- **M10** collapsing into Slate is used for **closing** the listening and typing screen only. **Opening keeps the approved rise and melt** (pebble-spec, Tide Line); the owner has not changed that. The prototype plays a reverse opening only so its demo can loop.
- **M11** the capture bar rides the keyboard; the melt of the round button is part of it.
- **M12** the idea card zooms into its page. Recommended: the system zoom transition (the title is scaled with the page, not travelled). The travelling title is the costly custom option.
- **M13** one pill for connect, working, done.
- **M14** hold to delete is **H5, the page braces**. H1 to H4 were tried and set aside.

## Rules that apply to all seven

- One accent: cobalt. No red except overdue. No glow, no particles, no sparkle.
- Nothing waits on an animation: every control is usable from the first frame.
- Reduce Motion: read `@Environment(\.accessibilityReduceMotion)`. Springs become **Reduced** (`.easeInOut(duration: 0.25)`), slides and blurs drop to fades, Slate stops breathing and blinking. Anything that follows a finger keeps following it. Each table has its own Reduce Motion column.
- Haptics are written per row. Use `.sensoryFeedback(_:trigger:)`; never more than one per event.

## M8. A sheet that fills in as you pull it up

The task sheet opens at medium height with only the title, when, tag and Mark done. Drag it up and the rest arrives line by line, each line fading and rising as the sheet makes room for it; drag down and they fold away again.

Borrowed from reference 13, where a sheet opens at half height with one line and the content fades up as it is dragged to full height. Here it is the task sheet C1, and the lines are tied to the finger, not to a timer.

**Approach.** The system sheet with two detents: `.presentationDetents([.height(288), .large], selection: $detent)` (the 288 pt medium fits the title, When, Tag and the buttons). Inside, read the live sheet height with `onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }` on the sheet content. The space for content is `sheetHeight - 100` pt (the buttons are pinned with `.safeAreaInset(edge: .bottom)`, with a 15 pt gap above them).

**Per line.** Each line knows its top `y` and height `h` in the large layout (Repeat 183, note 250, Steps label 320, steps 348 / 398 / 448, Move to Inbox 515, Delete task 568). Its progress is `p = clamp((space - max(y + 5, 188)) / (h + 8))`, eased with the strong ease-out curve. Apply `.opacity(p).offset(y: (1 - p) * 18).blur(radius: (1 - p) * 3)`; Repeat uses 10 pt. The first group grows by `52 * pRepeat`. The content area ends in a 22 pt soft fade above the buttons (`.mask` with a gradient), so a line rises out of it rather than appearing on top of the buttons.

**Snap.** The system decides between medium and large. Past medium with a downward flick, the sheet closes (system).

**Check on a device** *(unverified)*: that the content reports its height continuously during the drag. If it only updates at the detents, fall back to one 0.24 s fade per detent change.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Sheet | top edge follows the finger; release snaps to medium (288 pt tall) or large, or closes past medium | finger; snap with Settle carrying the release speed | `.presentationDetents([.height(288), .large], selection: $detent)` (system drag and snap) | same (it follows the finger) | none (system) |
| Each line (Repeat, note, Steps, the three steps, Move to Inbox, Delete task) | opacity 0 → 1, rises 18 pt (Repeat 10 pt), blur 3 pt → 0; each starts when its top reaches the soft edge above the buttons and is complete once the whole line and 8 pt under it are in view | tied to the sheet height, strong ease-out of that progress | `onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }`, then `.opacity(p).offset(y: (1 - p) * 18).blur(radius: (1 - p) * 3)` per line | opacity only, still tied to the height | none |
| Repeat row | the first group grows by one row as it arrives | tied to the height | the group's `.frame(height:)` from the same progress | same | none |
| Mark done, Reschedule | pinned to the bottom of the sheet; never move | none | `.safeAreaInset(edge: .bottom)` inside the sheet | same | none |
| Today behind | dims to 42% at medium, 56% at large | tied to the height | system dimming, or `.presentationBackgroundInteraction(.disabled)` | same | none |

**Cost:** Medium. The sheet is the system sheet with `.presentationDetents([.height(288), .large], selection:)`. The reveal needs the live sheet height: read it with `onGeometryChange(for:of:action:)` on the sheet content and turn it into a 0 to 1 value per line. Two days, most of it tuning the thresholds on a device.

**Risk:** Low. The drag is the system sheet's own, so nothing fights it. It is seen every time a task is opened, and it never slows anyone down: the lines show only what fits, and a fast flick still lands on large with everything in. Check on a device that the sheet reports its height during the drag and not only at the detents [unverified]; if it does not, the fallback is a plain fade per detent.

## M9. Your own week, floating in depth

A weekly wrap: "42 done this week" counts up in the wide display face while the week's finished tasks drift slowly behind it as small chips at three depths, the far ones softly out of focus. Slate is proud, one two-tone sentence says what stood out, and Plan next week starts the next week.

Borrowed from reference 13, where thumbnails of your own saved items drift behind the title of a sheet. Here the things drifting are your own finished tasks, on black, with no gradient sky.

**Approach.** A full-screen cover with a close button. The chips live in a `TimelineView(.animation(minimumInterval: 1/30, paused: !isActive))`; each chip's position is computed from the date (base position, depth speed, a 4 pt sideways sine), so there is no physics state. Pause the timeline when the screen is not active or in Low Power Mode.

**Depths.** far: 76% size, 34% opacity, 1.9 pt blur, 5 pt/s; middle: 88%, 60%, 0.6 pt, 9 pt/s; near: 100%, 92%, sharp, 14 pt/s. 20 chips at most. The chip layer is masked by a vertical gradient so chips dim to 16% behind the number (y 255 to 418 pt) and behind the sentence (488 to 555 pt).

**Count.** The E1 odometer (Today motion spec, section 8): 0 → 42 over 0.95 s from 0.3 s, strong ease-out, every column rolling, clipped to the glyph height.

**Parallax.** A `DragGesture` gives the lean: `52 * tanh(translation / 138)` per axis; near chips take 100%, middle 58%, far 28%, the hero -10%. On release `withAnimation(.wpSettle) { lean = .zero }`.

**Slate** arrives with In at 0.1 s and turns proud at 1.28 s (his one hop). The sentence and the button rise 12 pt with In at 1.15 s and 1.35 s.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Number | 0 → 42, every column rolls like an odometer, units fastest, with a short blur on the units | count-up 0.95 s, strong ease-out, from 0.3 s | the E1 count-up (Today motion spec, section 8): `.contentTransition(.numericText(value:))` stepped by a `TimelineView` | shows 42, one 0.25 s fade | none |
| Chips, three depths | far: 76% size, 34% opacity, 1.5 pt blur, rises 5 pt/s; middle: 88%, 60%, 0.5 pt, 9 pt/s; near: 100%, 92%, sharp, 14 pt/s; each sways 4 pt sideways on a slow sine | continuous, from time | `TimelineView(.animation(minimumInterval: 1/30, paused: !active))`, positions computed from the date; `.blur(radius:)`, `.scaleEffect` | still, no drift, no blur change | none |
| Chips, arriving | fade in, far first, then middle, then near, 0.14 s apart | In 0.6 s strong ease-out, staggered | `.opacity` with `.animation(.wpIn.delay(…))` | one fade | none |
| Parallax | drag leans the layers: near moves with the finger, middle 58%, far 28%, the number 10% the other way; it never travels more than 52 pt | finger; back with Settle | `DragGesture` feeding an offset per depth; `withAnimation(.wpSettle) { lean = .zero }` on release | off | none |
| Chips behind the number | dim to 16% in the bands behind the number and the sentence, so the words always read; sharp and bright only between them | none | a `.mask(LinearGradient(stops: …))` on the chip layer | same | none |
| Slate | arrives, then proud with his one hop as the count lands | Slate body spring, hop keyframes | pebble-spec section 3 | proud, no hop | none |
| Sentence, button | rise 12 pt and fade in at 1.15 s and 1.35 s | In, strong ease-out 0.4 s | `.transition(.opacity.combined(with: .offset(y: 12)))` | fade | none |

**Cost:** Medium. One new screen. The chips are plain views in a `TimelineView(.animation)` with positions from time, so there is no physics. The count is the E1 odometer. The week summary needs a small query and copy rules. About three days with the copy.

**Risk:** Low for gestures: the drag only leans the layers and springs back, and the screen has a close button. It is seen once a week, so it never slows a task down. Battery: pause the timeline when the screen is not active. The real risk is taste: with too many chips or too much movement it turns into a screensaver, so keep 20 chips at most and the slow speeds below.

## M10. Collapsing back into Slate

Closing the listening screen, the whole black and cobalt screen contracts into Slate's tile in the dock: the cobalt band floods down as it shrinks, so it lands as the tile, squashes a little and settles with a blink while Today comes back underneath. Opening plays the same move in reverse; after Add to plan the two new tasks land in their own cards.

Borrowed from reference 11, where a full-screen splash shrinks into the app's icon and lands with a small squash on the screen behind it. Here the screen is the Tide Line and the icon is Slate.

**Scope.** Closing only. Opening keeps the approved rise and melt.

**Approach.** Draw the listening screen as one `Canvas`: a rounded rectangle (the surface), black inside, the cobalt band, Slate's face, the mouth cut out with `.destinationOut`. One progress value `m` (1 = full screen, 0 = the dock tile) drives everything, animated with `withAnimation(.wpSettle) { m = 0 }` on close.

**Geometry.** The rectangle interpolates from the full screen to the dock tile's frame (read with `onGeometryChange` on the tile, or a `matchedGeometryEffect` anchor); corner radius 20 → 50 pt as `m` grows (square-root curve). The band floods down between 25% and 80% of the way back (`cover = smoothstep(0.2, 0.75, 1 - m)`), from 190 pt to the whole shape, and the tile's light (pebble-spec V8f) fades in over the last 28%. The face travels with the shape from the band (125 pt tile size) to the tile's face (65 pt), picking up the tile's 3° tilt.

**Landing.** When `m` is within 2.5% of 0, hide the canvas and show the real dock tile with the same face (set the tile's mood before landing, so nothing changes at the hand-over). Then a squash: height 90%, width 108%, easeOut 0.07 s, back with the Slate body spring (it overshoots slightly), then one forced blink 0.2 s after landing. `keyframeAnimator(trigger: landed)` on the tile.

**Today underneath** comes back from 97% size and a 60% black overlay, both from `1 - m`.

**After Add to plan.** Insert the new rows into their cards at once with zero height (Settle opens the gap, 50 pt each), keep them invisible, and fly a copy of each row from the listening screen to its row with Glide, starting 0.12 s after the tap and 60 ms apart, title 20 → 17 pt. `matchedGeometryEffect(id: task.id, in: ns)` between the two rows works if both exist in one hierarchy; otherwise an overlay copy positioned from the two frames. When a copy lands (about 0.7 s), show the real row with a cobalt wash (30%) fading over 1.6 s. The dock tile nods (happy, then neutral after 1.3 s) with `.impact(weight: .light)`. The count rolls with Settle, 0.1 s late. Then the approved receipt.

**If a target card is off screen**, skip that row's flight: it appears with its wash only.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Screen → tile | the rounded rectangle shrinks from the full screen to the 65 pt tile; corner radius 50 → 20 pt | Settle (no bounce, so it lands exactly on the tile) | a `RoundedRectangle` frame driven by one progress value in `withAnimation(.wpSettle)`; `matchedGeometryEffect(id: "slate", in:)` to the dock tile | cross-fade, Reduced | none |
| Cobalt band | floods down from 190 pt to the whole shape between 25% and 80% of the way back, so it arrives as solid cobalt; the tile's light fades in over the last 28% | with the shape | band height from the same progress inside a `Canvas` | none, the screen fades | none |
| Face | travels from the band to the tile's face position and shrinks from 125 to 65 pt; picks up the tile's resting tilt (3°) as it lands | with the shape; mood on Tap | the same `PebbleMark` shapes, scaled by the progress | cross-fade | none |
| Words, rows, bar | fade out at once and ride the shrinking screen | Out | `.opacity` | same | none |
| Landing | Slate squashes (height 90%, width 108%) for 0.07 s, springs back with a little overshoot, then blinks once | easeOut 0.07 s, then Slate body spring; blink 0.2 s after | `keyframeAnimator(trigger: landed)` on the dock tile | no squash, no forced blink | `.impact(weight: .light)` only after Add to plan |
| Today underneath | from 97% size and 60% dark back to normal as the screen leaves | with the shape | `.scaleEffect` and an overlay from the same progress | no scale; the dark fades | none |
| New rows (after Add to plan) | each row flies from the listening screen into its card while the card opens a 50 pt gap for it; title 20 → 17 pt; the real row takes over with a cobalt wash that fades over 1.6 s | flight Glide from 0.12 s (60 ms apart), so the gap is mostly open when it lands; gap Settle; wash easeInOut 1.6 s | `matchedGeometryEffect(id: task.id, in:)` between the two rows; the insert in `withAnimation(.wpSettle)` | rows appear with the wash, no flight | as above |
| Receipt | unchanged from the approved flow ("2 tasks added" with Undo); not drawn here, so the landed rows stay in view | as approved | as approved | as approved | none |
| Opening (not used) | shown in the prototype only so the demo can loop; the app keeps the approved rise and melt (pebble-spec, Tide Line) | as approved | as approved | as approved | as approved |

**Cost:** Large. The screen must be drawn as one shape that can become the tile: a `Canvas` (or a shape) for the band and the face, shared with the dock tile through `matchedGeometryEffect`. The landing rows need the frames of the new rows in Today, which means the list must insert them before the flight starts. About a week, with Today's insert animation.

**Risk:** Medium. It is seen every time Slate closes, so it must stay short: the collapse is 0.42 s and Today is usable from its first frame. The landing rows only play when something was added; a cancel is a plain collapse. It does not touch system gestures. If Today is scrolled so a target card is off screen, the row should simply land in the list with its wash and no flight.

## M11. The composer that rides the keyboard

In Slate's typing sheet the bar (close, the wide button, and the round button) sits on top of the keyboard and moves with it as one object: up when the keyboard rises, down when you drag it away. Switching from speaking to typing, the round keyboard button runs into the wide button and the microphone buds out of its far end, while the band above shrinks in the same move.

Borrowed from reference 4, where a chat composer grows as the keyboard rises and its buttons merge into one bar. Both phones play at 0.25x; press 0.25x to see them at full speed.

**Approach.** Put the bar in `.safeAreaInset(edge: .bottom) { CaptureBar() }` on the sheet content and give it **no** animation of its own. SwiftUI lays it out above the keyboard and moves it with the keyboard's own animation, so they move as one object, including when the keyboard is dragged away with `.scrollDismissesKeyboard(.interactively)`. The wrong version (a bar with its own `.animation`) is what happens by accident.

**Melt.** Wrap the three controls in `GlassEffectContainer(spacing: 10)` and give each a `glassEffectID` in one namespace (`"close"`, `"pill"`, `"kb"` / `"mic"`). Switching mode inside `withAnimation(.wpSettle)` removes `"kb"` and inserts `"mic"`; the container morphs the keyboard button into the wide button and buds the microphone out of its far end. The prototype uses solid shapes; on device they are the glass versions.

**Same move.** The band 190 → 125 pt, the face up 20 pt and to 82%, the words riding up, and the label "Listening" → "Ready to add", all in the same Settle transaction. "Done" fades out early in the move; "Add to plan" and the cobalt fill arrive in its second half once there are words.

**Keyboard numbers** (for checking only): 333 pt tall; the bar's bottom sits 10 pt above the keyboard; with no keyboard it rests 36 pt above the bottom edge.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Keyboard | rises 266 px (333 pt) or falls; follows the finger when dragged down | system keyboard animation (prototype: spring 0.5 s, no bounce) | system; `.scrollDismissesKeyboard(.interactively)` | system | none (keyboard clicks) |
| Bar | its bottom edge is the keyboard's top minus 10 pt, every frame; with no keyboard it rests 36 pt above the bottom | none of its own: it inherits the keyboard's | `.safeAreaInset(edge: .bottom) { CaptureBar() }`, with no `.animation` on the bar | same | none |
| Round keyboard button → wide button | moves 64 pt into the wide button and its radius shrinks 25 → 16 pt while they merge like liquid; the wide button swells 17 pt and back | Settle | `GlassEffectContainer(spacing: 10)` with `.glassEffectID("kb", in: ns)` and `.glassEffectID("pill", in: ns)`, changed inside `withAnimation(.wpSettle)` | icons cross-fade in place, Reduced | none |
| Microphone | buds out of the wide button's far end and grows to its 50 pt circle, from 42% of the move | Settle | `.glassEffectID("mic", in: ns)` inserted in the same transaction | cross-fade | none |
| Band and face | band 190 → 125 pt tall; the face rises 20 pt and shrinks to 82% | Settle, the same transaction | the band height from the mode | Reduced | none |
| Words | ride up with the band; a caret appears once the keyboard is up | Settle | the same layout change | same | none |
| Wide button colour | "Done" fades out early; "Add to plan" and the cobalt fill arrive in the second half of the move, once there are words | In | `.tint(hasText ? .wpCobalt : .gray)` | same | none |

**Cost:** Small (the ride), medium (the melt). The ride is free: put the bar in `.safeAreaInset(edge: .bottom)` and SwiftUI moves it with the system keyboard animation. The melt is a `GlassEffectContainer` with the two round buttons and the wide one given `glassEffectID` in one namespace, so the system morphs them; the solid buttons here would need the glass versions. Half a day for the ride, two days for the melt.

**Risk:** Low. Keyboard and dismissal are the system's own (`.scrollDismissesKeyboard(.interactively)`), so there is nothing to conflict with. It is seen every time someone types to Slate. It never slows anyone: the keyboard sets the pace, the bar adds nothing. The wrong version is what happens by accident if the bar gets its own `.animation`, so the spec says not to animate it at all.

## M12. An idea card zooming into its page

On the Ideas tab, tapping the Salt bread card grows that card into the idea page: its surface becomes the page, and its title travels into the page header and stays the title. Then the four steps rise in one after another; swiping back from the left edge shrinks the page into its card under your finger.

Borrowed from the brief of reference 7, where a project card opens into its page and the content arrives row by row. Here the card and the page are the approved Ideas tab and idea page.

**Recommended approach.** `NavigationStack` with `.matchedTransitionSource(id: idea.id, in: ns)` on the card and `.navigationTransition(.zoom(sourceID: idea.id, in: ns))` on the idea page. The system zooms the page out of the card (corner radius 25 → 50 pt) and gives the interactive swipe back from the edge, which shrinks the page into its card under the finger.

**Page entrance.** After the zoom, the four steps rise 20 pt and fade in, In for opacity and Settle for the rise, 55 ms apart from 0.2 s; "Plan these steps" rises 12 pt at 0.46 s. Nothing blocks a tap.

**Optional, costly.** The travelling title (it moves from the card's top left to the header and stays visible) needs a custom transition outside `NavigationStack`: `matchedGeometryEffect(id: "title", in:)` and a hand-made edge `DragGesture` from the leading 30 pt that competes with the system back gesture. Not recommended unless the zoom feels wrong on device.

**Reduce Motion.** The system zoom already falls back to a cross-fade; the steps appear with one fade.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Card → page | the card's rectangle grows to the screen; corner radius 25 → 50 pt; its fill darkens from the card grey to black | Settle | `.navigationTransition(.zoom(sourceID:in:))` with `.matchedTransitionSource(id:in:)` on the card | cross-fade, Reduced | none |
| Card content | fades out in the first 30% of the move | with the zoom | part of the source snapshot (system) | fade | none |
| Title | travels from the card's top left (20 pt semibold) to the centre of the header (the wide face, 21 pt) and stays visible throughout; the two styles cross-fade between 20% and 60% | Settle | custom only: `matchedGeometryEffect(id: "title", in:)` [the system zoom scales the whole page instead] | no travel, fade | none |
| Page content | fades in between 38% and 90% of the move | with the zoom | `.opacity` from the transition progress | fade | none |
| Steps | rise 20 pt and fade in, 55 ms apart, from 0.2 s | In for opacity, Settle for the rise | `.transition(.opacity.combined(with: .offset(y: 20)).animation(.wpIn.delay(0.2 + 0.055 * i)))` | one fade | none |
| Plan these steps | rises 12 pt and fades in at 0.46 s | In | the same pattern | fade | none |
| Swipe back from the edge | the page shrinks to as little as 50% and follows the finger; release past 22% of the width (or flicked) and it lands in its card, otherwise it springs back | finger; then Settle | system with the zoom transition; custom: `DragGesture` from the leading 30 pt | the page slides with the finger, then fades | none |

**Cost:** Small with the system zoom; large with the travelling title. System: `.matchedTransitionSource(id: idea.id, in: ns)` on the card and `.navigationTransition(.zoom(sourceID: idea.id, in: ns))` on the page, about a day including the step entrance. The travelling title needs a custom transition outside `NavigationStack` (`matchedGeometryEffect` on the title and a hand-made edge swipe), about a week, and you lose the system back gesture.

**Risk:** The edge swipe is a system gesture: with the system zoom it is handled for you; a custom one competes with it and must be tested carefully. Seen often (every idea opened), so it must stay at Settle (0.42 s) and the page must be usable before the steps finish arriving. They take 0.37 s and never block a tap.

## M13. One pill for connecting, working and done

Connect Calendar is one pill that does the whole job. Tap it and the label blurs out while the pill shrinks into a thin track with a highlight sliding back and forth; on success it becomes a cobalt circle whose check draws in, then settles into its new state, Connected, instead of going back to the old label.

Borrowed from reference 14, where a Sync Events chip turns into a loading track, then a check, then the chip again. Here the end state is new information (Connected), and there is a failure path and a very fast success too.

**Approach.** One view with a state enum `idle | working | connected | failed`. The shape is one `Capsule()` whose `.frame(width:height:)` and fill change per state inside `withAnimation`; SwiftUI retargets the springs if the state changes mid-flight, which is exactly what makes a very fast success go straight from the label to the check with no track and no flicker. Do **not** add a minimum loading time.

**Sequence (success).** Tap: label `.blurReplace` out (easeIn 0.16 s, 6 pt blur). From 0.04 s, Settle to a 120 × 8 pt track at 15% white. From 0.3 s (once the track has formed), a 42 pt highlight slides along it and back, 0.87 s each way, easeInOut (`phaseAnimator`). Success: Glide to a 45 pt circle (slight overshoot), a cobalt disc, the check drawn with `Image(systemName: "checkmark").symbolEffect(.drawOn)` from 0.14 s, `.success`. After 0.95 s, Settle to the Connected pill (200 pt wide on Sources) while the check shrinks to a 22 pt badge before the label; "Connected" blurs in once the badge is mostly in place. The Sources header changes to "Calendar is on." with a blur replace.

**Failure.** Settle back to a grey pill "Could not connect" with a retry arrow, `.error`, and under it Slate (apologetic, 45 pt) with one plain line, In from 0.2 s. Tap to retry. Nothing is red.

**Inbox card.** The same component, left-anchored, 125 pt wide; "Not now" fades out when it finishes.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Label | blurs 0 → 6 pt and fades out | easeIn 0.16 s | `.transition(.blurReplace)` | fade only | none |
| Pill → track | width to 120 pt, height to 8 pt, cobalt to 15% white | Settle, from 0.04 s | one `Capsule()` with animated `.frame(width:height:)` and fill | stays a pill; the label fades | none |
| Highlight | a 42 pt bar slides along the track and back, 0.87 s each way, easeInOut; only once the track has formed | In from 0.3 s | `phaseAnimator([false, true])` on its offset | a still bar at 60% | none |
| Track → circle (success) | to a 45 pt circle with a small overshoot; a cobalt disc fills it and the check draws from the short leg | Glide; check strong ease-out 0.3 s from 0.14 s | `Image(systemName: "checkmark").symbolEffect(.drawOn)` (iOS 26) | check appears, Reduced | `.success` as the check starts |
| Circle → Connected | after 0.95 s the pill grows to its new width around the check, which shrinks to a 22 pt badge before the label; "Connected" blurs in | Settle; label In | the same capsule, new state | cross-fade | none |
| Header (Sources) | "Nothing is connected yet." becomes "Calendar is on." | In, blur replace | `.contentTransition(.opacity)` with `.blurReplace` | fade | none |
| Failure | the track opens back into a grey pill, "Could not connect" with a retry arrow; Slate, apologetic, and one plain line fade in under it. Tap to try again | Settle; In from 0.12 s | state `.failed` | fade | `.error` |
| Very fast success (under 0.3 s) | the shape is still shrinking when the answer comes; the same springs retarget to the circle, so there is no track and no flash | springs keep their speed | SwiftUI retargets springs by itself; do not add a minimum loading time | same | `.success` |

**Cost:** Small. One view with a three-state enum and one `withAnimation` per change. The check is `Image(systemName: "checkmark")` with `.symbolEffect(.drawOn)`. The track highlight is a `phaseAnimator`. Half a day, and it is reused on the Inbox card unchanged.

**Risk:** Very low. No gestures beyond a tap. It is seen rarely (connecting a source). The only way it slows anyone is if the check stays too long; it holds 0.95 s, then becomes Connected, which is also the answer. Use `.error` only for a real failure, never for a cancel in the permission dialog.

## M14. Hold to delete: the page braces

On Delete everything, pressing and holding makes the whole page brace for it. The label changes to Keep holding, a bold white band fills the button left to right over 1.2 s while the button presses down, the rows that will be deleted dim and sink toward it nearest first, and Slate's eyes widen a step at each quarter. Let go early and everything springs back; hold to the end and it says Deleting, Slate closes his eyes, the counts roll to 0, and the result appears. A quick tap only shows the hint.

Borrowed from reference 15, where a Hold to Commit button fills while held. The first version here was too quiet, so five were tried side by side (H1 to H5, below); this is H5, the one picked. No red, no glow, no particles: it is weighty and deliberate, not celebratory.

**H5 sequence.** Touch down on "Hold to delete": the label changes to "Keep holding" (blur replace), one progress value `p` runs 0 → 1 linearly over 1.2 s, and everything reads `p`: the near-white band grows from the left (the label is drawn twice, the dark copy masked to the band), the button presses to 97.5% × 94%, the five rows dim and sink nearest first, and Slate's eyes widen a step at each quarter.

**Haptics at each quarter.** Start a `Task` on press that sleeps to 0.3, 0.6 and 0.9 s (of the remaining time, if `p` was not 0) and fires `.impact(weight: .light)` each time, with a 2% dip of the button (spring 0.22 s, bounce 0.2). Cancel the task on release. At full: `.impact(weight: .heavy)`; with the result: `.success`.

**The drain on release.** If the finger lifts (or drifts more than 30 pt) before full: `withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.22 + 0.14 * p)) { p = 0 }`, the label goes back to "Hold to delete", the rows spring back past their place (spring 0.5 s, bounce 0.32), the button springs up past its size (spring 0.42 s, bounce 0.45, the thunk), Slate's eyes return on Tap. Nothing is deleted.

**Quick tap.** Under 0.3 s it only shows "Keep your finger down until it fills." above the buttons (In, 8 pt rise) for 2.4 s.

**Full.** `perform:` of `onLongPressGesture(minimumDuration: 1.2, maximumDistance: 30, perform:onPressingChanged:)` starts the delete: the label says "Deleting", Slate closes his eyes (easeInOut 0.22 s), the counts roll to 0, 70 ms apart, with `.contentTransition(.numericText(countsDown: true))`, each count right-aligned in a fixed column so 0 ends where 128 ended. After 1.2 s (or when the delete finishes, whichever is later) the page cross-fades to the result (In, strong ease-out 0.4 s); Slate opens his eyes, neutral.

**Rows.** Row `i` counted from the button (0 = History): `k = smoothstep(0.13 * i, 0.13 * i + 0.42, p)`; opacity `1 - 0.72 k`, scale `1 - 0.04 k`, offset `k * f * 32.5` pt where `f` runs from 0.25 (bottom row) to 1 (top row), so the rows gather toward the button and none leaves the list (the list keeps a 12 pt bottom padding).

**VoiceOver.** The hold is not offered. `.accessibilityRepresentation { Button("Delete everything") { confirming = true } }` with `.alert("Delete everything?", isPresented: $confirming)` saying "Your tasks, ideas, routines, tags and history leave this iPhone. This cannot be undone." with a destructive Delete and Cancel. Announce "Deleting" and then the result.

**Reduce Motion.** The band still fills (it is the progress); the label fades without blur (the old one out first, the new one 0.12 s later); the rows only dim, they do not sink; no button press, no overshoot on release; Slate's face does not change during the hold. Haptics stay.

| What moves | Property | Timing | SwiftUI | Reduce Motion | Haptic |
|---|---|---|---|---|---|
| Label | "Hold to delete" → "Keep holding" on touch down → "Deleting" at full; back to "Hold to delete" on release | Out 0.1 s, then In 0.2 s from 0.06 s, with a 3 pt blur | `Text(label).id(state).transition(.blurReplace)` | Out, then a 0.25 s fade from 0.12 s; no blur | none |
| Progress (one value) | 0 → 1 over 1.2 s while held (the rest of the way if it was not empty); everything below reads it | Hold: linear 1.2 s | `withAnimation(.linear(duration: 1.2 * (1 - p))) { p = 1 }` in `onPressingChanged(true)` | same (it is the progress) | `.impact(weight: .light)` at 25, 50 and 75% |
| Band | near-white (#F2F2F5) grows from the left edge across the 59 pt button; the label under it is drawn again in near-black and masked to the band, so the edge stays sharp and the label always reads | from the progress | a `Rectangle` of width `p * w` masked to the capsule, with the dark label copy in the same mask | same | as Progress |
| Button press | width 100 → 97.5%, height 100 → 94% with the progress; a 1.2% / 2% extra dip at each quarter | from the progress; dip spring 0.22 s, bounce 0.2 | `.scaleEffect(x: 1 - 0.025 * p - 0.012 * dip, y: 1 - 0.06 * p - 0.02 * dip)` | none | as Progress |
| Rows (Tasks, Routines, Ideas, Tags, History) | nearest first, each starting 13% of the hold after the one below and taking 42% of it: opacity 1 → 0.28, size 96%, sinking toward the button (top row 33 pt, bottom row 8 pt, so none leaves the list) | from the progress | `.opacity`, `.scaleEffect`, `.offset(y:)` per row from `smoothstep(0.13 * i, 0.13 * i + 0.42, p)` | opacity only, no sinking | none |
| Slate (65 pt, worried) | eyes 16% taller at each quarter (to 48%); at full they close (to 8% height) for "Deleting"; neutral, eyes open, with the result | eyes Tap; close easeInOut 0.22 s; open 0.3 s after the result | two posture inputs on `PebbleMark`: eye height and eyes closed (pebble-spec section 2 shapes) | face unchanged (worried, then neutral) | none |
| Release early (the drain) | the progress drains back from wherever it is; rows spring back past their place and settle; the button springs up past its size (the thunk); Slate's eyes return | Drain: timingCurve(0, 0, 0.2, 1), 0.22 + 0.14 × progress s; rows spring 0.5 s, bounce 0.32; button spring 0.42 s, bounce 0.45 | `withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.22 + 0.14 * p)) { p = 0 }`; the springs on their own values | the drain only, no overshoot | none |
| Quick tap (under 0.3 s) | the band barely starts and drains; "Keep your finger down until it fills." rises 8 pt above the buttons for 2.4 s | In, then Out | time the press in `onPressingChanged` | fade | none |
| Full (commit) | "Deleting" for 1.2 s while the counts roll down to 0, 70 ms apart (128 → 0, 412 days → 0 days), each staying in its right-aligned column | counts Settle, digits roll down | `perform:` starts the delete; `.contentTransition(.numericText(countsDown: true))` on each count | counts change with a fade | `.impact(weight: .heavy)` |
| Result | the page cross-fades to "Everything is deleted. / Weekplan starts fresh." and a cobalt Start again | In, strong ease-out 0.4 s | a state change in one transaction | fade | `.success` |
| VoiceOver | no hold: "Delete everything" is a plain button that opens a confirmation alert ("Delete everything? This cannot be undone." with Delete and Cancel) | none | `.accessibilityRepresentation { Button("Delete everything") { confirming = true } }` with `.alert` | same | none |

**Cost:** Small to medium. `onLongPressGesture(minimumDuration: 1.2, maximumDistance: 30, perform:onPressingChanged:)` with one progress value: linear on press, a fast ease-out on release. Every moving part reads that value. A `Task` plays the quarter haptics and is cancelled on release. Slate takes two extra posture inputs (eye height, eyes closed). About a day and a half.

**Risk:** Very low. It is seen once in the life of the app, so speed does not matter; 1.2 s is deliberate without feeling stuck. Up to 30 pt of drift still counts as a hold. VoiceOver gets a plain button with a confirmation alert instead of the hold, since a hold is hard to discover and perform with VoiceOver.

Other versions tried (not used): **H1 Liquid fill**: A light grey liquid rises up the whole page as you hold, its surface sloshing with the speed of the rise; let go and it settles back; at the end it drains away. The most dramatic, but it turns a careful moment into a spectacle.; **H2 The page reacts**: The rows dim and sink toward the button one by one; let go and they spring back; the counts roll to 0. Kept in H5.; **H3 Ring around the button**: A thick white line traces the button's outline while the button presses down; let go and it springs back with a thunk. Clear but generic; its press and thunk are kept in H5, half as deep.; **H4 Slate holds his breath**: Slate, large, grows taller, leans back and widens his eyes at each quarter while a bold white band fills; he exhales on release and closes his eyes at the end. The band and his eyes are kept in H5.

## Tokens

New tokens are each used by one prototype; the reason is in the last column.

| Token | SwiftUI | Value | Used for |
|---|---|---|---|
| Tap | `.snappy(duration: 0.3)` | response 0.30, damping 0.85 | presses, Slate's face |
| Settle | `.smooth(duration: 0.42)` | response 0.42, damping 1 | sheet snaps, the collapse into Slate, the zoom, the melt, the pill's shape |
| Glide | `.snappy(duration: 0.46)` | response 0.46, damping 0.85 | rows flying into their cards (M10), track to circle (M13) |
| Out | `.easeIn(duration: 0.14)` | 0.14 s | content leaving |
| In | `.timingCurve(0.16, 1, 0.3, 1, duration: 0.24)` | 0.24 s | content arriving |
| Reduced | `.easeInOut(duration: 0.25)` | 0.25 s | every spring under Reduce Motion |
| Slate body | `.spring(duration: 0.44, bounce: 0.28)` | response 0.44, damping 0.72 | the landing squash springing back (M10), the hop (M9) |
| Open (new) | `.smooth(duration: 0.5)` | response 0.5, damping 1 | the sheet presenting (M8) and Slate opening into the screen (M10): the same as the system sheet, a touch calmer than Settle for a move that covers the screen |
| Hold (new) | `.linear(duration: 1.2)` | 1.2 s | the delete fill (M14): progress must be honest about time, so no easing |
| Drain (new) | `.timingCurve(0, 0, 0.2, 1, duration: 0.22…0.36)` | fast start | the fill emptying (M14): it must start at once so letting go feels instant |
| Count (new) | `.timingCurve(0.16, 1, 0.3, 1, duration: 0.95)` | 0.95 s | the weekly number (M9): longer than E1's 0.78 s because the number is the whole screen |
| Drift (new) | positions from time in a `TimelineView` | 5, 9 and 14 pt/s | the chips (M9): continuous, not an animation |

## Limits of the prototype

- Haptics are written under each phone when they would play; a browser cannot play them.
- The keyboard is a drawing. On a device the system draws it and sets its curve; the bar must take that curve, which `.safeAreaInset` does.
- Liquid Glass is approximated with CSS; the M11 melt uses solid shapes and a blur threshold, where the app would use `GlassEffectContainer`.
- Springs here are SwiftUI's own model with the same numbers, so timings match; the system sheet and keyboard curves are close stand-ins.
- Text uses Inter in place of SF Pro, so widths differ by a few points.
