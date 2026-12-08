# CI

Two workflows. There is no Mac; GitHub's runners are the only build machines.

| Workflow | File | When | What | Typical time |
|---|---|---|---|---|
| CI fast lane | `.github/workflows/ci-fast.yml` | Every push to any branch except `archive/**`, pull requests into `simulator-preview`, manual dispatch | Linux: guard rails and the Foundation-only logic checks. macOS: `xcodebuild build-for-testing`, products uploaded. No simulator, no screenshots, no UI tests. | About 1 min Linux, 1.5 to 2 min macOS |
| iPhone simulator preview | `.github/workflows/simulator-preview.yml` | Push to `simulator-preview`, manual dispatch | Build, screenshots, UI tests on two shards | About 60 min, about 80 macOS minutes |

The fast lane never starts the simulator preview workflow. Its triggers only cover pushes to `simulator-preview`
and manual dispatches, and nothing in `ci-fast.yml` dispatches it.

## Fast lane

### Triggers and filters

- `push` to every branch except `archive/**`; `pull_request` into `simulator-preview`; `workflow_dispatch`.
- **Docs-only changes skip both jobs**: a push whose changed files all match `**.md`, `docs/**` or `LICENSE*`
  does not start the workflow. Any other file in the push runs both jobs.
- The plan's second rule ("changes only under `Packages/PlannerCore` run Linux tests and the compile job, but no
  UI tests") needs no filter: the fast lane never runs UI tests, so such a change runs both jobs like any other.
- **Concurrency**: one group per event and branch (`ci-fast-<event>-<branch>`) with `cancel-in-progress`, so a
  newer push cancels the older run on the same branch. Push and pull-request runs are separate groups, so a branch
  with an open PR runs once for the push and once for the PR merge commit. If that doubling matters, drop the
  `pull_request` trigger: the push run's checks already show on the PR.
- **Branch protection**: a check skipped by a path filter stays "expected" and blocks a required-check merge.
  For docs-only PRs, either merge as admin or add a tiny no-op job later. Require the checks named
  `Linux · logic checks and guard rails` and `macOS · compile`.

### Manual dispatch

```
gh workflow run ci-fast.yml --ref <branch>                          # same as a push
gh workflow run ci-fast.yml --ref <branch> -f clean=true            # skip the DerivedData restore (stale-build errors)
gh workflow run ci-fast.yml --ref <branch> -f mac_runners=both      # measure macos-26 against macos-26-intel
gh run watch <run-id> ; gh run view <run-id> --log-failed
```

### Linux job

- `ubuntu-latest` with the official `swift:6.3.3-noble` container. Swift 6.3.3 is the same compiler that Xcode 26.6
  ships (`Apple Swift version 6.3.3 (swiftlang-6.3.3.1.3)`), so Linux and macOS agree on language behaviour.
  Bump the container tag together with `XCODE_APP`.
- Guard rails (`.github/scripts/`), then `linux-logic-checks.sh`, which runs three checks the way CI runs them
  today, as app sources concatenated with an examples file and run as a Swift script:
  - the parser preflight, copied unchanged from the "Verify sample capture parsing" step of
    `simulator-preview.yml` into `parser-preflight.swift`;
  - `Verification/TaggingExamples.swift` and `Verification/RoutineCaptureExamples.swift`, concatenated after
    `RoutinePlanning.swift`, `Planning.swift` and `RoutineCapture.swift` exactly as `planning()` in
    `Verification/verify-models.sh` does.
- The other checks in `verify-models.sh` need SwiftData and so cannot run on Linux. They still run in the simulator
  preview workflow. F06 replaces all of these scripts with test targets; F07 replaces this job's script with
  `swift test` on `Packages/PlannerCore`, and adds a `.build` cache keyed on `Package.swift` and the sources. Until
  then there is nothing worth caching: the three checks take about 7 seconds.
- Moving `Planning.swift`, `RoutinePlanning.swift` or `RoutineCapture.swift` breaks these checks (and the old
  ones). F06 must replace the scripts before any of those files move.

