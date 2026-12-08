# Slate celebrates: hand-off

> Copied into the repository on 8 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/celebrate/`](frames/celebrate/). The live mock page (`celebrate.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). Where this spec and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.


Decided by the owner on 8 December 2026: **Y3 Wave** is the everyday celebration (the tick that finishes the day) and **Y6 Takeover** is the rare one (the week is done; the first task ever). The live prototypes are in `celebrate.html` next to this file; every number below is the number running there.

Units: the prototype draws at 0.8 of the phone, so **1 pt = 0.8 px**. Values are given in pt, with the prototype's px in brackets where it helps. Times are in seconds **from the moment the last tick lands** (touch-up). Token names (Tap, Settle, In, Out, Slate body, Reduced) are the ones in [`motion-spec.md`](motion-spec.md).

Rules that still hold: Slate's body is the only thing that bounces. The list, the header and the tab bar move without overshoot. No confetti, no glow, no sparkles.

---

## 1. Y3 Wave (everyday)

One hop in the dock sends a wave up Today. Each part lifts and lands as the wave passes it. Done today rolls as the wave reaches it, and the greeting turns over to "Everything is done." word by word. It takes 1.96 s and never blocks anything.

### Timeline

| t (s) | What | Values | Curve |
|---|---|---|---|
| 0 | The last tick | Exactly as motion-spec section 1: press, fill, check, dim, strike, 0.6 s hold, leave (Out 0.14), gap closes (Settle from 0.73). **The greeting does not change at 0.1**; it waits for the wave. | as section 1 |
| 0.80 | Slate crouches | height 0.85, width 1.18 (area kept), anchored at the bottom centre; face **happy** | easeInOut 0.11 s |
| 0.92 | He hops | up 42.5 pt (34 px) in 0.24 s; stretch from speed, 1 + 0.00017 × px/s, up to 1.05; leans back 4° over the hop | quadratic ease-out |
| 0.94 | Face | **proud** (brows up) | Tap |
| 1.16 | Hang | 0.06 s, drifting up 1.9 pt | sine |
| 1.22 | He falls | 0.21 s | quadratic ease-in |
| 1.43 | He lands | squash to 0.82 in 40 ms, then rings out: period 0.26 s, damping 0.45; face **happy** (it stays happy while the day is empty) | Slate body |
| 0.90 to 1.83 | **The wave** | It starts at the tab bar as he pushes off and climbs **0.64 ms per pt** (0.8 ms per px), about 1560 pt/s. Each part lifts by its amount in 0.15 s (easeOut), then settles in 0.29 s (easeInOut), **0.44 s** in all, no overshoot. | see the next table |
| 1.215 | Done today | rolls 11 to 12 (Settle); its circle squeezes 12% and rings out (0.3 s, damping 0.6) | Settle |
| 1.338 | Greeting, line 2 | the old line leaves: Out 0.14, drops 7.5 pt, blur 2.5 pt | Out |
| 1.355 | Greeting, line 1 | " You have" leaves (Out 0.14); "Good evening." re-centres from 1.455 | Out, then Settle |
| 1.478 / 1.548 / 1.618 | "Everything" / "is" / "done." | each rises 15 pt and fades in, blur 2.5 pt to 0, 0.30 s, 70 ms apart | In (0.16, 1, 0.3, 1) |
| 1.96 | Rest | "Good evening. / Everything is done.", Done today 12, Slate happy | |

### The wave, part by part

| Part | Arrives (s) | Lift |
|---|---|---|
| Tab bar | 0.90 | 6 pt (5 px) |
| Done today | 1.215 | 10 pt (8 px) |
| Add task card | 1.254 | 11 pt (9 px) |
| Week strip | 1.300 | 14 pt (11 px) |
| Header cobalt (the bleed) | 1.280 | stretches 50 pt (40 px) down, over 0.55 s |
| Greeting line 2 | 1.338 | 17.5 pt (14 px) |
| Greeting line 1 | 1.355 | 16 pt (13 px) |
| Title block and both glass buttons | 1.390 | 12.5 pt (10 px) |

Arrival = 0.92 + (distance above the tab bar in pt) × 0.00064 s. In code, compute each part's delay from its measured centre: no table is needed.

