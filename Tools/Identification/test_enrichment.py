"""Tests for reading descriptions, building the search's evidence file and checking it."""
import argparse
import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit_traits as audit  # noqa: E402
import describe  # noqa: E402
import enrich  # noqa: E402
import wikipedia  # noqa: E402

HERE = Path(__file__).resolve().parent
ID = "00000000-0000-0000-0000-0000000000{:02d}"


def said(text, field="morphdat"):
    """What the reader finds, in the words `enrich.py show` uses."""
    return {enrich.in_words(row) for row in enrich.stated({field: text})[0]}


def colour(colours, region="body", form="main", basis="stated", **more):
    return {"kind": "colour", "colours": colours, "region": region, "form": form, "basis": basis, "evidence": [{"field": "species.Comments", "span": [0, 5]}], **more}


def pattern(kind="stripes", form="main", **more):
    return {"kind": "pattern", "pattern": kind, "form": form, "basis": "stated", "evidence": [{"field": "species.Comments", "span": [0, 5]}], **more}


def record(number=1, name=None, **fields):
    return {"id": ID.format(number), "commonName": f"Fish {number}", "scientificName": name or f"Testus fish{number}", "aliases": [], "categories": ["fish"], "colors": [], "markings": [], "bodyShapes": [], "habitats": [],
            "behaviors": [], "regions": ["pacific"], "subregions": [], "maximumSizeCentimeters": 20, "minimumDepthMeters": 1, "maximumDepthMeters": 20, "summary": "", "distinguishingFeatures": [], "typicalHabitat": "",
            "geographicRange": "", "regionalOccurrence": "unknown", "appearanceVariants": [], "similarSpecies": [], "taxonomy": {"family": "Testidae"}, "tailShape": None, "mouthAndHeadShape": [], "finAndSpineClues": [],
            "dataSources": [{"stableSourceID": f"FishBase:SpecCode:{number}"}], **fields}


class ReadingTests(unittest.TestCase):
    def test_a_colour_stays_on_its_part(self):
        found = said("Body blue; caudal fin yellow.")
        self.assertIn("body: blue", found)
        self.assertIn("tail: yellow", found)
        self.assertFalse(any("body" in x and "yellow" in x for x in found))

    def test_a_spot_on_the_tail_is_not_a_coloured_tail(self):
        found = said("A black spot on caudal fin base.")
        self.assertTrue(any("black spots on tail" in x for x in found), found)
        self.assertFalse(any(x.startswith("tail") for x in found), found)

    def test_an_edge_is_not_the_whole_fin(self):
        self.assertEqual({x for x in said("Dorsal fin with a white margin.") if "white" in x}, {"dorsalFin edge: white"})

    def test_direction_is_stored_only_when_stated(self):
        self.assertTrue(any("vertical black stripes" in x for x in said("Body with five vertical black bars.")))
        for text in ("Body with five black bands.", "Body with five black lines."):
            self.assertFalse(any(d in x for x in said(text) for d in ("vertical", "horizontal")), text)

    def test_counts_are_kept(self):
        self.assertTrue(any(x.startswith("5 ") for x in said("Body with five vertical black bars.")))
        self.assertTrue(any(x.startswith("6-8 ") for x in said("Side with 6-8 dark bars.")))

    def test_a_form_keeps_its_own_look(self):
        found = said("Juveniles are yellow with black spots, while adults are brown.")
        self.assertIn("[juvenile] body: yellow", found)
        self.assertIn("body: brown", found)
        self.assertNotIn("body: yellow", found)

    def test_what_is_denied_is_not_recorded(self):
        for text in ("Body without spots.", "No black bars on the body.", "Distinguished by the absence of vertically oriented bars on the caudal fin.", "Distinguished by the absence of a horn on the forehead."):
            self.assertEqual({x for x in said(text) if "spots" in x or "stripes" in x or "horn" in x}, set(), text)

    def test_a_short_fin_ray_is_no_streamer_and_a_lip_bump_no_horn(self):
        self.assertIn("feature: streamer", said("Second dorsal-fin spine filamentous and very long."))
        for text in ("Fifth caudal ray slightly prolonged as filaments.", "Dorsal spine tips forming short filaments.", "Bony protuberance above upper lip."):
            self.assertFalse({"feature: streamer", "feature: horns"} & said(text), text)

    def test_colours_after_death_and_of_other_things_are_left_out(self):
        self.assertEqual(said("In alcohol, body brown."), set())

    def test_the_place_in_the_text_is_kept(self):
        text = "Body blue. Tail bright yellow."
        for row in enrich.stated({"morphdat": text})[0]:
            start, end = row["evidence"][0]["span"]
            self.assertIn(row["colours"][0], text[start:end].lower())


