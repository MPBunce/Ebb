# Ebb

This folder holds both native builds of Ebb:

| Folder | Platform | Language / UI | Status |
|---|---|---|---|
| [`ios/`](ios) | iOS | Swift / SwiftUI | Source of truth (clone of github.com/MPBunce/Ebb) |
| [`android/`](android) | Android | Kotlin / Jetpack Compose | Ported (core) as a real launcher. Builds, 31 unit tests pass, runs on the Pixel 5 emulator. Skipped: see android/README.md |

The Android build is a port of the iOS app: same features, same rules, same look, rebuilt with
Android-native tools. When the two disagree, the iOS app is the reference.

`ios/` is its own git checkout. Commit and push iOS changes from inside it.
