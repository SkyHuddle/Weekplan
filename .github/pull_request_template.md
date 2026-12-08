<!-- One package per pull request. See AGENTS.md and docs/roadmap.md. Delete the hints in angle brackets. -->

## Package

- **ID:** <for example F07 or R1-10, from docs/roadmap.md>
- **Branch:** `wp/<ID>-<slug>`
- **Needs (all merged):** <package IDs, or "none">

## What changes

<Two or three plain sentences: what the app does differently, or "no behaviour change" for a refactor.>

## Declared file scope

<Every folder and file this pull request owns. Nothing outside this list should change.>

- 

**Hot files touched** (one owner at a time): <none, or which of `project.pbxproj`, `Store/Schema/*`, `App/Navigation/Route*.swift`, `DesignSystem/Tokens*`, `.github/workflows/*`>

## Spec frames covered

<Spec and frame codes from docs/specs/index.md, for example "task-spec C1-1 to C1-4". Write "none" for a refactor.>

## Screenshots

- [ ] **Pixel parity**: no visual change intended; the comparison is zero-diff.
- [ ] **Screenshots expected**: the UI changes on purpose. Contact sheet or screenshots attached, by frame code, for owner review.

CI run: <link to the green run>

## Checks

- [ ] CI green (fast lane once F01 exists; until then, say which workflow run and which checks ran)
- [ ] Unit tests added for new logic; a bug fix includes a test that failed before
- [ ] Accessibility: audit passes for touched screens; AX2 screenshot for new screens; Reduce Motion version for new motion
- [ ] Guard rails pass (file size, no raw colours, no writes from views), where they apply
- [ ] Launch arguments and accessibility identifiers kept, or `docs/launch-arguments.md` updated
- [ ] `docs/roadmap.md` ticked; other docs updated where relevant
- [ ] No secrets, personal details or local paths added (the repository is public)

## Device checks added

<Rows added to docs/device-checks.md for anything only a real iPhone can confirm, with the expected result. Write "none" if there are none.>

## Feature flag

<Flag name and state after merge (on, off, DEBUG only), or "none".>

## Open questions for the owner

<Anything assumed that the owner should confirm, by spec code. Write "none" if there are none.>
