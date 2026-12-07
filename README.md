# Weekplan

A native iPhone app for planning one week and keeping ideas separate. It uses SwiftUI, SwiftData, and Apple’s on-device speech recognition. The project targets iOS 17 and later.

## Run

Open `Weekplan.xcodeproj` in Xcode 16 or later and select an iPhone simulator or device.

- **Weekplan Demo** opens Sunday, Dec 6, 2026 with the sample week, Ideas, and Inbox. The blue plus plays the scripted capture without requesting microphone access. Demo data resets each launch.
- **Weekplan** opens the current week with local persistence. The blue plus uses live speech when on-device recognition is available. **Type** uses the same Review screen.

For a physical iPhone, select your Apple development team in Signing & Capabilities.

## First-pass checks

- Open Thursday from the date strip, then open Sunday from the stack. With standard text size and the sample data, all seven days should fit above the bottom bar. Larger text or longer days can scroll.
- Tap a checkbox and confirm the fraction updates. Swipe left on a task or idea, then tap Undo. Tap a task title to edit its planned day and deadline independently.
- Tap the blue plus in the demo and wait for Review. Dismiss it and check that neither item was saved. Replay it and add only the dentist. The seeded data already contains a matching dentist and idea, so Review offers **Add another**. Exit Review, discard the outstanding draft, and verify Thursday is open.
- Type `Meeting 2/4 tomorrow`. Check that `2/4` stays in the title. Tap the Tomorrow chip to restore the word to the title.
- In the regular scheme, add an undated task and check Inbox. Relaunch to verify it persists. On a device, try voice capture with and without microphone permission.

This first pass covers the stack, Ideas, Inbox, task and idea editing, and capture. Reminders, fixed-time appointments, repeats, weather suggestions, and shared household lists are outside this pass.
