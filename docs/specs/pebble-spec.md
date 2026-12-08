# Pebble: build hand-off

> Copied into the repository on 8 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/slate/`](frames/slate/). The live mock page (`pebble-final.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). Where this spec and [`../decisions.md`](../decisions.md) disagree, the decisions list is newer.


The final Pebble is a solid cobalt soft tile with two white eyes, a mouth that is a real cut through the tile, and brows that appear only when a mood needs them (face C4 with brows B1). The live reference is `pebble-final.html` in this folder; every number below is the number running there. It is vector SwiftUI. No Metal is needed.

Colours: tile `#085FF6`. Eyes and brows `#FFFFFF`. The mouth is a cut, so it shows whatever is behind the tile. A faint top-edge light (`#A9CCFF`, 50% opacity, blurred 3.5 units, offset 6 units down, clipped to the tile) and, in the dock, a shadow of `0 5 10` black at 50%.

## 1. Geometry

All values are in **units of a 100 × 100 frame** (call the frame size D; the dock uses D = 65 pt, so 1 unit = 0.65 pt). Origin is the frame centre, y points down.

### Tile

| Property | Value | As a fraction of D |
|---|---|---|
| Shape | superellipse `|x/a|^n + |y/a|^n = 1` | |
| Exponent n at rest | 3.7 | |
| Half-extent a at n = 3.7 | 46.3 units | 0.463 D (tile 60.2 pt wide at D = 65) |
| Rest scale | x 1.00, y 1.03, anchored at the bottom centre | |
| Rest lean | rotate −3° about the bottom centre | |
| Area rule | when n changes, rescale a so the area stays equal to a circle of diameter D | |

A `RoundedRectangle(cornerRadius: 0.32 × width, style: .continuous)` is a close fallback if a custom superellipse is not wanted (not verified against the mock).

### Face

The face is one group: `translate(3, −7)`, then `scale(0.92)`, then mood gaze `translate(gx, gy)` and tilt `rotate(tilt)`. Coordinates below are inside that group (multiply by 0.92 and add (3, −7) to get frame units).

| Part | At rest (neutral) | Frame position (fraction of D) |
|---|---|---|
| Eyes | two vertical strokes, length 7, width 12.5, centres at x = ±11, y = −4 | left (−0.071, −0.107), right (0.131, −0.107); stroke 0.115 D |
| Mouth (cut) | a short stroke: length 8.45, width 4.37, centred at (4, 13), rotated −8°, its centre lifted 0.9 (one end higher) | centre (0.067, 0.050); length 0.078 D; width 0.040 D |
| Brows | hidden at rest (opacity 0) | |

Every mark is a **centre line of 9 points** drawn as a round-capped stroke. Kinds:
- `bar(h)`: a vertical stroke of length h (drawn as a hair-thin loop, x = −0.3 cos(πs), so the turn at the top has no cusp).
- `arc(w, h)`: a horizontal stroke of length w whose middle is raised by h (h > 0 is a ∩, h < 0 a ∪), then rotated by `a` degrees and offset by (dx, dy).
Morphing between any two marks is a straight interpolation of the 9 points and the width. The page's `linePts()` is the reference implementation.

## 2. Moods

Twelve moods, each entered from neutral. Eyes and mouth use the **Tap** spring; posture uses the body spring (section 3).

### Eyes and gaze

