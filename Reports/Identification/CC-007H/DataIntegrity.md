# Your dives and sightings

2026-12-29. Checked with tests on Linux, on made-up data. No real log was opened.

| Situation | What happens | Checked by |
|---|---|---|
| Save, edit, move, close, reopen | Kept | `DiveLogTests`, `SavedIdentificationCompatibilityTests` |
| The app stops while saving | The old file stays whole: a new one replaces it in a single step | `DiveLogTests` |
| Older files (versions 1 and 2) | Read, and brought forward | The same |
| **A damaged file** | Nothing is overwritten. You may start a new log; the damaged one is kept beside it as `….damaged-1.json` | `testADamagedLogIsPutAsideWholeAndABackupCanThenBeImported` (new) |
| **A file from a newer app** | "Update the app". It can't be set aside or changed | `testAReadableOrNewerLogIsNeverPutAside` (new) |
| Importing a backup twice | Nothing is doubled | Import tests |
| A cut-off, partial or foreign backup | Refused whole, before anything is written | Import tests |
| **Removing a sighting with details** | Asks first (new) | `DiveLogScreenTests` |
| **Trying again after a failure** | Never removes or doubles anything (two faults fixed) | `DiveLogScreenTests` |
| Deleting a dive | Asks, and offers to keep its sightings | `DiveLogTests` |
| Pictures of species | Never written to a sighting, a photo or an export. A species ID is the only link | `PilotIllustrationTests` |

**The file format hasn't changed.** This version reads your present log, and the version before it can read a log this one has written. No data is migrated.

Still open: how iOS behaves when the phone is full or locked while saving. The code handles a refused write, but only a phone can show it. Export your log before testing; the plan says when.
