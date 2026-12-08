# Device checks

There is no Mac. CI and the simulator cover most of the work, but some things only a real iPhone can confirm. The owner runs this list on their own iPhone through TestFlight (F08, planned) at each R1 and R2 milestone build.

How to use it:

- Each package that adds something device-only adds a row here in the same pull request (definition of done, item 5), with the expected result.
- Rows are grouped by area. Each row names the package or spec it comes from.
- When the owner runs a build, they tick the box and write the build number and the result. A failure becomes an issue that links back to the row.
- Until TestFlight exists (F08), nothing on this page can be checked. Do not mark a row done from a simulator run.

Source: the engineering plan, section 8.1, plus the "verify on a device" notes in the specs in [`specs/`](specs/index.md).

## What CI can and cannot verify

| Area | CI or simulator substitute | Only TestFlight on the iPhone can confirm |
|---|---|---|
| Haptics | Assert the `sensoryFeedback` trigger fires (state tests) | The feel |
| Liquid Glass | Simulator renders glass; the solid fallback is screenshotted | Real refraction, motion and blur over content; the dock's `.destinationOut` mouth cut over glass |
| Dynamic Type | `simctl content_size` matrix, accessibility audit | Hardware text rendering and real reading comfort |
| Motion and 120 Hz | Frozen-motion screenshots, keyframe timing in unit tests, screen recordings from the simulator | Spring feel, the Slate body spring, the first-run hand-over |
| Notifications | Planner unit tests, pending-request inspector, `simctl push` for appearance | Delivery after the app is closed or force-quit, quiet behaviour under Focus and Scheduled Summary, which 64 survive |
| Background refresh | Call the handler directly in a test | Whether and when iOS grants `BGAppRefreshTask` time |
| Widgets and Live Activities | Widget gallery screenshots, timeline provider tests | Home and Lock Screen placement, refresh budget, interactive buttons after unlock, tinted and clear modes |
| Calendar | DEBUG seeding into the simulator calendar with granted access | Google and Exchange accounts, recurring and floating events |
| HealthKit | Fake `HealthSource`, simulator HealthKit with app-written samples | Watch data delays, the locked-phone store, limited history on iOS 27 |
| Speech | Demo transcript path, `SpeechAnalyzer` availability checks | Real recognition, voice level, permissions |
| Foundation Models | Unavailable path only | Everything about the model (engineering plan section 6.4) |
| Keyboard and Return in a vertical field, B1 panel in the keyboard's place | UI tests on the simulator keyboard | The real keyboard height and behaviour |
| Performance | Unit-level timing tests on large seeded stores, `XCTMetric` in UI tests on the simulator | Launch time, scrolling and memory on an older phone |
| App Group store move | Simulator relaunch test | The owner's existing data after the update |

## Checklist

Columns: the check, what should happen, where it comes from, and the result (build number, pass or fail, note).

### First TestFlight build (F08)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Install the build from TestFlight and open it | The launch screen (cobalt with Slate's face) hands over to Today without a jump | F08, first-run spec | |
| [ ] | Note the iPhone model and iOS version in the result | Recorded, so later checks know whether Apple Intelligence is possible (iPhone 15 Pro or later) | Engineering plan section 11 | |
| [ ] | Force a crash in a DEBUG or TestFlight-only build | The crash appears, symbolicated, in App Store Connect | F23 | |

### Data safety

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Update from a build with real data to the build that moves the store into the App Group | Every task, idea, routine and tag is still there | F17 | |
| [ ] | Export a copy, then Delete everything | The export file opens and holds everything; after the delete the app starts empty; pending notifications are gone | F20 | |

### Today and motion

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | First open of the day: the E1 count-up | Counting 0 to 11 in 0.78 s reads as one smooth count on a 120 Hz screen and is not busy for numbers 11 to 99 | motion spec section 8 | |
| [ ] | The repeat arrows draw on during the count-up | `.drawOn` speed and direction look right | motion spec section 8 | |
| [ ] | VoiceOver on, first open of the day | Only the final greeting sentence is read, never the counting digits | motion spec section 8, first-run spec | |
| [ ] | Tick a task | The press, fill, check and strikethrough feel immediate; the light impact plays at touch-up; the row holds 0.6 s before it leaves | motion spec section 1 | |
| [ ] | Tick the last task of the day | The success haptic plays instead of the light impact; the celebration (Y3 Wave) plays once and never blocks a tap | motion spec section 6, celebrate spec | |
| [ ] | Press and hold a task's circle, then let go | The circle squashes under the finger and rebounds once, without feeling playful | borrowed-1 spec M6 | |
| [ ] | Pull down at the top of Today, and tap the date | The month unfolds from the strip and folds back; it does not fight the vertical scroll | borrowed-1 spec M5 | |
| [ ] | Swipe rows quickly (flick) on Today and Inbox | The row follows the finger; a flick completes the action and the Undo receipt appears | borrowed-1 spec M7 | |
| [ ] | Glass buttons and tabs under the finger | If `.interactive()` glass already scales, there is no double shrink | motion spec section 7 | |
| [ ] | Select another day | The Back to today pill appears as a drop from the tab bar, is a compact centred pill, and the last row stays clear of it | motion spec section 4 | |
| [ ] | Scroll Today and let go halfway through the collapse | The header snaps open or closed; the strip is never left half under the band | motion spec section 5 | |
| [ ] | Large text (AX2 and AX5) on Today | Nothing is cut off; the title block uses the Large Content Viewer | F21, today record | |

