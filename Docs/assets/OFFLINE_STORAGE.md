# Illustration storage, formats and offline delivery

Written in CC-002 (2026-12-26). 1 KB is 1,000 bytes and 1 MB is 1,000,000.
**Measured** means read from files or produced by the test below. **Estimated** means arithmetic.

## Today (measured)

CC-002A removed the species photos from the app the same day. One 400 px photo remains, for
the photo-recognition self-check.

| | Before CC-002A, MB | Now, MB |
|---|---:|---:|
| Species photos | 102.3 | 0 |
| Species data | 17.4 | 15.1 |
| Photo index and its check photo | 12.3 | 12.4 |
| **Packs together** | **about 132** | **about 28** |

The size budget further down was written against 132 MB, so it is now cautious.

## Before CC-002A (measured)

| | MB |
|---|---:|
| 3,926 reference photos, 400 px JPEG, average 26 KB | 102.3 |
| Species data | 17.4 |
| Photo index | 12.3 |
| **Packs together** | **about 132** |

The app has no downloads and makes no network requests.

## Format

**Test.** No illustration exists, so ten of our reference photos' originals (fish, a ray, a
seahorse, a turtle, a lobster) were scaled to 1,024 px and cut to a soft-edged oval with
real transparency, then encoded with Pillow. A second version was smoothed, to be nearer a
painting. The files were temporary and deleted. This shows how formats compare; it does not
predict real illustration sizes, whose fine fin edges and texture may differ.

| Median KB (largest) | Display, photo detail | Display, smoothed | Thumbnail, photo detail |
|---|---:|---:|---:|
| PNG | 801 (931) | 619 (758) | 66 (79) |
| WebP lossless | 535 (649) | 470 (569) | 51 (62) |
| HEIC, quality 80 | 211 (252) | 166 (195) | 25 (28) |
| **WebP, quality 90** | **96 (150)** | **62 (81)** | **14 (18)** |
| WebP, quality 80 | 60 (100) | 40 (53) | 10 (13) |

Quality numbers aren't the same scale in different encoders, so this doesn't show that HEIC
is less efficient. All of them kept size and transparency when read back here, on Linux.

| | PNG | WebP | HEIC | Xcode asset catalogue |
|---|---|---|---|---|
| Transparency | Yes | Yes | Yes | Yes |
| Read by iOS 18 | Yes | Yes, through ImageIO; to be proved in this app | Yes | Yes |
| Quality | Exact | Lossy or exact | Lossy | Depends on settings |
| Made and checked on Linux | Yes | Yes, with Pillow, already used here | Needs a new package | No, Mac only |
| Fits how packs work today (plain files found by name) | Yes | Yes | Yes | No |
| Usable in a downloaded pack | Yes | Yes | Yes | Not simply |
| Size | About 6–8 times WebP | Smallest practical | Between | Not measured |