### macOS job

1. **Runner image diagnostic** (`macos-diagnostics.sh`): hardware, image version, every `/Applications/Xcode*.app`
   with its version and build, and the simulator runtimes. It takes a few seconds and appears, folded, in the job
   summary, so image drift is visible in every run.
2. **Xcode by exact path**: `XCODE_APP=/Applications/Xcode_26.6.app` (Xcode 26.6, build 17F113). The step fails
   with the list of installed Xcodes if the image drops it. Not "the last `Xcode_26*`" as the old workflow does.
3. **Metal toolchain**: compile `PebbleMorph.metal` once; download the component only if that fails. Both images
   already have it (3 s on arm64, 12 s on Intel).
4. **Restore DerivedData** with `actions/cache/restore`. Each run saves under its own key,
   `ci-fast-dd-v1-<os>-<arch>-<Xcode build>-<hash of project.pbxproj, Package.swift, Package.resolved>-<commit>-<run id>-<attempt>`,
   so the restore never hits exactly: it takes the newest entry with the same Xcode build and project hash, then
   the newest with the same Xcode build. Skipped when the dispatch input `clean` is true. Because keys are never
   reused, a clean run's DerivedData becomes the newest entry and replaces a stale one for every later run.
5. **Build for testing** (`macos-build-for-testing.sh`): scheme `Weekplan`, Debug,
   `-destination 'generic/platform=iOS Simulator'`, `ARCHS=<runner arch>`, fixed
   `-derivedDataPath $RUNNER_TEMP/weekplan-dd`, `COMPILATION_CACHE_ENABLE_CACHING=YES`,
   `COMPILER_INDEX_STORE_ENABLE=NO`, and the same `-solver-expression-time-threshold=3000` flag as the old
   workflow. No simulator is booted. The build timing summary is printed in the log.
6. **Upload build products**: `Build/Products` (both `.app` bundles, the `.swiftmodule`s and
   `Weekplan_iphonesimulator26.5-arm64.xctestrun`) packed with `tar` so executable bits and symlinks survive, as
   artifact `weekplan-build-products-<runner>` (about 13 MB, kept 3 days). F04 can download it and run
   `xcodebuild test-without-building -xctestrun ...` on the same runner type.
7. **Save DerivedData** under the run's key after a successful build. About 108 MB compressed per entry
   (342 MB on disk, of which 184 MB is the compilation cache).
8. **Timing summary**: phase timings and facts (runner, image, Xcode, cache state, build seconds, products size)
   in the job summary and in the log, plus the time the job waited for a runner.

The unit-test step (`-only-testing:WeekplanTests`) arrives with F06, which creates that target. It needs a booted
simulator, so expect it to add a minute or two.

### Why the warm build is fast

`COMPILATION_CACHE_ENABLE_CACHING=YES` works on Xcode 26.6 (verified): Swift compile results go into a
content-addressed cache inside DerivedData, so a restored cache replays them even though a fresh checkout gives
every source file a new modification time. Measured: `SwiftCompile` 68.3 s cold, 0.35 s warm on arm64
(129.7 s and 0.42 s on Intel). What is left of a warm build is mostly the asset catalog (about 17 to 19 s, not
cached), the Swift driver planning (about 6 s) and linking.

### Cache scope (important)

GitHub only lets a run restore caches made on its own branch or on the **default branch**. The default branch is
still the stale `main`, so every new work branch starts cold on its first push and becomes warm from its second
push. Cold costs only about 40 extra seconds today, but it grows with the code. Fix: make the integration branch
the default branch (plan section 1.3, step 6). Then pushes to `simulator-preview` seed a cache every branch can
use.

Each run saves a new entry (about 108 MB). GitHub evicts the least recently used entries past 10 GB per
repository, so the cache holds roughly the last 90 runs. Nothing else needs cleaning.

## Measurements (8 December 2026)

Run 1 was cold (no cache). Run 2 was the next push, restoring run 1's cache by prefix, so it is a realistic warm
run: fresh checkout, a different commit, same project file. Both runners built the same commit side by side.