| Mood | Left eye | Right eye | Pair centre y | Spacing (±x) | Gaze (gx, gy) | Tilt | Blinks | Habit while held |
|---|---|---|---|---|---|---|---|---|
| neutral | bar 7, w 12.5 | bar 7, w 12.5 | −4 | 11 | 0, 0 | 0 | yes | |
| listening | bar 10, w 13 | bar 10, w 13 | −6 | 11.5 | 0, 0 | 0 | yes | eye height +6% × voice level |
| thinking | arc 9.5×0 rot −6, w 7.5 | bar 3.5, w 10.5 | −5 | 10 | 6, −6 | −8° | yes | gaze drifts ±2.2 at 1.9 rad/s |
| speaking | bar 5.5, w 12.5 | bar 5.5, w 12.5 | −4 | 11 | 0, 0 | 0 | yes | gaze lifts 0.6 × level |
| happy | arc 14×5.5, w 5.8 | same | −4 | 11.5 | 0, 0 | 0 | no | |
| proud | arc 14.5×6.5 rot −12, w 6 | arc 14.5×6.5 rot +12 | −7 | 12 | 0, 0 | 0 | no | |
| focused | bar 4, w 11.5 | bar 4, w 11.5 | −3 | 10.5 | −5, −4 (toward the row) | 0 | no | |
| worried | bar 4.5, w 10.5, rot +12 | bar 4.5, rot −12 | −2 | 11 | −3, 2 | 0 | yes | double glance down every 3.4 s |
| confused | bar 8, w 12 | bar 4, w 10.5, 2 higher | −4 | 11 | 0, 0 | −7° | yes | tilt wobble 5° decaying |
| apologetic | arc 10×−1.5 rot −14, w 6 | arc 10×−1.5 rot +14 | 0 | 11.5 | 0, 2 | 0 | no | |
| sleepy | arc 3.5×0, w 9.5 | same | −1 | 11 | 0, 0 | 0 | yes | lids drop 18% every 4.2 s |
| asleep | arc 12×−4.5, w 5.6 | same | 0 | 11.5 | 0, 0 | 0 | no | deeper, slower breathing |
| glance (reaction) | as neutral | as neutral | −4 | 11 | toward the ticked row, then back | 0 | no | |

### Mouth (the cut)

| Mood | Shape | Length w | Curve h | Width t | Offset (dx, dy) | Rotation | Moves |
|---|---|---|---|---|---|---|---|
| neutral | arc | 8.45 | −0.9 | 4.37 | 4, 13 | −8° | |
| listening | arc (closed, still) | 6.5 | 0 | 4.14 | 4, 13 | 0 | |
| thinking | arc, pursed aside | 5.85 | 0 | 4.26 | 8, 12 | −16° | |
| speaking | arc | 7.15 | 0 | 4.37 | 4, 13 | 0 | width + 7 × voice level (opens per syllable) |
| happy | arc, closed curve up | 8.3 | −2.1 | 4.6 | 5, 12 | −10° | |
| proud | arc, slightly wider | 9.9 | −2.6 | 5.15 | 4, 12 | −8° | |
| focused | flat line | 7.8 | 0 | 3.92 | 3, 13 | 0 | |
| worried | down curve | 7.8 | 1.6 | 4.14 | 5, 14 | −8° | |
| confused | small o (bar 0.5) | | | 6.5 | 7, 13 | 0 | |
| apologetic | low down curve | 7.8 | 1.4 | 4.14 | 3, 15 | +6° | |
| sleepy | slack slot | 6.5 | 0 | 4.7 | 4, 14 | 0 | yawn: width + 5 for 1.6 s every 7.5 s |
| asleep | closed gentle curve | 6.5 | −1.3 | 3.92 | 4, 14 | 0 | |

### Brows (B1: on demand)

Hidden (opacity 0) in every mood not listed. Stroke width 3.2 to 3.4. Positions are in face units (dx is the brow centre).

| Mood | Left brow | Right brow | Why |
|---|---|---|---|
| thinking | hidden | arc 7×1.4 at (11, −23), rot −8° | one raised brow = curious |
| focused | flat 6 at (−11, −17.5) | flat 6 at (11, −17.5) | short, flat, slightly lowered: concentration, not anger (fixes F2d) |
| worried | flat 7 at (−11, −19.5), rot −11° | flat 7 at (11, −19.5), rot +11° | inner ends up |
| confused | hidden | arc 7×1.3 at (11, −24), rot −12° | one brow only |
| apologetic | flat 7 at (−11, −17), rot −13° | flat 7 at (11, −17), rot +13° | inner ends up, lower |
| proud | arc 6.5×1.2 at (−12, −24) | arc 6.5×1.2 at (12, −24) | raised, short |

Brows fade in and out with the Tap spring as part of the mood change.

### Posture

Posture is applied to the whole tile, anchored at the bottom centre: `translate(0, ty) · rotate(rest −3° + rot) · shear(x by −sh/2 per unit of height) · scale(sx, sy × 1.03)`.

