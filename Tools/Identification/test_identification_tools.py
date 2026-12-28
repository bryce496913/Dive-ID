"""Tests for the trait audit, the enrichment queue and the trait evidence check."""
import copy
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit_traits as audit  # noqa: E402
import trait_evidence as evidence  # noqa: E402

HERE = Path(__file__).resolve().parent


def record(number=1, **fields):
    base = {"id": f"00000000-0000-0000-0000-{number:012d}", "commonName": f"Fish {number}", "scientificName": f"Testus {number}", "aliases": [], "categories": ["fish"], "colors": [], "markings": [],
            "bodyShapes": [], "habitats": [], "behaviors": [], "regions": ["pacific"], "subregions": [], "maximumSizeCentimeters": None, "minimumDepthMeters": None, "maximumDepthMeters": None,
            "summary": f"Summary {number}.", "distinguishingFeatures": [], "typicalHabitat": "", "geographicRange": "", "regionalOccurrence": "unknown", "appearanceVariants": [], "similarSpecies": [],
            "taxonomy": {"family": "Testidae"}, "tailShape": None, "mouthAndHeadShape": [], "finAndSpineClues": []}
    return {**base, **fields}


def run(records, failures=()):
    return audit.audit(records, {"causes": {}, "failures": list(failures)}, "test:1")


class AuditTests(unittest.TestCase):
    def test_repeated_fields_and_ray_counts_are_not_features(self):
        has = audit.coverage(record(distinguishingFeatures=["Colours: blue.", "Dorsal fin: 9 spines, 10 soft rays."], finAndSpineClues=["Dorsal fin: 9 spines, 10 soft rays"]))
        self.assertFalse(has["distinguishing"] or has["diagnostic_anatomy"] or has["fin_characteristics"])
        self.assertEqual(audit.completeness(has), "generic_only")

    def test_placed_traits_count_only_when_placed(self):
        self.assertFalse(audit.coverage(record(markings=["spots"]))["pattern_located"])
        has = audit.coverage(record(markings=["spots"], distinguishingFeatures=["Black spot on the tail.", "Yellow tail."]))
        self.assertTrue(has["pattern_located"] and has["tail_colour"])

    def test_several_colours_have_no_known_main_one(self):
        self.assertFalse(audit.coverage(record(colors=["black", "white"]))["primary_colour"])
        self.assertTrue(audit.coverage(record(colors=["black"]))["primary_colour"])

    def test_a_cross_section_is_not_a_contradiction(self):
        report, _ = run([record(bodyShapes=["round", "serpentine"])])
        self.assertEqual((report["contradictory"], report["crossSectionAmongShapes"]), ([], 1))

    def test_contradictions(self):
        self.assertEqual(len(audit.contradictions(record(minimumDepthMeters=30, maximumDepthMeters=10))), 1)
        self.assertEqual(len(audit.contradictions(record(colors=["blue"], distinguishingFeatures=["White tail."]))), 1)
        self.assertEqual(audit.contradictions(record(colors=["red"], distinguishingFeatures=["Pink tail."])), [], "pink is stored as red")
        self.assertEqual(audit.contradictions(record(distinguishingFeatures=["White tail."])), [], "no colour list to disagree with")

    def test_damaged_text(self):
        self.assertTrue(audit.damaged_text(record(distinguishingFeatures=["Mimics a dead."])))
        self.assertFalse(audit.damaged_text(record(distinguishingFeatures=["Mimics a dead leaf."])))

    def test_identical_relatives_are_found_and_strangers_are_not(self):
        look = {"colors": ["blue"], "markings": ["spots"], "bodyShapes": ["torpedo"]}
        report, _ = run([record(1, **look), record(2, **look), record(3, **look, taxonomy={"family": "Otheridae"}), record(4), record(5)])
        self.assertEqual(report["sameRecordedAppearance"], [[record(1)["id"], record(2)["id"]]])

    def test_queue_puts_failed_searches_first_and_never_supplies_a_value(self):
        failure = {"case": "x", "cause": "missing_data", "speciesIDs": [record(2)["id"]], "note": "No colours.", "wanted": [{"trait": "fin_colour", "wanted": "Each fin."}]}
        _, queue = run([record(1, aliases=["a"] * 6, habitats=["reef"]), record(2)], [failure])
        self.assertEqual([q["speciesID"] for q in queue["species"]], [record(2)["id"], record(1)["id"]])
        self.assertIn("fin_colour", [w["trait"] for w in queue["species"][0]["wantedTraits"]])
        self.assertTrue(all(set(w) == {"trait", "wanted"} for q in queue["species"] for w in q["wantedTraits"]))

    def test_guided_sessions_ask_for_research_and_are_counted_apart(self):
        failure = {"case": "dev-1", "cause": "incorrect_data", "speciesIDs": [record(2)["id"]], "note": "The tail differs.", "wanted": [{"trait": "tail_colour", "wanted": "Its colour."}]}
        report, queue = audit.audit([record(1), record(2)], {"causes": {}, "failures": [], "guided": [failure]}, "test:1")
        first = queue["species"][0]
        self.assertEqual(first["speciesID"], record(2)["id"])
        self.assertIn("Guided session dev-1 failed on its data: The tail differs.", first["reasons"])
        self.assertEqual(report["searchFailures"]["cases"], 0)

    def test_ambiguous_failures_ask_for_nothing(self):
        failure = {"case": "x", "cause": "ambiguity", "speciesIDs": [record(1)["id"]], "note": "Both fit."}
        _, queue = run([record(1)], [failure])
        self.assertFalse(any("Development search" in r for r in queue["species"][0]["reasons"]))

    def test_unknown_species_in_the_failure_list_is_refused(self):
        with self.assertRaises(SystemExit):
            run([record(1)], [{"case": "x", "cause": "missing_data", "speciesIDs": ["nope"], "note": ""}])

    def test_committed_reports_are_current(self):
        catalogue, failures = json.loads(audit.CATALOGUE.read_text()), json.loads(audit.FAILURES.read_text())
        report, queue = audit.audit(catalogue, failures, f"global:{json.loads(audit.MANIFEST.read_text())['packVersion']}", json.loads(audit.ENRICHMENT.read_text())["species"])
        self.assertEqual(audit.OUT_JSON.read_text(), audit.dump(report))
        self.assertEqual(audit.QUEUE.read_text(), audit.dump(queue))
        self.assertEqual(audit.OUT_MD.read_text(), audit.markdown(report, queue, failures))
        self.assertTrue({f["cause"] for f in failures["failures"]} <= set(failures["causes"]))

    def test_every_wanted_trait_is_one_the_evidence_format_takes(self):
        allowed = set(evidence.SCHEMA["$defs"]["trait"]["properties"]["trait"]["enum"])
        queue = json.loads(audit.QUEUE.read_text())
        self.assertEqual({w["trait"] for q in queue["species"] for w in q["wantedTraits"]} - allowed, set())

    def test_check_split_cases_are_never_listed(self):
        fixture = json.loads((audit.REPO / "DiveIDTests/Fixtures/DiverDescriptions.v1.json").read_text())
        check = {c["id"] for c in fixture["cases"] if c["split"] == "check"}
        self.assertEqual({f["case"] for f in json.loads(audit.FAILURES.read_text())["failures"]} & check, set())


