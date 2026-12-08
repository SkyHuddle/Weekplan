# Launch arguments

The app reads a few launch arguments. The UI tests, the screenshot scripts and the workflow depend on them, so treat them as a contract: do not rename or remove one without updating every caller in the same pull request. This page describes the code on `today-redesign` as of 8 December 2026. F11a (planned) moves the handling out of `WeekplanScreen.swift` into `Demo/` without changing any argument.

## Where they are read

| File | What it reads |
|---|---|
| `Weekplan/WeekplanApp.swift` | `--demo`, `--preview-solid-glass` |
| `Weekplan/WeekplanScreen.swift` | every `--preview-*` argument that seeds or opens a screen (`usesTodayPreview`, `previewArgument(_:)`, the `.task` block on the root view, `seedDemo()`, `seedTodayPreview()`, `seedPremiumDayPreview()`) |
| `Weekplan/CaptureScreen.swift` | `--demo` (routine dates in capture), `--preview-routine-review`, `--preview-tag-receipt` |

## Callers

| Caller | Arguments it passes |
|---|---|
| `Verification/WeekplanFlowTests.swift` (the 14 UI tests) | `--demo`, `--preview-blue-hour`, `--preview-premium-day`, `--preview-premium-busy`, `--preview-routines`, plus `-AppleLanguages (en) -AppleLocale en_US` |
| `Verification/capture-today.sh` | `--demo --preview-today --preview-clock HH:MM` with `--preview-scroll`, `--preview-afternoon`, `--preview-day`, `--preview-pebble`, `--preview-all-done`, `--preview-overdue`, `--preview-filter`, `--preview-solid-glass` |
| `Verification/capture-blue-hour.sh` | `--demo` with `--preview-blue-hour`, `--preview-blue-light`, `--preview-blue-checklist`, `--preview-premium-day`, `--preview-premium-checklist` |
| `.github/workflows/simulator-preview.yml` (step "Capture the redesigned screens") | `--demo` alone and with `--preview-ideas`, `--preview-review`, `--preview-review-clean`, `--preview-tag-receipt`, `--preview-tag-filter`, `--preview-history`, `--preview-routines`, `--preview-routine-review`, `--preview-routine-history` |
| `Weekplan Demo` scheme | `--demo` |

## Rules that apply to all of them

- `--demo` works in every build configuration. Every `--preview-*` argument is compiled only in DEBUG builds (`#if DEBUG`), and each one is ignored unless `--demo` is also present.
- Flags are matched exactly with `arguments.contains(...)`. Arguments that take a value read the next argument (`--preview-day 2026-12-09`).
- Only one screen-opening branch runs per launch. The `.task` block on the root view checks them in this order and stops at the first match: the `--preview-today` options, `--preview-premium-checklist`, `--preview-blue-light`, `--preview-blue-checklist`, `--preview-ideas`, `--preview-routines` or `--preview-routine-history`, `--preview-tag-receipt` or `--preview-routine-review`, `--preview-tag-filter`, `--preview-history`, `--preview-review` or `--preview-review-clean`.
- System arguments such as `-AppleLanguages (en) -AppleLocale en_US` are passed by the callers for stable text and OCR. They are not read by the app.

## `--demo`

The sample mode used by every UI test and screenshot.

- **Store.** The SwiftData container is in memory (`modelContainer(..., inMemory: demo)`). Nothing is saved between launches.
- **Calendar.** The week starts on Monday whatever the setting says, and the "Week starts on" picker in Settings is disabled.
- **Date.** Today is Sunday, 6 December 2026, unless a sample below sets another date.
- **Clock.** Today reads a fixed clock of 8:00 AM for the greeting, "in N min" and the earlier-time proposal. `--preview-clock` changes it.
- **Sample data** (`seedDemo()`, once per launch): today Pick up groceries at 11:00 AM, Take kids to the park at 3:00 PM and Call the dentist; earlier days Soccer practice, Dentist and Bins; in Inbox Order a birthday gift; four ideas (Weekend at the lake, Family recipe app, Pottery class, New reading chair). The Today, Blue Hour and premium samples skip the dated tasks and add their own.
- **Capture.** Tapping Slate in the dock opens capture in demo mode: no microphone or speech permission is asked, the transcript "Dentist Thursday at 11, and an idea for a family recipe app." types itself, and the review opens. Ideas saved from a demo capture get the note "From what you just said." Routine dates in capture use the sample day instead of now.
- **Known issue.** The demo check sits inside the production capture path. F15b (planned) moves it out.

