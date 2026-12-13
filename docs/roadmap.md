# Roadmap

The package list from the engineering plan (8 December 2026). Each package is one branch named `wp/<ID>-<slug>` and one squash-merged pull request (see [`../AGENTS.md`](../AGENTS.md)).

How to use it:

- Tick a package (`[x]`) in the pull request that merges it, and add the merge commit's short SHA after it.
- Start a package only when every package in its "Needs" list is ticked. Do not stack branches.
- Sizes S, M, L and XL are relative. There are no dates.
- "Never parallel" groups are listed at the end of each section. Two packages from one group never run at the same time.

## Work in progress

Branches with work that is pushed but not merged. Remove a line when its branch merges.

- **`wp/routine-logic`** (12 December 2026), four commits on `simulator-preview`. Spec: [`specs/routines-and-recognised-lists-spec.md`](specs/routines-and-recognised-lists-spec.md); the owner approved all five of its decisions on 12 December 2026. Built: routine steps that belong to some times and carry free-text amounts; the six recognised types (Shopping, Packing, Medicine, Personal care, Workout, Chores) with remembered corrections; the routine capture fixes; a pure notification planner that delivers nothing yet. No new screens. CI run 49041575206 passed on 12 December 2026. Not merged. It covers parts of the spec's new packages R1-28 and R1-30 (a), which the list below does not name yet.

## Foundations

- [ ] **F00** Land the redesign (S). Needs: nothing. Wait for a green run on `today-redesign`, owner screenshot review, then a pull request from `today-redesign` into `simulator-preview` (a fast-forward). Tag `archive/today-redesign`. After this, `simulator-preview` is the integration branch.
- [ ] **F01** CI feedback loop: fast lane (M). Needs: nothing (a new workflow file, safe to build while F00 settles). New `.github/workflows/ci-fast.yml`: Linux job for the Foundation-only checks, macOS compile job with cached DerivedData, `paths` filters so docs-only changes skip both, guard-rail scripts. Writes `docs/ci.md`.
- [ ] **F03** Repository guide, durable specs, PR template (S). Needs: nothing. This file, `AGENTS.md`, `docs/specs/`, `docs/decisions.md`, `docs/device-checks.md`, `docs/launch-arguments.md`, the pull request template.
- [ ] **F04** Screenshot workflow rebuilt for speed and determinism (M). Needs: F00, F01. `screens.yml`, screenshot manifests, `--freeze-motion`, pixel-parity gate, contact sheets against `docs/specs/frames`.
- [ ] **F05** Raise the deployment target to iOS 26 (S). Needs: F00. Remove the iOS 17 to 25 glass fallbacks; keep Reduce Transparency and Increase Contrast fallbacks.
- [ ] **F06** Project structure: synchronized folders, test targets, split UI tests (L). Needs: F05. Hot file: `project.pbxproj`. Adds `WeekplanTests`, `UITests/`, `Shared/AccessibilityID.swift`; replaces `verify-models.sh`.
- [ ] **F07** `PlannerCore` local package, tested on Linux (M). Needs: F06. Moves `Planning.swift`, `RoutineCapture.swift`, `RoutinePlanning.swift`, `RoutineAvailability.swift`, `Recurrence.swift`.
- [ ] **F08** TestFlight from CI (M). Needs: F06 and owner actions (Apple Developer Program, App Store Connect record and API key, repository secrets). The only real-device path.
- [ ] **F09** Versioned schema V1, migration plan and golden fixtures (M). Needs: F06. Hot file: `Store/Schema/*`.
- [ ] **F10** `PlannerStore` package and service layer (L). Needs: F07, F09. No view writes to SwiftData after this.
- [ ] **F11a** Split `WeekplanScreen.swift`: demo and preview seeding, `--preview-*` handling, `SwipeRow`, `BlueHourPager` into `Demo/` and `Shared/` (S). Needs: F06. The launch-argument contract stays identical.
- [ ] **F11b** Split: `Features/Today/` with a `TodayModel` (L). Needs: F10, F11a.
- [ ] **F11c** Split: `Features/Ideas/`, `Features/Inbox/`, `App/Shell/` (M). Needs: F11b.
- [ ] **F11d** Split: the rest of the root becomes `AppShell`; no file over 600 lines (M). Needs: F11c.
- [ ] **F12** Router, tab model and navigation container (M). Needs: F11b (the plan draws it after F11b; land it after F11d if the root is still moving). Hot file: `App/Navigation/Route*.swift`.
- [ ] **F13** Split `CaptureScreen.swift`, `RoutineViews.swift` and `HistoryScreen.swift` (L). Needs: F10. Can run beside F11b to F11d.
- [ ] **F14** Schema V2: durations, part of day, civil days, provenance, change log, events as plan items (M). Needs: F10. Hot file: `Store/Schema/*`.
- [ ] **F15a** Weekday words resolve to the next such day (S). Needs: F07.
- [ ] **F15b** Missed repeating tasks, stale tag references, deletable ideas, transcript purge after 30 days, demo check out of the production capture path, the dead capture day menu (M). Needs: F10.
- [ ] **F15c** Time zone shift and unused deadlines (S). Needs: F14. A small visual change: owner review.
- [ ] **F16** Colour and type token pass; cobalt ticks everywhere (M). Needs: F11 (a to d), F13. Hot file: `DesignSystem/Tokens*`.
- [ ] **F17** App Group, shared container and store move (M). Needs: F10; the device check needs F08. Hot file: `project.pbxproj`.
- [ ] **F18** Notification scheduler foundation (L). Needs: F07 for the Core part; F10 and F14 for the app adapter.
- [ ] **F19** Privacy manifest and purpose strings (S). Needs: nothing.
- [ ] **F20** Export and Delete everything (M). Needs: F10, F12.
- [ ] **F21** Accessibility and Dynamic Type checks in CI (M). Needs: F04.
- [ ] **F22** User-facing rename to Daysera (S). Needs: nothing. `AppInfo.name`, display name, purpose strings, visible "Weekplan" strings, OCR expectations.
- [ ] **F23** Diagnostics: MetricKit, `os.Logger`, Share diagnostics (S). Needs: nothing; the device check needs F08.

