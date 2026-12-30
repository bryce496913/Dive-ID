import copy
import json
import unittest

import corrections
import publish_global


def record(**changes):
    base = {"id": "a", "scientificName": "Aa bb", "commonName": "Old name", "colors": ["yellow"], "markings": ["barbels", "stripes"],
            "tailShape": "truncate", "appearanceVariants": [{"id": "juvenile", "description": "Young.", "distinguishingFeatures": []}],
            "review": {"status": "verified", "reviewerNotes": "Approved.", "verifiedBy": "Bryce"}}
    return dict(base, **changes)


def one(*changes, **item):
    base = dict(speciesID="a", scientificName="Aa bb", commonName="Old name", request="R1", group="A", changes=list(changes),
                reason="r", sources=[{}], verification="v", searchImpact="s", illustrationImpact="i")
    return [dict(id="P", date="2026-12-29", authorisedBy="Bryce", corrections=[dict(base, **item)], open=[])]


def change(field, old, new, **more):
    return dict(more, field=field, **{"from": old, "to": new})


class CorrectionTests(unittest.TestCase):
    def test_values_lists_and_forms_are_corrected_and_the_approval_stays(self):
        r = record()
        corrections.apply([r], one(change("commonName", "Old name", "New name"), change("markings", "barbels", None),
                                   change("colors", None, "blue"), change("tailShape", "truncate", "rounded"),
                                   change("appearanceVariants", None, "Black tail", id="juvenile", key="distinguishingFeatures")))
        self.assertEqual((r["commonName"], r["markings"], r["colors"], r["tailShape"]), ("New name", ["stripes"], ["blue", "yellow"], "rounded"))
        self.assertEqual(r["appearanceVariants"][0]["distinguishingFeatures"], ["Black tail"])
        self.assertEqual((r["review"]["status"], r["review"]["verifiedBy"]), ("verified", "Bryce"))
        self.assertTrue(r["review"]["reviewerNotes"].startswith("Approved. Corrected after that approval in P"))
        self.assertIn("by an agent, not by a person", r["review"]["reviewerNotes"])

    def test_it_stops_when_the_old_value_is_gone(self):
        for bad in (change("tailShape", "forked", "rounded"), change("markings", "spots", None), change("colors", None, "yellow"),
                    change("appearanceVariants", None, "x", id="male", key="distinguishingFeatures")):
            with self.assertRaises(corrections.CorrectionError):
                corrections.apply([record()], one(bad))

    def test_it_never_changes_the_id_the_name_in_science_or_the_review(self):
        for field in sorted(corrections.FIXED):
            with self.assertRaises(corrections.CorrectionError):
                corrections.apply([record(categories=[], dataSources=[], imageAssetName=None, bundledImage=None)], one(change(field, None, "x")))
        with self.assertRaises(corrections.CorrectionError):
            corrections.apply([record()], one(change("tailShape", "truncate", "rounded"), scientificName="Cc dd"))
        with self.assertRaises(corrections.CorrectionError):
            corrections.apply([record()], one(change("tailShape", "truncate", "rounded"), sources=[]))


class RecordedCorrectionTests(unittest.TestCase):
    """The corrections of CC-007I against the published pack."""

    def setUp(self):
        self.group = corrections.load()[0]
        self.pack = {r["id"]: r for r in json.loads((publish_global.PACK / "Creatures.json").read_text())}

    def test_all_62_questions_have_one_outcome(self):
        rows = self.group["corrections"] + self.group["open"]
        self.assertEqual(len(rows), 62)
        self.assertEqual(len({(r["request"], r["speciesID"], r["group"]) for r in rows}), 62)
        self.assertTrue(all(r["reason"] for r in rows))
        for source in (s for r in self.group["corrections"] for s in r["sources"]):
            self.assertTrue(source["citation"] and source["url"].startswith("https://") and source["accessedDate"])

    def test_a_corrected_record_leads_back_to_the_owners_approval_and_no_other_change_does(self):
        batches = publish_global.global_batches
        applied = json.loads(corrections.APPLIED.read_text())
        self.assertEqual(set(applied), {i["speciesID"] for g in corrections.load() for i in g["corrections"]})
        records = list(copy.deepcopy(self.pack).values())
        without, _ = batches.approved_reviews(records, batches.BATCHES)
        self.assertFalse(set(applied) & set(without), "corrected content is not what was approved")
        reviews, _ = batches.approved_reviews(records, batches.BATCHES, applied)
        self.assertTrue(set(applied) <= set(reviews))
        changed = next(r for r in records if r["id"] in applied)
        changed["summary"] += " Unrecorded."
        reviews, report = batches.approved_reviews(records, batches.BATCHES, applied)
        self.assertNotIn(changed["id"], reviews)

    def test_ranges_in_the_wrong_ocean_leave_their_region(self):
        by_name = {r["scientificName"]: r["id"] for r in self.pack.values()}
        for name, region in (("Centropyge argi", "IndoPacific"), ("Coris julis", "IndoPacific"), ("Decodon puellaris", "PacificCoast"),
                             ("Acanthurus guttatus", "TropicalAtlantic"), ("Epinephelus itajara", "PacificCoast")):
            members = json.loads((publish_global.PACK.parent / region / "Members.json").read_text())["speciesIDs"]
            self.assertNotIn(by_name[name], members, name)

    def test_the_register_is_current(self):
        for group in corrections.load():
            folder = publish_global.REPO / "Reports/Identification" / group["id"]
            self.assertEqual((folder / "CorrectionRegister.md").read_text(), corrections.register([group]))
        self.assertEqual((folder / "ScientificCorrections.md").read_text(), corrections.review(group, list(self.pack.values())))

    def test_the_second_set_answers_every_question_of_its_requests(self):
        group = corrections.load()[1]
        self.assertEqual((len(group["corrections"]), len(group["open"])), (12, 25))
        for row in group["corrections"] + group["open"]:
            self.assertTrue(row["concern"] and row["reason"] and row["evidence"], row["scientificName"])
        for row in group["open"]:
            self.assertIn(row["disposition"], ("held", "closed"))
            if row["disposition"] == "held" and row["group"] != "H":
                self.assertIn("Next source: ", row["reason"], row["scientificName"])


if __name__ == "__main__":
    unittest.main()
