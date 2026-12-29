"""Search excerpts are leads, and what may become of them (CC-007F)."""
import copy
import json
import tempfile
import unittest
from pathlib import Path

import describe
import enrich
import trait_evidence
import verification

SPECIES = "00000000-0000-5000-8000-000000000001"
NAMES = {SPECIES: "Testus primus", "00000000-0000-5000-8000-000000000002": "Testus secundus"}


def source(site="example.org", how="species page, read as a search excerpt", date="2026-12-27", name="testus-primus"):
    return {"citation": f"{site}, {how}", "url": f"https://{site}/{name}", "accessedDate": date, "statement": "The page gives blue."}


def trait(value="blue", *sources, confidence="medium", variant="all", kind="primary_colour", location=None):
    return {"trait": kind, "value": value, "location": location, "variant": variant, "sources": list(sources) or [source()], "confidence": confidence, "conflicts": [],
            "review": {"status": "unreviewed", "reviewer": None, "date": None, "note": None}}


def evidence(*traits, name="Testus primus"):
    return {"schemaVersion": 1, "speciesID": SPECIES, "scientificName": name, "researchedBy": "an agent", "researchedDate": "2026-12-28", "traits": list(traits)}


def record(fact, outcome, **more):
    row = {"id": verification.fact_id(SPECIES, fact), "speciesID": SPECIES, "name": "Testus primus", "file": "a.json", "variant": fact["variant"], "fact": {}, "sources": fact["sources"], "extraction": "x", "outcome": outcome, "checked": "2026-12-28",
           "verifiedWith": {"source": "A guide", "url": "https://guide.example/1"}, "method": "read the page", **more}
    return {row["id"]: row}


class Policy(unittest.TestCase):
    def use(self, fact, rows, policy="supporting"):
        return verification.for_runtime(SPECIES, fact, rows, policy)

    def test_an_excerpt_nobody_looked_into_never_reaches_the_app(self):
        for policy in verification.POLICIES:
            self.assertEqual(self.use(trait(), {}, policy), (None, False))

    def test_a_page_that_was_read_needs_no_record(self):
        fact = trait("blue", source(how="species page, page read"))
        self.assertEqual(self.use(fact, {}), (fact, False))

    def test_confirmed_facts_are_used_as_written_even_ones_first_called_low(self):
        for outcome in verification.CONFIRMED:
            fact = trait(confidence="low")
            self.assertEqual(self.use(fact, record(fact, outcome)), (fact, False))

    def test_wrong_facts_are_out_and_corrected_ones_are_replaced(self):
        fact = trait("red")
        for outcome in verification.WRONG:
            self.assertEqual(self.use(fact, record(fact, outcome, note="n"))[0], None)
        found, doubt = self.use(fact, record(fact, "WRONG_VARIANT", note="n", corrected={"variant": "juvenile", "value": "green"}))
        self.assertEqual((found["variant"], found["value"], doubt), ("juvenile", "green", False))
        self.assertEqual(fact["value"], "red", "the research keeps what was found")

    def test_the_quarantine_can_be_switched_and_switched_back(self):
        fact = trait(); rows = record(fact, "SOURCE_UNAVAILABLE")
        self.assertEqual(self.use(fact, rows, "supporting"), (fact, True))
        self.assertEqual(self.use(fact, rows, "excluded"), (None, False))
        self.assertEqual(self.use(fact, rows, "supporting"), (fact, True))
        self.assertEqual(self.use(trait(confidence="low"), record(trait(confidence="low"), "SOURCE_UNAVAILABLE")), (None, False), "withheld before, withheld still")

    def test_changing_a_fact_loses_its_check(self):
        rows = record(trait("blue"), "SOURCE_CONFIRMED")
        for changed in (trait("green"), trait("blue", variant="male"), trait("blue", location="tail"), trait("blue", source("elsewhere.example"))):
            self.assertIsNone(self.use(changed, rows)[0])

    def test_the_policy_file_is_known_and_says_who_decided(self):
        self.assertIn(verification.policy(), verification.POLICIES)
        self.assertEqual(verification.policy(), "excluded", "D-CC-62")
        self.assertIn("owner", json.loads(verification.POLICY.read_text())["decisionStatus"])
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "p.json"; path.write_text('{"unresolved": "verified"}')
            with self.assertRaises(SystemExit): verification.policy(path)
            self.assertEqual(verification.policy(Path(folder) / "none.json"), "excluded")


