# Weekplan

A native iPhone app for planning a week, keeping ideas, and tracking everyday routines. It uses SwiftUI, SwiftData, and Apple’s on-device speech recognition. The project targets iOS 17 and later.

## Run

Open `Weekplan.xcodeproj` in Xcode 26 and select an iPhone simulator or device. The app uses native Liquid Glass on iOS 26 and adapts its controls on earlier supported releases.

- **Weekplan Demo** opens Sunday, Dec 6, 2026 with the sample week, Ideas, and Inbox. Tap Pebble beside the dock to play the scripted capture without requesting microphone access. Demo data resets each launch.
- **Weekplan** opens the current week with local SwiftData storage. Tap Pebble beside the dock to dictate when on-device recognition is available. Choose **Type** during capture or press and hold Pebble and select **Type a capture**. Both go to the same draft review.

For a physical iPhone, select your Apple development team in Signing & Capabilities.

## Verify on an iPhone

- Open Thursday from the date strip. Swipe horizontally on the blue day header to see Friday, then tap Sunday in the strip. Swipe the strip to change weeks. Tap the date title, now a glass button with a return arrow, to go back to today. Touch and hold the title for week, filter and routine shortcuts. Selecting a date updates the agenda and its task count together.
- Tap **Add a task** on the open day, enter a title, and tap **Add task**. The task should appear once on that day. In its editor, turn on **Top Three** and save. The day’s total stays the same. Tap its completion circle to update progress, then **Undo** to restore it.
- Switch among **Plan**, **Ideas**, and **Inbox** using the glass dock. In the demo, **Order a birthday gift** opens from Inbox. Open History and return to the same destination.
- In the regular scheme, type “For Huddle, fix signup and email the designer Friday. For family, buy Dad a birthday gift. Also save an idea for Bruut about program sharing.” Review the three tasks and one idea. Add one draft, flag another, close the review, and open it again from the waiting-for-review row. Use **Add remaining** to approve eligible drafts and check that the flagged draft still needs attention.
- Type “Add skincare every evening.” Review the daily routine and approve it. In **Plan**, use the routine’s completion circle to check it off. Open another day to see its independent occurrence, then use **History** to find the original recorded completion.
- For a multistep routine, tap its row and check off a step in the sheet. Tap **Done** to return to the same place in Plan. Reopen the sheet to verify its progress. Use the regular scheme to verify the same progress after an app restart. An edit starting on a future date keeps earlier steps intact.
- Correct a draft by editing its fields or using **Correct with words**. Use **Add more** for omitted items. Tap **Undo add** in the Added group to return an unchanged item to review.
- Filter by Huddle and check matching scheduled work, undated tasks in **Inbox**, and related **Ideas**. Establish that Huddle belongs to Work in tag management and check that the Work filter also includes Huddle.
- Tap a task’s completion circle and find it in **Completed today** and **History**. Reopen it. For a scheduled task with an explicit repeat, completing then reopening it should leave exactly one next occurrence.
- Open an idea and choose **Make a task**. Review and add the linked task, then complete it. The idea still has its own **Mark done** and **Archive** actions. Find an archived idea in History and restore it.
- Type `Meeting 2/4 tomorrow`. Check that `2/4` stays in the title. Tap the Tomorrow chip to restore the word to the title.
- On a device, try voice capture with and without microphone permission. Check that **Stop** opens review and the recording creates active items only after approval.

On a Mac, run `Verification/verify-models.sh` from a checkout with the design branch history to verify the parser, occurrence store, and migration from the audited build. The [iPhone simulator workflow](https://github.com/SkyHuddle/Weekplan/blob/simulator-preview/.github/workflows/simulator-preview.yml) also runs the app’s UI tests and captures screens. Natural-language interpretation is local and supports English phrasing. Live dictation depends on Apple’s on-device language support. SwiftData stores reviews and approved items on the device.