**Strengthened after the pick.** The first version lifted 5 to 11 pt and climbed about 2500 pt/s, so every part moved at nearly the same moment and the wave read as a twitch. Now it lifts 6 to 17.5 pt and takes 0.18 s to reach the top, long enough to be seen travelling at normal speed on a phone. Each part still moves for only 0.44 s.

### With the three-line greeting

The greeting is centred, with the NB6 icons (orange ticked coin, green arrows, white and purple calendar page), at 22 pt icons and 18 pt semibold text. When an earlier tick in the evening removes a kind, the everyday tick re-counts it as motion-spec section 1 has it: "and [arrows] 1 routine" leaves (Out 0.14), and "1 task" re-centres (Settle from +0.22 s). "Left today." first slides along line 3 to its final x, then rises 27.5 pt to join line 2 (Settle). It must never cross the task words. The week strip and the list rise 27.5 pt (one line) in the same transaction. By the last tick the greeting is always two lines ("Good evening. You have / [coin] 1 task left today."), so the wave's word turn always starts from two lines.

In SwiftUI the greeting is one `Text`. Its re-count is the system re-layout with `.contentTransition(.numericText())` and a cross-fade of the changed runs. "Left today." moving up as an object is a prototype nicety; do not build it by hand.

### Haptics

`.success` at the tick (unchanged). `.impact(flexibility: .soft, intensity: 0.5)` when he lands (1.43).

### Reduce Motion

No hop and no wave. The face turns proud with a 0.25 s cross-fade (Reduced), then happy. The greeting and Done today change with `.contentTransition(.opacity)` at 0.1 s, as the motion spec has it today.

### Input

Never blocked. Nothing moves more than 17.5 pt. A tap anywhere ends the celebration in 0.28 s (every part goes to rest, easeInOut) **and still does what it hit**. A tap on Slate ends it and opens capture as usual.

### SwiftUI approach (about 1.5 days)

- **Trigger:** the existing `dayCompletedAt` (motion-spec snippet 12), gated by `CelebrationPolicy.shouldPlay(.dayDone)` (section 3).
- **Slate:** the existing `keyframeAnimator` on the dock tile, with the hop's values above. Tracks: `y`, `sx`, `sy`, `rotation`, plus a 60 ms-lagged `faceY` track for the face's follow-through (up to 6 face units).
- **The wave:** a `WaveLift` view modifier on each part: `.keyframeAnimator(initialValue: 0, trigger: waveTrigger) { content, y in content.offset(y: y) } keyframes: { _ in KeyframeTrack { LinearKeyframe(0, duration: delay); CubicKeyframe(-amount, duration: 0.15); CubicKeyframe(0, duration: 0.29) } }`. `delay = 0.12 + (tabBarTop - partMidY) * 0.00064` comes from `onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY }`. Apply it to Done today, the Add task card, the strip, both greeting lines, the title block and the two glass buttons. The bleed's height gets the same keyframes, 50 pt, over 0.55 s.
- **Tab bar:** if the bar is the custom one from snippet 14, give it a `WaveLift` of 6 pt. If it becomes the system Liquid Glass `TabView` bar, leave it out *(unverified that the system bar takes an offset)*.
- **The word turn:** show the greeting's new line through a `TextRenderer` (iOS 17+) whose `Animatable` elapsed time drives each word's offset, opacity and blur. Mark the words with a `TextAttribute`, as in Apple's "Create custom visual effects with SwiftUI" sample. Fallback: an `HStack` of three `Text` words, each with `.transition(.opacity.combined(with: .offset(y: 15)))` and staggered `.animation(.wpIn.delay(...))`; VoiceOver then reads the combined label. *(Verify the renderer's per-word timing on a device.)*
- **Done today:** set the count inside the wave (`Task.sleep` until 1.215 s) with the existing `.contentTransition(.numericText(value:))`.
- No Canvas, no shader.

---

## 2. Y6 Takeover (rare)

The cobalt field opens out of Slate. He flies up through drops as if a camera follows him, stops, and blinks. Only then does the week count up to its real total while the week row fills day by day, then the line, then the buttons. It is 4.0 s to the full card, and one tap gets you there at once.

### When