(F02 is reserved; it became F00.)

**Safe in parallel (disjoint files):** F07 with F09 with F11a with F08. F13 with F11b to F11d. F15a, the F18 Core part and R1-04 (all PlannerCore, different files). F19, F21, F22 and F23.

**Never parallel:** packages that change the schema (F09, F14, R1-11, R2-05, R2-07). Packages that edit `project.pbxproj` (F05, F06, F07, F17, R1-15, R2-19).

## Release 1: "the reliable planner that listens"

Scope: the planner with calendar events, notifications, widgets and on-device Slate. Not in R1: cloud AI, rules, focus, HealthKit, app blocking, email, Watch, paywall.

- [ ] **R1-01** Slate complete: 12 moods, the small-size rule, the V8f finish from 28 pt, Reduce Motion, VoiceOver; capture moves to the character; remove the glass Pebble, `PebbleMorph.metal`, `PebbleShell` and the CI Metal step (M). Needs: F13, F16. Spec: pebble spec 1 to 9, motion spec 12 and 15.
- [ ] **R1-02** Today motion completion; NB6 greeting icons with events counted, if the owner confirms them (M). Needs: F11b, F16; R1-10 for event counts. Spec: motion spec, Today record, celebrate spec.
- [ ] **R1-03** Typed sheet A3 (L). Needs: R1-04, F14, R1-07. Spec: task spec A3, frames T02 to T12.
- [ ] **R1-04** Parser additions in PlannerCore (M). Needs: F07, F15a. Spec: task spec, parser table.
- [ ] **R1-05** Speaking mode on the Tide Line: SpeechAnalyzer with a DictationTranscriber fallback, voice level, microphone then speech permission (L). Needs: R1-01, F05. Spec: pebble spec Tide Line, first-run P1.
- [ ] **R1-06** Task sheet and reschedule, three pull requests: (a) C1 sheet, D1 menu, delete with undo, Top Three swap line; (b) E gestures; (c) B1 picker in the keyboard's place (L, three of M). Needs: F11b, F14. Spec: task spec C1, D1, E, B1; borrowed-2 spec M8 for the sheet.
- [ ] **R1-07** Proposals, risk classes, executor, change log, undo (S3) (L). Needs: F10, F14.
- [ ] **R1-08** On-device understanding, staged A0 to A4 (M to L). Needs: R1-07, R1-04.
- [ ] **R1-09** Inbox and Ideas headers plus Inbox N4 (L). Needs: F12, R1-07, F14. Spec: tabs spec steps 1 to 4.
- [ ] **R1-10** Calendar events, read only (P3) (L). Needs: F14, F12. Spec: Today record (events), search-settings spec (Sources).
- [ ] **R1-11** Repeating tasks on the rule engine (P7) (L). Needs: F14, F15b. A schema version.
- [ ] **R1-12** Notifications, user-facing (X1): N1, N3, N5, N6 opt-in (L). Needs: F18, F12, R1-07. Spec: outside-the-app page, search-settings spec (Notifications).
- [ ] **R1-13** Morning brief card (S6, facts only) (M). Needs: R1-12, R1-07.
- [ ] **R1-14** App Intents set (X4), controls E2 and the Action button E3 (M to L). Needs: F10, F17. Spec: outside-the-app page.
- [ ] **R1-15** Widget extension (X2): W5, W1, W3, L5, L2, StandBy, tinted and clear, BG1 (L). Needs: F17, R1-14, F16. Hot file: `project.pbxproj`.
- [ ] **R1-16** Guided routine G2 and Live Activity A1 (X3) (L). Needs: R1-15, R1-14. Spec: motion spec 2 and 11, outside-the-app page A1.
- [ ] **R1-17** Search S3 (P11) (L). Needs: F12, R1-04; events after R1-10. Spec: search-settings spec section 5.
- [ ] **R1-18** Settings G1 pages, two pull requests: (a) shell, Slate page, Tags, About and Acknowledgements; (b) Parts of the day and Routines management (L, two of M). Needs: F12, F14. Spec: search-settings spec sections 1 to 5.
- [ ] **R1-19** First run (T3): I6 hello, C1 hand-over, O1 question card, H2 tip (M). Needs: R1-01, R1-03, R1-05. Spec: first-run spec.
- [ ] **R1-20** R1 release hardening: store checklist, privacy policy, age rating, EU trader status, store screenshots, full accessibility audit, TestFlight device checklist pass, the independent audit (M). Needs: all of R1.

