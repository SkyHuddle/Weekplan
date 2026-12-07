# Weekplan design

Weekplan opens one day at a time. The open day puts tasks first. The other days and routine groups keep their contents folded until requested. Pebble is the entrance to capture, and Review presents Weekplan’s interpretation before anything is added.

## Color and material

| Role | Treatment |
| --- | --- |
| Page | Graphite `#101216` from the system launch screen through Plan, Review, and History. |
| Contained content | Graphite surface `#191D24` for a transcript, an expanded checklist, an inline proposal, or a selected control. |
| Reading | White titles, 64% white supporting text, and light dividers. Keep dates, conflict explanations, and error recovery legible at reading size. |
| Accent | Cyan for scheduled times and small state cues. Pair state with a recognizable shape, a label, or both. |
| Approval | One solid light action per decision. A batch approval can lead while the draft row actions remain available. If a row is the only way to approve, give its action visible emphasis. |
| Recording and destruction | Use red with explicit text. Stop ends a recording. Delete removes a task. Neither means approval. |
| Liquid Glass | Use native glass for navigation and utility controls on supported systems. Keep the text-bearing rows and panels opaque. Use graphite fallbacks and check contrast over moving content. |

## Rows and controls

Use system type, a shared title and metadata scale, and tabular numbers for clocks and counts. Give task rows, disclosures, and buttons at least 44 points of touch space. At accessibility text sizes, let a secondary control stack below the title if needed. A narrow date rail can scroll horizontally to keep its seven controls usable.

- **Plan.** Use one completion circle per task and a right-aligned time. The selected date and Today each have their own visible and accessible cue. Keep routine step detail out of the collapsed week.
- **Earlier time.** A timed one-off task can open a proposal under its own row. Show the exact proposed start and a way to keep the current time. Check known task starts and routine times across the full day. Commit on approval and offer Undo. The proposal concerns a start time within Weekplan.
- **Routines.** A parent with steps is a disclosure with a progress count. Give steps stable positions and visible checkmarks. In Today’s focus view, a quiet Next cue can help the user find the next unchecked step. Complete individual steps or the whole occurrence explicitly.
- **Review.** Keep one scrollable set of drafts with stable titles. Give duplicates and flagged items an explanation in their own row. Use explicit Add and Save actions, and retain Undo for an approved item.
- **History.** Mark the status filter with a filled surface and checkmark. Keep Reopen for completed tasks and Restore for ideas and archives. Plan or Ideas in the back label identify the origin.

## Capture states

Pebble sits in one place from Listening through Ready. Keep the transcript and footer in predictable positions as the words develop. The large orb can move its reflection within the shell while listening. The eyes and status text communicate state without the motion. The compact dock image is static. Stop ends listening and leads to Review. Respect Reduce Motion throughout.

## Verification

Compare the normal sample, a day with 24 routines, a mixed Review, and a duplicate-only Review. Record cold launch and capture. Check the inline proposal through Keep, Move, and Undo. Check two steps of one routine and undo the last. Repeat critical interactions at accessibility text sizes, with VoiceOver and Reduce Motion, and on a device using the graphite fallback before treating those cases as verified.
