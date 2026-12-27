# Processing illustration candidates

[Contract 1.0](ASSET_CONTRACT.md) remains authoritative. The [pilot evidence](../../Reports/IllustrationReview/CX-006/) is for review only. There is no integration command or automatic signing step.

## From a clean checkout

Run from the repository root. Measured on Linux with Python 3.12.14, Pillow 13.0.0 (WebP 1.6.0, LittleCMS 2.19), NumPy 2.3.5, SciPy 1.17.0 and DejaVu Sans for reports. Install those Python packages in a virtual environment. Use the same codec builds for byte comparisons. Staging needs a filesystem supporting hard links.

```sh
P=Tools/SpeciesIllustrations
python3 -B "$P/process.py" inspect --ids 08
python3 -B "$P/process.py" process --ids 03 05 08 15 --dry-run
python3 -B "$P/process.py" process --ids 08 --only thumbnail
python3 -B "$P/process.py" validate --ids 08
# To reproduce the full study in isolation
R=$(mktemp -d)
python3 -B "$P/process.py" process --out "$R/candidates" --profiles current contract medium compact > "$R/processing.jsonl"
python3 -B "$P/process.py" process --out "$R/candidates" --profiles frame thumb > "$R/trials.jsonl"
python3 -B "$P/process.py" process --out "$R/candidates" --profiles fine lossless --ids 02 03 05 08 12 14 18 > "$R/detail.jsonl"
python3 -B "$P/process.py" validate --out "$R/candidates" --profiles current contract medium compact frame thumb
python3 -B "$P/process.py" validate --out "$R/candidates" --profiles fine lossless --ids 02 03 05 08 12 14 18
python3 -B "$P/processing_report.py" --root "$R"
```

Omit the output override to validate checked-in candidates. Default profile is contract. Use --only display or --profiles medium --only medium for one rendition. Inspect and dry runs check the sources and list planned outputs without writing. Validate checks existing files. Each mode emits one JSON line per subject. A nonempty errors list fails the command after independent records finish. Review issues and holds separately even on exit zero. The report builder expects one complete pilot run per profile, refreshes summaries and sheets and rejects competing revisions. Use a fresh root for new experiments. JSONL is the batch report for arbitrary selections.

## Source and provenance

The pilot adapter joins CX-005, CX-005A and the explicit 08 r3 correction. [Pilot pins](../../Tools/SpeciesIllustrations/pilot-sources.json) bind each complete source object including legacy packets, review notes and hashes. Keep these frozen. Historical CX-005 export code retains its thumbnail refit and quality fallback for reproducibility. New work uses process.py, the existing catalogue resolver, group rules, presentation measurements and CC-002 WebP validator. Historical proofs verify the source packs independently of the live Debug selection. Run the illustration tests and import check to verify Debug separately.

For other batches supply --records with a JSON array shaped like inspection.source in processing.jsonl. Use unique id, speciesId, scientificName, commonName, variant, group, view, assetID, positive revision, style, review, master, nativeSHA256, generation, generationSHA256, origin and originSHA256. Paths are relative to the repository. assetID is illus:<speciesId>:<variant>:<view>. Use only one revision per asset in a batch. The generation JSON must bind speciesId, variant, view, group, revision, native.sha256, styleVersion and prompt. Supply promptSHA256 when available. Origin records identify the tool or exact reused master. For current comparison also supply current.display and current.thumbnail with path and sha256. Keep human decisions in the independent review workflow. Use an explicit selected batch, never directory discovery for inputs.

## Configuration and safeguards

[processing.json](../../Tools/SpeciesIllustrations/processing.json) version 1 records finalized dimensions and caps alongside provisional settings. Format is single-frame 8-bit RGBA PNG to transparent WebP. No enlarging, sharpening, background removal or changes to source pixels on disk. Native longest edge below 2048 triggers individual review. Display 1024 with shortest edge at least 256, thumbnail 256 with proportional rounding. Average targets 100000 and 14000 bytes, hard limits 300000 and 40000. No individual exception has been granted.

Profile | Settings and purpose
---|---
current | Check historical selected file hashes only
contract | q90 method 4, trial padding 4.5% of final long edge
frame | 3.5% padding at q90
thumb | q85 thumbnail only
medium | 512 q90 independent experiment
compact / fine / lossless | q80 / q95 / lossless same framing as contract

* Validate PNG ICC, sRGB, gamma and chromaticity before resizing. Convert RGB ICC via LittleCMS, keeping alpha. Ambiguous tags, unsupported profiles and incomplete declarations fail closed. If a conversion changes a channel by more than two levels, process saves a hashed neutral proof under colour, original left and converted right. Untagged input needs a verified colourSpecification object with space sRGB and evidence identifying the applicable vendor specification. Operators must check that evidence. Otherwise keep RGB numbers unchanged before resampling, flag unknown, and seek provenance or a documented replacement. Never assume an export tag proves the master.
* Alpha bounds are half-open at 1, 8 and 128. Report left/top/right/bottom, fractional occupancy and pixel center offset. Test margins against 3–6% of the long edge at 1. Count border samples, eight-connected components, enclosed zeros, alpha 1–7 and near-black/white faint samples. These are inspection signals. Look for clipping, missed antennae, matte and true holes over all plates before requesting any edit. Crop only zero-alpha exterior, pad symmetrically around all remaining pixels and preserve aspect. Resize independently in premultiplied alpha with Lanczos. Raster reduction can lose faint samples. Require exact alpha across encoding and check reopened dimensions, bytes and SHA-256.
* Staging uses profile/id/processing-ID-prefix with a full SHA-256 in record.json. It binds source, effective settings, engine, Pillow, WebP and rendition. Bump the engine for processing or dependency changes, version configuration updates and add new named trials after device review. Never edit a reviewed record. Rerun the same command after interruption. Complete files are checked and reused, missing files reconstructed, conflicting bytes rejected. Timestamps and timing logs vary. Preserve each historical processing root. Rollback means reselecting an exact previously approved digest and its original sign-off via the contract workflow. No pilot is approved.
* Check source holds, output issues, diagnostic art, paired shape, visual fit, device results, accessibility and scientific review before a separate production submission. Candidate records always have null approval and false eligibility. Any changed pixels require fresh review and the release contract's revision and validation process.

## Owner decisions after the CX-006 study

[D-CX-04](../../coordination/DECISIONS.md) sets the default q90 candidate,
conditional q80 and experimental-only 512 roles in
[review_policy.json](../../Tools/SpeciesIllustrations/review_policy.json).
This review policy is separate from the immutable encoding recipe.
Run process.py validate --profiles current contract compact medium to
reassess the existing outputs. Inspect nativeReview, usage, presentationGroup
and issues. historicalIssues retains the original rule results. The landscape
override applies only to the listed adult lateral asset. The original
anatomical group and archived measurements stay intact.

2048 px is preferred. Queue 1536–2047 px for individual exception review.
Inspect smaller sources separately. Require a native detail check against
diagnostic anatomy, the exact device evidence and an explicit owner decision
bound to the original revision and digest. Follow the
[shared exception procedure](ASSET_CONTRACT.md#native-resolution-exceptions).
CX-006 staging always flags sub-2048 sources. Only the production record
validator can accept an exact reviewed exception. No exception overrides
colour, science, accessibility or final human approval.
