# Agent guide

Read this before you change anything. It applies to every agent and every person working in this repository. `CLAUDE.md` points here.

## What this is

A native iPhone day planner, written in Swift and SwiftUI with SwiftData. iPhone only, portrait, dark only. No third-party dependencies, no backend, no accounts. Everything stays on the phone.

| Name | Used for |
|---|---|
| **Daysera** | The app's name for users: the home screen, the App Store, every visible string. The screens still say "Weekplan" in places until F22 renames them. |
| **Slate** | The assistant: the cobalt character in the dock that you talk or type to. Called Pebble in code (`PebbleCharacter`, `Pebble`); the visible name comes from `PebbleCharacter.displayName`. |
| **Weekplan** | The internal codename, kept on purpose: the repository, targets, schemes, folders, Swift types and the bundle id `app.weekplan.ios`, which never changes. The planned App Group (`group.app.weekplan.ios`) and URL scheme (`weekplan://`) use it too. New packages get brand-free names (`PlannerCore`, `PlannerStore`). Do not rename codename things to Daysera. |

What the app is for, in one line: a calm day planner where you tell Slate what's on your mind, it suggests where everything fits, and nothing changes until you say yes.

Today on `today-redesign` (8 December 2026): deployment target iOS 17.0 (F05 raises it to iOS 26), Swift 5 language mode, version 0.1.0 (1), 8 SwiftData models, 14 UI tests, no unit-test target.

## Read first

1. This file.
2. [`docs/roadmap.md`](docs/roadmap.md): the packages, their sizes and what each one needs first.
3. [`docs/decisions.md`](docs/decisions.md): what the owner decided, what is assumed and what is still open.
4. The spec for your package in [`docs/specs/`](docs/specs/index.md), and its frames.
5. [`docs/launch-arguments.md`](docs/launch-arguments.md) if you touch demo data, screenshots or tests.
6. [`docs/device-checks.md`](docs/device-checks.md) if your package does anything only a real iPhone can confirm.
7. `docs/ci.md`: coming with F01 (the fast CI lane) on its own branch. Until it lands, the CI section below is the reference.

`DESIGN.md` describes the app as built, but parts of it predate the decisions (green completion outside Today, red for destructive actions, the old Pebble). Where it disagrees with `docs/decisions.md` or a spec, the decisions and specs win.

## Folder map today

```
.github/workflows/simulator-preview.yml   The only workflow: build, screenshots and UI tests on macOS runners
DESIGN.md, README.md                      Design notes and run instructions (partly out of date, see above)
docs/                                     This guide's companions: specs, decisions, roadmap, checklists
Verification/
  WeekplanFlowTests.swift                 The 14 XCUITests (target WeekplanFlowTests), all in --demo mode
  *Examples.swift, RoutineMigrationFixture.swift
                                          Foundation-only logic checks, run as Swift scripts by verify-models.sh
  verify-models.sh                        Assembles the checks from app files with sed ranges (fragile, see below)
  capture-today.sh, capture-blue-hour.sh  Screenshot capture with on-screen text (OCR) checks
Weekplan.xcodeproj/                       Hand-written project file (objectVersion 56, sequential IDs)
                                          Schemes: Weekplan (real store), Weekplan Demo (--demo)
Weekplan/                                 All app code in one flat folder
  WeekplanApp.swift        @main, the Entry model, DailyPriorities, Theme, glass helpers
  WeekplanScreen.swift     The root view: Today, Ideas, Inbox, the dock, sheets, demo seeding (3,632 lines)
  TodayViews.swift         Today's building blocks: cards, circle, bleed, week strip, motion constants
  PebbleCharacter.swift    Slate in the dock (5 moods so far)
  PebbleMorph.metal        Shader for the old glass Pebble, still used by capture (removed in R1-01)
  CaptureScreen.swift, SpeechCapture.swift, ReviewSession.swift
                           Voice and typed capture, and the review of drafts
  Planning.swift           CaptureParser, PlanningWeek, drafts and tokens (pure Foundation)
  RoutineCapture.swift, RoutinePlanning.swift, RoutineAvailability.swift, Recurrence.swift
                           Routine and repeat logic (pure Foundation)
  RoutineStore.swift, RoutineViews.swift
                           Routine models, store and screens
  TagStore.swift, TagViews.swift
                           Tags, capture batches, tag screens
  EntryEditor.swift        The task editor and the current search (EntryDirectory)
  HistoryScreen.swift      History, EntryLifecycle, EntryFeedback (undo receipts)
  PlanningPreferences.swift
                           Planning preferences (stored, not yet read by anything)
  Assets.xcassets, Fonts/ (Archivo and its OFL licence), Info.plist
```

