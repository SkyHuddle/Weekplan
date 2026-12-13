# Weekplan first run: hand-off

> Copied into the repository on 8 December 2026 and updated on 12 December 2026 from the design working folder, unchanged except for links. Decided frames: [`frames/first-run/`](frames/first-run/). The live mock page (`first-run.html`) and the design tools named below are kept outside the repository; see [the specs index](index.md). The sections dated 9 December 2026 (kit v2.16, the `refresh/v41-numo` round) are newer than [`../decisions.md`](../decisions.md) and have no frames in the repository; elsewhere, where this spec and the decisions list disagree, the decisions list is newer.


Pictures: `first-run.html`, section Decided (frames D-01 to D-16), and the live I6 demo. Frames are in `frames/`.

Decided by the owner: **O1**. Recommended, pending the owner's pick: the intro **I6**. **Assumed**, not yet confirmed: the launch hand-over **C1** and hint style **H2**. Not decided, so not in this flow: reminders (P2) and the calendar row (P3).

Motion uses the tokens in [`motion-spec.md`](motion-spec.md): Tap, Settle, Glide, In, Out, Count up, Slate body, Reduced. Slate is drawn as in [`pebble-spec.md`](pebble-spec.md), with the V8f finish (section 9) from 28 pt up.

## What exists today (read from the repo)

- No onboarding. The app opens on Today with the real date and an empty store.
- The launch screen exists: `UILaunchScreen` with `LaunchCobalt` and `LaunchFace` in `Info.plist`.
- The once-a-day greeting reveal exists (`todayGreetingRevealDay`: rise about 20 pt, counts from zero, 1.0 s; 0.25 s fade under Reduce Motion).
- Voice capture asks for speech recognition first, then the microphone, on the first capture, with no explanation first. If either is refused, capture switches to typing.
- The dock Slate has five moods in code (neutral, glance, happy, proud, asleep). Sleepy, speaking and listening are in the spec, not in the dock code.

Everything below is new unless it says otherwise.

## The sequence

| Step | Frames | What happens |
|---|---|---|
| 1. Launch screen | D-02 | iOS shows the launch screen from `Info.plist`. Unchanged. |
| 2. I6 hello (first launch only) | D-03, D-04 | The app's first frame draws the same cobalt field and face, so nothing jumps. Slate blinks once, glances down, and two lines arrive word by word: "Hi, I'm Slate." then "Let's plan your day." (two tones). He turns happy. |
| 3. C1 hand-over (assumed) | D-05 | The field draws up into the header bleed. The header and tab bar fade in over it. The hello rises toward the greeting's place and fades as the greeting counts in. The face gathers its lit tile and drops into the dock. Slate's question card rises from below. |
| 4. O1 Today | D-06 | "Good morning. Nothing planned yet." One card from Slate: "What's one thing you need to do today?" with Say it, Type it and Not now (the close button). Slate gives one happy nod, then rests. |
| 5a. Type it | D-07 | Opens the decided typing sheet (task spec A3), focused, keyboard up in the same transition. |
| 5b. Say it (first time) | D-10 to D-14 | P1: Tide Line shows one explanation with a single Continue button. Then the microphone alert, then the speech recognition alert. Then listening, then ready to add. |
| 5c. Microphone refused | D-15 | The same sheet calms into typing. The microphone button shows a crossed-out microphone and explains that it is turned on in Settings, with Open Settings. |
| 6. First task lands | D-08 | The question card becomes the part-of-day card. The greeting re-counts into "You have 1 task today." Slate does a happy nod. |
| 7. H2 tip (assumed) | D-09 | About 2 s later, once only: an inline tip under the first task, "Tap the circle when it's done. Swipe left to move it." It has a close button. |
| 8. Day two | D-16 | No intro, a plain C1 launch. The first-open count-up runs with the sleepy-to-neutral wake. Anything undone from yesterday is in From earlier. |

## Timings for I6 (seconds from the app's first frame)