**Critical path:** F10 and F14, then R1-07, then R1-03 and R1-09, then R1-08. In parallel: F18, R1-12, R1-13. Then F17, R1-14, R1-15, R1-16.

**Lanes (separate agents, disjoint folders):** Core (`Packages/PlannerCore`): R1-04 and the Core halves of R1-07 and R1-11. Capture (`Features/Capture`, Slate): R1-01, R1-05, then R1-03, then R1-19. Today (`Features/Today`): R1-06, R1-02, R1-13. Inbox and Ideas: R1-09. Settings and Search: R1-18, R1-17. System (`Extensions/`, `Intents/`, the notification adapter): R1-12, R1-14, R1-15, R1-16. Store (serialized): the store half of R1-07, the store half of R1-10, R1-11.

## Release 2: the essentials

The owner's core R2 items come first (R2-01 to R2-11). The rest can slip.

- [ ] **R2-01** Recurring commitment engine: targets, frequency, source, rest days, free pause, rolling consistency; no streak counter (L). Needs: F10.
- [ ] **R2-02** Habits UI; the parser accepts "3 times a week" (M to L). Needs: R2-01, R1-06, R1-18b.
- [ ] **R2-03** Timer engine: stores dates, not ticks (M). Needs: F18.
- [ ] **R2-04** Routine step timers on G2 (S to M). Needs: R2-03, R1-16.
- [ ] **R2-05** Focus session from a task (F1), `FocusSession` model, Live Activity A2 (L). Needs: R2-03, R1-16, F14. A schema version.
- [ ] **R2-06** Break prompts inside a session only (S). Needs: R2-05.
- [ ] **R2-07** Quantity log and water (E3), `QuantityLog` model (M to L). Needs: R2-08 for the Health write, F17. A schema version.
- [ ] **R2-08** HealthKit foundation (M). Needs: F05, F08. No Health value leaves the phone; enforced by a test.
- [ ] **R2-09** Steps (E4) with "as of" times (M). Needs: R2-08.
- [ ] **R2-10** Essentials strip (E5), off by default (M). Needs: R2-01, R2-07, R2-09. Spec: essentials spec (draft).
- [ ] **R2-11** Water reminders in gaps, inside the notification budget (S to M). Needs: R2-07, R2-05, F18.
- [ ] **R2-12** Week overview with move between days (P4) (M to L). Needs: F14, R1-10.
- [ ] **R2-13** Conflict warnings (P10) (S). Needs: F14, R1-10.
- [ ] **R2-14** Replan my day (P8) (M). Needs: R1-07.
- [ ] **R2-15** Subtasks (P6) (S to M). Needs: a schema version if stored fields are needed.
- [ ] **R2-16** Month view in Search (P5) (S). Needs: R1-17.
- [ ] **R2-17** Ideas with steps, idea page, plan sheet, T3 cards (S5) (L). Needs: R1-09; a schema version.
- [ ] **R2-18** Evening "plan tomorrow" (S7) (S). Needs: R1-12.
- [ ] **R2-19** Share extension and paste into Inbox (S15) (M). Needs: F17, R1-07. Hot file: `project.pbxproj`.
- [ ] **R2-20** Alternate icons (C2), each with dark, clear and tinted variants (S). Needs: nothing.
- [ ] **R2-21** Request the Family Controls (Distribution) entitlement once R2-05 ships and shows use (S, an admin task). Needs: R2-05.

**Lanes:** Habits: R2-01, then R2-02. Timers and focus: R2-03, R2-04, R2-05, R2-06. Health: R2-08, then R2-09. Water: R2-07, then R2-10 and R2-11 once both lanes meet. Planning extras: R2-12 to R2-16, beside the rest.

**Schema lane order:** R2-05 (`FocusSession`), then R2-07 (`QuantityLog`), then R2-15 and R2-17 if they need stored fields.

## Not scheduled here

The design work also produced pieces that no package above names yet. Add them to a package before building them:

- The weekly wrap (borrowed-2 spec M9) and the Y6 week celebration (celebrate spec) are both once-a-week moments; decide how they relate first (see [`decisions.md`](decisions.md)).
- The accepted motion pieces belong with existing packages: the result landing in the sentence (M2), collapsing into Slate on close (M10) and the bar riding the keyboard (M11) with R1-03; the routine chip (M3) with R1-16; the popover from the plus (M4) with R1-18 and R2-17; pull down for the month (M5) with R1-17 or R2-16; the tick press squash (M6) with R1-02; row swipes with physics (M7) with R1-06b and R1-09; the task sheet filling in (M8) with R1-06a; the idea card zoom (M12) with R2-17; the connect pill (M13) with R1-10; hold to delete H5 (M14) with F20. Name them in the pull request.