The SwiftData models are `Entry`, `WeekTag`, `CaptureBatch`, `ReviewSession`, `RoutineDefinition`, `RoutineRevision`, `RoutineOccurrenceRecord` and `PlanningPreference`. There is no versioned schema yet (F09).

## Folder map after the foundations (planned)

Nothing below exists yet. Packages create it; the ID says which.

```
.github/workflows/ci-fast.yml     F01: fast lane on every push (Linux and macOS compile)
.github/workflows/screens.yml     F04: screenshots on demand, pixel parity, contact sheets
.github/workflows/testflight.yml  F08: builds for the owner's iPhone
Packages/PlannerCore/             F07: pure logic, tested on Linux (parser, routines, recurrence, later the notification planner)
Packages/PlannerStore/            F10: SwiftData models, schema versions, services (TaskService, RoutineService, ...)
Weekplan/                         F06: a synchronized folder, so new files need no project edits
  App/                            F11d AppShell; F12 Navigation/ (AppTab, AppRouter, Route enums, DeepLink)
  Features/Today/                 F11b
  Features/Ideas/, Features/Inbox/   F11c
  Features/Capture/, Features/Routines/, Features/History/   F13
  Features/Settings/, Features/Search/   F12, R1-17, R1-18
  DesignSystem/                   F16: colour, type and motion tokens
  Demo/                           F11a: demo and preview seeding, the --preview-* handling
  Shared/                         F06 AccessibilityID.swift, F11a SwipeRow
WeekplanTests/                    F06: unit tests
UITests/                          F06: the UI tests, one file per feature
Extensions/, Intents/             R1-14, R1-15: App Intents, widgets, Live Activity
Verification/screens/             F04: one screenshot manifest per feature
```

## How work is organised

- **One package per branch.** Each package in [`docs/roadmap.md`](docs/roadmap.md) is one branch named `wp/<ID>-<slug>`, for example `wp/F07-planner-core` or `wp/R1-10-calendar-read`, and one pull request.
- **Integration branch.** `simulator-preview` becomes the integration branch once F00 lands the redesign. Until then, branch from the commit your task names (today that is `origin/today-redesign`). Never branch from `main`: it is stale.
- **Start only when ready.** Start a package only when every package it needs has merged. **Do not stack branches**: with slow CI, a chain re-runs everything after every rebase.
- **Declare your scope.** Every pull request lists the folders and files it owns. Before parallel agents start, the coordinator checks that the declared scopes do not overlap. Stay inside your scope; if you must touch a file outside it, stop and ask.
- **Hot files have one owner at a time.** Never edit these in two open branches at once:
  - `Weekplan.xcodeproj/project.pbxproj`
  - `Store/Schema/*` (and any SwiftData model change)
  - `App/Navigation/Route*.swift` (features own their own route sub-enums)
  - `DesignSystem/Tokens*`
  - `.github/workflows/*`
