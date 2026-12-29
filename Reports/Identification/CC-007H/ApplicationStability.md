# Stability: what was wrong and what changed

2026-12-29. Found by reading the code paths and proved with tests on Linux where the code runs there. Nothing here has been seen on an iPhone.

## Faults fixed

| # | What could happen | Now | Test |
|---|---|---|---|
| 1 | You tap Find Matches, go back while it searches, and open something else. The results open over it | Results open only from the screen that asked for them. The same for the visual and photo ways in | `testResultsOpenOnlyFromTheScreenThatAskedForThem` |
| 2 | Saving another sighting fails. **Try Again** removes the bookmark instead of saving | Try Again repeats what failed, and only that | `testRetryAfterAFailedAdditionNeverRemovesTheSighting` |
| 3 | A new dive is made, but adding the sighting fails. Trying again makes a second dive | The dive counts as made, and only the adding is repeated | `DiveLogScreenTests` |
| 4 | **Remove** deletes a sighting with your notes at one tap or swipe | It asks first when details would be lost. A plain bookmark goes at once | `DiveLogScreenTests` |
| 5 | A damaged dive log leaves an error screen with no way on | **Start a New Log…** sets the damaged file aside under a new name, never deletes it, and the app works again | `DiveLogTests`, [data](DataIntegrity.md) |
| 6 | A log written by a newer app looked damaged | It asks for an app update, and can't be set aside | `testAReadableOrNewerLogIsNeverPutAside` |
| 7 | A dive with depth in one unit and visibility in another showed the visibility's number under the wrong unit | It is converted | `DiveLogScreenTests` |
| 8 | A dive that couldn't be saved closed or stayed without a word | "The dive wasn't saved", and what you typed stays | Read only |
| 9 | The strip of technical text at the bottom of Debug took room from every screen | Shown only when an experimental engine is on. The health report has the same facts | Read only |
| 10 | Debug prepared less in the background than Release, so its first question came later | Both prepare the same | `AppHealthReportTests` |

## Looked at and found sound

- **Opening:** one catalogue load however many screens ask, a second attempt after a failure, index from storage or rebuilt when damaged, work off the main thread.
- **Leaving:** a search, a visual update and a picture request stop when their screen goes. An older result can't replace a newer one.
- **Identification:** names exact, partial and misspelt; adding, changing and clearing answers; Back; restarting; saving and reopening. The existing tests of each pass, and no fault was confirmed, so nothing in ranking changed apart from the two evidence decisions.
- **Offline:** no network code in the app.

## The app health report

Debug only. Home > **App Health Report (Debug)**. It replaces guessing from screenshots: versions, device, catalogue, search preparation and times, pictures, memory, and error codes, each check with PASS or FAIL. **Check Every Picture** opens all 1,024 files with the phone's own decoder and looks at the pixels. **Share Report** gives a text and a JSON file.

- It can't hold what you wrote, dives, places, photos or backups: errors are kept as codes, and a test plants a secret in each and looks for it in both files.
- "Local validation status" is the list of checks it runs itself. It can't know whether the Mac script passed.
- Nothing is sent. Release and Internal don't contain it, which the Mac script checks in the built apps.

## Screens and accessibility

Read through for small phones, large text and VoiceOver: visual builder, results, questions, species page, dive log, forms, share sheets. Touch targets are about 44 points or more, tiles and dialogs have spoken names, and long names wrap. **One fault confirmed and fixed** (9 above). The rest needs a real screen: steps T85 and `--small`.