**Decision: WebP, quality 90, provisional.** PNG would make 1,000 species about 870 MB.
WebP needs no new dependency on either side. Known risk: iOS has had
[WebP colour-profile bugs](https://bugs.webkit.org/show_bug.cgi?id=216645), so exports are
converted to sRGB and don't depend on an embedded profile. Decoding speed on an iPhone is
**not measured**; CC-003 checks it, with HEIC as the fallback.

## Dimensions

| | Decision | Why |
|---|---|---|
| Display | 1,024 px longest edge | The species page is up to about 1,224 px wide at 3x, or about 1,128 px inside its padding. 1,024 is enlarged by a tenth at most; 1,280 would cost roughly half as many bytes again |
| Thumbnail | 256 px longest edge | Rows need 132–216 px at 3x. Only the 96 pt top result (288 px) and enlarged text need more, and use the display image |
| Master | 2,048 px or more | Allows a larger export later without generating again |

Natural shapes, not a fixed 4:3: a seahorse in a 4:3 canvas wastes most of it.

**Is a thumbnail worth it?** It adds about 14%. Each row then reads 14 KB rather than
100 KB, and every species can keep a picture even if display images later move to a download.

## App size (estimated)

Added megabytes, for illustrations only.

| File sizes | Contents | 384 species | 1,000 | 2,500 | 5,000 | 10,000 |
|---|---|---:|---:|---:|---:|---:|
| Small: 60 KB display, 10 KB thumbnail | One display image | 23 | 60 | 150 | 300 | 600 |
| Small: 60 KB display, 10 KB thumbnail | Display and thumbnail | 27 | 70 | 175 | 350 | 700 |
| Small: 60 KB display, 10 KB thumbnail | 1.5 of each on average | 40 | 105 | 262 | 525 | 1,050 |
| Small: 60 KB display, 10 KB thumbnail | 2 of each on average | 54 | 140 | 350 | 700 | 1,400 |
| **Expected: 100 KB, 14 KB** | One display image | 38 | 100 | 250 | 500 | 1,000 |
| **Expected: 100 KB, 14 KB** | Display and thumbnail | 44 | 114 | 285 | 570 | 1,140 |
| **Expected: 100 KB, 14 KB** | 1.5 of each on average | 66 | 171 | 428 | 855 | 1,710 |
| **Expected: 100 KB, 14 KB** | 2 of each on average | 88 | 228 | 570 | 1,140 | 2,280 |
| Large: 150 KB, 18 KB | One display image | 58 | 150 | 375 | 750 | 1,500 |
| Large: 150 KB, 18 KB | Display and thumbnail | 65 | 168 | 420 | 840 | 1,680 |
| Large: 150 KB, 18 KB | 1.5 of each on average | 97 | 252 | 630 | 1,260 | 2,520 |
| Large: 150 KB, 18 KB | 2 of each on average | 129 | 336 | 840 | 1,680 | 3,360 |

| Kind of size | How it relates to the table |
|---|---|
| In the bundle, and installed | The table, plus a few percent for file blocks on disk |
| Download | About the same. WebP is already compressed, so App Store compression gains almost nothing |
| Manifest | About 1.4 KB per illustration as readable JSON: 1.4 MB for 1,000 |
| Decoded in memory | Width × height × 4 bytes: 3.1 MB for 1,024 × 768, up to 4.2 MB square; a thumbnail is up to 0.26 MB |
| Cache of 400 thumbnails | Up to 105 MB, so CC-003 needs a byte limit. 32 MB holds about 160 at 4:3 |
| Temporary, while producing | Masters at roughly 2.5–4 MB each: 2.5–4 GB for 1,000, and more with rejected candidates. Outside Git |
| Temporary, while updating a download | Old and new pack together, so up to twice the pack |
| Git history | Grows by every approved revision, for good |

At 5,000 species with one illustration each, packs would grow from about 132 MB to about 700 MB.

## Delivery

| Option | For | Against | Verdict |
|---|---|---|---|
| Everything bundled | Always offline; simplest; no failures to handle | Size; every art update is an app update | First release |
| Bundled core, rest downloaded | Small app; art can be updated alone | New network feature, storage screen, recovery, privacy text | Later, if the size limit requires it |
| Region packs holding their own art | Divers download only where they dive | 555 species are in two or more regions, so files would be duplicated and removal gets risky | No |
| Separate illustration packs that don't overlap | No duplicates; each can be removed safely | Needs a rule for shared species | Best shape for downloads |

### First production release

Bundle everything, for a limited, chosen set of species: one adult illustration each, with
thumbnail. **At 384 species that adds about 44 MB; at 1,000, about 114 MB.** Update with the
app. Species without one keep their photo. This needs no network and no new service.

The owner sets the limit ([D-CC-11](../../coordination/DECISIONS.md)). Recommended: packs
of at most 250 MB in total, which leaves room for about 1,000 species at the expected size.

### Expansion beyond that

1. Keep every **thumbnail** bundled (5,000 species: about 70 MB), so lists are always complete offline.
2. Move **display images** into optional packs, each file in exactly one: `core` (bundled),
   `widespread` (species in two or more regions, 555 today) and one per region for the rest
   (3,230 Indo-Pacific, 668 Tropical Atlantic, 304 Pacific Coast, 9 Mediterranean). Split
   Indo-Pacific by group if it is too large. The 32 species in no region go in `core`.
3. A diver downloads before a trip. Without a pack, the photo or thumbnail shows; nothing else changes.

| Need | Rule |
|---|---|
| Shared assets | One file, one pack. Regions refer to species IDs, not files |
| Incremental updates | Compare asset ID and SHA-256; fetch only what changed |
| Removal | Any pack but `core`. Safe, because packs don't overlap |
| Version compatibility | `catalogue.minimumPackVersion` and `maximumPackVersion`; an incompatible pack is ignored, not deleted |
| Interrupted download | Download beside the old pack, check every SHA-256, then switch in one step. If anything fails, keep the old one |

**Apple's hosting.** On-Demand Resources is a
[legacy technology](https://developer.apple.com/forums/thread/807744) that is
[reported as deprecated in iOS 27](https://blakecrosley.com/blog/on-demand-resources-deprecated-background-assets),
and the system may purge its files, which would break offline use. The replacement,
Apple-hosted Background Assets, is reported to need iOS 26 or later, above today's iOS 18.
Read Apple's documentation again when this is built. No hosting was built or chosen in this pass.

## The pilot collection (measured in CC-004)

20 unapproved CX-005 pictures, in Debug builds only.

| Measured | |
|---|---:|
| Display images | 2.89 MB; average 144 KB, 44 KB (blacktip reef shark) to 287 KB (swimcrab) |
| Thumbnails | 0.30 MB; average 15 KB, 7 to 26 KB |
| Manifest | 35 KB, 1.7 KB each |
| Added to a Debug build | **3.23 MB**; 3.21 MB zipped, so a download shrinks by under 1% |
| Duplicate files | None |
| Decoded, calculated from dimensions | Display 2.5 MB on average, 3.5 MB at most; thumbnail 0.16 MB |

At the pilot's average of 160 KB for a display image and thumbnail, one per species:

| Estimated MB | 384 species | 1,000 | 2,500 | 5,000 | 10,000 |
|---|---:|---:|---:|---:|---:|
| Both sizes | 61 | 160 | 399 | 798 | 1,597 |
| Thumbnails only | 6 | 15 | 38 | 76 | 152 |

This agrees with Codex's estimate of 798.5 MB for 5,000, and is 40% above the 114 KB expected
above. So the 250 MB limit recommended in D-CC-11 holds about 1,400 species, given 28 MB of other
packs, and all 4,798 would add about 766 MB. Twenty detailed show species may not be typical.

**For CC-006:** quality 80 against 90 on this art; decode time and scrolling memory on an iPhone;
installed size of a Release build; whether display images need a download beyond about 1,400 species.
No app build was measured in CC-004, because it needs a Mac.

## To measure on the test collection

Real file sizes at quality 80 and 90; sharpness on a 3x iPhone; decode time and memory
while scrolling; edge quality on dark surfaces; installed size before and after.