class Register(unittest.TestCase):
    def found(self, rows, *facts, name="Testus primus"):
        return verification.errors(rows, [("a.json", evidence(name=name), f) for f in facts])

    def test_every_excerpt_fact_in_the_project_has_a_valid_record(self):
        facts = verification.leads()
        self.assertGreater(len(facts), 0)
        self.assertEqual(verification.errors(verification.register(), facts), [])

    def test_a_missing_record_is_an_error(self):
        self.assertIn("nobody has looked into", self.found({}, trait())[0])

    def test_a_record_must_say_what_was_read(self):
        fact = trait()
        self.assertEqual(self.found(record(fact, "SOURCE_CONFIRMED"), fact), [])
        for bad in ({"verifiedWith": None}, {"method": None}, {"verifiedWith": {"source": "x", "url": None}}):
            self.assertIn("without saying what was read", self.found(record(fact, "SOURCE_CONFIRMED", **bad), fact)[0])
        self.assertIn("without saying what is wrong", self.found(record(fact, "INCORRECT_EXTRACTION"), fact)[0])

    def test_an_excerpt_never_confirms_itself(self):
        fact = trait()
        self.assertIn("can't confirm an excerpt", self.found(record(fact, "SOURCE_CONFIRMED", method="the search excerpt says so"), fact)[0])
        own = {"source": "the same page", "url": fact["sources"][0]["url"]}
        self.assertIn("independently", self.found(record(fact, "INDEPENDENTLY_CORROBORATED", verifiedWith=own), fact)[0])

    def test_species_and_form_must_match(self):
        fact = trait()
        self.assertIn("is about Testus secundus", self.found(record(fact, "SOURCE_CONFIRMED"), fact, name="Testus secundus")[0])
        self.assertIn("another form", self.found(record(fact, "SOURCE_CONFIRMED", variant="juvenile"), fact)[0])

    def test_an_agent_is_no_reviewer(self):
        fact = trait()
        for reviewer in ("Claude Code", "an agent", ""):
            self.assertIn("named person", self.found(record(fact, "SOURCE_CONFIRMED", humanReview={"reviewer": reviewer, "date": "2026-12-28"}), fact)[0])
        self.assertTrue(all("humanReview" not in r for r in verification.register().values()), "nobody has reviewed one yet")

    def test_unknown_outcomes_and_leftovers_are_errors(self):
        fact = trait()
        self.assertIn("unknown", self.found(record(fact, "VERIFIED"), fact)[0])
        self.assertIn("no research file", self.found(record(fact, "SOURCE_CONFIRMED"))[0])


class Intake(unittest.TestCase):
    def errors(self, *traits):
        return " ".join(trait_evidence.errors(evidence(*traits), NAMES))

    def test_a_new_excerpt_fact_is_low(self):
        self.assertIn("which is a lead", self.errors(trait("blue", source(date="2026-12-29"))))
        self.assertEqual(self.errors(trait("blue", source(date="2026-12-29"), confidence="low")), "")

    def test_a_source_about_another_species_is_refused(self):
        self.assertIn("is about Testus secundus", self.errors(trait("blue", source(name="wiki/Testus_secundus"))))
        self.assertEqual(self.errors(trait("blue", source(name="Testus_primus-and-Testus-secundus"))), "")

    def test_the_same_source_twice_is_one(self):
        self.assertIn("same source twice", self.errors(trait("blue", source(), source())))

    def test_a_source_must_be_findable(self):
        self.assertIn("nobody can find it", self.errors(trait("blue", {**source(how="species page, page read"), "url": None})))

    def test_only_a_named_person_accepts(self):
        fact = trait(); fact["review"] = {"status": "accepted", "reviewer": "Codex", "date": "2026-12-28", "note": None}
        self.assertIn("only a named human", self.errors(fact))


