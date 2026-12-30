# Adding a set of new species

Research a set of species, check it against the catalogue, try it in a copy, and let it in only on the owner's word.

| File | |
|---|---|
| `expansion.py` | `facts`, `build`, `check`, `reports`, `trial`, `activate`, `deactivate`. Its opening lines say what each does |
| `staged.py` | What the catalogue tools read. **Empty until a set has an `Activation.json`.** Expansion1 has had one since 2026-12-30 (D-CC-78) |
| `rosters.py` | The tables of a set that isn't active yet |
| `reports.py` | The tables in the reports of each set's pass |
| `register.py` | Compares every name with WoRMS and OBIS, and writes `NameRegister.json` |
| `trial.py` | The whole import and rollback in a separate copy |
| `test_expansion.py`, `test_sets.py` | `python3 -m unittest discover -s Tools/Expansion -p 'test_*.py'` |

**Every command takes `--set`.** Without it, set 1.

A new set starts with a folder and an entry in `SETS`, in `expansion.py`.

| Set | Species | State |
|---|---|---|
| [Expansion1](../../Data/GlobalMarine/Expansion1) | 165: sea stars, sea anemones, hermit crabs, sharks, rays | Active as drafts |
| [Expansion2](../../Data/GlobalMarine/Expansion2) | 65: nudibranchs and mantis shrimps | **Staged, not active** ([plan](../../Reports/Identification/CC-007J/ActivationPlan.md)) |

In each folder, `Species.txt` and `Rejected.txt` are written by hand; everything else there is made.

## Changing a staged species

1. Edit its lines in `Species.txt`. The top of the file explains each letter. Say only what a source listed in its `s` line says, in your own words. Leave out what isn't known.
2. A new source also needs an entry in `Sources.json`.
3. ```bash
   python3 Tools/Expansion/expansion.py build
   ```
4. ```bash
   python3 Tools/Expansion/expansion.py check
   ```
5. ```bash
   python3 Tools/Expansion/expansion.py trial
   ```
   About a minute. It writes `Trial.json`, which a test compares with the records.
6. ```bash
   python3 Tools/Expansion/expansion.py reports
   ```

`facts` is needed only for a new species. It reads the pinned SeaLifeBase and FishBase tables, which `Tools/FishBaseIntake/fetch.py` downloads, and needs `pyarrow`.

## Why it is separate

- `DiveID/` is copied into every build, so staged species stay outside it.
- The decision names the exact records by their hash. Change one afterwards and publishing stops until the owner's decision covers it.
- **To take the set out again:** `expansion.py deactivate`, then the six commands of the plan below. `trial` does exactly that in a copy each time, and checks that the catalogue is then as it was.
- The records are drafts. Release shows only records a person has approved in a batch, so an activated set appears in Debug and Internal first.
- An ID rests on the source's number for the species, not on its name. A renamed species keeps it.

How to let a set in, and how to take it out: [set 1](../../Reports/Identification/CC-007I/ActivationPlan.md), [set 2](../../Reports/Identification/CC-007J/ActivationPlan.md). Each set has an `Activation.json` of its own, so one can go without the other.