### Slate

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Slate at 16 and 24 pt (notifications, inline mentions, Dynamic Island) | Eyes only, still legible on a 3x screen | pebble spec section 8 | |
| [ ] | The dock tile over the glass tab bar | The `.destinationOut` mouth cut shows the content behind it correctly under the bar's blur | pebble spec section 8, engineering plan 8.1 | |
| [ ] | The Slate body spring (0.44 s, damping 0.72) | The nod and the hop feel right at 120 Hz | pebble spec section 8 | |
| [ ] | The superellipse tile next to the continuous rounded rectangle fallback | The chosen shape matches the mock | pebble spec section 8 | |
| [ ] | Increase Contrast on | The V8f finish drops the bounce and the eye shadow; the face stays readable | pebble spec section 9 | |

### Capture and typing (R1-03, R1-05)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Open the typed sheet from Add task | The keyboard is up in the same transition; no second tap | task spec | |
| [ ] | Press Return in the vertical text field | Return adds the task and keeps focus; it never inserts a new line | task spec, Not verified | |
| [ ] | Tap a day or time chip | The B1 panel takes the keyboard's exact height; tapping the field brings the keyboard back | task spec, Not verified | |
| [ ] | The capture bar while the keyboard rises and is dragged away | The bar moves with the keyboard as one object | borrowed-2 spec M11 | |
| [ ] | First Say it | One explanation with Continue, then the microphone alert, then the speech alert, in that order | first-run spec P1 | |
| [ ] | Speak a few tasks | Real recognition works; the voice level drives the mouth and the Tide Line | R1-05, pebble spec | |
| [ ] | Refuse the microphone | The sheet calms into typing; the crossed-out microphone opens Settings | first-run spec | |

### First run (R1-19)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | First launch after install on 390, 402 and 440 pt wide phones (whichever the owner has) | The app's first frame matches the launch image pixel for pixel | first-run spec, Open checks | |
| [ ] | The I6 hello and the hand-over | The face swaps to the lit tile and drops into the dock smoothly at 120 Hz | first-run spec | |

### Sheets, settings and search

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Pull the task sheet up slowly | The lines fill in with the finger, not only at the detents | borrowed-2 spec M8 | |
| [ ] | Swipe back from a Settings page | The system edge swipe works with the custom title block | search-settings spec section 5 | |
| [ ] | The system back button on iOS 26 | It is a glass circle that matches the header buttons | search-settings spec section 5 | |
| [ ] | Open Search | The field is at the bottom and the keyboard is up at once | search-settings spec section 5 | |
| [ ] | Hold to delete with VoiceOver | The default action shows a confirmation; the hold works without VoiceOver | search-settings spec, borrowed-2 spec M14 | |

### Notifications (R1-12)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | A timed task with the app closed | N1 arrives 10 minutes before, once | outside-the-app page | |
| [ ] | The same after force-quitting the app | Record what happens; local notifications already scheduled should still arrive | engineering plan 8.1 | |
| [ ] | Focus and Scheduled Summary on | The morning summary is featured; nothing breaks through that should not | outside-the-app page | |
| [ ] | Done and Snooze from a notification | They work without opening the app | outside-the-app page | |
| [ ] | Tap a notification | Today opens at the row, which glows once | R1-12 | |
| [ ] | Hidden previews on | Only the placeholder text shows ("Task", "Routine", "Your day") | outside-the-app page | |

### Widgets, Live Activity, controls (R1-14 to R1-16)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Add W5, W1, W3, L5 and L2 | They draw as designed; ticks work from the Home Screen | outside-the-app page | |
| [ ] | Lock Screen widgets while locked | Buttons do nothing until unlock; a tap opens Today | outside-the-app page | |
| [ ] | Tinted and clear Home Screen modes | Slate reads as one shape; the Done fill stays readable | outside-the-app page | |
| [ ] | Widgets over a day | They refresh at task times and part-of-day changes within the budget | outside-the-app page | |
| [ ] | Start a routine, then lock the phone | A1 shows on the Lock Screen and in the Dynamic Island; Done works after unlock; it ends at the last step or after 60 minutes idle | outside-the-app page A1 | |
| [ ] | Talk to Slate control and the Action button | Capture opens listening | outside-the-app page E2, E3 | |

### Calendar (R1-10)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Connect a Google or Exchange account calendar | Its events show on Today in the right part of the day | engineering plan 8.1 | |
| [ ] | A recurring event and a floating (no time zone) event | Both show at the right time | engineering plan 8.1 | |

### On-device model (R1-08)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Run the DEBUG or TestFlight Evaluation screen | It exports a JSON report; attach it to an issue | engineering plan 6.4, A3 | |
| [ ] | Turn Apple Intelligence off | Capture still works through the parser, and the app says why the model is unavailable | engineering plan 6.4 | |

### Release 2 (planned)

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Steps with denied Health access | It reads as "no data", never zero | R2-09 | |
| [ ] | Steps from a Watch | The "as of" time is shown and is honest about delays | R2-09 | |
| [ ] | A focus session with the phone locked | The Live Activity counts down by itself | R2-05 | |

### Performance

| Done | Check | Expected | From | Result |
|---|---|---|---|---|
| [ ] | Launch and scroll Today on the oldest iPhone available | Launch feels quick; scrolling stays smooth with a large store | engineering plan 8.1 | |