class Articles(unittest.TestCase):
    def row(self, *articles):
        return {"name": "Testus primus", "source": "Wikipedia:x", "articles": [{"language": l, "title": t} for l, t in articles],
                "observations": [{"kind": "habitat", "value": "sand", "evidence": [{"language": l, "article": t} for l, t in articles]}]}

    def test_what_an_article_about_another_species_says_is_dropped(self):
        names = set(NAMES.values())
        kept = enrich.right_articles(self.row(("fr", "Testus primus"), ("es", "Testus secundus")), names)
        self.assertEqual([a["title"] for a in kept["articles"]], ["Testus primus"]); self.assertEqual(len(kept["observations"][0]["evidence"]), 1)
        self.assertIsNone(enrich.right_articles(self.row(("es", "Testus secundus")), names))
        same = self.row(("fr", "A common name"), ("es", "Testus oldname"))
        self.assertIs(enrich.right_articles(same, names), same, "a common name or a synonym isn't another species")

    def test_none_is_left(self):
        names = {r["scientificName"] for r in enrich.catalogue()}
        for path in (enrich.ARTICLES, enrich.TRANSLATED):
            self.assertEqual([r["name"] for r in enrich.read_lines(path) if enrich.right_articles(r, names) is not r], [])


class Unconfirmed(unittest.TestCase):
    def colour(self, colours, unconfirmed=False, region="tail", basis="researched"):
        return {"kind": "colour", "form": "main", "basis": basis, "colours": colours, "region": region, "evidence": [{"research": "a.json", "trait": 0, **({"unconfirmed": True} if unconfirmed else {})}]}

    def test_it_settles_nothing_and_gives_way_to_what_was_read(self):
        active, disputes = enrich.resolve([self.colour(["yellow"], basis="stated"), self.colour(["blue"], True)])
        self.assertEqual(([r["colours"] for r in active], disputes), ([["yellow"]], []))

    def test_it_is_marked_for_the_app_and_only_where_nothing_else_says_it(self):
        form = enrich.runtime_forms([self.colour(["blue"], True)], RECORD)[0]
        self.assertEqual((form["c"], form["u"]), (["tail:blue"], ["tail:blue"]))
        both = enrich.merged([copy.deepcopy(self.colour(["blue"], True)), copy.deepcopy(self.colour(["blue"], basis="stated"))])
        self.assertNotIn("u", enrich.runtime_forms(both, RECORD)[0])


RECORD = {"colors": [], "markings": [], "bodyShapes": [], "habitats": [], "behaviors": [], "distinguishingFeatures": [], "mouthAndHeadShape": [], "tailShape": None, "categories": ["fish"], "finAndSpineClues": []}


class Lives(unittest.TestCase):
    """Places and habits a text denies, or says of others. Each is from a real source text."""
    def values(self, text):
        return {o["value"] for o in describe.read({"species.Comments": text})[0]}

    def test_a_place_it_is_absent_from(self):
        self.assertNotIn("seagrass", self.values("Adults however, tend to be absent from seagrass areas."))
        self.assertNotIn("lagoon", self.values("Common on outer reef flats, seldom on lagoon reefs."))
        self.assertIn("lagoon", self.values("Found on lagoon reefs, seldom on outer slopes."))

    def test_what_others_do(self):
        self.assertNotIn("schooling", self.values("Preference for herring and, if not, on other schooling fishes."))
        self.assertNotIn("cleaning", self.values("They maintain home sites for access to shelter and cleaning stations."))
        self.assertIn("cleaning", self.values("Juveniles hold cleaning stations."))

    def test_words_that_only_look_like_a_place(self):
        self.assertNotIn("sand", self.values("Utilized for vitamins, sand paper and leather."))
        self.assertNotIn("open water", self.values("Has pelagic stage to at least 5 cm."))
        self.assertIn("open water", self.values("Adults are pelagic and abundant around oceanic islands."))

    def test_seldom_seen_is_still_solitary(self):
        self.assertIn("solitary", self.values("Solitary and seldom seen."))


if __name__ == "__main__":
    unittest.main()