class EvidenceTests(unittest.TestCase):
    def setUp(self):
        self.example = json.loads((HERE / "trait-evidence.example.json").read_text())
        self.names = {self.example["speciesID"]: self.example["scientificName"]}

    def errors(self, change=lambda e: None):
        value = copy.deepcopy(self.example)
        change(value)
        return evidence.errors(value, self.names)

    def test_example_is_valid_against_the_real_catalogue(self):
        names = {r["id"]: r["scientificName"] for r in json.loads(evidence.CATALOGUE.read_text())}
        self.assertEqual(evidence.errors(self.example, names), [])

    def test_wrong_species(self):
        self.assertTrue(self.errors(lambda e: e.update(scientificName="Gomphosus caeruleus")))
        self.assertTrue(self.errors(lambda e: e.update(speciesID="00000000-0000-0000-0000-00000000ffff")))

    def test_a_value_needs_a_source(self):
        self.assertTrue(self.errors(lambda e: e["traits"][0].update(sources=[])))
        self.assertTrue(self.errors(lambda e: e["traits"][0].pop("conflicts")))
        self.assertTrue(self.errors(lambda e: e["traits"][0].update(trait="vibe")))

    def test_high_confidence_needs_two_sources(self):
        self.assertTrue(self.errors(lambda e: e["traits"][0].update(confidence="high")))

        def two(e):
            e["traits"][0]["confidence"] = "high"
            e["traits"][0]["sources"].append({**e["traits"][0]["sources"][0], "citation": "Another author, 1999"})
        self.assertEqual(self.errors(two), [])

    def test_only_a_named_human_accepts(self):
        def accept(name, date="2026-12-28"):
            return lambda e: e["traits"][0]["review"].update(status="accepted", reviewer=name, date=date)
        self.assertEqual(self.errors(accept("Bryce")), [])
        for change in (accept("Codex"), accept("Claude Code"), accept(None), accept("Bryce", None)):
            self.assertTrue(self.errors(change))
        self.assertTrue(self.errors(lambda e: e["traits"][1]["review"].update(status="accepted", reviewer="Bryce", date="2026-12-28")), "nothing to accept")
        self.assertTrue(self.errors(lambda e: e["traits"][0]["review"].update(reviewer="Bryce")), "unreviewed")


if __name__ == "__main__":
    unittest.main()
