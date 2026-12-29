# Speed and memory

2026-12-29, on a 4-core Linux machine. **An iPhone is slower, and none was measured.** The health report now gives its figures.

## Search, against CC-007G

Release build, each version run twice in turn, nothing else running:

| | CC-007G | CC-007H |
|---|---:|---:|
| First search after starting, everything built from nothing | 1.18 and 1.28 s | 1.28 and 1.31 s |
| Later searches, median | 28 and 28 ms | 27 and 28 ms |
| … 95% within | 94 and 93 ms | 92 and 93 ms |
| … longest | 105 and 115 ms | 109 and 120 ms |
| Memory added | 53 and 53 MB | 44 and 53 MB |
| Closest names after a tap in the visual builder, median | not measured again | 15 ms |

No real difference. The first search varies by more than the gap between the versions.

## Do the illustrations slow anything?

Debug build (only Debug has pictures, and it is several times slower than Release), 22 searches, three rounds, second and third shown. Each match's small picture is asked for, as in the app:

| | None | 20 pilots | All 512 |
|---|---:|---:|---:|
| Reading the lists of pictures at opening | 0 ms | 1 to 2 ms | 28 to 34 ms |
| First search | 3.5 and 2.5 s | 3.0 and 2.7 s | 3.2 and 2.7 s |
| Later searches, median | 203 and 166 ms | 214 and 175 ms | 173 and 169 ms |

- **The search takes the same time with and without them.** It doesn't know about pictures: the same descriptions give the same matches, order and labels (`testSearchFieldGuideAndRecordsAreTheSameWithIllustrationsAndWithout`).
- Decoding isn't in these numbers, because Linux has no Apple decoder.
- Half of the 50 pictures asked for came from memory; none was read twice.
- A list for all 4,798 species would open in about 0.7 s in Debug, away from the main thread. Worth a look before the count passes about 2,000.

## Rules that hold

At most 32 MB of pictures in memory. Lists use the small file only. Opening decodes no picture. A row that scrolls away stops its request. Nothing uses a network. Each has a test.