- **The week is done:** the last open task of a week (Monday to Sunday) that had at least 5 tasks, ticked on Friday or later. It **replaces** that day's Y3.
- **The first task ever:** the same motion. The copy is "Your first task is done.", with no count and no week row, and one button, **Continue**.

### Content (the app's sample week, from the v11 data)

| | |
|---|---|
| Count | **35**, tasks done Monday to Sunday (11, 6, 3, 8, 5, 0, 2) |
| Label | "tasks done this week" |
| Week row | the strip's own letters with each day's count: M 11, T 6, W 3, T 8, F 5, S 0, S 2 |
| Line | "Your week is done." |
| Primary button | **See next week**: opens Today on Monday 14 December. The week's last task was "Plan next week", so the button says what it does, not what you just did. |
| Secondary | **Done**: closes the field back into the dock |

Only tasks are counted; routines and events are not.

### Layout (pt from the top of the 874 pt screen; prototype px in brackets)

Slate 150 pt tile, bottom at 375 (300). Count, 75 pt Inter Tight semibold, tabular, at 395 (316), clipped to its 82 pt line. Label 16.9 pt at 478 (382). Week row: 7 cells, 42.5 × 52.5 pt, radius 12.5, gap 7.5, at 522 (418). Line 25.6 pt semibold at 608 (486). Primary button: white capsule, 55 pt tall, 19 pt margins, cobalt `#0650D6` label, at 730 (584). Done at 795 (636).

The field is a vertical gradient: `#0A63FF` at the top, `#085FF6` at 38%, `#0650D6` at the bottom.

### Timeline

| t (s) | What | Values | Curve |
|---|---|---|---|
| 0 | The last tick | as motion-spec section 1; `.success` | |
| 0.60 | Crouch | height 0.85 | easeInOut 0.11 s |
| 0.72 | The field opens out of him | a circle from the dock tile's centre, radius 0 to 1125 pt, 0.48 s | (0.55, 0, 0.2, 1) |
| 0.72 | He flies to centre | 0.48 s; scale 1 to 2.3 (65 to 150 pt); leans back 8° and returns; stretch from speed; face **proud** | x easeInOut, y (0.2, 0.6, 0.3, 1) |
| 0.90 to 1.95 | Camera follows | the drop speed ramps 0.90 to 1.10, holds to 1.60, eases off by 1.95 (easeInOut) | |
| | Drops | 26 ellipses in 3 depths (0.3, 0.62, 1.0); at full speed 2125 pt/s × depth; vertically stretched by 1 + 2.2 × depth × speed share. Colours `#9DC2FF` 30%, `#6FA6FF` 34%, `#4A8FFF` 42% (near drops lighter, never dark) | |
| 1.60 | Overshoot | he rises on 22.5 pt as the camera slows, and settles by 2.35 without overshoot; a 5% squash at 2.28 | lift curve |
| 1.95 | He stops | face **neutral**; `.impact(flexibility: .soft, intensity: 0.6)` | |
| 2.05, 2.18 | Double blink | close 70 ms, open 120 ms | |
| 2.22 | Count appears | fades in, rises 10 pt | In 0.30 |
| 2.28 to 3.18 | **The count** | 0 to 35, the E1 odometer: each column rolls, the units fastest, a leading zero stays blank, travel 37.5 pt, up to 2 pt motion blur; face **happy** | (0.16, 1, 0.3, 1), 0.90 s |
| 2.30 / 2.34 | Week row, label | fade in, rise 10 pt | In 0.30 |
| as the count passes each day's running total (11, 17, 20, 28, 33, 35) | A day fills | white 12% to 96%, label to cobalt, scale 0.94 to 1. Saturday has nothing planned and stays empty. **Sunday fills last, as the count lands on 35.** | In over 1 count |
| 3.18 | The count lands | `.impact(weight: .light)` | |
| 3.32 | The line | fades in, rises 10 pt | In 0.32 |
| 3.60 / 3.68 | See next week / Done | fade in, rise 15 pt / fade | In 0.34 / 0.32 |
| 4.02 | The card waits | Slate floats ±2.8 pt over 3.2 s and breathes | |
| Done | Closing | the card Out 0.14; the field closes into the dock tile, 0.46 s, curve (0.5, 0, 0.7, 0.2); Slate flies back as it closes (x easeInOut, y quadratic ease-in, scale 2.3 to 1) and lands with a 0.82 squash; Today is there, finished | |

