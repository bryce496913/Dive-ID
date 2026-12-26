"""Rebuild text-only planning outputs. Never write candidate images."""
import json

from prompts import DATA, REPORT, STYLES, build, load


def write(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n", encoding="utf8")


def package():
    folder = REPORT / "CX-003"
    for path in sorted((DATA / "Research").glob("*.json")):
        research = load(path)
        write(REPORT / "dry-runs" / path.name, build(research))
    research = load(DATA / "Research/ocellaris.json")
    write(REPORT / "dry-runs/revision.json", build(research, revision=load(DATA / "correction.json")))
    for concept in "ABCD":
        run = build(research, concept)
        write(folder / (concept + ".json"), run)
        name = f"{run['speciesID']}-illus-{run['variant']}-lateral-v1.png"
        write(folder / (concept + "-plan.json"), dict(
            assetID=run["assetID"], assetVersion=1, speciesID=run["speciesID"],
            scientificName=research["identity"]["acceptedName"], variant=run["variant"],
            view="lateral", depicts="adult", concept=concept, style=run["styleVersion"],
            state="blocked", reason=run["warnings"], approval=None, sha256=None,
            path=f"Data/SpeciesIllustrations/Candidates/cx-003/{concept.lower()}/{name}",
            promptFile=concept+".json", prompt=run["prompt"], provenance=dict(
                generatedBy=None, generatedDate=None, seed=None, inputImages=[],
                promptSHA256=run["promptSHA256"], termsURL=None)))


if __name__ == "__main__":
    package()