class ArticleTests(unittest.TestCase):
    NAMES = {"Zanclus cornutus": 1, "Heniochus acuminatus": 2}

    def test_the_subject_is_named_before_the_verb(self):
        self.assertEqual(wikipedia.subject("Moorish idol", "The Moorish idol (Zanclus cornutus) is a marine fish.", self.NAMES), "Zanclus cornutus")

    def test_an_article_that_only_mentions_a_species_is_not_about_it(self):
        self.assertIsNone(wikipedia.subject("Some worm", "Some worm is a parasite that infects Zanclus cornutus.", self.NAMES))


class ResolvingTests(unittest.TestCase):
    def test_the_same_statement_twice_counts_once_and_keeps_both_sources(self):
        rows = enrich.merged([colour(["blue"]), {**colour(["blue"]), "evidence": [{"field": "opening", "span": [1, 9], "article": "A"}]}])
        self.assertEqual(len(rows), 1)
        self.assertEqual(len(rows[0]["evidence"]), 2)

    def test_disagreement_about_a_part_leaves_it_unknown(self):
        active, disputes = enrich.resolve([colour(["blue"], "tail"), colour(["yellow"], "tail"), colour(["red"], "head")])
        self.assertEqual([r["region"] for r in active], ["head"])
        self.assertEqual(disputes[0]["region"], "tail")

    def test_disagreement_about_the_body_keeps_both_as_possible(self):
        active, disputes = enrich.resolve([colour(["blue"]), colour(["yellow"])])
        self.assertEqual({r["region"] for r in active}, {"listed"})
        self.assertEqual(len(disputes), 1)

    def test_forms_never_dispute_each_other(self):
        active, disputes = enrich.resolve([colour(["blue"], form="juvenile"), colour(["yellow"])])
        self.assertEqual((len(active), disputes), (2, []))

    def test_an_import_that_lost_the_spot_is_superseded(self):
        flat = record(distinguishingFeatures=["Black tail."])
        self.assertEqual(enrich.superseded(flat, [pattern("spots", colours=["black"], region="tail")])[0]["statement"], "Black tail.")
        self.assertEqual(enrich.superseded(flat, [colour(["black"], "tail"), pattern("spots", colours=["black"], region="tail")]), [])
        self.assertEqual(enrich.superseded(flat, []), [])


class ValidationTests(unittest.TestCase):
    def test_errors_name_the_fault(self):
        fish, urchin = record(), record(categories=["sea urchin"])
        for row, words in ((colour(["mauve"]), "unknown"), (colour(["red"], "wheel"), "body part"), (pattern(count=[9, 3]), "count"), (pattern("spots", direction="vertical"), "with a direction"),
                           ({**colour(["red"]), "evidence": []}, "no evidence"), (colour(["red"], form="elder"), "form"), (colour(["red"], edge=True), "edge")):
            self.assertTrue(any(words in e for e in enrich.row_errors(row, fish)), (words, enrich.row_errors(row, fish)))
        self.assertTrue(any("has no tail" in e for e in enrich.row_errors(colour(["red"], "tail"), urchin)))
        self.assertEqual(enrich.row_errors(colour(["red"], "tail"), fish), [])

    def test_identity_faults_and_disputes_are_told_apart(self):
        rows = [{"id": ID.format(1), "name": "Testus fish1", "source": "FishBase:SpecCode:1", "reader": enrich.READER, "observations": [colour(["blue"], "tail"), colour(["yellow"], "tail")]},
                {"id": ID.format(9), "name": "Nobody", "source": "FishBase:SpecCode:9", "reader": enrich.READER, "observations": []},
                {"id": ID.format(2), "name": "Testus fish2", "source": "FishBase:SpecCode:77", "reader": enrich.READER, "observations": []}]
        errors, warnings = enrich.validate_rows([record(1), record(2)], rows)
        self.assertTrue(any("not in the catalogue" in e for e in errors) and any("its record cites" in e for e in errors))
        self.assertEqual(len(errors), 2)
        self.assertEqual(len(warnings), 1)