- **One schema change at a time.** F09, F14, R1-11, R2-05 and R2-07 never run in parallel. Neither do packages that edit the project file (F05, F06, F07, F17, R1-15, R2-19).
- **Squash merge, rebase from integration.** Keep pull requests under about 600 changed lines where you can (pure moves can be larger). Rebase on the integration branch; do not merge it in.
- **Feature flags.** Half-built features merge dark behind a flag (compile-time `FeatureFlags` plus a DEBUG launch argument), so branches stay short. Note the flag's state in the pull request.
- **Move first, refactor second.** Never move code and change it in the same pull request.
- **Do not grow `WeekplanScreen.swift`.** New UI goes in its own file. F11 takes the root view apart.
- **Contracts.** Launch arguments ([`docs/launch-arguments.md`](docs/launch-arguments.md)) and accessibility identifiers (such as `plan.date.N`, `dock.capture`, `plan.openDay.header`) are used by tests and scripts. Keep every value when you move code.
- **Fragile checks.** `Verification/verify-models.sh` cuts code out of `WeekplanApp.swift` and `HistoryScreen.swift` with `sed` ranges (`^@Model` to `^@main`, and up to `^enum EntryFeedback`), and the workflow's parser check concatenates `RoutinePlanning.swift`, `Planning.swift` and `RoutineCapture.swift`. Moving or reordering those files breaks CI until F06 replaces the scripts.
- **The repository is public.** Never commit secrets, personal details, local absolute paths or account names. Signing secrets live only in GitHub repository secrets (F08).

## Build and test: there is no Mac

There is no Mac, and none is planned. **GitHub's macOS runners are the only way to build, test and take screenshots.** The owner's iPhone, through TestFlight (F08, planned), is the only real device. Nothing Swift compiles on the Windows machine today (an optional Swift toolchain for `PlannerCore` is an owner question).

So: read the code carefully, keep changes small, and let CI be the compiler.

### The workflow today: `simulator-preview.yml`

- **Triggers:** a push to `simulator-preview`, or a manual dispatch. Pushes to any other branch (including `wp/*`) start nothing.
- **Dispatch input:** `skip_tests` (true builds and captures screenshots without the UI tests).
- **Jobs:** two shards on `macos-26-intel`. `preview` builds, runs the logic checks, captures screenshots and runs most UI tests (about 59 minutes). `typed-capture` rebuilds and runs three typed-capture tests (about 21 minutes). **One full run costs about 80 macOS minutes.**
- **Commit tags** `[plan only]`, `[test only]` and `[plan diagnostic]` change what runs, but only on pushes to `simulator-preview`. A dispatch ignores them.
- **Artifacts:** `weekplan-iphone-preview` (screenshots), `weekplan-test-log-preview` and `weekplan-test-log-typed-capture`, `weekplan-interaction-screenshots` and `weekplan-interaction-screenshots-typed-capture`, and `weekplan-plan-launch-diagnostic` when asked for.
- The fast lane (F01) and the screenshot workflow (F04) will change all of this; `docs/ci.md` will describe them.

### Dispatch and read runs with `gh`

```sh
# What is already running or queued? Check before you start another run.
gh run list --workflow simulator-preview.yml --limit 10

# Start a run on your branch (the workflow file must exist on that branch).
gh workflow run simulator-preview.yml --ref wp/F07-planner-core
gh workflow run simulator-preview.yml --ref wp/F07-planner-core -f skip_tests=true   # screenshots only

# Find the run you started, then follow it.
gh run list --workflow simulator-preview.yml --branch wp/F07-planner-core --limit 3
gh run watch <run-id> --exit-status

# Read the result.
gh run view <run-id>                    # jobs and steps with their status
gh run view <run-id> --log-failed       # only the logs of failed steps
gh run view <run-id> --job <job-id> --log

# Download artifacts into a folder outside the clone (the repository has no .gitignore).
gh run download <run-id> -n weekplan-iphone-preview -D <folder outside the repo>

# Stop a run you no longer need.
gh run cancel <run-id>
```

### Be frugal with macOS minutes

- Do not dispatch a run for documentation-only changes.
- Check `gh run list` first. Do not start a second run on the same branch while one is queued or running; cancel the older one.
- Batch your fixes and run once, rather than once per small commit.
- Use `skip_tests=true` when you only need screenshots.
- Do not retry a flaky test in a loop. Each retry costs about an hour. Quarantine it (skip it with a linked issue) and move on.
- macOS jobs are limited in how many run at once. Several agents dispatching together queue behind each other.
- macOS minutes cost nothing only while the repository is public. If it goes private they are billed at a high rate.

## Definition of done

Every package, before it is merged:

1. The fast lane is green (once F01 exists; until then, the relevant workflow run). Unit tests cover the new logic. A bug fix includes a test that failed before the fix.
2. If the UI changed on purpose: the screenshot run is green, a contact sheet (spec frame beside app screenshot) is attached, and the owner approved it by frame codes. If the UI did not change on purpose: pixel parity is zero-diff.
3. The accessibility audit passes for the screens you touched. New screens have an AX2 screenshot attached.
4. Guard rails pass: no Swift file over 800 lines (existing giant files are allow-listed until split), no raw colour literals outside `DesignSystem/` (after F16), no SwiftData writes from views under `Features/` (after F10).
5. Anything only a real iPhone can confirm is added to [`docs/device-checks.md`](docs/device-checks.md) with the expected result.
6. Docs are updated: the feature's docs, [`docs/launch-arguments.md`](docs/launch-arguments.md), `DESIGN.md` where relevant, and the package ticked in [`docs/roadmap.md`](docs/roadmap.md).
7. Squash-merged, branch deleted, feature flag state noted.

Items 1 to 4 are partly planned: the fast lane, pixel parity, contact sheets, the audit and the guard rails arrive with F01, F04 and F21. Until then, say in the pull request which checks ran.

**When the owner reviews.** A pure refactor needs no owner review if pixel parity is green. A UI change against an agreed spec gets a contact sheet, reviewed by frame code (batched, for example twice a week). Assumed items in a spec go into one decisions list per release. Device-only behaviour waits for the TestFlight checklist at each milestone.

## Design rules that must not be broken

Details and codes are in [`docs/decisions.md`](docs/decisions.md) and the specs.

- **Dark only**, for now. No light palette, no appearance switch. Use tokens (F16) so light mode stays possible later.
- **Cobalt `#085FF6` is the one accent**: the brand and action colour. Task ticks are cobalt everywhere, never green.
- **Red `#FF453A` only for overdue.** Not for delete, errors or past items. A past item is dimmed, never red. Delete is grey.
- **Kind colours only where kinds are counted or sit together**: orange for tasks, green for routines, purple for events, as small icons in the greeting, summaries, result rows, widgets and search tokens. Task circles, titles, times, tags, the title block, buttons and backgrounds never take a kind colour. Ideas and things to sort are white and pale cobalt. (The NB6 greeting icons are applied but still waiting for the owner to confirm.)
- **Liquid Glass on floating controls, solid surfaces for content.** Glass for the header buttons, tab bar, Back to today pill, filter chip and sheet close buttons. Cards, rows and Slate are solid (page `#000000`, card `#141416`, control `#212124`). Keep the solid fallback for Reduce Transparency and Increase Contrast.
- **No dots or lines under dates**, in the week strip, the month view or any picker. Busy days are brighter numbers instead.
- **No sparkle ornaments**: no sparkles, confetti, glows or particles. Slate's body is the only thing that bounces.
- **Never repeat information.** Two things on screen, or two surfaces you would see together, never say the same thing.
- **Reduce Motion and Dynamic Type are supported everywhere.** Every animation has a Reduce Motion version (springs become a 0.25 s fade). Layouts work at accessibility sizes (AX2 at least). Every gesture has a VoiceOver action.
- **The app never depends on AI.** Every feature works with the rule-based parser alone, and CI always tests that path. The on-device model is an extra, behind a flag, with a timeout and a fallback.
- **Slate proposes, the user approves.** Nothing changes without a card the user accepts; every change has Undo and a plain reason; nothing moves in the background.
- **Health data never leaves the phone.** Not to any server, not to iCloud, not to any cloud model, including Apple's.
- **Slate's name is one constant**, and so is the app's (`AppInfo.name`, F22). Never hard-code either in new strings.

## Where the specs live

[`docs/specs/index.md`](docs/specs/index.md) lists every spec, what it covers, its decision codes, its status and its frames. Design sources (tab icons, greeting icons, app icon layers) are in `docs/specs/assets/`. The large HTML mock pages are kept outside the repository; the index lists them.

## Git

- Commit messages: a short imperative subject that says what changed for the app ("Use the X3 tab icons for Plan, Ideas and Inbox"), then a plain body.
- Push only your own `wp/...` branch. Never push to `simulator-preview`, `today-redesign` or `main`, never force-push a shared branch, never rewrite history others have.
- Open pull requests with [the template](.github/pull_request_template.md) filled in.