### Input

Modal by design. **The first tap at any moment jumps to the full card in 0.28 s.** Done closes in 0.46 s, so getting back takes under 1 s at worst. Swipe down also closes. The field never closes by itself.

### Reduce Motion

The field fades in over 0.25 s. Slate appears at the centre (cross-fade). The card shows 35, the full week row, the line and the buttons together in one 0.25 s fade. Done fades it all out.

### VoiceOver

The field is a modal (`.accessibilityAddTraits(.isModal)`), focused on the line. Its label is "Your week is done. 35 tasks done this week." The counting digits and the week row are hidden from accessibility; the buttons are "See next week" and "Done".

### SwiftUI approach (about 2.5 to 3 days)

- **Where:** an overlay in the root `ZStack` above the `TabView`, not a `.sheet` or `fullScreenCover`, so the field can grow from the tile.
- **The field:** `Rectangle().fill(gradient).mask { Circle().frame(width: 2 * r, height: 2 * r).position(dockCenter) }`, with `r` animated by `withAnimation(.timingCurve(0.55, 0, 0.2, 1, duration: 0.48))`.
- **Drops:** one `Canvas` inside `TimelineView(.animation)`. The camera offset is the integral of the speed curve above, precomputed as a 200-entry table. No shader.
- **Slate:** the dock tile is drawn in the overlay while the field is up. Use `matchedGeometryEffect` from the dock, or a `keyframeAnimator` with the tracks above (position, scale, sx, sy, rotation, faceY).
- **The count:** the E1 `OdometerText` from motion-spec section 8, at 75 pt, inside a clipped frame.
- **The week row:** an `HStack` of 7 `DayCell`s. Each fill time is known in advance: tᵢ = 2.28 + 0.90 × curve⁻¹(runningTotalᵢ / 35), with curve (0.16, 1, 0.3, 1). So each cell gets `.animation(.wpIn.delay(tᵢ))`, with no shared clock.
- **Line and buttons:** `.transition(.opacity.combined(with: .offset(y: 10)))` with staged delays; `sensoryFeedback` for the two impacts.

---

## 3. Settings and frequency

**Settings, Slate: "Celebrations: Full / Small / Off"**, default Full.

- **Full:** Y3 every day, Y6 for the week and the first task.
- **Small:** Y5, a hop in the dock with a glass ripple, about 1 s. **Assumed; the owner has not chosen Small yet.**
- **Off:** no celebration motion. The success haptic, "Everything is done." and the count still change.

**The frequency rule** (one `CelebrationPolicy`, persisted in `@AppStorage`):

1. One celebration per moment, one Full a day, one takeover a week. The first-task takeover counts as that week's.
2. The takeover replaces that day's wave. Never both.
3. Never two within 15 minutes. The smaller one is dropped, not queued.
4. Only for a tick made by hand, on screen, in Today. Ticks from a widget, the Watch, Siri, a Shortcut or another device never celebrate; Slate is simply happy when Today is next opened.
5. Earned once: untick and finish the day again, and the second time is Small.
6. After three Full celebrations skipped in a row, Slate switches to Small. Settings shows one line: "Switched to Small because you skip them."
7. Low Power Mode plays Small. Reduce Motion plays the Reduce Motion versions above.

| Moment | Full | Small (assumed Y5) | Off | At most |
|---|---|---|---|---|
| The day is done | Y3 Wave | Y5 | face, haptic, words | once a day |
| The week is done (new) | Y6 with count and week row | Y5 | face | once a week |
| The first task ever | Y6, "Your first task is done.", Continue | Y5 | face | once, ever |
| A routine finished | the decided node hop in the guided sheet; Y3 when the sheet closes if the day is now done | node hop | node face | per routine |
| Inbox zero | Y5, proud | Y5 | face | once a day |
| Long overdue, finally (7+ days late) | Y5 with relief: eyes close, he sinks 6%, then happy | Y5 | face | once a day |

---

## 4. Replacement for motion-spec.md section 6 ("The last task of the day")

[`motion-spec.md`](motion-spec.md) is not edited here. When it is updated, replace its section 6 with the following.

