"""What is read of sharks, rays and invertebrates, and how their groups are counted (CC-007E)."""
import unittest

import describe
import enrich
import group_audit


def features(text):
    words = [w for w, *_ in describe.tokens(text)]
    return {name for name, pattern in describe.FEATURES if describe.matches(pattern, words)}


def trait(kind, value, location=None):
    return {"trait": kind, "value": value, "location": location, "variant": "all"}


class Reading(unittest.TestCase):
    def test_the_parts_of_a_ray(self):
        self.assertIn("diamondDisc", features("The disc is rhomboid"))
        self.assertIn("thorny", features("There are thorns along the back"))
        self.assertNotIn("transparent", features("The snout has translucent areas"), "part of it, not the animal")

    def test_a_trait_belongs_to_the_animals_that_can_have_it(self):
        self.assertEqual(describe.FEATURES_OF["shortTail"], {"ray"})
        self.assertEqual(describe.FEATURES_OF["smallSecondDorsal"], {"shark"})
        self.assertNotIn("fish", describe.FEATURES_OF["transparent"])
        self.assertNotIn("crustacean", describe.FEATURES_OF["bumpySkin"])

    def test_researched_words_become_the_apps_terms(self):
        rows = enrich.researched_rows(trait("diagnostic_anatomy", "a very long whip-like tail"))
        self.assertEqual([r["value"] for r in rows], ["whipTail", "longTail"])
        self.assertEqual([r["value"] for r in enrich.researched_rows(trait("diagnostic_anatomy", "a short tail"))], ["shortTail"])
        self.assertEqual(enrich.researched_rows(trait("diagnostic_anatomy", "a feature nobody has a word for")), [])

    def test_a_fin_tip_is_an_edge_and_a_belly_is_a_belly(self):
        tip = enrich.researched_rows(trait("fin_colour", "black", "dorsal fin tip"))[0]
        self.assertEqual((tip["region"], tip.get("edge")), ("dorsalFin", True))
        self.assertEqual(enrich.researched_rows(trait("primary_colour", "white", "belly"))[0]["region"], "belly")

    def test_every_researched_term_is_one_the_app_knows(self):
        source = (enrich.REPO / "DiveID/Core/Identification/DiverObservation.swift").read_text()
        for terms in enrich.RESEARCHED_FEATURES.values():
            for term in terms.split():
                self.assertRegex(source, rf"\b{term}\b")


class Groups(unittest.TestCase):
    @staticmethod
    def record(category, genus="Testus", family=None, **more):
        return {"id": "1", "commonName": "A", "scientificName": f"{genus} alpha", "categories": [category], "taxonomy": {"family": family}, **more}

    def test_every_animal_is_in_one_group(self):
        for category, family, group in [("ray", "Rajidae", "Skates"), ("ray", "Dasyatidae", "Rays and stingrays"), ("shark", None, "Sharks"), ("crustacean", "Portunidae", "Crabs"), ("crustacean", "Penaeidae", "Shrimps and prawns"),
                                        ("mollusk", "Sepiidae", "Cuttlefishes"), ("mollusk", "Pectinidae", "Bivalves"), ("mollusk", "Unknownidae", "Other molluscs"), ("fish", "Labridae", None)]:
            self.assertEqual(group_audit.group(self.record(category, family=family), family), group)
        self.assertTrue(set(group_audit.SINGLE.values()) <= set(group_audit.GROUPS))

    def test_a_pale_belly_is_not_a_visible_trait(self):
        self.assertNotIn("visible", group_audit.traits(self.record("ray"), [{"form": "main", "c": ["belly:white"]}]))
        self.assertIn("visible", group_audit.traits(self.record("ray"), [{"form": "main", "c": ["back:brown"]}]))
        self.assertNotIn("visible", group_audit.traits(self.record("ray"), [{"form": "juvenile", "c": ["body:brown"]}]), "the usual look, not a young one's")

    def test_a_missing_answer_is_never_a_difference(self):
        self.assertEqual(group_audit.differences({"discShape": 1, "tailLength": 0, "size": 1}, {"discShape": 2, "tailLength": 1, "size": 2}), ["discShape"])
        self.assertEqual(group_audit.differences({"discShape": 3}, {"discShape": 2}), [], "one answer in common")
        self.assertEqual(group_audit.differences({"discShape": -1}, {"discShape": 2}), [])


if __name__ == "__main__":
    unittest.main()