| Mood | n (exponent) | sx | sy | ty (units) | Lean sh | Extra rot | One-shot |
|---|---|---|---|---|---|---|---|
| neutral | 3.7 | 1 | 1 | 0 | 0 | 0 | |
| glance | 3.7 | 1 | 1 | 0 | −0.06 | 0 | |
| listening | 3.4 | 0.95 | 1.07 | 0 | 0 | 0 | sy + 1.6% × voice level |
| thinking | 3.7 | 1 | 1 | 0 | +0.12 (leans back) | +2° | |
| speaking | 3.6 | 1 | 1 | 0 | 0 | 0 | sy + 3%, sx − 1.2% × voice level |
| happy | 3.6 | 1 | 1 | 0 | 0 | 0 | nod |
| proud | 3.5 | 1 | 1.03 | 0 | 0 | 0 | hop (once) |
| focused | 3.7 | 1 | 1 | 0 | −0.11 (leans toward the row) | 0 | |
| worried | 3.7 | 1 | 0.93 | 3 | −0.05 | 0 | |
| confused | 3.7 | 1 | 1 | 0 | +0.05 | −4° | |
| apologetic | 3.6 | 1 | 0.94 | 2 | 0 | −2° | |
| sleepy | 3.2 | 1 | 0.93 | 3 | 0 | 0 | |
| asleep | 2.6 (melts) | 1.10 | 0.84 | 5 | 0 | 0 | |

## 3. Motion

Tokens are the ones in [`motion-spec.md`](motion-spec.md).

| What | Timing |
|---|---|
| Eyes, mouth, brows between moods | **Tap**: `.snappy(duration: 0.3)` (response 0.30, damping 0.85; the prototype uses 0.80) |
| Posture (n, scale, lean, ty) | **Pebble body**: `.spring(duration: 0.44, bounce: 0.28)` (response 0.44 s, damping 0.72), the value the approved prototype runs. [`motion-spec.md`](motion-spec.md) states the same value |
| Breathing | sy ± 1.1% (asleep ± 2.5%) on a 4.8 s sine (asleep 6.5 s), sx moves the opposite way at 45% |
| Blink | 9.7 s cycle, closes at 2.30, 5.98 and 6.42 s (a quick double); close 70 ms ease-in, open 120 ms ease-out, eyes to 8% height. Not in moods marked "no" above |
| Nod (happy) | ty +2.6 units and sy −1.2% over 0.5 s, starting 0.08 s in |
| Hop (proud, day done) | as motion-spec snippet 12: crouch 0.09 s (sy 0.94), rise 11 pt in 0.2 s, fall 0.18 s, land squash 0.95, settle 0.4 s |
| Voice level | microphone RMS → dB → 0 to 1, with a 30 to 50 ms attack and 150 to 250 ms release. The mouth width, the body swell and the Tide Line surface all read the same value |

### Reactions on Today (already decided)

- **Tick a task:** glance at the ticked row (gaze toward it, lean −0.06) for 0.38 s, then happy with a nod for about 0.9 s, then neutral. **At most once every 12 s**; inside that window only the glance plays.
- **The tick that empties the day:** proud with one hop, then happy. Once a day.
- **A timed task within 10 minutes:** focused, leaning toward the row, until it starts.
- **Another day selected:** a short glance toward the "Back to today" pill when it appears.
- **Routine finished:** the end node of the guided timeline (34 pt) hops once, then happy.
- **Capture:** listening (stands taller) → thinking → speaking (the cut opens with the read-back) → happy when the tasks are ready.
- **Error ("I didn't catch that"):** confused (small o, one brow), then apologetic (sinks, inner brows up). Always with the text.

## 4. Small-size rule

| Drawn size | What draws | Used for |
|---|---|---|
| 44 pt and up | eyes, mouth cut, brows when the mood asks | dock 65, capture sheet 88, error card 88, Tide Line |
| 28 to 43 pt | eyes and mouth; **brows drop**; no stroke thinner than 1.5 pt | routine end node 34, widget mark 32 |
| below 28 pt | **eyes only**, drawn 10% larger; no mouth, no brows; posture and blink stay | notification 24, inline "Ask Pebble" 16, Dynamic Island 20, any tab-bar glyph |

