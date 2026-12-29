# Will it build? What was checked, and what only your Mac can tell

2026-12-29. **There has been no Xcode build, no simulator run and no iPhone run in this pass.** This session runs on Linux. Your Mac lists the Dive-ID folder but still doesn't offer it to cloud sessions, checked twice today.

## One command on your Mac

```bash
Tools/CI/local_xcode_checks.sh
```

Then paste back `build/xcode-check-report.txt`, whole. It replaces the earlier script of the same name:

| Before | Now |
|---|---|
| "FAILED: name (log: path)", and you had to find the error | The first compiler errors or the names of the failed tests are in the report |
| Stopped oddly without Xcode or a simulator | Says first what is missing, and how to get it |
| A step that couldn't run was easy to miss | It is listed as skipped. "All passed" appears only if everything ran |
| Largest iPhone only | `--small` also runs the screen tests on the smallest iPhone installed |
| | Commit, macOS, Xcode, Swift and simulator are at the top. Your home folder's name is taken out |
| | The new health report is checked to be in Debug and **not** in Internal or Release |

`--no-ui` is faster. Nothing is signed, installed or uploaded, and builds are removed afterwards. Its logic has eight tests that use a pretend `xcodebuild` (`Tools/CI/test_local_xcode_checks.py`). They prove what it reports, not that the app compiles.

## What was checked here

| Check | Result |
|---|---|
| App logic, everything outside SwiftUI, Vision, Core ML and UIKit: compiled with Swift 6.0.3 in Swift 6 mode | Debug and Release build on Linux |
| Its tests | [Numbers in the main report](../CC-007H.md#tests) |
| **Screens:** 28 files of `App`, `Features`, `Core/Components` and `Core/Theme`, type-checked against a hand-written stand-in for SwiftUI | No errors, as Debug, Release and Internal |
| Project file: targets, deployment (iOS 18.0), Swift 6.0, compiler flags of all three configurations, folder membership, `Info.plist`, scheme, resources | No fault. Checked by reading, and by `static_xcode_settings.py` for the flags |
| Unapproved illustrations | In the app target as a folder, and excluded in Release and Internal by `EXCLUDED_SOURCE_FILE_NAMES` |
| Entitlements | None are used, and none are needed: no iCloud, push or shared storage |
| New Apple calls | Need iOS 18 or less |

**The stand-in is not Apple's SwiftUI.** It knows the names and types the app uses, as I wrote them. It finds a misspelt property, a wrong type or a missing `@MainActor`. It can't find a wrong belief about SwiftUI itself, a view too large for the compiler, or anything about layout. `PhotoIdentification.swift` and `PhotoProcessingService.swift` were left out: they are mostly camera and UIKit code, and only one line changed there.

## Faults it found, now fixed

| Fault | Where | Would have |
|---|---|---|
| `displayName` asked of a type that hasn't got it | `SpeciesDetail.swift`, written in this pass | Stopped the build |
| A gradient that belongs to the main actor, used from code that doesn't | `SpeciesIllustrationView.swift`, `PilotPresentation.Background.style`, since CC-004B | Possibly stopped the build in Swift 6 mode. Now marked `@MainActor` |

No compiler setting was changed.

## Risks left for Xcode

| Risk | Where | If it happens |
|---|---|---|
| The compiler gives up on a long view | `VisualIdentificationView`, `GuidedQuestionCard`, `SavedIdentifications` | The report has the line. The fix is to split the view |
| A SwiftUI overload differs from the stand-in | Confirmation dialogs and the share button added now | The report has the line |
| UI tests, never compiled since CC-004B | `DiveIDUITests/`, now with `AppHealthUITests` | The app itself still runs |
| Decoding, layout, scrolling, memory, VoiceOver | Everywhere | [Quick test](QuickDeviceAcceptance.md), then the [whole plan](../../../Docs/DEVICE_TESTING.md) |

## Could GitHub do it?

GitHub has Macs with Xcode, and this project used them until you removed those jobs on 2026-11-04. The new script would run there as it is, without signing. **I haven't added it**: Mac minutes cost more than Linux ones, and removing them was your decision. If your Mac stays out of reach, one job that you start by hand is the cheapest way to get a real answer. Say so and I'll prepare it.
