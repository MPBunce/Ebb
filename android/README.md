# Ebb for Android

Kotlin / Jetpack Compose port of Ebb. iOS can't replace the Home Screen, so the iPhone app fakes one with widgets and a matching wallpaper. Android can do the real thing, so this version is an **actual launcher**: set it as your default home app and the quiet text-only home screen is the phone's home screen.

## Build

Android Studio (JBR 17), SDK 34. `./gradlew assembleDebug testDebugUnitTest`, or open `android/` in Android Studio.
Package `com.mpbunce.ebb`, minSdk 26. State is kept in SharedPreferences on the device.

## Ported

- **A real launcher**: registers for the `HOME` intent. Settings has a button to pick Ebb as the default home app. Pressing Home returns to the apps page.
- **Three pages**, swipe or tap the status line (`[apps]  today  time`):
  - **apps** (home, the first page and where it opens): only your pinned apps as plain lowercase text at the thumb, plus a `› search apps` prompt. Swipe up or tap the prompt for the launcher.
  - **today** (second page): habits (`[x]`, a week of blocks, streak) and to-dos. Tap to check, hold a habit for details or a to-do to edit or delete it, add a to-do from the bottom (habits are added in Settings).
  - **time** (last page): the clock on one line, the year as 52 weekly dots, life progress, time given back.
- **Launcher**: type to filter every installed app. Prefix matches rank first, then word starts, then anywhere, then letters in order. The top match is highlighted and Enter opens it. Long-press an app to pin it or add a mindful pause.
- **Mindful pause**: a 5-second breathing screen before chosen apps. "Let it go" counts a typical visit as time given back (an estimate).
- **Habits**: editable (name, cue, times a day, every day, chosen days or N times a week); daily, weekdays, weekends or N times a week; counted habits; streaks that ignore days off; forgive one miss a week; planned days off; "never miss twice"; best streak, 30-day count and month rate.
- **To-do**: finished items clear at midnight.
- **Themes** (Settings), in the style of Omarchy: Tokyo Night (default), Gruvbox, Catppuccin, Nord, Rosé Pine, and a light Paper. Monospace type throughout.
- **Clock**: 24-hour or 12-hour in Settings (starts as the phone's own setting). To-dos can be edited too (hold one).
- Gestures: swipe up for all apps, hold the apps page for settings. Birthday uses a date picker. Muted text meets 4.5:1 contrast in every theme (tested).
- Home: hold a pinned app to move it up or down or unpin it. Apps are pinned from Settings › home screen (a searchable list where taps pin or unpin). Habits are added from Settings › habits, so the Today page stays clean.
- Settings is an index of pages: appearance, home screen, habits, life, mindful pause.
- Life on the time page can be counted in years, months, weeks, days or hours, as time left or time lived.
- 37 unit tests (habit rules incl. bonus days, to-dos, progress, time saved, app search ranking, theme contrast).

## Not ported

- Home Screen widgets (the launcher replaces them), the matching wallpaper and wallpaper calibration, weather.
- **Focus / Screen Time blocking** and the block screen. Android has no equivalent API; it needs Usage Access plus an accessibility service or overlay, which is a bigger design and permission step.
- Auto-habits fed by focus sessions, habit tune-ups ("make it smaller"), heat map and reminders, someday to-dos.
- Ebb Plus purchases, Insights charts, onboarding and help, setup sharing, Shortcuts, the App Store search, per-widget editing, app icons (the launcher is text only on purpose).