> ## 6. The last task of the day
>
> The last tick plays the success haptic instead of the light tap, and the emptied header folds away as the row leaves. Then Slate celebrates with **Y3 Wave** ([`celebrate-spec.md`](celebrate-spec.md) section 1): he crouches and hops 42.5 pt in the dock, and the push sends a wave up Today. The tab bar, Done today, Add task, the week strip, the greeting and the title each lift 6 to 17.5 pt and land, 0.44 s each, without overshoot, as the wave climbs about 1560 pt a second. Done today rolls to 12 as the wave reaches it, and the greeting turns over to "Everything is done." word by word. He lands with a squash and stays happy. It lasts 1.96 s from the tick and never blocks a tap; a tap ends it at once and still does what it hit. No confetti, no glow; the moment belongs to Slate and to Today itself.
>
> **Tried:** a 9 pt hop alone (easy to miss at dock size), and six fuller celebrations (v23: launch, liquid tide, wave, stack, small, takeover). **Decided:** Y3 Wave daily; Y6 Takeover when the week is done and for the first task ever (`celebrate-spec.md` section 2). It is played at most once a day, by the rule in `celebrate-spec.md` section 3, and only if Settings, Slate, Celebrations is Full.
>
> | What moves | Property | Timing | Delay | SwiftUI | Reduce Motion | Haptic |
> |---|---|---|---|---|---|---|
> | Haptic | the last task plays success instead of the light impact | | at touch-up | `.sensoryFeedback(trigger: doneCount) { isDayComplete ? .success : .impact(weight: .light) }` | unchanged | `.success` |
> | Press, circle, hold, row | as section 1 | as section 1 | as section 1 | as section 1 | as section 1 | |
> | Header and gap | the emptied part's header fades and its 62.5 pt close; Add task takes its place | Out; Settle | with the gap | a header shown only while the card has tasks | Reduced | |
> | Slate hop | crouch to 0.85 in 0.11 s; up 42.5 pt in 0.24 s (quadratic ease-out), stretch from speed up to 1.05, lean back 4°; 0.06 s hang; down 0.21 s (quadratic ease-in); land 0.82, ringing out at a 0.26 s period, damping 0.45 | keyframes, 0.75 s | 0.80 s | `keyframeAnimator(trigger: dayCompletedAt)` (snippet 12, new values) | none | `.impact(flexibility: .soft, intensity: 0.5)` at landing (1.43 s) |
> | Slate face | happy at the crouch, proud (brows) at 0.94 s, happy at the landing; stays happy while the day is empty | Tap | 0.80 s | moods per `pebble-spec.md` | cross-fade proud, then happy | |
> | The wave | each part lifts and settles: 0.15 s easeOut up, 0.29 s easeInOut down, no overshoot; tab bar 6 pt, Done today 10, Add task 11, strip 14, greeting line 2 17.5, line 1 16, title and glass buttons 12.5; the header cobalt stretches 50 pt over 0.55 s | 0.44 s each | 0.92 s + 0.64 ms per pt above the tab bar | a `WaveLift` keyframe modifier per part, delay from `onGeometryChange` | none | |
> | Done today | 11 to 12 rolls as the wave reaches it; its circle squeezes 12% | Settle | 1.215 s | `.contentTransition(.numericText(value:))` | opacity at 0.1 s | |
> | Greeting | "Good evening. You have / [coin] 1 task left today." becomes "Good evening. / Everything is done.": the old line leaves (Out 0.14, down 7.5 pt, 2.5 pt blur), "You have" leaves and "Good evening." re-centres (Settle), then "Everything", "is" and "done." rise 15 pt, 70 ms apart | Out, Settle, In 0.30 | 1.338 s | `TextRenderer` per word *(verify)*; fallback three words with staggered transitions | `.contentTransition(.opacity)` at 0.1 s | |
> | Untick from Done today | Done today opens like a card; untick: the task returns, the header returns, Slate goes back to neutral; finishing the day again plays Small | as section 1 | | the same model | Reduced | `.impact(weight: .light, intensity: 0.5)` |
>
> Also update `pebble-spec.md` section 3 "Hop (proud, day done)" with the hop values above, and add the Celebrations row to Settings.
