# CX-006 · Offline processing review

All 20 selected masters ingested, including 08 r3. All produced 1024 displays, 256 thumbnails and experimental 512 files. All 188 generated WebPs validated against their records. Ten q90 pairs clear the derived checks. **Zero are release eligible.** All require human, colour, scientific and device review. No artwork or app replacement.

[Individual files and measurements](pilot.md) · [Thumbnail margins](margins.md) · [Source checks, identity, scientific concerns, holds and hashes](processing.jsonl) · [All trials](candidates/) · [Commands and configuration](../../../Docs/assets/IMAGE_PROCESSING.md)

## Inspect the actual renders

[Display comparison](display.png) · [Thumbnail comparison](thumbnail.png) · [Black, dark plates, app gradient and white](alpha.png) · [Thumbnail detail](small-detail.png) · [Resolution](resolution.png)

![Same-source q80, q90, q95 and lossless detail](compression.png)

The baseline is the selected CX-005 set with CX-005A lionfish r3. The vertical plate runs from #5A4870 to #4A3A60. Open sheets at full size. Compare the surgeonfish eye and dark border, idol filament, mandarin dorsal markings, lionfish membrane, shark tip and shading, ray tail and prawn antennae. These are offline previews.

## What needs review

* All 20 masters lack ICC, sRGB, gamma and chromaticity evidence. No documented source specification was verified. No managed colour change was warranted. Obtain generation specifications or verified originals before approval. Recheck diagnostic hues against trusted evidence. Unknown provenance remains a hold even if the colours look right.
* All have transparent areas, faint samples, disconnected pixels, enclosed transparent regions and potential pale/dark matte samples. 18 touch a canvas edge at alpha ≥1 (all except 02 and 07), zero have opaque border samples. These signals cannot distinguish noise from anatomy. No automatic cleanup or artistic correction is justified by the counts alone. Inspect 03, 08, 14, 17 and 18 in particular. No confirmed new anatomy error from processing.
* All q90 displays meet the strict margin range. Thumbnail exceptions increase from 05, 07 and 19 to nine with direct resizing. Faint extremities can disappear before encoding. 01 now measures 16/13/14/16 instead of 14/12/12/15 px. The 3.5% trial trades one set of nine exceptions for another. q85 changes bytes without fixing the geometry. 09 fails the irregular group's square ratio on both files while the pilot importer treats it as landscape. Resolve classification before reframing. Keep the existing exports.
* Preserve the [CX-005B trials](../CX-005B/) and wait for CC-004A. Compare real 64 pt rows, 96 pt spotlight and 361 pt pages at 2×/3×, larger text and normal brightness. Check 02 and 12 dark edges, 03 filament, 14 tail, 18 antennae, 08 r3 membranes and 05/15 positioning. Compare row height and on-demand 512 decoding before bundling any intermediate. Verify iOS decoding, halo, colour and contrast. Record decisions, then revise only affected files and repeat review.

## Owner decision on native resolution

Only 11–13 meet 2048. Under option A (existing rule) all other 17 require higher-native replacements before release. All current masters can feed the requested candidates. None were upscaled. Device demand before fit and padding is up to 192 px for 64 pt rows, 288 for 96 pt and 1083 for 361 pt at 3×. A 1024 display can itself limit future zoom.

[Same-source crops](resolution.png) reduce each 2172 original to 2048 or 1536 and then 1024. Major outlines and markings remain comparable at display size. This cannot test detail never captured by the generator, or prove that native 1536 preserves delicate anatomy. Existing native outputs vary from 1371 to 2172. Cross-species comparisons are uncontrolled.

**Recommend C**, prefer 2048 with individually reviewed exceptions after device and detail checks. Consider 1536–2047 for review first and retain a separate hold on 14 at 1371. B, lowering the floor for everyone, risks losing zoom detail. D, requiring more only for detailed subjects, needs a validated anatomy classification. Use fine anatomy to prioritize review under C. Keep A until an explicit contract decision.

## Compression evidence

Seven matched subjects, mean encoded bytes and mean per-image RGB RMSE in 8-bit levels against uncompressed resized tiles composited over #777777. Lower error means closer pixels. Exact decoded alpha matched pre-encode alpha throughout.

Setting | Display bytes | Display error | Thumbnail bytes | Thumbnail error
---|---:|---:|---:|---:
q80 | 94187 | 3.654 | 10994 | 5.991
q90 | 125880 | 2.857 | 13536 | 5.384
q95 | 154890 | 2.539 | 15761 | 5.126
Lossless | 382001 | 0 | 31484 | 0

Retain q90 as quality candidate. q95 buys a small improvement for 23% more display storage on this subset. Lossless exceeds the display cap on average. q80 is the reduced-storage candidate pending close review of the coloured borders, eyes and narrow bands. At row scale the thinnest structures remain difficult at every quality. Pixel error alone cannot establish identification fidelity.

## Capacity and time

[All byte statistics](storage.json) · [Timed runs](performance.json). Decimal units. Masters total 40,922,861 bytes archived separately. q90 displays total 2,834,046 bytes and thumbnails 290,588. Their means of 141,702 and 14,529 exceed provisional targets, though all fit hard caps. Medians 125,623 and 12,657. Smallest pair components are 12 at 43,124 and 6,776, largest 20 at 280,920 and 25,780. Medium adds 845,112 bytes. Estimated decoded RGBA for all 20 q90 displays is 50,507,776 bytes, thumbnails 3,155,968 and medium 12,630,016, excluding caches and buffers.

Projected MB using pilot means and one pair per subject, excluding package overhead, variants and historical revisions.

Species | Archive only | Current | q90 | q80 | q90 + 512
---|---:|---:|---:|---:|---:
384 | 785.7 | 61.373 | 59.993 | 45.421 | 76.219
1000 | 2046.1 | 159.826 | 156.232 | 118.284 | 198.487
2500 | 5115.4 | 399.565 | 390.579 | 295.711 | 496.218
5000 | 10230.7 | 799.131 | 781.159 | 591.421 | 992.437
10000 | 20461.4 | 1598.262 | 1562.317 | 1182.842 | 1984.873

Primary fresh Linux run including inspection, baseline verification, q90, q80 and 512 took 26.63 s for 100 files, 0.75 subjects/s or 3.75 files/s. Peak child RSS 213340 KiB. Measured by monotonic wall clock and getrusage. Additional trials overlapped, so do not add their wall times. These measurements do not predict iPhone performance.