## The Today sample: `--preview-today` and its options

The Today design's sample week: Monday, 7 December 2026, with the tags Work, Huddle, Personal and Home, eleven tasks today, tasks across the week and the Morning reset routine (2 of 4 steps done). Use these to compare the app with the frames in `docs/specs/frames/today/`.

| Argument | Value | Effect |
|---|---|---|
| `--preview-today` | none | Seeds the sample week and sets today to Monday, 7 December 2026. The options below need it. |
| `--preview-clock` | `HH:MM`, 24-hour | Fixes the demo clock, for example `08:42`. Works with any `--demo` launch, not only the Today sample. |
| `--preview-afternoon` | none | The first four timed tasks and the Morning reset are done (use with `--preview-clock 13:42`). |
| `--preview-all-done` | none | Every task today and the routine are done (use with `--preview-clock 21:10`). |
| `--preview-overdue` | none | Adds two tasks from earlier days and a second routine, Before work, for From earlier and the overdue greeting. |
| `--preview-day` | `YYYY-MM-DD` | Selects that day after launch, for example `2026-12-09`. |
| `--preview-filter` | a tag name | Applies that tag filter, for example `Work`. |
| `--preview-pebble` | `happy`, `proud`, `asleep` or `glance` | Holds Slate's dock tile in that mood. Other values are ignored. |
| `--preview-scroll` | `Morning`, `Afternoon`, `Evening` or `Anytime`, optionally `@fraction` | About 0.7 s after launch, scrolls that part-of-day card into view. Without a fraction its top sits under the pinned band; `Morning@0.17` places it 17% down the screen. |

## Other screens

| Argument | Needs | Effect |
|---|---|---|
| `--preview-solid-glass` | `--demo` | Draws every glass control in its solid fallback, as Reduce Transparency would, without changing simulator settings. |
| `--preview-ideas` | `--demo` | Opens the Ideas tab. |
| `--preview-review` | `--demo` | Opens voice capture in demo mode; the scripted transcript produces a review with a duplicate. |
| `--preview-review-clean` | `--demo` | The same, without the sample Dentist and Family recipe app entries, so the review has no duplicate. |
| `--preview-tag-receipt` | `--demo` | Opens typed capture and submits "For Huddle, fix signup and email the designer Friday. For family, buy Dad a birthday gift. Also save an idea for Bruut about program sharing." |
| `--preview-routine-review` | `--demo` | Opens typed capture and submits "For Huddle, fix signup and email the designer. Save an idea about program sharing for Bruut. Also add a daily reading routine." |
| `--preview-tag-filter` | `--demo` | Saves three Huddle tasks and applies the Huddle filter. |
| `--preview-history` | `--demo` | Marks two sample tasks done, adds one done yesterday, and opens History. |
| `--preview-routines` | `--demo` | Seeds 24 routines across Morning, Afternoon and Evening, with some done, for the dense routine screen. |
| `--preview-routine-history` | `--demo` | The same seed, then opens History. |
| `--preview-blue-hour` | `--demo` | An earlier design's sample (Monday, 7 December 2026, tags Work, Family, Huddle, Personal). Used by one UI test and the Blue Hour screenshots. |
| `--preview-blue-light` | `--preview-blue-hour` | Selects Tuesday. |
| `--preview-blue-checklist` | `--preview-blue-hour` | Opens the routine checklist sheet. |
| `--preview-premium-day` | `--demo` | An earlier design's single-day sample on Wednesday, 10 October 2018 (a past date, so the checklist can be edited). Used by two UI tests. |
| `--preview-premium-busy` | `--preview-premium-day` | Adds six more tasks, including one with a very long title and tag. |
| `--preview-premium-checklist` | `--preview-premium-day` | Opens the routine checklist sheet. |

## Planned arguments

These are named in the engineering plan and do not exist yet.

| Argument | Package | Purpose |
|---|---|---|
| `--freeze-motion` | F04 | Pauses Slate's breathing and blinking and `TimelineView` animations, so screenshots can be compared pixel for pixel. |
| `--preview-four-tabs` | F12 | A DEBUG-only fourth tab, to prove the dock layout with four tabs. |
| `--legacy-store-seed` | F17 | A persistent (not demo) seed, to test the store move into the App Group. |

Add every new argument to this page in the pull request that adds it.
