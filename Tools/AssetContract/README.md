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
