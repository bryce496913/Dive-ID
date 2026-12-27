# Test the pilot illustrations on an iPhone

For CC-004 and CC-004A. You need your Mac with Xcode, and an iPhone with iOS 18 or later. No code reading
and no preparation: the pictures are already in the project.

**Not yet run by anyone.** The layouts were designed from the art, not seen in the app.

## Install

1. On the Mac, open the branch `claude/vigilant-goodall-ccz4ki`, or `main` once its pull request is merged.
2. Open `DiveID.xcodeproj`.
3. At the top, choose the scheme **DiveID** and your iPhone.
4. Product > Scheme > Edit Scheme > Run: **Build Configuration is Debug** (the default).
5. Press Run. *Expected: the app opens. Your dive log is unchanged, because it is the same app.*
6. On Home, scroll down and tap **Pilot Illustrations (Debug)**. *Expected: "20 candidates", and Red Lionfish says r3.*
   If it says none are in this build, step 4 was not Debug.
7. At the bottom, tap **Load every picture**. *Expected: "40 of 40 pictures loaded", "Also at 512 px: 20 of 20", no "Failed" line.
   Note the times and memory shown.* This proves the files are inside the app.

## Pictures

8. Tap the first, then use the arrows through all 20. *Expected: the whole animal, nothing cut off,
   no box or pale edge around it, colours as in the review sheets.*
9. Look hardest at: the idol's long fin (03), black fin tips (02, 12), pale fins (07, 08, 10),
   the ray's tail (14), the seahorse's tail (15), the prawn's antennae (18).
10. On 08, use **Full screen** and count the pointed dorsal spines. *Expected: 13, in revision 3.*
    Then try the row sizes, pictures and backgrounds, and take notes: [the review steps](PILOT_REVIEW.md).
11. On any, tap **Open species page**. *Expected: the picture, a caption ending "not approved", then the
    name, scientific name and every section of text as before.*
12. Compare sharks (12, 13) and moray (11) with the seahorse (15) and ray (14). *Expected: wide animals
    get a low panel, tall ones a taller panel, and the name is still on screen.*

## The rest of the app

13. Home > Field Guide. *Expected: groups with a pilot species show it; others show a wave symbol. Names line up.*
14. Open **Sharks** and scroll fast. *Expected: two illustrated species among plain ones, smooth, no wrong
    picture flashing.* Search for "whale shark".
15. Home > Describe What You Saw: "orange fish with three white bars living in an anemone".
    *Expected: Clown anemonefish is shown with its picture if it is listed. Other species are still listed.*
16. Switch pilots off (gallery switch), close the app fully, reopen, and repeat step 15.
    *Expected: exactly the same species in the same order.* Switch them on again and reopen.
17. Save a pilot species as a sighting, then open Dive Log. *Expected: its picture beside it, your older entries intact.*
18. If you use Identify From Photo, *expected: your own photo is unchanged and still shown as before.*
19. Open the species page of **Longnose butterflyfish**. *Expected: under Similar species, the Forcepsfish picture.*
20. Settings > Accessibility > Larger Text, largest size. *Expected: names stay readable, nothing overlaps.*
    Then try VoiceOver on a species page. *Expected: "Illustration of …".*

## Offline and performance

21. Turn on Airplane Mode, close the app fully and reopen. Repeat steps 7 and 14. *Expected: no difference.*
22. In Xcode, open the Debug navigator > Memory while scrolling the field guide and gallery.
    *Expected: it rises, then levels off; pictures use at most about 32 MB.* Note the peak.
23. Settings > General > iPhone Storage > Dive ID. Note the size. *Expected: about 3 MB more than without pilots.*

## Check that Release has none

24. In Terminal, in the project folder. It takes a while.

```bash
Tools/CI/local_xcode_checks.sh
```

*Expected: `ok` for `pilots-release`, `pilots-internal` and `pilots-debug`.* If `pilots-release` fails,
do not archive the app; send the message to Claude Code.

## Report

Take notes in the gallery and export them ([steps 7 and 8](PILOT_REVIEW.md#steps)).
For each picture: fine, or what is wrong. Say whether it looks wrong in the **preview** (the art:
Codex) or only in a **list or page** (the app: Claude Code). Add the times from 7 and the peak from 22.

The UI tests also keep screenshots of the gallery, all 20 previews, every row size, picture and background, full screen, and the main screens: in Xcode,
run `PilotIllustrationUITests` and open the test report.
