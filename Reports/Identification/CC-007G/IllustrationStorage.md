# Illustration storage

Generated 2026-12-29 by `python3 Tools/PilotIllustrations/import_pilot.py --report Reports/Identification/CC-007G`. Counted from species IDs and the files on disk.

Sizes are bytes in the files, in millions (MB). A phone rounds each file up to its block size, and the App Store compresses nothing here, because WebP is already compressed.

## Measured

|  | Files | Size |
|---|---|---|
| Pilots, display | 20 | 2.9 MB |
| Pilots, thumbnails | 20 | 0.3 MB |
| New candidates, display | 458 | 54.5 MB |
| New candidates, thumbnails | 458 | 5.5 MB |
| Two manifests | 2 | 757 KB |
| **The whole Debug folder** | 958 | **64.0 MB** |
| Release and Internal, unapproved | 0 | 0 |
| Release and Internal, approved | 0 | 0 |
| Merged but in no build (superseded or not authorised) | 200 | 13.1 MB |

| Per picture | Mean | Median | Largest |
|---|---|---|---|
| Display | 120 KB | 124 KB | 287 KB |
| Thumbnail | 12 KB | 12 KB | 26 KB |

### Largest pairs

| Number | Species | Display | Thumbnail |
|---|---|---|---|
| 20 | Blunttooth swimcrab | 287 KB | 26 KB |
| 08 | Red Lionfish | 230 KB | 23 KB |
| 17 | Sandbird octopus | 230 KB | 23 KB |
| 011-11 | Ternate damsel | 220 KB | 18 KB |
| 030-02 | Speckled butterflyfish | 209 KB | 21 KB |
| 16 | Green Sea Turtle | 199 KB | 19 KB |
| 04 | Emperor angelfish | 192 KB | 21 KB |
| 029-23 | Bluelashed butterflyfish | 193 KB | 18 KB |
| 004-12 | Tail-eye cardinalfish | 193 KB | 18 KB |
| 09 | Spotfin frogfish | 190 KB | 18 KB |

### By Codex's anatomical group

| Group | Species | Total | Mean pair |
|---|---|---|---|
| reef | 158 | 22.5 MB | 142 KB |
| benthic | 93 | 10.2 MB | 110 KB |
| labroid | 60 | 8.0 MB | 133 KB |
| predator | 58 | 8.2 MB | 142 KB |
| ornate | 50 | 8.4 MB | 169 KB |
| moray | 17 | 1.1 MB | 62 KB |
| tang | 11 | 1.4 MB | 128 KB |
| shark | 9 | 0.5 MB | 52 KB |
| ray | 7 | 0.7 MB | 94 KB |
| horse | 3 | 0.4 MB | 134 KB |
| eel | 3 | 0.1 MB | 44 KB |
| deep | 1 | 0.1 MB | 121 KB |
| spiny | 1 | 0.3 MB | 253 KB |
| irregular | 1 | 0.2 MB | 208 KB |
| turtle | 1 | 0.2 MB | 217 KB |
| octopus | 1 | 0.3 MB | 253 KB |
| shrimp | 1 | 0.2 MB | 184 KB |
| holothurian | 1 | 0.1 MB | 149 KB |
| crab | 1 | 0.3 MB | 313 KB |
| pipe | 1 | 0.0 MB | 42 KB |

## Estimates, not measurements

One pair for each species at today's quality 90 and sizes, plus 1,576 bytes of manifest each. "If all like today's" uses the mean pair of 132 KB. The range uses a mean as low as today's lightest tenth (85 KB) or as high as the heaviest (171 KB), because the 478 drawn so far are mostly reef fish, and invertebrates, sharks and the rest may be simpler or busier.

| Species | If all like today's | Range | Thumbnails alone |
|---|---|---|---|
| 4,798 | 642.0 MB | 413.7 MB to 828.0 MB | 57.9 MB |
| 5,000 | 669.0 MB | 431.1 MB to 862.9 MB | 60.3 MB |
| 10,000 | 1,338.1 MB | 862.2 MB to 1,725.8 MB | 120.7 MB |

What to do about it: [options and a recommendation](IllustrationStorageOptions.md).
