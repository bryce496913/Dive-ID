# Quick acceptance test on your iPhone

**15 steps, 15 to 20 minutes.** No source code needed. Nobody has run these on a phone yet; your results are the first.
The [whole plan](../../../Docs/DEVICE_TESTING.md) stays for later.

## Before you start

1. **Save your dive log first:** Dive Log > Export > JSON > Share > Save to Files. Step 1 only asks for a clean install if you have that file.
2. On the Mac, get this pass's version, open `DiveID.xcodeproj`, choose scheme **DiveID** and your iPhone.
3. In Terminal, in the project folder, run this once. It takes a while, and you can do the phone steps after the first build:

```bash
Tools/CI/local_xcode_checks.sh
```

It writes `build/xcode-check-report.txt`. Paste that back whole, also when it says FAILED.

## The 15 steps

Leave the region on **Global**.

| Test | Do this | Expected | Pass/fail | Notes |
|---|---|---|---|---|
| **1. Install and open** | With your export saved, delete the app if you want a clean start. Press Run | "Build Succeeded", then Home within a few seconds | | |
| **2. Catalogue** | Home > **Browse All Species** | A long list, 4,798 species, in a second or two | | Seconds: |
| **3. First description** | Home > **Describe What You Saw** > `red and white striped fish with long venomous spines` > **Find Matches** | **Red Lionfish** first, with what matched. It may take a few seconds this once | | Seconds: |
| **4. A known species** | Search `Amphiprion ocellaris` | One match, **Clown anemonefish**, no question | | |
| **5. Plain words** | Search `Brown ray with bright blue spots` | **Ribbontail stingray** first, as a possible match. Quicker than step 3 | | Seconds: |
| **6. By tapping** | Home > **Build a Visual Description** > Fish, then Yellow > **View Possible Matches** | Both ticked, then matches with your choices above them | | |
| **7. Questions** | Search `yellow fish with stripes`. Answer one question, then tap **Not sure** | The answer changes the list by itself. "Not sure" doesn't | | |
| **8. Gallery** | Home > **Illustration Review (Debug)** | "512 of 4,798 species illustrated", **Could not be used 0** | | |
| **9. Fast scrolling** | In the gallery, then Browse All Species, scroll fast for 20 seconds each | Smooth. Never another animal's picture, even for a moment | | |
| **10. With a picture** | Browse > filter `spotted eagle ray` > open it | The picture, "AI-generated illustration", and that it isn't approved | | |
| **11. Without one** | Browse > filter `titan triggerfish` > open it | Starts with the name. No empty box | | |
| **12. Save** | Repeat step 3, open Red Lionfish > **Save Identification** > **New Dive…**, name it "Test A" | In the Dive Log under Test A, with your words | | |
| **13. Close and reopen** | Close the app from the app switcher. Open it from the Home Screen | Test A is there, unchanged | | |
| **14. Airplane mode** | Airplane Mode on, Wi-Fi off. Close, reopen, repeat steps 3 and 7 | No difference, no message about a connection | | |
| **15. Health report** | Home > **App Health Report (Debug)** > **Check Every Picture**, wait, then **Share Report** > Save to Files | Every line under CHECKS says PASS, and "1024 of 1024 files fine". **Paste the text file back** | | |

Delete Test A when you have finished, and turn Airplane Mode off.

**A fault is:** a crash, a stuck spinner, something cut off, lost data, or a wrong animal shown as a good or strong match. A right animal in fourth place is only a weak result.

## Paste this back

```text
iPhone and iOS:
Commit:
1 pass  2 pass  3 pass  4 pass  5 pass
6 pass  7 pass  8 pass  9 pass  10 pass
11 pass 12 pass 13 pass 14 pass 15 pass
Seconds: open __  first search __  later search __
What went wrong (step, what I saw, screenshot):

--- xcode-check-report.txt ---

--- DiveID-Health .txt ---
```

The health report holds versions, counts and times. It has no descriptions, dives, places, notes or photos. If step 1 fails, stop there: the Xcode report is all that is needed.