| t | What moves | Token |
|---|---|---|
| 0.10 | Blink: eyes close in 70 ms and open in 120 ms (pebble-spec section 3) | pebble-spec blink |
| 0.35 | Gaze 3 units down, toward the words | inout, 0.35 s |
| 0.30, 0.42, 0.54 | "Hi," "I'm" "Slate." Each word fades in and rises 6 pt over 0.24 s | In |
| 1.00 to 1.36 | "Let's" "plan" "your" "day.", 0.12 s apart | In |
| 1.45 | Mood changes to happy (eyes and mouth) | Tap |
| 2.10 | Hand-over starts (H). Field height down to the bleed over 0.46 s, then fades out at H+0.30 to H+0.55. | Glide, then Out |
| H to H+0.2 | Header and tab bar fade in | In |
| H to H+0.45 | The hello rises to the greeting's place and shrinks to 0.67. It fades out between H+0.12 and H+0.32. | Glide |
| H to H+0.5 | The face swaps to the lit tile (5.9 times dock size) and travels to the dock | Glide |
| H+0.25 | Greeting lines rise 20 pt, 80 ms apart; the strip arrives at H+0.30 | Count up |
| H+0.35 | Question card rises 26 pt and fades in over 0.42 s | In |
| H+0.5 to H+1.3 | Dock Slate happy with one nod, then neutral | Slate body |

The total is about 3.4 s, roughly 2 s more than C1 alone.

**Skip:** one tap anywhere jumps straight to H, never to a blank screen. Nothing is interactive behind the field, so nothing is lost.

**Shown once:** set `@AppStorage("introShown")` as soon as I6 starts, so a crash, a skip or a kill never replays it. Every later launch runs C1 only.

## Reduce Motion

- No blink, gaze, rise, travel or nod.
- The first line fades in at 0, the second at 0.6 s, each over 0.25 s (Reduced).
- At 1.5 s the whole field and the words cross-fade to Today in 0.25 s. Today's own count-up is then a plain fade, as decided.
- Total about 1.8 s.

## Large text

- The hello wraps under the face. At AX2 it is about 40 pt on three lines and still clears the face and the home indicator.
- O1's card stacks at AX2: Slate first, then the question, then Say it and Type it full width at 52 pt.
- The tab bar and the strip keep their size and use the Large Content Viewer.

## VoiceOver

- The intro is a single element labelled "Hi, I'm Slate. Let's plan your day." with the hint "Double-tap to start." Activating it skips to Today. With VoiceOver running, the field holds until it is activated, so nothing auto-advances under the user.
- After the hand-over, focus goes to the greeting, then Slate's card: "Slate asks: What's one thing you need to do today?" with Say it, Type it and Not now as buttons.
- P1's explanation is read in full, then Continue. The system alerts are read by iOS.
- Counting digits are hidden from VoiceOver; the final sentence is read once.

## Permissions (P1)

- Ask only on the first Say it, never at launch.
- Order: microphone first, then speech recognition. This is a change from the code.
- The explanation screen has exactly one button, Continue. It has no close and no Not now, following Apple's rule for screens shown before a system alert.
- Proposed purpose strings:
  - Microphone: "Weekplan uses the microphone only while you talk to Slate, to add tasks by speaking."
  - Speech recognition: "Weekplan turns what you say into text on this iPhone, so Slate can add it to your plan."
- If refused: typing in the same sheet. The crossed-out microphone opens `UIApplication.openSettingsURLString`.

## State to store

- `introShown: Bool`
- `firstQuestionDone: Bool`: set by the first task added from anywhere, or by Not now. When set, the empty day shows the usual Add task card.
- `tipsShown`: H2 uses TipKit with display frequency daily.

The greeting reveal already stores its day in `todayGreetingRevealDay`.

## Note from the Numo round (owner, December 9, 2026)

First run is **not** reopened: no full-dump invitation, no new step. Two kit-wide behaviours reach it unchanged: the first “Say it” is capture
one, so while listening and before any word, the one example line shows under the meter (rules §23; it goes when words arrive, as in
D-13); and “Type it” shows the typed hint under “Adding to …” while the field is empty (task spec, typed sheet).

## Open checks

- Whether the app's first frame matches the launch image pixel for pixel on 390, 402 and 440 pt wide phones. The launch image is a 390 pt canvas centred on the screen. Check on a device.
- The tile hand-off (the face swapping to the lit tile at 5.9 times dock size) on a 120 Hz screen.
- The odometer count from 0 to 1 at 0.78 s reads as one roll. This is already an open item in the motion spec.
- The greeting badges are being redesigned. These frames keep the current white outline icons.
