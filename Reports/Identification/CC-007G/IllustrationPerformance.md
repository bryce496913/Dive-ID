# How fast the illustrations load, and what they keep in memory

CC-007G, 2026-12-29. 478 pictures. **No figure here is from an iPhone.** They come from a 4-core Linux computer, which runs the app's own loading code but can't run Apple's picture decoder.
What only a phone can tell is in the last table.

## In short

- Pictures are read when they come into view, off the main thread, one time each. Nothing loads at start but the two lists of pictures.
- Memory for decoded pictures never passes **32 MB**, however long the list. That holds for 478 species and for 4,798.
- A picture is never decoded larger than it is asked for, and rows use the small file.
- Searching reads no picture and doesn't wait for one.

## Measured here

| | Median | 95% within |
|---|---:|---:|
| Opening both lists of pictures (758 KB), once per start | 30 ms | 52 ms, the first time |
| Asking for a species without a picture | 0.003 ms | |
| A picture still in memory | 0.007 ms | |
| Decoding a thumbnail | 1.0 ms | 1.3 ms |
| Decoding a page picture | 12.0 ms | 16.4 ms |

The first three are from a Debug build of the app's code. Decoding was timed with Pillow, another decoder than the phone's: read it as a size of effort, not a prediction.
Reading a file and checking its checksum took 8 ms for a thumbnail and 73 ms for a page picture here. That says nothing about the phone, which has a fast built-in checksum: this computer uses a slow stand-in.

| Memory | |
|---|---:|
| One thumbnail, decoded | 139 KB on average, 224 KB at most |
| One page picture, decoded | 2.2 MB on average, 3.6 MB at most |
| All 478 thumbnails one after another | Levels off at 32.0 MB |
| All 478 page pictures one after another | Levels off at 29.9 MB |
| After the system warns of low memory | 0 |

So about 230 rows, or 14 species pages, are ready at once. The oldest go first and are read again when needed.

## By design, tested on Linux

| | |
|---|---|
| Twenty rows asking for one picture | One load |
| A row scrolled past | Its load is cancelled when nobody waits for it |
| A reused row | Shows only the picture of its own species: each answer is matched to its request |
| A row that has left the screen | Lets go of its picture. **New:** before, a long list could have kept every one, outside the limit |
| The gallery's pages | Only the open page and its neighbours hold anything. **New**, needed for 478 pages |
| A damaged file | Tried once, then the stand-in |
| An update with other pictures | A new revision is a new file with a new name, and memory starts empty. Nothing old can show |

## The whole catalogue

A made-up list for all 4,798 species is 7.6 MB and opens in 245 ms here in a Debug build, against 24 ms for the present one. It is read off the main thread, and the names appear without waiting for it. Memory for pictures stays 32 MB.
If that time matters on a phone, a more compact list is the first thing to try. It isn't worth doing for 478.

## Is anything needed now?

No. The limit of 32 MB, two sizes of file and the locked presentation stay. A 512 px file isn't needed on this evidence: it would spare the large first match one decode of a page picture.

## Only the phone can tell

| | Step |
|---|---|
| Time and memory to load all 956 files with Apple's decoder | [T87](../../../Docs/DEVICE_TESTING.md#phase-o-the-new-illustrations) |
| Smooth scrolling, no wrong picture in a fast scroll | T102, T103 |
| Search with pictures and without | T104 |
| Memory at Home, after scrolling, after twenty pages | T105 |
| Space on the phone | T106 |
