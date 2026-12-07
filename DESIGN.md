# Weekplan design

Weekplan opens one day at a time. The open day puts tasks first. The other days and routine groups keep their contents folded until requested. Pebble is the entrance to capture, and Review presents Weekplan’s interpretation before anything is added.

## Color and material

| Role | Treatment |
| --- | --- |
| Page | Neutral charcoal `#111214` from the system launch screen through Plan, Review, and History. Keep contained reading surfaces graphite. |
| Contained content | Graphite surface `#1E2024` for a transcript, an expanded checklist, an inline proposal, or a selected control. |
| Reading | White titles, neutral white supporting text, and light dividers. Times stay distinct through placement, weight, and tabular figures. Keep conflict explanations and recovery text legible at reading size. |
| Accent | Reserve blue for the open day’s cap, the selected date, navigation accents, and Pebble. Use a light underline for the selected date. Pair state cues with a recognizable shape, a label, or both. |
| Approval | One solid light action per decision. A batch approval can lead while the draft row actions remain available. If a row is the only way to approve, give its action visible emphasis. |
| Recording and destruction | Use a red indicator with an explicit recording label, and give destructive actions recognizable red icon or platform treatment. Stop ends a recording. Delete removes a task. |
| Liquid Glass | Use native glass for navigation, grouped utility controls, and key selections on supported systems. Keep reading rows and their content panels opaque. Use solid charcoal for navigation and deep blue for the day header on older iOS and with Reduce Transparency or Increase Contrast. |

## Rows and controls

Use system type, a shared title and metadata scale, and tabular numbers for clocks and counts. Give task rows, disclosures, and buttons at least 44 points of touch space. At accessibility text sizes, let a secondary control stack below the title if needed. A narrow date rail can scroll horizontally to keep its seven controls usable.

- **Plan.** Place the date controls on one glass rail close to the open day. The selected date has an underline and Today has its own indicator. Give the blue day header a single tinted glass surface with softer lower corners above the graphite task list. Use one completion circle per task and a right-aligned time. Filter the full day using the tag controls at the top of the task surface. Count completed tasks against all tasks scheduled for that day and filter. Show routines as a counted disclosure beneath the schedule. Use one neutral glass surface for the tag controls and one for the folded weekday navigation. Each group shares its material across all its buttons.
- **Ideas.** Align titles with the page margin and give descriptive details a quieter line. Keep category and tag filters above the rows.
- **Earlier time.** A timed one-off task can open a proposal under its own row. Show the exact proposed start and a way to keep the current time. Check known task starts and routine times across the full day. Commit on approval and offer Undo. The proposal concerns a start time within Weekplan.
- **Routines.** A parent with steps is a disclosure with a progress count. Give steps stable positions and visible checkmarks. In Today’s focus view, a quiet Next cue can help the user find the next unchecked step. Complete individual steps or the whole occurrence explicitly.
- **Review.** Keep one scrollable set of drafts with stable titles. Give duplicates and flagged items an explanation in their own row. Use explicit Add and Save actions, and retain Undo for an approved item.
- **History.** Mark the status filter with a filled surface and checkmark. Keep Reopen for completed tasks and Restore for ideas and archives. Plan or Ideas in the back label identify the origin.

## Capture states

Use one Pebble per visible screen where it has a role. Plan, Ideas, and History use a text-only Weekplan header and place Pebble in the dock. Voice Capture uses the large, animated Pebble. Keep the transcript and footer in predictable positions from Listening through Ready. The eyes and status text communicate state without the motion. The compact dock image is static. Stop ends listening and leads to a text-focused Review. Respect Reduce Motion throughout.

## Verification

Compare the normal sample, a day with 24 routines, a mixed Review, and a duplicate-only Review. Record cold launch and capture. Check the inline proposal through Keep, Move, and Undo. Check two steps of one routine and undo the last. Repeat critical interactions at accessibility text sizes, with VoiceOver and Reduce Motion, and on a device using the graphite fallback before treating those cases as verified.