In code: `let lod = width >= 44 ? .full : width >= 28 ? .noBrows : .eyesOnly`, and `lineWidth = max(lineWidth, 1.5 / scale)` below 44 pt.

## 5. Reduce Motion

Read `@Environment(\.accessibilityReduceMotion)`.
- Mood changes become a 0.25 s cross-fade (**Reduced** token); no springs, no lean animation, no nod or hop.
- No breathing, no blinking, no gaze drift, no yawns.
- Speaking: the mouth holds a half-open width (t + 3.5) instead of following each syllable.
- Tide Line: no rise or melt; the band fades in, the words appear, the rows fade in, the tile fades back.
- The face still changes, so state stays visible, and the status text carries it as well.

## 6. VoiceOver

- The dock Pebble is one button: label **"Pebble"**, hint **"Speak or type tasks to add"**. Long press is exposed as a custom action **"Type a capture"**.
- The face is decorative: `.accessibilityHidden(true)` on the drawn marks. Moods are never the only signal; each one already has a text or haptic partner (DESIGN.md: "The eyes and status text communicate state").
- Capture sheet: the status text ("Listening", "Ready to add") is the accessibility value of the sheet's header.

## 7. SwiftUI approach

- **`PebbleTile: Shape`** draws the superellipse from 72 samples with `animatableData` = n. Fill `Color.wpCobalt`.
- **`PebbleMark: Shape`** draws a 9-point centre line as a Catmull-Rom curve (the page's `openPath`). Its `animatableData` is a small `VectorArithmetic` struct of the 18 coordinates, so SwiftUI interpolates eye, mouth and brow shapes directly. Stroke with `StrokeStyle(lineWidth:, lineCap: .round, lineJoin: .round)`.
- **The cut:** `ZStack { PebbleTile().fill(cobalt); mouth.stroke(...).blendMode(.destinationOut) }.compositingGroup()`. The mouth then shows whatever is behind the tile: list rows, the sheet, the icon background.
- **Face layer:** eyes and brows as white `PebbleMark` strokes in a group with `.offset`, `.rotationEffect` and `.scaleEffect`.
- **Posture:** `.transformEffect` with an affine of shear, rotation and scale about the bottom centre, animated with Glide.
- **One-shots:** `keyframeAnimator(trigger:)` for the nod and the hop (motion-spec snippet 12).
- **Idle and voice:** one `TimelineView(.animation(minimumInterval: 1/30, paused: !isActive))` drives breathing, blink and the voice level. Pause it when the app is inactive, when Pebble is off screen, or in Low Power Mode.
- **Tide Line:** a `Canvas` with `context.addFilter(.alphaThreshold(min: 0.5))` after `.blur(radius:)` merges the band, the melting tile and the drops into one liquid. The mouth is cut with `.destinationOut` in the same layer. The drops hand off to the checkbox circles with `matchedGeometryEffect`.

### What it replaces

- Remove `PebbleGlassShell`, the `PebbleShell` image asset, and both shaders in `PebbleMorph.metal` (`pebbleSurface`, `pebbleMorph`).
- Keep the `Pebble(width:expression:…)` call sites. `expression` grows from four cases (resting, listening, reading, ready) to the twelve moods (reading → thinking, ready → happy). The old `tension` maps to sy and n, `lean` to sh, `gaze` to gx, and `openness` to the blink scale.
- `CapturePebbleReaction` keeps its spring entrance but animates posture values instead of shader uniforms.
- The same paths export as PDF or SVG for the app icon (option I1: cobalt tile on a dark icon, white face), widgets and the Live Activity.

## 8. Open checks

- Legibility at 16 and 24 pt on a 3x device. The rule was set from a desktop render.
- Whether `.destinationOut` inside the glass dock area shows the content correctly under the tab bar's blur.
- The Pebble body spring (0.44 s, damping 0.72) on a 120 Hz device; it was settled on a desktop render.
- Superellipse against the continuous `RoundedRectangle` fallback.

## 9. Finish (V8f, approved)

The same character, now lit: light from the upper left, a deeper lower right, a faint bounce light along the bottom edge, eyes with a little volume, and light catching the lower edge of the mouth cut. Source: `v18-icon/tools/finish.py` (`MODELS['volume']`, `finish_pebble`, and the eye treatment in `build(eyes='vol', eye_shadow=.18, cut_rim=True)`). Everything below is a SwiftUI fill or stroke; no shader.

Coordinates use the 100 × 100 frame of section 1 (origin at the centre, y down). In `UnitPoint` terms, x = 0.5 + units / 100 and y = 0.5 + units / 100. Every layer sits inside the posture transform, so the light leans with the body.

| Layer | What | SwiftUI |
|---|---|---|
| Body | Radial light model replacing the flat fill. Centre (−23.7, −29.1) = `UnitPoint(x: 0.263, y: 0.209)`, radius 99.5 units = 0.995 D. Stops: 0 `#3F88FF`, 0.36 `#1868F9`, 0.60 `#085FF6`, 1.00 `#0338A6`. | `PebbleTile().fill(RadialGradient(stops: [...], center: UnitPoint(x: 0.263, y: 0.209), startRadius: 0, endRadius: 0.995 * D))` |
| Bounce | Light bounced up from below: a vertical gradient from the bottom of the frame (y 50) to y 25, `#5E9BFF` at 34% fading to 0%. Clipped to the tile, and cut by the mouth like the body. | `Rectangle().fill(LinearGradient(stops: [.init(color: c.opacity(0.34), location: 0), .init(color: c.opacity(0), location: 1)], startPoint: UnitPoint(x: 0.5, y: 1.0), endPoint: UnitPoint(x: 0.5, y: 0.75))).clipShape(PebbleTile())` inside the same `compositingGroup()` as the cut |
| Top edge light | Unchanged from section 1: `#A9CCFF` at 50%, blurred 3.5 units, 6 units down, clipped to the tile. | as before |
| Cut edge | Light catching the lower edge of the mouth cut: the mouth stroke again, 0.8 units wider, moved 0.4 face units down, `#9CC2FF` at 30%. Drawn under the cut, so it shows only as a thin lit lip below the hole; the hole stays clean. | the mouth `PebbleMark` stroked `Color(#9CC2FF).opacity(0.3)`, `lineWidth: t + 0.8`, `.offset(y: 0.4 face units)`, then the same `.blendMode(.destinationOut)` cut on top |
| Eyes | A little volume: each eye stroke filled top to bottom in face space, y −14 to +6 face units: white to the middle, `#D3E2FF` at the bottom. No pupils, no highlight. | `PebbleMark().stroke(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .white, location: 0.5), .init(color: Color(#D3E2FF), location: 1)], startPoint: .top, endPoint: .bottom), style: ...)` over the face's 20-unit band |
| Eye shadow | So the eyes sit on the body: a copy of both eye strokes in `#001237` at 18%, 1.6 face units lower, blurred 0.9 units (0.6 pt at the 65 pt dock). | the eye marks again, `.foregroundStyle(Color(#001237).opacity(0.18))`, `.offset(y: 1.6 units)`, `.blur(radius: 0.009 * D)`, drawn under the eyes |
| Dock shadow | Unchanged: 0 5 10 black at 50%. | `.shadow(color: .black.opacity(0.5), radius: 10, y: 5)` |

Rules:
- **Small sizes.** The finish draws from 28 pt up. Below 28 pt (notifications, inline mentions, the Dynamic Island) Slate stays flat `#085FF6` with eyes only, as section 4 says; gradients that small read as mud.
- **Brows** stay flat white; they are too thin to carry volume.
- **Reduce Motion, Reduce Transparency, Increase Contrast.** The finish is still shown; it is a solid fill, not glass. With Increase Contrast, drop the bounce and the eye shadow.
- **Contrast** (measured on the dock render): white eyes on the tile beside them 3.9:1, on the brightest band above them 3.0:1, on the flat cobalt 5.3:1; graphics need 3:1. The deepest lower-right corner is about 2.0:1 against black. The lit top and left edges define the shape, and the corner is only a falloff.
- **Cost.** One radial gradient, one linear gradient, two extra strokes and one blurred copy per drawn Slate. Redraw only when the mood or size changes, not per frame.