class LookAlikeTests(unittest.TestCase):
    def test_only_what_both_are_known_to_have_is_compared(self):
        a = enrich.visible([colour(["blue"]), colour(["yellow"], "tail"), pattern(colours=["black"], count=[2, 2])])
        b = enrich.visible([colour(["blue"]), colour(["white"], "tail"), pattern("spots", colours=["red"]), pattern(colours=["black"], count=[5, 6])])
        alike, differs = enrich.compare(a, b)
        self.assertEqual({d["trait"] for d in differs}, {"stripes count", "colour"} if not enrich.agree(["yellow"], ["white"]) else {"stripes count"})
        self.assertFalse(any(d["trait"].startswith("spots") for d in differs + alike))


class BuildTests(unittest.TestCase):
    """`build`, `integrate` and `validate` on a small catalogue in a temporary folder."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        (self.root / "Research").mkdir()
        paths = {name: self.root / f"{name}.json" for name in ("CATALOGUE", "RUNTIME", "OBSERVATIONS", "ARTICLES", "INTEGRATED", "REGISTER", "DISTINCTIONS")}
        patch = mock.patch.multiple(enrich, FOLDER=self.root, RESEARCH=self.root / "Research", **paths)
        patch.start()
        self.addCleanup(patch.stop)
        self.paths = paths
        self.records = [record(1), record(2), record(3)]
        paths["CATALOGUE"].write_text(json.dumps(self.records))
        self.mine({1: [colour(["blue"]), colour(["mauve"], "tail"), colour(["yellow"], "tail", form="juvenile")], 2: []})

    def mine(self, rows):
        self.paths["OBSERVATIONS"].write_text(enrich.lines([{"id": ID.format(n), "name": f"Testus fish{n}", "source": f"FishBase:SpecCode:{n}", "reader": enrich.READER, "batch": "source-01", "read": "2026-12-27", "observations": r} for n, r in rows.items()]))

    def run_command(self, *arguments):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            enrich.main(list(arguments))
        return out.getvalue()

    def research(self, number=3, **trait):
        evidence = json.loads((HERE / "trait-evidence.example.json").read_text())
        first = {**evidence["traits"][0], "trait": "primary_colour", "location": None, "variant": "adult", "value": "yellow", "confidence": "medium", "conflicts": [], "review": {"status": "unreviewed", "reviewer": None, "date": None, "note": None}, **trait}
        first["review"] = {k: v for k, v in first["review"].items() if k in evidence["traits"][0]["review"]}
        path = self.root / "Research" / f"{ID.format(number)}.json"
        path.write_text(json.dumps({**evidence, "speciesID": ID.format(number), "scientificName": f"Testus fish{number}", "traits": [first]}))
        return path

    def app(self):
        return json.loads(self.paths["RUNTIME"].read_text())["species"]

    def test_one_bad_observation_does_not_cost_the_rest(self):
        self.run_command("build")
        self.assertEqual(self.app()[ID.format(1)], [{"form": "main", "c": ["body:blue"]}, {"form": "juvenile", "c": ["tail:yellow"]}])
        with self.assertRaises(SystemExit):
            self.run_command("validate")

    def test_a_silent_source_and_an_unread_one_are_not_the_same(self):
        self.run_command("build")
        states = {r["name"]: r["state"] for r in enrich.read_lines(self.paths["REGISTER"])}
        self.assertEqual(states, {"Testus fish1": "source_read", "Testus fish2": "source_says_nothing", "Testus fish3": "not_researched"})
        self.assertNotIn(ID.format(2), self.app())

    def test_check_finds_a_stale_file_and_a_second_build_changes_nothing(self):
        self.run_command("build")
        before = {p: p.read_bytes() for p in self.paths.values() if p.exists()}
        self.run_command("build")
        self.assertEqual(before, {p: p.read_bytes() for p in self.paths.values() if p.exists()})
        self.run_command("build", "--check")
        self.mine({1: [colour(["red"])]})
        with self.assertRaises(SystemExit):
            self.run_command("build", "--check")

    def test_research_waits_until_it_is_listed_and_again_after_it_changes(self):
        path = self.research()
        self.run_command("build")
        self.assertNotIn(ID.format(3), self.app())
        self.assertTrue(next(r for r in enrich.read_lines(self.paths["REGISTER"]) if r["id"] == ID.format(3))["awaitingReview"])
        self.run_command("integrate", str(path))
        self.run_command("build")
        self.assertEqual(self.app()[ID.format(3)], [{"form": "main", "c": ["body:yellow"]}])
        self.assertEqual(json.loads(path.read_text())["traits"][0]["review"]["status"], "unreviewed")
        self.research(value="red")
        self.run_command("build")
        self.assertNotIn(ID.format(3), self.app())

    def test_weak_or_contested_research_is_never_used(self):
        for trait in ({"confidence": "low"}, {"value": None}, {"conflicts": ["Another source says red."]}):
            path = self.research(**trait)
            with contextlib.suppress(SystemExit):
                self.run_command("integrate", str(path))
            self.run_command("build")
            self.assertNotIn(ID.format(3), self.app(), trait)

    def test_the_coverage_report_counts_the_evidence_apart_from_the_records(self):
        self.run_command("build")
        report, queue = audit.audit(self.records, {"causes": {}, "failures": []}, "test:1", self.app())
        self.assertEqual((report["coverage"]["any_colour"]["recordsAlone"], report["coverage"]["any_colour"]["species"]), (0, 1))
        self.assertEqual(report["speciesWithEvidence"], 1)
        wanted = {q["speciesID"]: {w["trait"] for w in q["wantedTraits"]} for q in queue["species"]}
        self.assertIn("primary_colour", wanted[ID.format(2)])
        self.assertNotIn("primary_colour", wanted[ID.format(1)])


class RepositoryTests(unittest.TestCase):
    """The files in the repository."""

    def test_the_files_are_valid_and_up_to_date(self):
        with contextlib.redirect_stdout(io.StringIO()):
            enrich.validate(argparse.Namespace(all=False))

    def test_every_line_the_search_reads_uses_known_words(self):
        app = json.loads(enrich.RUNTIME.read_text())
        self.assertEqual(app["schemaVersion"], enrich.RUNTIME_SCHEMA)
        ids = {r["id"] for r in enrich.catalogue()}
        self.assertLessEqual(set(app["species"]), ids)
        for forms in app["species"].values():
            self.assertEqual(len({f["form"] for f in forms}), len(forms))

    def test_nothing_is_marked_as_reviewed_by_an_agent(self):
        for path in enrich.research_files():
            for trait in json.loads(path.read_text())["traits"]:
                self.assertEqual(trait["review"]["status"], "unreviewed", path.name)

    def test_no_illustration_is_a_source(self):
        for path in enrich.research_files():
            text = path.read_text().lower()
            for word in ("speciesillustrations", "art-pipeline", "illustrationreview"):
                self.assertNotIn(word, text, path.name)


if __name__ == "__main__":
    unittest.main()