| | macos-26 (arm64) cold | macos-26 (arm64) warm | macos-26-intel cold | macos-26-intel warm | Linux |
|---|---:|---:|---:|---:|---:|
| Waited for a runner | 2 s | **5 min 5 s** | 4 s | 4 s | 2 s |
| Setup, checkout, diagnostic, Xcode, Metal | 19 s | 20 s | 39 s | 51 s | container start 36 to 38 s |
| Cache restore | 0 s (miss) | 3 s | 1 s (miss) | 6 s | n/a |
| `build-for-testing` | **78 s** | **40 s** | **115 s** | **43 s** | n/a |
| Upload products and save cache | 5 s | 9 s | 8 s | 10 s | n/a |
| Guard rails and logic checks | n/a | n/a | n/a | n/a | 7 s |
| **Job time** (runner start to end) | **1 min 54 s** | **1 min 18 s** | **2 min 48 s** | **1 min 56 s** | **48 s / 55 s** |

Runs: cold [48176053643](https://github.com/SkyHuddle/Weekplan/actions/runs/48176053643) (its compile steps were
green; only the old timing-summary script failed), warm
[48176741652](https://github.com/SkyHuddle/Weekplan/actions/runs/48176741652) (all green). Linux has no cache, so
both of its runs are "cold"; most of its time is pulling the Swift container.

Then the final configuration (arm64 only, one cache entry per run), four more runs:

| Run | Kind | Waited for a runner | `build-for-testing` (SwiftCompile) | macOS job | Linux job |
|---|---|---:|---:|---:|---:|
| [48178534112](https://github.com/SkyHuddle/Weekplan/actions/runs/48178534112) | push, warm | **5 min 3 s** | 39 s (0.4 s) | 1 min 21 s | 51 s |
| [48179768333](https://github.com/SkyHuddle/Weekplan/actions/runs/48179768333) | dispatch `clean=true`, cold | 3 s | 52 s (49.3 s) | 1 min 17 s | 45 s |
| [48180250207](https://github.com/SkyHuddle/Weekplan/actions/runs/48180250207) | push, warm | 2 s | 41 s (0.5 s) | 1 min 24 s | 43 s |
| [48180603733](https://github.com/SkyHuddle/Weekplan/actions/runs/48180603733) | push, warm | 2 s | 35 s (0.3 s) | 1 min 23 s | 42 s |

Summary for the chosen setup: **macOS cold about 1 min 15 s to 1 min 55 s, warm about 1 min 20 s** of job time
(the cold build itself varies between 50 and 78 s from one virtual machine to the next). **Linux about 45 s**, of
which about 37 s is starting the container. Each job's summary page shows the same table of phases, the cache
state, the Xcode and Swift versions, and how long the job waited for a runner.

The plan's target was a warm run of 10 to 15 minutes on macOS and under 5 on Linux. Both lanes come in far below
that. The old workflow's 14 to 15 minute "build" step (15 min 7 s in run 48171178646 on Intel) compiles the same
code; the difference is most likely that it builds while a freshly booted iOS 26 simulator is still settling on a
4-core machine, and that it builds an index store. F04 should build before booting the simulator, or reuse this
job's products.

## Runner and Xcode choice

**Chosen: `macos-26` (arm64), Xcode 26.6 (17F113) at `/Applications/Xcode_26.6.app`.**

What the diagnostic found:

| | `macos-26` | `macos-26-intel` |
|---|---|---|
| Image | macOS 26.7.2 (25G332), image 20261130.0538.1 | macOS 26.6.1 (25G76), image 20260824.0517.1 (not updated for 3 months) |
| Hardware | Apple M1 (virtual), 3 cores, 7 GB | Intel i7-8700B, 4 cores, 14 GB |
| Xcode | 26.0.1, 26.1.1, 26.2, 26.3, 26.4.1, 26.5, **26.6 (default)** | the same list |
| iOS simulator runtimes | 26.2, 26.4 (26.4.1), 26.5 | the same |
| iOS Simulator SDK in Xcode 26.6 | 26.5 | 26.5 |

Both labels exist and match the runner-images README. Every Xcode is installed by its full version
(`Xcode_26.6.app`, with `Xcode_26.6.0.app` and `Xcode.app` as symlinks), so the plan's
`/Applications/Xcode_26.x.app` pattern is right.

Why arm64:

- Faster where it counts: 78 s against 115 s cold. Warm they are close (40 s against 43 s) because the
  compilation cache removes most of the work, and arm64 spends less time in setup (about 20 s against 40 to 50 s).
- Its image is current; the Intel image has not been refreshed since August.
- The iOS 27 SDK is already arm64-only: Xcode 27 ships on a separate `xcode-27` label (arm64 only). The plan's
  "unverified" guess is confirmed.

The cost of arm64 is queueing. Six `macos-26` jobs today waited 2 s, **5 min 5 s**, **5 min 3 s**, 3 s, 2 s and
2 s for a runner. During the first long wait the Intel job of the same run started in 4 s, with only two other
macOS jobs running in this repository, so it was the arm64 pool and not the concurrency cap (unless other
repositories of the same account were using it). On 7 December a `macos-26` job got no runner for 15 minutes
before it was cancelled, which is why the screenshot workflow moved to Intel. Intel queues were 2 to 5 s whenever
this repository was not already running several macOS jobs.

So the queue, not the build, decides how quickly feedback arrives. If arm64 queueing keeps costing minutes, switch
the fast lane to Intel **without a commit**: set the repository variable `CI_FAST_MAC_RUNNER` to
`macos-26-intel` (Settings, Secrets and variables, Actions, Variables). The check name stays `macOS · compile`.
Remeasure with `-f mac_runners=both` after image updates.

When you change Xcode: update `XCODE_APP` in `ci-fast.yml`, the Swift container tag in the Linux job to the Swift
version that Xcode prints, and this file. The cache key includes the Xcode build, so the first run after a change
is cold.

## Guard rails (Linux job)

| Guard rail | Script | State | Enable when |
|---|---|---|---|
| No Swift file over 800 lines | `check-file-sizes.sh` | **On** | Now. Today's five giant files are listed in `file-size-allowlist.txt` with their current line counts: `WeekplanScreen.swift` 3,632, `CaptureScreen.swift` 1,998, `RoutineViews.swift` 1,828, `HistoryScreen.swift` 891, `Planning.swift` 836. They may shrink but not grow. Remove each line when F11 or F13 splits the file. |
| No raw colour literals (`Color(red:`, `Color(white:`, `Color(hue:`, `Color(.sRGB`, `UIColor(red:`, `#colorLiteral(`, ...) outside `DesignSystem/` | `check-raw-colours.sh` | Off | In the F16 token-pass PR, once every colour is a token in `DesignSystem/`: set `GUARD_RAW_COLOURS: enforce` in `ci-fast.yml`. Today it would report 46 literals. `warn` reports them as annotations without failing. |
| No `context.insert`, `context.delete` or `try context.save` (also `modelContext.`) under `Features/` | `check-view-writes.sh` | Off | When F10 lands and `Features/` exists with its writes going through `PlannerStore`: set `GUARD_VIEW_WRITES: enforce`. |

Run any of them locally with `bash .github/scripts/<script>.sh` (needs bash 4).

## Runner minutes

The repository is public, so standard hosted runners cost nothing. Each fast-lane run uses about 2 macOS minutes
and 1 Linux minute (billing rounds each job up to the minute). Compared with about 80 macOS minutes for a run of
the screenshot workflow, the fast lane costs about 2.5 % of it. If the repository goes private, macOS minutes are
billed at a multiple of Linux minutes; check GitHub's current pricing before deciding.

GitHub's free plan caps concurrent macOS jobs (5 at the time of writing; verify on GitHub's "usage limits" page).
Every fast-lane run takes one macOS slot for about 2 minutes, and a screenshot run takes two for about an hour.
