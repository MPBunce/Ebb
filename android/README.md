# Ebb for Android

Kotlin / Jetpack Compose port of Ebb. iOS can't replace the Home Screen, so the iPhone app fakes one with widgets and a matching wallpaper. Android can do the real thing, so this version is an **actual launcher**: set it as your default home app and the quiet text-only home screen is the phone's home screen.

## Build

Android Studio (JBR 17), SDK 34. `./gradlew assembleDebug testDebugUnitTest`, or open `android/` in Android Studio.
Package `com.mpbunce.ebb`, minSdk 26. State is kept in SharedPreferences on the device.

## Ported

- **Launcher**: registers for the `HOME` intent. Settings has a button to pick Ebb as the default home app. Pressing Home returns to the main page.
- **Home**: large clock and date, your pinned apps as plain text, progress for today / week / month / year, life progress, today's habits and to-dos, and time given back.
- **All apps**: search and open any installed app. Long-press to pin to Home or add a mindful pause.
- **Mindful pause**: a 5-second breathing screen before chosen apps. "Let it go" counts a typical visit (by app, else your setting) as time given back. It is an estimate, as on iOS.
- **Habits**: daily, weekdays, weekends, or N times a week; counted habits (8 glasses); streaks that ignore days off; forgive one miss a week; two planned days off a month; "never miss twice" nudge; best streak, 30-day count and month rate; habit cue ("After I…").
- **To-do**: add, check off, delete. Finished items clear at midnight.
- **Life progress**: from a birthday and CDC 2023 US averages, with "extra time" past the average.
- Midnight (dark) and Paper (light) colours follow the system theme.
- 21 unit tests (habit rules, to-dos, progress, time saved).

## Not ported

- Home Screen widgets (the launcher replaces them), the matching wallpaper and wallpaper calibration, weather.
- **Focus / Screen Time blocking** and the block screen. Android has no equivalent API; it needs Usage Access plus an accessibility service or overlay, which is a bigger design and permission step.
- Auto-habits fed by focus sessions, habit tune-ups ("make it smaller"), heat map and reminders, someday to-dos.
- Ebb Plus purchases, Insights charts, onboarding and help, setup sharing, Shortcuts, the App Store search, per-widget editing, app icons (the launcher is text only on purpose).
