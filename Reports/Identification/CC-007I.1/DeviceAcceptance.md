# Quick acceptance test on your iPhone

**Part 1: 15 steps, 15 to 20 minutes. Part 2: the new animals, 10 minutes.** Nobody has run any of this on a phone or built this version in Xcode. Your results are the first.
The [whole plan](../../../Docs/DEVICE_TESTING.md) stays for later. This page replaces the one of CC-007H: the steps are the same, and the numbers are up to date.

## Before you start

1. **Save your dive log first:** Dive Log > Export > JSON > Share > Save to Files. Step 1 only asks for a clean install if you have that file.
2. On the Mac, get this pass's version, open `DiveID.xcodeproj`, choose scheme **DiveID** and your iPhone. This is a **Debug** build. Release doesn't have the new animals.
3. In Terminal, in the project folder, run this once. It takes a while, and you can do the phone steps after the first build:

```bash
Tools/CI/local_xcode_checks.sh
```

It writes `build/xcode-check-report.txt`. Paste that back whole, also when it says FAILED.

## Part 1: the app as a whole

Leave the region on **Global**.

| Test | Do this | Expected | Pass/fail | Notes |
|---|---|---|---|---|
| **1. Install and open** | With your export saved, delete the app if you want a clean start. Press Run | "Build Succeeded", then Home within a few seconds | | |
| **2. Catalogue** | Home > **Browse All Species** | A long list, **4,963 species**, in a second or two | | Seconds: |
| **3. First description** | Home > **Describe What You Saw** > `red and white striped fish with long venomous spines` > **Find Matches** | **Red Lionfish** first, with what matched. It may take a few seconds this once | | Seconds: |
| **4. A known species** | Search `Amphiprion ocellaris` | One match, **Clown anemonefish**, no question | | |
| **5. Plain words** | Search `Brown ray with bright blue spots` | **Ribbontail stingray** first, as a possible match. Quicker than step 3 | | Seconds: |
| **6. By tapping** | Home > **Build a Visual Description** > Fish, then Yellow > **View Possible Matches** | Both ticked, then matches with your choices above them | | |
| **7. Questions** | Search `yellow fish with stripes`. Answer one question, then tap **Not sure** | The answer changes the list by itself. "Not sure" doesn't | | |
| **8. Gallery** | Home > **Illustration Review (Debug)** | "551 of 4,963 species illustrated", **Could not be used 0** | | |
| **9. Fast scrolling** | In the gallery, then Browse All Species, scroll fast for 20 seconds each | Smooth. Never another animal's picture, even for a moment | | |
| **10. With a picture** | Browse > filter `spotted eagle ray` > open it | The picture, "AI-generated illustration", and that it isn't approved | | |
| **11. Without one** | Browse > filter `titan triggerfish` > open it | Starts with the name. No empty box | | |
| **12. Save** | Repeat step 3, open Red Lionfish > **Save Identification** > **New Dive…**, name it "Test A" | In the Dive Log under Test A, with your words | | |
| **13. Close and reopen** | Close the app from the app switcher. Open it from the Home Screen | Test A is there, unchanged | | |
| **14. Airplane mode** | Airplane Mode on, Wi-Fi off. Close, reopen, repeat steps 3 and 7 | No difference, no message about a connection | | |
| **15. Health report** | Home > **App Health Report (Debug)** > **Check Every Picture**, wait, then **Share Report** > Save to Files | Every line under CHECKS says PASS, and "1102 of 1102 files fine". **Paste the text file back** | | |

## Part 2: the new animals, ten minutes

Stay in Airplane Mode, so this also shows that they work offline. "Expected" is what the same search engine answers on our computer.

| Test | Do this | Expected | Pass/fail | Notes |
|---|---|---|---|---|
| **N1. Sea star** | Search `starfish covered in long spikes` | **Crown-of-thorns starfish** first, as a possible match. Only sea stars near the top | | |
| **N2. Anemone** | Search `anemone with bubbles on the ends` | **Bubble-tip anemone** first | | |
| **N3. Hermit crab** | Search `hermit crab with blue legs` | **Blue-legged hermit crab** first, other hermit crabs after it | | |
| **N4. A crab in a shell** | Search `crab walking around in a shell` | Hermit crabs, and none certain: several fit | | |
| **N5. By tapping** | Home > **Build a Visual Description** > **Sea star**, Blue, **Five arms**, **Long, thin arms** > **View Possible Matches** | The animal tiles include Sea star, Sea anemone and Hermit crab. No fins or tail offered for a sea star. **Blue sea star** first | | |
| **N6. Questions** | Search `starfish on the sand`. Answer three questions as for a red star with thick arms and knobs. Change one answer, then take it away | Questions about its colour, arms and surface, never about fins, tail or anything you said already. With red, thick arms and knobs, **Panamic cushion star** and **Chocolate chip sea star** come near the top. The list follows each change | | |
| **N7. New shark and ray** | Search `big shark with ragged teeth sticking out hovering by a wreck`, then `small round yellow ray in Florida` | **Sand tiger shark**, then **Yellow stingray** first | | |
| **N8. Pictures** | Browse > filter `clown triggerfish` > open it. Then open one of the new sea stars | A new picture (batch 077), then a page that starts with the name. No new sea star, anemone or hermit crab has a picture | | |
| **N9. Save a draft** | Open the first match of N1 > **Save Identification** > add it to Test A. Close the app from the app switcher and open it again | The sea star is in Test A, with your words, and its page opens | | |
| **N10. Your own memory** | Describe one sea star, anemone or hermit crab you have really seen | Write down your words, the first three matches and how sure the app was | | |

Delete Test A when you have finished, and turn Airplane Mode off.

**A fault is:** a crash, a stuck spinner, something cut off, lost data, or a wrong animal shown as a good or strong match. A right animal in fourth place is only a weak result.

The species added in this pass are **drafts nobody has reviewed**. If a page says something wrong, that is worth reporting too.

## Paste this back

```text
iPhone and iOS:
Commit:
1 pass  2 pass  3 pass  4 pass  5 pass
6 pass  7 pass  8 pass  9 pass  10 pass
11 pass 12 pass 13 pass 14 pass 15 pass
N1 pass N2 pass N3 pass N4 pass N5 pass
N6 pass N7 pass N8 pass N9 pass
N10, my words, first three, how sure:
Seconds: open __  first search __  later search __
What went wrong (step, what I saw, screenshot):

--- xcode-check-report.txt ---

--- DiveID-Health .txt ---
```

The health report holds versions, counts and times. It has no descriptions, dives, places, notes or photos. If step 1 fails, stop there: the Xcode report is all that is needed.
