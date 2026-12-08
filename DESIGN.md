# Weekplan design

Weekplan opens one day at a time. The weekly date rail selects one daily agenda. Timed tasks appear chronologically, followed by other tasks on that day. A compact routine summary opens its checklist in a sheet. Pebble is the entrance to capture, and Review presents Weekplan’s interpretation before anything is added.

## Color and material

| Role | Treatment |
| --- | --- |
| Page | Use `#0B0C0F` for the Plan canvas. The system launch screen, Review, and History use neutral graphite `#202020`. Keep contained reading surfaces graphite. |
| Contained content | Charcoal `#292929` for reading surfaces, with raised controls at `#353535`. Use these surfaces for a transcript, an expanded checklist, an inline proposal, or a selected control. |
| Reading | White titles, neutral white supporting text, and light dividers. Times stay distinct through placement, weight, and tabular figures. Keep conflict explanations and recovery text legible at reading size. |
| Accent | Begin the Plan header in royal blue, pass through indigo behind the date and fade through the weekly rail into the near-black agenda. Pebble keeps its own cobalt treatment. Give the selected date a raised graphite tile, today a bright dot, and other days with scheduled tasks a quieter dot. Offer a Today shortcut while browsing another date. Pair state cues with a recognizable shape, a label, or both. |
| Approval | One solid light action per decision. A batch approval can lead while the draft row actions remain available. If a row is the only way to approve, give its action visible emphasis. |
| Recording and destruction | Use a red indicator with an explicit recording label, and give destructive actions recognizable red icon or platform treatment. Stop ends a recording. Delete removes a task. |
| Liquid Glass | Use native glass for navigation, grouped utility controls, and key selections on supported systems. Keep reading rows and their content panels opaque. Use solid charcoal for navigation on older iOS and with Reduce Transparency or Increase Contrast. Increase Contrast deepens the cobalt to `#0747B3`. |

## Rows and controls

Use system type, a shared title and metadata scale, and tabular numbers for clocks and counts. Give task rows, disclosures, and buttons at least 44 points of touch space. At accessibility text sizes, let a secondary control stack below the title if needed. A narrow date rail can scroll horizontally to keep its seven controls usable.

- **Plan.** Center the Weekplan wordmark between Search and Settings. Give the scrolling day header a bold date and its own quick-add action. After the headline scrolls away, the toolbar shows the selected date and remaining task count. Place the schedule directly on the canvas, with tags beneath each title and tabular times aligned to the title baseline. Group tag filters in one horizontally scrollable glass capsule. Align white clock labels to the same outer inset as the completion marks. Tap the rail to select a day, swipe the rail to change weeks, or swipe the day header to move one day. The range menu supplies tap alternatives. Keep row-level swipes independent. On busy days, allow time groups to fold within the same continuous agenda. Keep light days open.
- **Completion.** Use a 24-point rounded square in a minimum 44-point target. A white check with a fine contrasting edge appears on solid green (`#12D779`) for completed tasks and steps. Increase Contrast deepens the fill. On Today, completion saves immediately and the check remains in its row for 300 milliseconds. The Undo receipt echoes the check. A completed task joins the disclosure under its scheduled time of day, where it can be reopened. History groups by actual completion date.
- **Priorities.** Mark up to three explicitly chosen tasks with a small inline star. Retain each task’s position and show it once. The day header shows tasks left and tasks done for the selected date and tag. Routine progress has its own label.
- **Adding.** Add a task opens the manual editor with the chosen date and filter. Saving there is explicit approval. The separate dock Pebble opens voice or typed capture and its draft review.
- **Inbox.** Unscheduled active tasks share Plan’s row actions and tag filters. Plan, Ideas and Inbox are peer destinations inside one floating glass capsule. Use a filled tab selection, visible labels and a separate bare Pebble. Float both controls directly over scrolling content and reserve enough space at the end to reach the last row.
- **Ideas.** Align titles with the page margin and give descriptive details a quieter line. Keep category and tag filters above the rows.
- **Earlier time.** A timed one-off task can open a proposal under its own row. Show the exact proposed start and a way to keep the current time. Check known task starts and routine times across the full day. Commit on approval and offer Undo. For an elapsed one-off task, tapping the past time opens replanning actions. A prior-day task without a time uses a Replan control. Move its planned time or return it to Inbox and preserve its deadline.
- **Routines.** Show one named routine or an aggregate progress row. A simple occurrence can be checked in place. Open detailed steps in a sheet and return to the same place in the planner. Give steps stable positions and visible checkmarks. A single named progress row opens a partial routine at its first unchecked step. Short checklists show a segment for each step. All routines in the sheet opens the other matching occurrences. If several qualify, feature the one with the most recent step check inside the active filter. Keep the full routine list available. Complete individual steps or the whole occurrence explicitly.
- **Review.** Keep one scrollable set of drafts with stable titles. Give duplicates and flagged items an explanation in their own row. Use explicit Add and Save actions, and retain Undo for an approved item.
- **History.** Mark the status filter with a filled surface and checkmark. Keep Reopen for completed tasks and Restore for ideas and archives. Plan or Ideas in the back label identify the origin.

## Capture states

Use one Pebble per visible screen where it has a role. Plan, Ideas, and History use a text-only Weekplan header and place Pebble in the dock. Voice Capture uses the large, animated Pebble. Keep the transcript and footer in predictable positions from Listening through Ready. The eyes and status text communicate state without the motion. Give the resting dock Pebble a slow breathing movement and pause it while obscured or inactive. Stop ends listening and leads to a text-focused Review. After a successful approval or completion, a brief cobalt and violet light gathers at the lower edge of its feedback and settles into the rim. Keep the text clear and use a static edge for Reduce Motion, Reduce Transparency, and increased contrast.

## Verification

Compare the normal sample, a day with 24 routines, a mixed Review, and a duplicate-only Review. Record cold launch and capture. Check the inline proposal through Keep, Move, and Undo. Check two steps of one routine and undo the last. Repeat critical interactions at accessibility text sizes, with VoiceOver and Reduce Motion, and on a device using the graphite fallback before treating those cases as verified.


## Blue Hour references

- [Jaimin’s app boards](https://x.com/jaimintf/status/2128853457595683170) and [Adi’s composition studies](https://x.com/0xaditin/status/2128522934180512219) informed the date rail and the continuous boundary between the blue header and graphite agenda.
- [Yousr’s Mobile Calendar, shared by Collect UI](https://x.com/collectui/status/2128791431863279731), informed the separate date tiles and contextual Today control.
- [Jibon’s transfer animation](https://x.com/jibonuix07/status/2129916750653530606) informed the brief edge light on successful changes.
- [Karthik’s DailyLoop study](https://x.com/karthik_designs/status/2004934042701930651) informed the shared checkbox column and quiet, collapsible time groups on busy days.
- The blue overview panel, white lettering, and neutral surfaces in [prosku.a’s assets carousel](https://x.com/proskuaaa/status/2084279117449716119) informed the planner palette. White text on the sampled cobalt has a 5.28:1 contrast ratio.
- Onyx’s motion study informed an earlier progress-ring exploration. Cobalt Brief uses live task counts to give the date more room. [Onyx’s motion study](https://x.com/onyx__albert/status/2049016172742398022)
