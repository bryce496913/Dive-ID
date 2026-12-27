# Asset contract validator

Checks species illustration records and manifests against the
[asset contract](../../Docs/assets/ASSET_CONTRACT.md). Python 3 only; no packages, no
network, and it never changes a file. Claude Code owns this folder; Codex runs it and asks
for changes with a request.

```bash
python3 Tools/AssetContract/contract.py records [DIR] [--files DIR] [--state pending_approval]
python3 Tools/AssetContract/contract.py manifest FILE [--files DIR] [--production --records DIR]
python3 Tools/AssetContract/contract.py integration FILE
python3 -m unittest discover -s Tools/AssetContract -p 'test_*.py'
```

Errors exit with status 1. Warnings, such as a species renamed since its record was written, don't.

| Checked | Where |
|---|---|
| Schema, required and unknown fields, schema version, formats, size limits, path characters | All |
| Species exists; asset ID and file names follow from the attributes; no duplicate assets | Records, manifest |
| Variant combinations; link to the catalogue's variant; known regions; one adult primary | Records, manifest |
| Dimensions, thumbnail shape, presentation group, alternative text | Records from `pending_approval`, manifest |
| State history: allowed steps, who took them, reasons, dates, revision numbers | Records |
| Evidence, passed checks, master size, no photo given to the generator, approval matches | Records from `pending_approval` |
| Files exist, are whole WebP files with transparency, and match their size and SHA-256 | With `--files` |
| No unlisted files | Manifest with `--files` |
| Catalogue version and one major style version | Manifest |
| Every entry approved on these exact bytes, and nothing marked `example` | Manifest with `--production` |

It reads WebP headers only. It doesn't decode pictures, check margins or halos, or judge anatomy.

- `schemas/`: JSON Schema 2020-12. `contract.py` reads the keywords they use and refuses
  any other. Where the `jsonschema` package is installed, a test compares the two.
- `examples/`: valid documents for real species: a reef fish, a juvenile and adult pair, two
  colour phases, a ray, a seahorse, a lobster, and an octopus with no illustration. The
  species are real; the images, hashes, sources and approvals are not.
- `fixtures/`: invalid cases, each with the message it must produce.

All are marked `"purpose": "example"`, which the production check refuses.

## Native master exceptions

See [section 6](../../Docs/assets/ASSET_CONTRACT.md#native-resolution-exceptions).
Keep masters native. Below 2048 px the original dimensions and digest in
provenance.nativeSource must match both the master and nativeException.native.
The non-upscaled declaration is mandatory for this route. Review the
archived source yourself, including any edits. The validator compares
metadata and rejects declared enlargement. It cannot infer undisclosed
processing from a checksum or authenticate a person's identity.

Keep the owner's decision JSON in Data/CatalogReview/IllustrationBatches.
The record's nativeException is the same JSON object. A file pointer alone
cannot substitute for the decision, device observations or detail findings.
Validate it before requesting separate final approval. Generate that
fingerprint from approval_fingerprint(asset, revision) on the record.
The runtime-only comparison is internal to validated production checks.
Do not put the decision or its evidence in the app. No migration is needed
for existing preferred-size records or manifests.
