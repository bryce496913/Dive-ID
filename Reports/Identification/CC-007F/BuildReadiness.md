# Will it build? A review without a Mac

2026-12-28, CC-007F. **This is not a build.** No Xcode, simulator or iPhone could be reached: the owner's Mac lists the folder, but doesn't offer it to cloud sessions. The code since the last pass anyone could have built (CC-004B) was read and checked by other means.

## What was checked

| Check | Result |
|---|---|
| The app's logic (everything except SwiftUI, Vision and Core ML code) compiles with Swift 6.3 in Swift 6 mode, Debug and Release, and its tests run | Yes, on Linux. Test methods on the main actor are marked `async` in a copy, which Linux needs and Xcode doesn't |
| Every Swift file in the app and its tests parses | Yes |
| Every name the screens use from `AppCopy`, `AppTheme` and our colours exists | Yes |
| New screens (CC-007 to CC-007C), read line by line: observation, main-actor use, bindings, generic views, focus, cancellation | No fault found. They were also type-checked in CC-007C against a small stand-in for SwiftUI, and only the change below was made since |
| New Apple calls need no more than iOS 18 | Yes: `sensoryFeedback`, `AccessibilityNotification`, `AnyLayout`, `LazyVGrid`, two-value `onChange`, `FocusState.Binding`. The one iOS 26 call is behind `#available` |
| New files reach the targets | Yes: Xcode takes everything in `DiveID/`, `DiveIDTests/` and `DiveIDUITests/` |
| Two files with the same name would stop the build | None among the tests' files. In the app only the asset catalogue's and the region packs' own files repeat, as before, and the packs are copied as a folder |
| Nothing new in the app talks to a network | No `URLSession`, web view or socket anywhere in `DiveID/` |
| Debug-only code stays out of Release | Diagnostics and pilots are behind `#if`; `validate_xcode_settings.py` and the pilot check cover the settings, and need a Mac for the built app |

## Changed in this pass

One heading in the visual builder worked out its spoken text inside a long chain of view modifiers, joining five strings. The compiler sometimes gives up on that ("unable to type-check this expression in reasonable time"). It is now a property of its own. Not a confirmed fault; a cheap way to avoid one.

## What only Xcode can tell

| Risk | Where | If it happens |
|---|---|---|
| The compiler takes too long over a view | `VisualIdentificationView`, `GuidedQuestionCard` | Copy the error; the fix is to split the view |
| A SwiftUI overload is chosen differently from what we read | The same, and `VisualMeasureField` | Copy the first error |
| Swift 6 complaints about UI tests | `VisualIdentificationUITests.swift` and `GuidedQuestionUITests.swift`, never compiled | They don't stop the app from running |
| The app target sees Vision, Core ML and UIKit code that Linux skips | Unchanged since the measurements on an iPhone in November | Unlikely |
| Layout, scrolling, touch, VoiceOver, memory | All new screens | [The device plan](../../../Docs/DEVICE_TESTING.md) |

## What the owner runs

```bash
Tools/CI/local_xcode_checks.sh
```

Then the [smoke test](../../../Docs/DEVICE_TESTING.md#smoke-test).
