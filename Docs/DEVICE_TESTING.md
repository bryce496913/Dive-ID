# Test Dive ID on your iPhone

**Short of time? Do the [quick acceptance test](../Reports/Identification/CC-007I.1/DeviceAcceptance.md) first:** 15 steps, 15 to 20 minutes, and ten minutes more for the new sea stars, anemones and hermit crabs.
This page is the whole plan, for everything built up to CC-007I.1. It needs no source code. **No results are recorded yet:** none of this has been
built in Xcode or run on a phone by an agent.

| Plan | What | Time |
|---|---|---|
| [**Smoke test**](#smoke-test) | T01 to T20. Is the app sound enough to go on? If one fails, stop and send it to Claude Code | About 35 minutes |
| [**Extended test**](#extended-test) | T21 to T113, in fifteen phases, A to O. **[Phase O](#phase-o-the-new-illustrations) has the 531 new illustrations.** Do the phases in any order after A, over several days if you like | About four hours, and one to two for O |
| [Reference lists](#reference-lists) | The lists from earlier passes: pilot pictures, and 89 example animals to judge. The plan sends you there when needed | |

You need your Mac with Xcode 26 or later, an iPhone with iOS 18 or later, a cable, and about 300 MB free (the Debug app holds 73 MB of illustrations).

## Before you start

1. **Your dive log is real.** The Debug app uses the same storage as a Dive ID you installed before from Xcode. If it is on the phone already: Dive Log > Export > JSON > Share > Save to Files.
2. On the Mac, get the version to test: `main` after this pass is merged, or the branch named in the [handover](../coordination/handovers/claude/CC-007I.1.md).
3. Copy the [results form](#results-form) into a note.
4. Take a screenshot where you see 📷, and of anything that looks wrong.
5. Use the region **Global** unless a test says otherwise.

**What counts as a fault:** a crash, a stuck spinner, something cut off, lost data, or a **wrong animal shown as a good or strong match**. A right animal in fourth
place is not a fault: write it down as a weak result. The app identifies by comparing records, and says "possible" most of the time on purpose.

## Smoke test

| ID | Phase | Do this | Expected |
|---|---|---|---|
| **T01** | A | Open `DiveID.xcodeproj`, scheme **DiveID**, your iPhone. Press Command-B | "Build Succeeded". If not, copy the **first** red error, whole, and stop |
| **T02** | A | Press Run 📷 | Home appears within a few seconds: Describe What You Saw, Build a Visual Description, Identify From Photo, Dive Log, Field Guide, Browse All Species. A diagnostics strip at the bottom is normal in Debug |
| **T03** | B | Browse All Species. Filter by "whale shark". Open it | One row, then its page with name, scientific name and text |
| **T04** | C | Describe What You Saw > "red and white striped fish with long venomous spines" > Find Matches 📷 | Red Lionfish is first, and each match says why |
| **T05** | C | Search "blue fish" | "Not enough to go on yet" and a question. No list of blue fish |
| **T06** | C | Search "Amphiprion ocellaris" | One match, Clown anemonefish, and no question |
| **T07** | D | Search "yellow fish with stripes". Answer one question 📷 | The list below updates by itself. The next question appears |
| **T08** | D | Tap **Not sure** | The matches don't change. Another question, or the questions stop |
| **T09** | E | Home > Build a Visual Description. Choose Fish, then Yellow. Tap **View Possible Matches** 📷 | Ticks on both, names in the bar at the bottom, then matches with your choices above them |
| **T10** | F | Search "blue fish with yellow tail", then "yellow fish with blue tail" | Two different lists |
| **T11** | G | Search "Brown ray with bright blue spots" | Ribbontail stingray first, as a possible match |
| **T12** | H | Search "ray with two dark eye-like spots, one on each wing" 📷 | Possible matches only. **No good or strong match** |
| **T13** | H | Search "big ray with pointed wings, dark back covered in white spots, long thin tail and a snout like a duck's bill" | Spotted Eagle Ray first, as a **Strong match** |
| **T14** | I | Open the first match of T04 📷 | Picture or name first, then **What matched**, and the text. A picture says "AI-generated illustration" and that it is not approved |
| **T15** | J | Tap **Save Identification** > **New Dive…**, name it "Test A" | It is in the Dive Log under Test A, with your words |
| **T16** | K | Dive Log > Test A. Tap **Edit** on the sighting, set a depth, Save | The depth is kept |
| **T17** | L | Dive Log > Export > JSON > Share > Save to Files. Import Backup, choose that file | The preview finds nothing new to add |
| **T18** | M | Turn on Airplane Mode with Wi-Fi off. Close the app from the app switcher, reopen it, repeat T04 and T07 | No difference |
| **T19** | N | Reopen the app from the Home Screen (not from Xcode). Time T04 with a stopwatch, twice | The first may take several seconds, the second feels immediate. Write both down |
| **T20** | N | Restart the iPhone. Open the app | Your dives, Test A and the region are as you left them |

All pass? The app is ready for the extended test.

## Extended test

### Phase A: Installation and startup

| ID | Do this | Expected |
|---|---|---|
| **T21** | In Terminal, in the project folder, run the command below | It ends with "RESULT: all passed". Paste back `build/xcode-check-report.txt`, whole, whatever it says |
| **T22** | Delete the app **only if you made a backup**, then Run again | A first start with an empty Dive Log |
| **T23** | Stop Xcode. Open the app from the Home Screen, five times | It opens each time. Time the slowest |
| **T24** | Turn the phone sideways on Home and on a species page | Nothing turns, or the page fits. Say which |
| **T25** | Product > Scheme > Edit Scheme > Run > **Release**, and Run | It works. **No illustrations at all**, no Illustration Review, no diagnostics strip, no Identify From Photo. Switch back to Debug afterwards |

```bash
Tools/CI/local_xcode_checks.sh
```

### Phase B: Species catalogue and region

| ID | Do this | Expected |
|---|---|---|
| **T26** | Field Guide > each group. Scroll one long list for a minute 📷 | Smooth, and no wrong pictures |
| **T27** | Browse All Species. Filter by a scientific name, a common name and a word that isn't there | Right rows twice, then a plain "nothing found" |
| **T28** | Change the dive region to another one. Repeat T04 | The number of species changes, and matches come from that region |
| **T29** | In that region search "Pisaster" or an animal that doesn't live there | Nothing from elsewhere is listed |
| **T30** | Go back to **Global** | 4,963 species again (Release: 4,798) |

### Phase C: Written identification

| ID | Do this | Expected |
|---|---|---|
| **T31** | Search "Long brown snake thing sticking out of the rocks" | Eels and other snake-shaped fish, each with what matched |
| **T32** | Search "a green frog sitting on a leaf" | "No match in this catalogue" |
| **T33** | Search "yelow fish with blak stripes" (typed so) | Yellow fish with black stripes are understood |
| **T34** | Search "not a shark, grey, flat, lying on the sand" | No sharks in the lead |
| **T35** | **Add Details** on any result: choose a place and a depth, **Search Again**, then Back | The new list uses them. Back shows the first list |
| **T36** | Describe five animals from your own dives. Write down what you typed, what it was, and its place in the list | No crash and no wrong good or strong match. Your own words are the best test there is |

### Phase D: Guided identification

| ID | Do this | Expected |
|---|---|---|
| **T37** | [K3](#k-guided-questions), K6, K7 and K8 | As written there |
| **T38** | Search "blue fish with a yellow tail". Open **What I described**, **Correct** the tail to black | The list changes. Your description still says yellow |
| **T39** | Answer five questions | It stops by itself and offers **Answer Another Question** |
| **T40** | Tap **Not sure** three times running | It stops asking |
| **T41** | Answer, and at once press Home. Return | Never a stuck spinner |
| **T42** | Judge five of the [fifteen searches](#fifteen-searches-to-judge) | Could you answer the questions? Did the list get better or worse? |

### Phase E: Visual identification

| ID | Do this | Expected |
|---|---|---|
| **T43** | Open every section, and **Show More** where it appears 📷 | You can tell the drawings apart without reading. Say which you can't |
| **T44** | [L4](#l-visual-description) to L10 | As written there |
| **T45** | On the results tap **Change** | The builder, with every choice |
| **T46** | Search "yellow fish" in words, then **Choose Colours and Markings**, add a shape and search | Your words are under Note, and both count |
| **T47** | Judge five of the [eighteen descriptions](#eighteen-descriptions-to-build) | How long did each take? |

### Phase F: Colours, patterns and markings

| ID | Do this | Expected |
|---|---|---|
| **T48** | Search "Yellow angelfish with blue edges on the fins and blue ring round the eye" | Lemonpeel angelfish near the top. Not every blue fish |
| **T49** | Search "It was entirely blue apart from a yellow tail" | No question about the tail |
| **T50** | Search "small fish, half purple and half yellow" | Two-coloured fish such as the royal gramma, or a question |
| **T51** | Judge ten rows of [M](#m-colours-in-the-right-place), five in words and five by tapping | Its three questions, answered for each |

### Phase G: Sharks, rays and invertebrates

| ID | Do this | Expected |
|---|---|---|
| **T52** | Search "Shark with a head like a hammer", then answer two questions | Hammerheads. The kind is clear, the species isn't |
| **T53** | Search "Big fat grey shark with a blunt nose, no markings" | Several grey sharks, as possible matches |
| **T54** | Search "Transparent shrimp with bands on its legs" | Shrimps and prawns |
| **T55** | Judge ten rows of [N](#n-sharks-rays-and-invertebrates) | Its three questions, answered for each |

### Phase H: Confidence and ambiguity

New in CC-007F: a good match now needs a clear lead over every close rival **in what you described**. The app should be sure less often without reason,
and still sure when you say enough. Each match in a list carries a label: **Strong, Good, Possible or Weak match**. "Possible only" below means none is Good or Strong; Weak is fine too.

| ID | Search | Expected | Why |
|---|---|---|---|
| **T56** | "brown stingray with a pointed snout and a long whip tail in shallow water" | Possible only | Several stingrays fit, and one of the likeliest isn't in the catalogue |
| **T57** | "black sea urchin with extremely long thin spines and an orange ring in the middle" | Possible only | That urchin isn't in the catalogue. "Black sea urchin" is another one's name |
| **T58** | "flat animal with a diamond shape, a ray, with a diamond shaped body and pointed wings" | Possible only | One clue said three times is still one clue |
| **T59** | "grey shark with black tips, maybe white tips, I am not sure" | Possible only | You weren't sure, so it isn't either |
| **T60** | "bright pink starfish with five arms on a rock" | Sea stars, only possible ones | Several pink or red stars fit. In a Release build: no match |
| **T61** | "yellowish shark covered in dark spots with a very long tail and ridges along its body, lying on sand" | Zebra shark, **good** | Enough was said |
| **T62** | "slim grey shark with a white tip on its back fin and tail, resting on the bottom in a cave" | Whitetip reef shark, **good** | The same |
| **T63** | "crab with red eyes and velvety brown shell and blue lines on its legs" | Velvet crab, **good** | The same |
| **T64** | T56 again, answering its questions as well as you can | It may become good only if your answers single one out | More evidence may raise it |
| **T65** | Three animals you know well, with everything you remember | Say what you typed, the first match, and how sure the app was | **A wrong good or strong match is the most useful thing you can report** |

### Phase I: Species detail and illustrations

| ID | Do this | Expected |
|---|---|---|
| **T66** | Open a match from a search, scroll to the end 📷 | **What matched**, **What didn't fit**, **Not in this species' record** and **Possible uncertainty** where they apply. No percentage |
| **T67** | Open a species without a picture | It starts with the name. No empty box |
| **T68** | Illustrations (Debug): [B1, B2](#b-pilot-resources), [D1, D2](#d-full-screen) | As written there. All of B to E only if something looks wrong |
| **T69** | Data Sources and Credits | Opens and scrolls. Links need a connection |

### Phase J: Recording sightings

| ID | Do this | Expected |
|---|---|---|
| **T70** | Save a match from a guided search | Your words as written, and the answers under them |
| **T71** | Save a match from a visual search | "What you chose". No description you didn't write |
| **T72** | Log another sighting of the same species on a new dive "Test B" | Both dives have one |
| **T73** | Save one and **Skip** the dive | It is under Unassigned sightings |
| **T74** | Open a sighting saved **before** this version, if you have one | It is as it was |

### Phase K: Dive log

| ID | Do this | Expected |
|---|---|---|
| **T75** | Edit Test A: date, place, notes. Reopen it | Kept |
| **T76** | Move the unassigned sighting to Test A | It moves, once |
| **T77** | Delete Test B with **Delete Dive, Keep Sightings** | The sighting stays, unassigned |

### Phase L: Backup and restore

| ID | Do this | Expected |
|---|---|---|
| **T78** | Export JSON and CSV. Open both | T70's answers and T71's choices are in them |
| **T79** | **Delete Dive and Its Sightings** on Test A. Import the JSON | The preview lists what comes back, and it comes back whole, once |
| **T80** | Import the backup you made before you started | Nothing is changed or doubled |

### Phase M: Offline

| ID | Do this | Expected |
|---|---|---|
| **T81** | Airplane Mode, Wi-Fi off. Do T09, T13, T38, T70 and T78 | No difference. No sign-in, no "no connection" |

### Phase N: Performance and persistence

| ID | Do this | Expected |
|---|---|---|
| **T82** | Not from Xcode, Release if you can. Time: opening the app, the first search, a second search, an answer, a choice in the builder | Write all five down. Only the first search may take seconds |
| **T83** | Xcode > Debug navigator > Memory. Note it on Home, after ten searches, after the builder | It rises, then levels off. A steady climb is a fault |
| **T84** | iPhone Storage > Dive ID | Write down the size |
| **T85** | Largest text size, then VoiceOver: do T04, T07 and T09 📷 | Nothing cut off. Every choice says its name and whether it is selected |

### Phase O: The new illustrations

551 species have a picture in Debug: the 20 pilots you accepted and 531 candidates from Codex's batches 001 to 082 (074 to 082 since CC-007I.1).
**None is approved, and saying one looks good doesn't approve it.** The other 4,286 species have no picture, and that is normal.
You need the list of [64 to look at](../Reports/Identification/CC-007G/IllustrationDeviceReview.md), with names and IDs.

**A. Coverage**

| ID | Do this | Expected |
|---|---|---|
| **T86** | Home > **Illustration Review (Debug)**. Open the first line 📷 | "551 of 4,963 species illustrated (11.1%)". New candidates 531, Pilots 20, Without an illustration 4,412, **Could not be used 0** |
| **T87** | Tap **Load every picture listed (551)**. Wait 📷 | "1,102 of 1,102 pictures loaded", and no line starting "Failed". Write down the times and memory. This is the only time the app loads them all |
| **T88** | Show > **New candidates**, then Batch > 023, then Group > ray | Shorter lists, and "… of 551" beside **Clear filters** |
| **T89** | Search "eagle", then "aetobatus", then "023-12" | Spotted Eagle Ray each time |
| **T90** | Show > **Species without one**. Search "triggerfish". Open one | A page that starts with the name. No empty box |

**B. Appearance.** Leave Row size, Picture and Background on their defaults: those are decided.

| ID | Do this | Expected |
|---|---|---|
| **T91** | Look at each animal on [the list of 64](../Reports/Identification/CC-007G/IllustrationDeviceReview.md) 📷 of any fault | The whole animal, sharp, the right colours, easy to see. Save a note for each one that isn't |
| **T92** | The rays and guitarfishes, `023-25` first, in the list and on the page | A tall picture is small in a row and whole on the page |
| **T93** | The morays and eels, `025-06`, `026-21` and `027-13` | Thin in a row. You can still say it is an eel |
| **T94** | Those with a tight margin. **Full screen**, zoom to a fin tip and the tail | Nothing is cut off |
| **T95** | Ones with a master under 2,048 px. **Full screen**, 200% | Say if it looks soft at 100% |

**C. In the app**

| ID | Do this | Expected |
|---|---|---|
| **T96** | Follow **Spotted Eagle Ray** through Browse All Species, Field Guide, the search in T13, its page, a saved sighting and the dive it is in 📷 | The same picture each time, with "not approved" on its page |
| **T97** | Do the same for two more, one by questions and one by **Build a Visual Description** | The same |
| **T98** | Search "yellow angelfish with blue edges on the fins and blue ring round the eye" 📷 | Species with and without pictures in one list, in order of fit. **Having a picture never moves a species up** |
| **T99** | Turn off **Show unapproved illustrations in the app**, close the app from the app switcher, reopen, repeat T98 | The same species, in the same order, with the same labels. Turn it on again and reopen |
| **T100** | Open a sighting you saved **before** this version, of a species that now has a picture | The picture is there. Your notes, date and photo are as they were |
| **T101** | Open a page, then **Compared with** or **Similar species** | Pictures belong to the names beside them |

**D. Performance.** Not from Xcode, except T105.

| ID | Do this | Expected |
|---|---|---|
| **T102** | Browse All Species. Scroll fast from A to Z and back | Smooth. A picture may arrive a moment late, **never another animal's** |
| **T103** | Field Guide > Fish. The same | The same |
| **T104** | Time a search with pictures on, then T99's with them off | No difference you can feel |
| **T105** | Xcode > Debug navigator > Memory. Home, after T87, after five minutes of scrolling, after opening twenty pages | It rises, then levels off. Write all four down |
| **T106** | iPhone Storage > Dive ID | About 68 MB more than before. Write it down |
| **T107** | Go to the Home Screen, open a few heavy apps, return | Pictures come back. No blank page |

**E. Review tools**

| ID | Do this | Expected |
|---|---|---|
| **T108** | On three animals choose a fault, type a line, **Save note** | Show > **With a problem noted** lists those three |
| **T109** | Choose **Looks correct** on two | They leave **Not reviewed yet**. Nothing says approved |
| **T110** | Swipe between animals while a filter is on, saving a note on the way | You stay in the same filtered list |
| **T111** | Close the app from the app switcher and reopen | The notes are there |
| **T112** | **Prepare export**, **Share review**, Save to Files. Open the CSV in Numbers | Three files. A line per note: species ID, both names, batch, revision, checksums, outcome, note |
| **T113** | Dive Log > Export > JSON | Your review notes aren't in it |

### Phase P: New in CC-007H

| ID | Do this | Expected |
|---|---|---|
| **T114** | Home > **App Health Report (Debug)** 📷 | A page of counts, times and versions. Every line under CHECKS says PASS. Nothing you typed, no dive, no place |
| **T115** | Tap **Check Every Picture**, wait | "1024 of 1024 files fine". This is the test on Apple's own decoder that no agent could run |
| **T116** | **Share Report** > Save to Files, and send the text file to Claude Code | Two files, `.txt` and `.json` |
| **T117** | Open a sighting with a note, tap **Remove** | It asks first. Cancel keeps it. A bookmark without notes goes at once |
| **T118** | Dive Log, swipe a sighting left, **Remove** | It asks first |
| **T119** | Tap **Find Matches**, and at once go back to Home. Open Dive Log | You stay in the Dive Log. The results don't open over it |

Send the CSV to Codex, and the JSON and any app fault to Claude Code.

Delete Test A when you have finished.

## Results form

```
Date:                      iPhone and iOS:
Xcode:                     Build: Debug / Release
Commit (git rev-parse --short HEAD):

SMOKE   T01 pass/fail/skipped - note
        T02 ...
STOPPED AT (if any):

TIMES   open ___ s   first search ___ s   second ___ s   answer ___ s   choice ___ s
        app size ___ MB   memory: Home ___  after searches ___  after builder ___

SEARCHES (one line each: T36, T42, T47, T51, T55, T65)
  test | what I typed or chose | what it was | its place | first match | Strong/Good/Possible | right?

WRONG GOOD OR STRONG MATCHES (always, with a screenshot):

FAULTS  test | what I did | what I saw | screenshot name
```

Leave places, names and photos of people out of what you share. Send the form and the screenshots to Claude Code; see [If something fails](#if-something-fails).

---

# Reference lists

Kept from earlier passes, unchanged. Their letters are not the phases above. The plan above says when to use them; otherwise you don't need them.

Written in CC-004B (2026-12-27). This is the one list to follow for the current Debug app, with the 20 pilot
illustrations. It needs no source code. **No results are recorded here yet.**

Updated in CC-005: you have accepted the 20 pictures and how the app shows them, so C and D only need a look if something
seems wrong. **F10 to F15 are new**: descriptions are now identified by a new engine that no phone has run.

Updated in CC-007: **[K](#k-guided-questions) is new**. After a description, the app can ask short questions about what you saw.

Updated in CC-007C: **[L](#l-visual-description) is new**. You can identify an animal by tapping what you saw, without typing.

Updated in CC-007D: **[M](#m-colours-in-the-right-place) is new**: 28 descriptions that depend on which part had which colour. The figures in K are from CC-007B.

Updated in CC-007E: **[N](#n-sharks-rays-and-invertebrates) is new**: 28 descriptions of sharks, rays, crabs, shrimps, octopuses, squids, shells and others.

| | Tests | Time |
|---|---|---|
| **Essential** | Those marked **E**. If one fails, stop and send it to Claude Code | About an hour |
| **Extended** | The rest | About an hour and a half more |

You need your Mac with Xcode 26 or later, an iPhone with iOS 18 or later, a cable, and a few MB free.

## How the earlier lists were used

Copy this into a note, and add the results as you go.

```
Date:
iPhone model and iOS version:
Xcode version:
Commit (Terminal, in the project folder: git rev-parse --short HEAD):
A1 pass / fail / skipped - what I saw:
A2 ...
```

- **Take a screenshot** where you see 📷, and of anything that looks wrong.
- **Your dive log is real.** The Debug app uses the same storage as the Dive ID already on your phone, if you installed that from
  Xcode with the same settings. Do **A0** first.
- Leaving the pilots switched on changes nothing in your records.

## A. Build and launch

| ID | Do this | Expected |
|---|---|---|
| **A0 E** | If Dive ID is already on the phone: Dive Log > Export > JSON > Share > Save to Files | A backup file you can import later |
| **A1 E** | On the Mac, open `DiveID.xcodeproj` from `main`. Choose the scheme **DiveID** and your iPhone. Press Command-B | "Build Succeeded". If not, copy the first red error, whole, and stop |
| **A2 E** | Press Run | The app opens on Home within a few seconds, black with a purple glow. A small diagnostics strip at the bottom is normal in Debug |
| **A3 E** | Look at Home | Describe What You Saw, Identify From Photo, Dive Log, Field Guide, **Illustration Review (Debug)**, Browse All Species, Data Sources and Credits |
| **A4** | Turn the phone sideways on Home and on a species page | Either nothing turns, or the page fits the new shape. Say which. No setting in the project decides this, so it is unconfirmed |
| **A5** | In Terminal, in the project folder, run the command below. It takes a while | `ok` for every line, including `pilots-debug`, `pilots-release` and `pilots-internal`. If `pilots-release` fails, don't archive the app |

```bash
Tools/CI/local_xcode_checks.sh
```

If Illustration Review is missing in A3, the build was not Debug: Product > Scheme > Edit Scheme > Run > Build Configuration.

## B. Pilot resources

Home > Illustration Review (Debug). It now holds 551 pictures: set **Show** to **Pilots** for this list.

| ID | Do this | Expected |
|---|---|---|
| **B1 E** | Read the top of the list 📷 | "20 illustrations", numbered 01 to 20, each with a picture. **08 Red Lionfish says r3** |
| **B2 E** | At the bottom, tap **Load every picture listed (20)** 📷 | "40 of 40 pictures loaded", "Also at 512 px: 20 of 20", and no line starting "Failed". Write down the times and memory |
| **B3 E** | Tap 01, then use the arrows through all 20 | The whole animal every time, nothing cut off, no box or pale edge around it |
| **B4** | On 08, tap **Full screen** and count the pointed spines on its back | 13 |
| **B5** | At the bottom of a preview, open **Details** | Science and technical status, "Not approved", and what was drawn |

## C. Illustration comparison

What each control means is in [the pilot review guide](assets/PILOT_REVIEW.md#the-choices).

| ID | Do this | Expected |
|---|---|---|
| **C1 E** | Tap **Row size** and try each 📷 | Pictures change size at once. Names stay. The line below shows 85 × 64, 96 × 72, 128 × 96 and 144 × 108 |
| **C2 E** | Turn on **Details**. Tap **Picture** and try A, B and C at 108 pt 📷 | "Got 256", "Got 512", "Got 1024" on the picture's long side |
| **C3** | Tap **Background** and try each 📷 | Only what is behind the animal changes |
| **C4** | Scroll the list quickly in each picture size | No wrong animal, even for a moment |
| **C5** | Tap **Reset**, go back Home, open Field Guide > Fish | Reset turns grey. The field guide never changed |
| **C6** | Settings app > Accessibility > Larger Text, at the largest. Come back to the gallery 📷 | Controls still scroll sideways and leave room for pictures. Names are readable |

Look hardest at these:

| # | Animal | Look for |
|---|---|---|
| 02, 12 | Palette surgeonfish, Blacktip reef shark | Black fins against the background |
| 03 | Moorish idol | The tip of the long fin in small rows |
| 05, 15 | Mandarinfish, Spotted seahorse | They sit off-centre |
| 07, 19 | Yellow boxfish, Elephant trunkfish | They fill only about two thirds of the height |
| 08, 10 | Red Lionfish, Forcepsfish | Pale fins and spines |
| 11 | Giant moray | Thin in a row, because it is long |
| 14 | Ribbontail stingray | The end of the tail |
| 18 | Green tiger prawn | The antennae |

## D. Full screen

Open any preview, then **Full screen**.

| ID | Do this | Expected |
|---|---|---|
| **D1 E** | Pinch out, drag, pinch in | It follows your fingers, up to 800%, and the picture's page never leaves the screen |
| **D2 E** | Double-tap, then double-tap again | Zooms to where you tapped, then back to 100% |
| **D3 E** | Zoom in, then tap **Done** and the other buttons | They always work, even when the picture is large |
| **D4** | Zoom in, then **Next** | The next animal starts at 100%, with nothing left of the last one |
| **D5** | Tap **Next** quickly from 01 to 20 | The title and picture always match at the end |
| **D6** | While pinching, pull down Notification Centre or press the side button. Come back, then drag and pinch | Both still work, without a jump |
| **D7** | Zoom in, go to the Home Screen for a minute, come back | The same picture, not blank |
| **D8** | Tap **Done** | The preview shows the animal you ended on |

## E. Feedback and export

| ID | Do this | Expected |
|---|---|---|
| **E1 E** | In a preview, choose **Too small**, type two lines of text with an emoji, tap **Save note** 📷 | The note appears below with your settings, and the fields clear |
| **E2 E** | On another animal, choose something and type a few words. **Don't save.** Swipe two animals on, and come back | What you chose and typed is still there |
| **E3 E** | Tap Done. Look at **Review** at the bottom of the list | "Not saved yet, so not in the export", with that animal's number |
| **E4 E** | Go to the Home Screen, then close the app from the app switcher. Reopen it | E1's note and E2's unfinished note are both there |
| **E5** | Save two notes on one animal. Delete one | The other stays |
| **E6 E** | Tap **Prepare export**, then **Share review**, and save to Files | Three files, `.json`, `.md` and `.csv`. The `.md` lists your notes, and how many illustrations have none |
| **E7** | Prepare and share again, straight away | Works again |
| **E8** | Search the `.md` file for your name, a dive site and a place | None is there, unless you typed it in a note |

Then use the gallery for your real review and share the files with both agents: [how](assets/PILOT_REVIEW.md#steps).

## F. Identification

Pilots must never change which species are found. Use the region **Global**.

| ID | Do this | Expected |
|---|---|---|
| **F1 E** | Describe What You Saw > "red and white striped fish with long venomous spines" > Find Matches 📷 | Ten possible matches. **Red Lionfish is first, with its picture**. Smallmouth squirrelfish is second, with a wave symbol |
| **F2 E** | Search "Amphiprion ocellaris" | One match: Clown anemonefish, with its picture |
| **F3** | Search "a green frog sitting on a leaf" | "No match in this catalogue" |
| **F4 E** | Field Guide > Sharks. Search "whale shark" | Whale shark with its picture. Other sharks show a wave symbol and stay in the list |
| **F5** | Browse All Species. Filter by "Pterois volitans" and then "lionfish" | Red Lionfish both times |
| **F6** | Browse All Species. Filter by "Longnose butterflyfish" and open it | No picture of its own. Under **Similar species**, the Forcepsfish has one |
| **F7** | Open Red Lionfish 📷 | The picture, "AI-generated illustration" and that it is not approved, then the name, the scientific name and all the text |
| **F8** | In the gallery, turn off **Show unapproved illustrations in the app**. Close the app from the app switcher, reopen, repeat F1 | The same species in the same order, with no pictures. Turn it on again and reopen |
| **F9** | Identify From Photo > choose a photo of a fish | Your photo is unchanged. You see possible matches or a clear reason for none. It is experimental and off in Release |
| **F10 E** | Search "Long brown snake thing sticking out of the rocks" 📷 | Eels and other snake-shaped fish, each saying what matched |
| **F11 E** | Search "blue fish" | "Not enough to go on yet", with a first question about what you saw. No list of blue fish |
| **F12 E** | Search "blue fish with yellow tail", then "yellow fish with blue tail" | Two different lists |
| **F13 E** | Open the first result of F12 | **What matched**, and where they apply **What didn't fit**, **Not in this species' record** and **Possible uncertainty**. No percentage |
| **F14 E** | Close the app from the app switcher, reopen, and search F10 at once. Then search it again. Time both with a stopwatch | Say both times. The second should feel immediate |
| **F15** | At the bottom of a results page (Debug only), open **Identification diagnostics** | What was read from your words, and why each species is where it is |

## G. Sightings and dive logs

| ID | Do this | Expected |
|---|---|---|
| **G1 E** | In F1's results open Red Lionfish and tap **Save Identification**. Choose **New Dive…**, name it "Test A" | It is in Dive Log under Test A |
| **G2 E** | Open the same species again, tap **Log Another Sighting**, and put it on a new dive "Test B" | Both dives have the sighting. Neither replaced the other |
| **G3 E** | Open one, tap **Edit**, set a depth and notes, Save | Only that one changed |
| **G4** | Save a species with no illustration, and Skip the dive | It is under Unassigned sightings |
| **G5** | Dive Log > Export > JSON > Share > Save to Files. Then Import Backup and choose that file | The preview finds nothing new to add |
| **G6** | Delete Test B with **Delete Dive, Keep Sightings** | The dive goes, the sighting is unassigned |

Delete the test dives when you have finished phase J.

## H. Offline

| ID | Do this | Expected |
|---|---|---|
| **H1 E** | Turn on Airplane Mode with Wi-Fi off. Close the app from the app switcher and reopen it from the Home Screen | It opens as before |
| **H2 E** | Repeat B2, F1 and G3 | No difference |

Links on Data Sources and Credits open the browser, so they do need a connection.

## I. Performance and memory (extended)

| ID | Do this | Expected |
|---|---|---|
| **I1** | Stop Xcode, open the app from the Home Screen, and time it to a usable Home | A few seconds. Release took about 2.6 s in October; Debug is slower |
| **I2** | Time the first search after opening, then a second one | Release took about 0.9 s and 0.8 s. The first ever search builds an index and took about 6 s. Debug may be several times slower |
| **I3** | Run from Xcode with Debug navigator > Memory open. Note it on Home, then after B2 | It rises, then levels off |
| **I4** | Go through all 20 full screen, twice | The second round adds little or nothing. A steady climb is a failure: write down the numbers |
| **I5** | Change **Picture** ten times while scrolling, then go back to Home | The same: it levels off. Pictures in memory never exceed 32 MB in B2's line |
| **I6** | Scroll Browse All Species for a minute | Smooth, no wrong pictures |
| **I7** | iPhone Storage > Dive ID | Write down the app's size. The illustrations add about 64 MB to a Debug build |

Times from an app started by Xcode are slow and don't count for I1 and I2.

## J. Relaunch and persistence

| ID | Do this | Expected |
|---|---|---|
| **J1 E** | Restart the iPhone and open the app | Dives, sightings, edits, gallery notes and region are all as you left them |
| **J2 E** | Press Run in Xcode again, which installs over the top | The same |
| **J3** | Compare the Dive Log with your backup from A0 | Nothing older is missing |

## K. Guided questions

Use the region **Global**. [How it works](GUIDED_IDENTIFICATION.md).

| ID | Do this | Expected |
|---|---|---|
| **K1 E** | Search "yellow fish with stripes" 📷 | Matches first. **Help narrow it down** sits just above them, with one question. Nothing is cut off |
| **K2 E** | Tap one answer | The list below updates by itself, without a full loading screen or a jump. A new question appears |
| **K3 E** | Tap an answer twice, fast | Only the first question is answered |
| **K4 E** | Tap **Not sure** | The matches don't change. Another question comes |
| **K5 E** | Open a match, then go back | The same answers and the same matches |
| **K6 E** | Open "2 answers" (or however many). **Change** one, then **remove** one, then **Clear answers and show the first matches** | The list follows each time and ends as it was in K1 |
| **K7** | Tap **Something else** on a colour question | The other colours appear, for the same question |
| **K8** | Tap **Skip**, then **Answer Another Question** or **Help narrow it down** | The question goes away and comes back. The matches stay |
| **K9** | Search "blue fish with a yellow tail". Open **What I described**, tap **Correct** beside the tail colour, choose Black | Different matches. The card lists "Tail colour: Black". Your description still says yellow |
| **K10 E** | Search "Amphiprion ocellaris" | One match and no question |
| **K11 E** | Search "Fish.", answer until matches appear | A question at once, then matches. None is called good or strong |
| **K12** | Answer one question, then **Add Details**, choose a place, **Search Again** | "Your answers so far" is on the sheet. The new results keep the answer |
| **K13 E** | Answer two questions, open a match, **Save Identification**. Open it from the Dive Log | Your description as written, and your answers below it |
| **K14** | Settings > Accessibility > Display & Text Size > Larger Text, at the largest. Repeat K1 and K2 📷 | One answer per row, all readable |
| **K15** | Turn on VoiceOver. Answer one question | Every answer is read out, and then "Matches updated" with the first match |
| **K16 E** | Airplane Mode on. Repeat K1 and K2 | No difference |
| **K17** | Time K2 with a stopwatch: tap to new list | Say the time. It should feel immediate |
| **K18** | Answer, and at once press Home. Return | Either the answer counted, or it is asked again. Never a stuck spinner |
| **K19** | Search "yellow fish with a long nose". Answer the shape question with "Tall or round". When it asks about markings, tap **No clear markings** | The answer is listed. The matches don't move: the records can't be trusted on this |
| **K20** | Debug build. Open **Identification diagnostics** at the bottom of the results after two answers 📷 | Every question with a reason it was asked or passed over, and what each answer moved. It is absent from Release |

### Fifteen searches to judge

Answer from the photo or memory of a real animal if you can. The answers here are examples. "Measured" is what a scripted run
gave on Linux in CC-007B with those answers, in the order the app asked; it is **not** a target to reach. Say for each: were the questions
ones you could answer, and did the list get better or worse?

| | Search | Think of | Answers, in order | Measured | Fine if | Look for |
|---|---|---|---|---|---|---|
| 1 | Blue fish with a yellow tail | Palette surgeonfish | Tall or round; blue fins; hand to forearm; patches; reef | First, then 5th | In the first ten | Falling after "blue fins": rivals have them too |
| 2 | Long brown thing hiding in a hole | Giant moray | Eel or snake; longer than my arm; spots; black; Not sure | 54th to 8th | Morays lead | The first match staying a shark |
| 3 | Flat animal on the sand | Ribbontail stingray | Shark or ray; brown; spots; blue; Not sure | 31st to 6th | Rays lead | A question about fins, tail or body shape |
| 4 | Bright yellow fish with black markings | Foxface | Tall or round; hand to forearm; Not sure; Not sure; with one other | 164th to 18th | Yellow reef fishes | Known to be weak |
| 5 | Tiny colourful thing crawling on the reef | A small shrimp or crab | Shell, legs or arms; legs or claws; its colour | Not measured | Crustaceans appear | Questions that only fit fish |
| 6 | Big shark with spots | Whale shark | Grey; white spots; open water; Not sure; alone | 45th to 11th | Only sharks | Confidence above "possible" |
| 7 | Yellow fish with a long nose | Forcepsfish | Tall or round; no clear markings; with one other; Not sure; Not sure | First throughout | Stays first | |
| 8 | Striped fish with a lot of spikes | Red Lionfish | Red; white; up and down; Not sure; Not sure | First throughout | Stays first | |
| 9 | Small orange fish | Clown anemonefish | Tall or round; orange tail; orange fins; stripes; white | 28th to 6th | Anemonefishes lead | Three questions about orange feeling like one |
| 10 | Weird fish that looked like a rock | Stonefish | Brown; lumpy; patches; reef; Not sure | 17th to 6th, then 23rd | Stonefish near the top | "Patches" pushes it down: its record has none |
| 11 | Silver fish in a large school | Bigeye trevally | Tall or round; Not sure; up to my arm; Not sure; no clear markings | 234th to 32nd | Jacks and trevallies | Too many alike to settle |
| 12 | Small creature with long antennae | Caribbean spiny lobster | Shell, legs or arms; brown; reef; spots; white | 25th to 5th | Lobsters and shrimps | Records are thin here |
| 13 | Black and white fish | Whitetail dascyllus | Tall or round; white; Not sure; shorter than my hand; stripes | 2nd to first | In the first three | |
| 14 | Big fish with a bump on its head | Humphead wrasse | Green; tall or round; rounded; reef | First throughout | In the first three | |
| 15 | Creature like a snake in the reef | Ribbon moray | Blue; up to my arm; no clear markings; hole | 91st to first | Eels lead | |

## L. Visual description

Use the region **Global**. [How it works](VISUAL_IDENTIFICATION.md). Everything here is new and has never run on a phone.

| ID | Do this | Expected |
|---|---|---|
| **L1 E** | Home 📷. Tap **Build a Visual Description** | A builder with nine headings. Animal and Colours are open. The other ways to identify are still on Home |
| **L2 E** | Look at every section, open. Tap **Show More** where it appears 📷 | You can tell the drawings apart without reading the names. Say which you can't |
| **L3 E** | Tap Fish, then yellow under Colours | A tick and a border on each. **What you chose** lists both. The bar below names a few species within a second |
| **L4 E** | Tap several choices quickly | No stutter, and the names settle on your last choice |
| **L5 E** | Remove one from **What you chose**. Tap **Clear All**, then **Undo** | One goes, all go, all come back |
| **L6** | Choose Fish and a body shape. Untap Fish and choose Crab, lobster or shrimp. Then change back | The shape is listed as not used. It comes back with Fish |
| **L7** | Choose two body colours, then **One, not sure which** | The line below changes from "and" to "or" |
| **L8** | Choose Spots, then a colour, a place and a number | The summary reads as one marking, such as "White spots (lots), side" |
| **L9** | Choose **No obvious markings** | It is kept as a note, and the names below don't change |
| **L10** | Type a length of 30 cm, then change the unit. Type 0 | The length is kept in the unit you typed. 0 gives a message |
| **L11 E** | **View Possible Matches**. Answer a question, open a match, go back | Your choices are at the top. No question repeats a choice. Everything is as you left it |
| **L12 E** | Tap **Change** | The builder, with every choice, and your answer under it |
| **L13 E** | Save a match to a dive. Restart the app and open it from the Dive Log | "What you chose" lists your choices. There is no description you didn't write |
| **L14** | Export that dive as CSV and JSON. Import the JSON | `visual_description` holds the choices, and they survive the import |
| **L15** | Search "yellow fish" in words. On the results tap **Choose Colours and Markings**, add a shape and search | Your words are under Note, unchanged, and both count |
| **L16 E** | Airplane Mode on. Repeat L3 and L11 | No difference |
| **L17** | Larger Text, at the largest. Go through L3 to L5 📷 | Nothing cut off or overlapping, fewer tiles per row, **View Possible Matches** in reach |
| **L18** | VoiceOver on. Go through L3, L5 and L6 | Every tile says its name and whether it is selected. Clearing and "not used" are announced |
| **L19** | Settings > Accessibility > Display & Text Size > Increase Contrast, then Color Filters > Grayscale | You can still tell what is selected, and every colour has its name |
| **L20** | Smallest iPhone you have, or the iPhone SE simulator. Hold it in one hand | The tiles and the bar can be reached and none is clipped |

### Eighteen descriptions to build

"Measured" is where the right species came with these choices alone, and then after a scripted run's answers, on Linux
([report](../Reports/Identification/CC-007D.md)). It is **not** a target. Answer the questions from memory of the real animal.
Say for each: could you find what you wanted to say, how long did it take, and were the names reasonable?

| | Choose | Think of | Measured | Look for |
|---|---|---|---|---|
| 1 | Fish; Body: Blue; Tail: Yellow; Black blotches | Palette surgeonfish | 1st, then 1st | The blotches and the tail colour are two things |
| 2 | Fish; Body: Orange; White vertical bars (two or three); Coral reef | Clown anemonefish | 1st, then 1st |  |
| 3 | Fish; Body: Red and white; Stripes; Long spines | Red Lionfish | 1st, then 1st |  |
| 4 | Fish; Body: Yellow; Long, pointed nose | Forcepsfish | 1st, then 1st |  |
| 5 | Fish; Blue and yellow horizontal stripes (more than six) | Lined surgeonfish | 2nd, then 1st | Slow to say "blue and yellow lines"? |
| 6 | Fish; Body: Red; Blue spots (lots, all over) | Coral hind | 2nd, then 1st |  |
| 7 | Fish; Tall and thin, like a plate; Body: Yellow | Yellow tang | 7th, then not in ten | Many fishes are all yellow. Better than before CC-007D, still not certain |
| 8 | Fish; Diagonal stripes | White-banded triggerfish | not in ten, then 2nd | Nothing at first, then a question |
| 9 | Fish; Flat, like a pancake; Blue rings; Both eyes on one side; Sand | Plate fish | 3rd, then 2nd |  |
| 10 | Eel or snake-like; Body: Brown; Cave, hole or ledge | Giant moray | 2nd, then 1st | "Where was it?" must not be asked |
| 11 | Eel or snake-like; Body: Blue; Head: Yellow | Ribbon moray | 1st, then 1st |  |
| 12 | Shark; Body: Grey; White spots; Longer than a person | Whale shark | 2nd, then 1st | Nothing above possible |
| 13 | Ray; White spots; Tail like a whip; Open water | Spotted Eagle Ray | 1st, then 1st |  |
| 14 | Fish; Like a leaf; Mouth like a tube; Upright or head down | Harlequin ghost pipefish | 1st, then 1st |  |
| 15 | Turtle; Body: Brown; Beak-like mouth; Coral reef | Hawksbill turtle | 3rd, then 1st |  |
| 16 | Crab, lobster or shrimp; Long, like a lobster; Claws; Long antennae | European lobster | 2nd, then 1st |  |
| 17 | Octopus; Body: Brown; Arm length; Cave, hole or ledge | Common octopus | 1st, then 1st |  |
| 18 | Jellyfish; Body: White | Moon jelly | 1st, then 1st | Few sections suit it |

## M. Colours in the right place

Use the region **Global**. New in CC-007D: the app compares body, tail, fins, head and markings separately. For each row, search the words
**or** tap the choices; do both for five of them. [Why](../Reports/Identification/CC-007D.md).

"Measured" is where the first fitting species came on Linux, for the words and for the taps, before any question. It is **not** a promise, and first place
isn't the goal. Say for each:

1. Was one of the animals under "Fits" shown, or were the leaders at least reasonable for what you said?
2. Did a question ask about something you had already said? It shouldn't.
3. Was a wrong animal shown as a good or strong match? **Always report that.**

"Did its fins have tips or edges in another colour?" is a new question. **Not sure** must always be there.

| | Say it | Or tap it | Fits | Measured: words, taps | Look for |
|---|---|---|---|---|---|
| 1 | Completely yellow tall flat fish with a long snout, yellow tail and yellow fins | Fish; Tall and thin, like a plate; Body: Yellow; Tail: Yellow; Fins: Yellow; Long, pointed nose | Yellow tang | 2nd, 2nd | Yellow tang among other all-yellow fishes. The forcepsfish has the same clues |
| 2 | Completely yellow fish | Fish; Body: Yellow | Yellow tang or Okinawa goby | 3rd, 4th | Nothing or very little shown at first: many fishes are all yellow. Questions about shape and size should come |
| 3 | Small completely yellow damselfish | Fish; Body: Yellow; Finger length | Lemon damsel or Sulphur damsel | 3rd, not in ten | Several yellow damselfishes. No good or strong match |
| 4 | It was entirely blue apart from a yellow tail | Fish; Body: Blue; Tail: Yellow | Goldtail demoiselle or Yellowtail tang | 3rd, 9th | The tail as its own colour, not part of a yellow fish |
| 5 | Purple blue tang with a bright yellow tail | Fish; Tall and thin, like a plate; Body: Purple and blue; Tail: Yellow | Yellowtail tang | 3rd, 3rd | Asked about shape or markings, not about the tail |
| 6 | Bright blue tall fish with a black palette mark and a yellow tail | Fish; Tall and thin, like a plate; Body: Blue; Tail: Yellow; Black blotches, side | Palette surgeonfish | 2nd, 1st | The black marking and the tail count separately |
| 7 | Yellow surgeonfish young one with blue around the eye | Fish; Tall and thin, like a plate; Body: Yellow; Hand length | Atlantic Blue Tang or Yellow tang | 1st, 1st | A young blue tang may lead, and the page says it is a juvenile look |
| 8 | Yellow angelfish with blue edges on the fins and blue ring round the eye | Fish; Tall and thin, like a plate; Body: Yellow; Blue fin edges | Lemonpeel angelfish | 1st, 3rd | Fin **edges**, not blue fins |
| 9 | Dark blue angelfish with one white vertical bar and a yellow tail | Fish; Tall and thin, like a plate; Body: Blue; Tail: Yellow; White vertical bars (one) | King angelfish | 8th, 5th | Known to be weak: other blue angelfishes come first |
| 10 | White butterflyfish with yellow at the back and a black spot on the trailing fin | Fish; Tall and thin, like a plate; Body: White; Black spots (one), back fin | Threadfin butterflyfish or Spotfin butterflyfish | 1st, 1st | Threadfin and its relatives together |
| 11 | White butterflyfish with thin black bars and a yellow tail | Fish; Tall and thin, like a plate; Body: White; Tail: Yellow; Black vertical bars | Vagabond butterflyfish or Threadfin butterflyfish | 2nd, 2nd | Vagabond and threadfin are both fair |
| 12 | Black, white and yellow tall fish with a long streamer and a black tail | Fish; Tall and thin, like a plate; Body: White and black; Tail: Black; Long trailing fin | Moorish idol | 1st, 2nd | Moorish idol, with the bannerfishes near |
| 13 | White tall fish with black bars and a very long white streamer, yellow tail | Fish; Tall and thin, like a plate; Body: White; Tail: Yellow; Black vertical bars; Long trailing fin | Pennant coralfish or False moorish idol | 3rd, 1st | The reverse of the row above |
| 14 | Black angelfish with bright yellow edges on its scales and a yellow eye ring | Fish; Tall and thin, like a plate; Body: Black | French Angelfish | 1st, 2nd | Edges of the scales |
| 15 | Pale surgeonfish with narrow black bars like a prison uniform | Fish; Tall and thin, like a plate; Body: Grey; Black vertical bars | Convict surgeonfish | 2nd, 2nd | Its grey or white body and its bars |
| 16 | Small white damselfish with three black bars and a white tail | Fish; Body: White; Tail: White; Black vertical bars (two or three); Finger length | Whitetail dascyllus | 1st, 1st | The three-bar and the four-bar dascyllus are told apart by the tail |
| 17 | Orange fish with three white bands edged in black | Fish; Body: Orange; White vertical bars (two or three); Finger length | Clown anemonefish or Orange clownfish | 1st, 1st | Two near-identical clownfishes: both should be there |
| 18 | Green wrasse with a long birdlike snout | Fish; Long and slender; Body: Green; Long, pointed nose | Bird wrasse | 1st, 4th | The snout decides |
| 19 | Green parrotfish with a yellow spot near the gill and yellow at the tail base | Fish; Body: Green; Yellow spots (one), behind the head | Stoplight Parrotfish | 1st, not in ten | Stoplight Parrotfish, terminal phase |
| 20 | Green triggerfish with orange diagonal lines and an orange tail | Fish; Tall and thin, like a plate; Body: Green; Tail: Orange; Orange diagonal stripes | Orange-lined triggerfish | 1st, 1st | Orange lines, orange tail, green body |
| 21 | Brown grouper covered in small blue spots | Fish; Body: Brown; Blue spots | Peacock hind | 1st, 1st | Not the red one with the same spots |
| 22 | Green moray, all green | Eel or snake-like; Body: Green | Green moray | 1st, 4th | All green is the clue |
| 23 | Grey shark with black tips on all its fins | Shark; Body: Grey; Black fin edges | Blacktip reef shark or Blacktip shark | 1st, 1st | Several sharks have black tips. Nothing above possible unless you add more |
| 24 | Slim grey shark with white tips on its dorsal fin and tail resting on the sand | Shark; Long and slender; Body: Grey; White fin edges; Resting or keeping still | Whitetip reef shark | 1st, 2nd | The tips are used, and not asked about again |
| 25 | Grey shark with a black edge along the back of its tail | Shark; Body: Grey | Grey reef shark | 4th, not in ten | Known to be weak from choices: grey sharks look alike |
| 26 | Brown ray with bright blue spots | Ray; Body: Brown; Blue spots | Ribbontail stingray or Blue-spotted stingray | 1st, 1st | Two rays with blue spots |
| 27 | Reddish brown octopus with white spots | Octopus; Body: Red or brown; White spots | Common octopus or Big blue octopus | 1st, 1st | Several octopuses. Colour changes, so no strong match |
| 28 | Bright red rock crab with blue belly | Crab, lobster or shrimp; Wide, like a crab; Body: Red | Lightfoot crab | 3rd, 2nd | Few crabs have colours on record |

## N. Sharks, rays and invertebrates

Use the region **Global**. New in CC-007E: the app knows more of what tells these animals apart, and asks about it. For each row, search the words **or** tap the
choices; do both for five of them, and answer the questions from memory of the real animal. [Why](../Reports/Identification/CC-007E.md).

"Measured" is where the first fitting species came on Linux, for the words and for the taps, before any question. It is **not** a promise. "First question" is what it asked after the words.
In every row the app showed possible matches at most, never a good or strong one. Say for each:

1. Was one of the animals under "Fits" shown, or were the leaders at least the right kind of animal?
2. Could you have answered the questions after a dive? **Not sure** must always be there.
3. Was a wrong animal shown as a good or strong match? **Always report that,** above all for rays.

| | Say it | Or tap it | Fits | Measured: words, taps | First question | What it tests |
|---|---|---|---|---|---|---|
| 1 | Grey shark with black tips on its fins in shallow water | Shark; Body: Grey; Coloured edge on the fins: Black | Blacktip reef shark among other black-tipped sharks | 1st, 1st | Markings | Fin tips. Several fit: a list is right |
| 2 | Sleek grey shark with a white tip on its back fin, resting on the sand under a ledge | Shark; Body: Grey; Long and slender; Coloured edge on the fins: White; Resting or keeping still | Whitetip reef shark | 1st, 1st | Markings | White tip on the first back fin, and resting |
| 3 | Grey shark with a black edge along the back of its tail | Shark; Body: Grey; Markings on the tail: Black | Grey reef or blacktip reef shark | 4th, 2nd | Markings | The tail's edge, asked on its own |
| 4 | Big shark with white tips on all its fins, even the chest fins | Shark; Coloured edge on the fins: White | Silvertip or oceanic whitetip shark | 2nd, 2nd | Main colour | Blacktip and whitetip sharks may lead: a white tip is on record for them too |
| 5 | Yellowish shark with two back fins the same size | Shark; Body: Yellow; Two back fins the same size | A lemon shark | 1st, 1st | Place | Size of the second back fin |
| 6 | Brown shark with whiskers lying on the bottom | Shark; Body: Brown; Whiskers; Resting or keeping still | A nurse shark | 2nd, 1st | Body shape | Whiskers and resting; two species, two oceans |
| 7 | Big fat grey shark with a blunt nose, no markings | Shark; Body: Grey; No obvious markings | Bull shark somewhere in the list | 1st, 2nd | Place | A plain grey shark must **not** give a good or strong match |
| 8 | Shark with a really long tail and spots | Shark; Spots; Very long tail | Zebra shark | 2nd, 1st | Main colour | Tail about as long as the body |
| 9 | Shark with a head like a hammer | Shark; Hammer-shaped head | A hammerhead | 2nd, 1st | Main colour | The kind is clear, the species isn't |
| 10 | Flat diamond shaped thing with a long tail | Ray; Like a diamond or kite; Very long tail | Rays with a diamond shape | – | Main colour | Only the kind of animal is known: must stay unsure |
| 11 | Looked like it was flying through the water, black with white spots and a long tail | Ray; Like a diamond or kite; Body: Black; Spots: White; Very long tail | Spotted or ocellated eagle ray | 1st, 1st | Kind of animal | White spots on dark, and a head that sticks out |
| 12 | Small brown stingray with bright blue spots | Ray; Body: Brown; Spots: Blue | Ribbontail or blue-spotted stingray | 1st, 1st | Shape from above | Shape from above should tell the two apart: one is round, the other a diamond |
| 13 | Round stingray with a short tail on the sand | Ray; Round or oval from above; Short tail; Sand | A round stingray | 2nd, 3rd | Main colour | Round, not a diamond |
| 14 | Ray much wider than it was long with a tiny tail | Ray; Much wider than long; Short tail | A butterfly ray | 1st, 1st | Main colour | They look alike: a list is right |
| 15 | Enormous black ray with horns on its head | Ray; Body: Black; Horns | A manta or devil ray | 1st, 1st | Shape from above | Width from wing tip to wing tip |
| 16 | Brown ray with thorns down its back | Ray; Body: Brown; Thorns along the back | Thornback ray or another thorny skate | 1st, 1st | Shape from above | Thorns |
| 17 | Ray that looked like half a shark | Ray; Flat front, shark-like tail | Guitarfishes and wedgefishes | – | Main colour | The words may find nothing, and then it asks. The taps should show guitarfishes |
| 18 | Green moray with its mouth open in a hole | Eel or snake-like; Body: Green; Hiding | Green moray | 1st, 2nd | Length | Green all over |
| 19 | Crab covered in bits of seaweed | Crab, lobster or shrimp; Wide, like a crab; Covered in seaweed or sponge | A spider crab | 1st, 1st | Main colour | It decorates itself |
| 20 | Transparent shrimp with bands on its legs | Crab, lobster or shrimp; Slim, like a shrimp; See-through body | Common or rockpool prawn | 4th, 3rd | Main colour | See-through, and bands on the legs |
| 21 | Big lobster with no claws, long spiny feelers and white spots | Crab, lobster or shrimp; Long, like a lobster; Long antennae; Spots: White | A spiny lobster | 1st, 1st | Main colour | Spots, and bands on the legs |
| 22 | Bright green thing with big eyes that punches | Crab, lobster or shrimp; Body: Green | No mantis shrimp: the catalogue has none | – | Kind of animal | Must **not** name an animal with a good or strong match |
| 23 | Octopus changing colour on a rock | Octopus; Rocky reef | An octopus of the right ocean | 1st, 1st | Main colour | Colour that changes says little: must stay unsure |
| 24 | Cuttlefish with zebra stripes | Cuttlefish; Stripes, not sure which way | Common or pharaoh cuttlefish | 1st, 1st | Main colour | A pattern males show for a while |
| 25 | Big coiled shell with a pink opening on the sand | Snail, clam or shell; One coiled or domed shell; Sand | Pink (queen) conch | not in ten, not in ten | Kind of animal | **Known to be weak:** its record says little about the pink. Do the questions help? |
| 26 | Purple slug with yellow edges | Snail, clam or shell; Body: Purple | No sea slug: the catalogue has none | – | None | Must **not** name an animal with a good or strong match |
| 27 | Sea cucumber with eye spots all over it | Sea cucumber; A spot like an eye | Leopard fish, a sea cucumber | 1st, 1st | Main colour | Rings with a dark centre |
| 28 | Star shaped thing with lots of tiny moving arms | Something else | No brittle star: the catalogue has none. Sea stars may come up in Debug | – | Main colour | Nothing above possible |

## Not faults

- Every pilot says it is not approved. All 20 still have open science and technical checks.
- 551 of 4,963 species have a picture. The others show a wave symbol in lists, and their page starts with the name.
- Descriptions can miss. "huge shark with white spots" lists the whale shark fifth, and "orange fish with three white bars living in an
  anemone" lists the Clown anemonefish fourth, among its close relatives. This was so before the pictures.
- B, "Display at 512 px", is made in memory. There is no such file.
- The gallery's settings go back to normal when you leave it.
- The full-screen view always uses the 1,024 px file, so it softens as you zoom in.
- The full-screen buttons and gallery controls stop growing at the first accessibility text size, to leave room for the picture.
- An unfinished note is saved when you close the preview or leave the app. Pressing Stop in Xcode while you type can lose it.

## Not yet known

- Whether the visual builder looks and scrolls as intended. No screenshot of it exists. L answers it.
- Whether the app compiles in Xcode since 2026-12-26. That is why A1 comes first.
- Whether WebP pictures decode on an iPhone. B2 answers it.
- Whether the Release and Internal builds really leave the pilots out. A5 answers it.
- Whether the screen turns. A4 answers it.
- Real loading times and memory. B2, I3 and I4 answer them.

## If something fails

| What you see | Who fixes it |
|---|---|
| A build error, a crash, a missing or wrong picture, layout, notes, export, search or dives | Claude Code |
| The animal itself looks wrong, in the preview and full screen as well | Codex |

Send the test's ID, what you saw and a screenshot. For a crash, in Xcode: Window > Devices and Simulators > View Device Logs.
For a picture problem, copy the text under **Details** in its preview.

**Automatic version.** In Xcode, `PilotIllustrationUITests` does much of B to E and keeps screenshots in the test report.
Run it on a simulator, or on the phone, where it uses an empty dive log and a notes file of its own.

**Release and TestFlight** have their own older procedures: [Release checklist](V05CandidateValidation.md#release-device-checklist-prepared-2026-10-22-unexecuted),
[installed app](InstalledReleaseValidation.md), [TestFlight](TestFlight.md). The last real results are from [October](DeviceValidation-2026-10-25.md).
