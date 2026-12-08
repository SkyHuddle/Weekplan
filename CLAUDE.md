# CLAUDE.md

Read [`AGENTS.md`](AGENTS.md) first. It is the guide for this repository: what the app is (Daysera, with the assistant Slate; codename Weekplan), the folder map, the branch and file-ownership rules, how to build and test on GitHub's macOS runners with `gh` (there is no Mac), the definition of done, and the design rules.

The short version:

- One package per branch, `wp/<ID>-<slug>`, from the integration branch. Packages and their order: [`docs/roadmap.md`](docs/roadmap.md).
- Stay inside your declared file scope. Hot files (`project.pbxproj`, the schema, routes, design tokens, workflows) have one owner at a time.
- Decisions and open questions: [`docs/decisions.md`](docs/decisions.md). Specs and frames: [`docs/specs/index.md`](docs/specs/index.md).
- Be frugal with macOS CI minutes. A full run costs about 80.
- The repository is public. No secrets, personal details or local paths.
