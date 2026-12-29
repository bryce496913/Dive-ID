"""Tests for reading descriptions, building the search's evidence file and checking it."""
import argparse
import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import audit_traits as audit  # noqa: E402
import color_coverage  # noqa: E402
import describe  # noqa: E402
import enrich  # noqa: E402
import gloss  # noqa: E402
import idkeys  # noqa: E402
import topic_coverage  # noqa: E402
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

    def test_a_section_of_the_body_is_not_the_whole_body(self):
        self.assertEqual(said("Ventral part of head and body whitish."), {"belly: white"})
        self.assertEqual(said("Upper surface of disc gray; lower surface of disc white."), {"back: gray", "belly: white"})
        self.assertEqual(said("Front of body yellow."), {"front: yellow"})
        self.assertEqual(said("Head and body whitish."), {"head: white", "body: white"})

    def test_what_a_part_is_marked_with_is_not_its_colour(self):
        """"Finely spotted with black ventrally" once made a parrotfish's belly black."""
        found = said("Head reddish brown, finely spotted with black ventrally.")
        self.assertFalse(any("belly" in x for x in found), found)
        self.assertTrue(any("spots on head" in x for x in found), found)
        self.assertIn("belly: silver", said("Blue above, silvery ventrally."))

    def test_a_marking_stays_on_the_part_just_named(self):
        """"Yellow iris, blotched with brown" once put blotches on the whole fish."""
        for text, place in (("Yellow iris, blotched with dark brown.", "eye"), ("Pelvic fins whitish, blotched with red.", "pelvicFin"), ("Head spotted and banded.", "head"), ("With a spotted caudal fin.", "tail")):
            patterns = [row for row in enrich.stated({"morphdat": text})[0] if row["kind"] == "pattern"]
            self.assertTrue(patterns and all(row.get("region") == place for row in patterns), (text, patterns))
        for text in ("Body brown, mottled with white.", "A distinctive yellow head and striped to mottled body."):
            patterns = [row for row in enrich.stated({"morphdat": text})[0] if row["kind"] == "pattern"]
            self.assertTrue(patterns and all(row.get("region") is None for row in patterns), (text, patterns))
        self.assertEqual(said("Sides of body, excluding cheeks, mottled with cream."), set())

    def test_a_sentence_goes_on_over_a_line_break(self):
        """A break between "fins" and "black" once made the whole mahi-mahi black."""
        self.assertEqual(said("Dorsal and anal fins\r\nblack."), {"dorsalFin: black", "analFin: black"})
        self.assertEqual(said("Body blue\nTail yellow"), {"body: blue", "tail: yellow"})

    def test_beside_a_part_is_not_on_it(self):
        found = said("Dark spots running below dorsal fin.")
        self.assertFalse(any("dorsalFin" in x for x in found), found)

    def test_the_depth_ratio_is_quoted_from_its_own_place(self):
        text = "<i>Testus</i> (Ref. 12345). Body depth 1.9-2.1 in SL."
        row = next(r for r in enrich.stated({"morphdat.AddChars": text})[0] if r["kind"] == "shape")
        start, end = row["evidence"][0]["span"]
        self.assertEqual(text[start:end], "Body depth 1.9-2.1 in SL")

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


class TranslatedTests(unittest.TestCase):
    """Reading German, French, Spanish and Italian through the glossary."""

    def read(self, text, language, **more):
        text = "Testus piscis a.\n" + text  # an article's first sentence says what the animal is, and is skipped
        return {enrich.in_words(row) for row in enrich.observation_rows([{**item, "source": {"article": "A", "language": language}} for item in gloss.read_article(text, language, **more)[0]])}

    def test_the_same_statement_in_four_languages(self):
        for language, text in {"de": "Der Körper ist blau. Die Schwanzflosse ist gelb.", "fr": "Le corps est bleu. La nageoire caudale est jaune.", "es": "El cuerpo es azul. La aleta caudal es amarilla.",
                               "it": "Il corpo è blu. La pinna caudale è gialla."}.items():
            self.assertLessEqual({"body: blue", "tail: yellow"}, self.read(text, language), language)

    def test_an_unknown_word_makes_nothing(self):
        self.assertEqual(self.read("Der Fisch hat eine Quietscheente auf dem Kopf.", "de"), set())

    def test_what_is_denied_is_not_recorded(self):
        for language, text in {"de": "Der Körper hat keine schwarzen Streifen.", "fr": "Le corps est sans rayures noires.", "es": "El cuerpo no tiene rayas negras."}.items():
            self.assertFalse(any("stripes" in x for x in self.read(text, language)), text)
        self.assertTrue(any("black stripes" in x for x in self.read("Der Körper hat schwarze Streifen.", "de")))

    def test_young_animals_keep_their_own_colours(self):
        self.assertEqual(self.read("Les subadultes sont bleus avec une queue jaune.", "fr"), {"[juvenile] body: blue", "[juvenile] tail: yellow"})
        self.assertEqual(self.read("Negli esemplari giovanili le fasce sono arancioni; sulle pinne sono presenti macchie nere.", "it") & {"black spots on fins", "black patches on fins"}, set())
        self.assertEqual(self.read("Les jeunes sont noirs, alors que les adultes ont une queue jaune.", "fr") & {"tail: yellow"}, {"tail: yellow"})

    def test_a_missing_horn_and_a_broad_snout_are_not_features(self):
        self.assertEqual(self.read("Se identifica por la ausencia de cuerno en la frente.", "es"), set())
        self.assertEqual(self.read("Er hat eine mehr breite als lange Schnauze.", "de"), set())
        self.assertEqual(self.read("El hocico es largo.", "es"), {"feature: longSnout"})

    def test_spans_point_at_the_original_words(self):
        text = "Testus piscis a.\nDer Körper ist blau. Die Schwanzflosse ist gelb."
        found = gloss.read_article(text, "de")[0]
        self.assertEqual(len(found), 2)
        for item in found:
            start, end = item["span"]
            self.assertTrue({"blue": "blau", "yellow": "gelb"}[item["colours"][0]] in text[start:end], text[start:end])


class KeyTests(unittest.TestCase):
    ROWS = [{"KeyCode": 5, "CoupleNum": 1, "CouplePart": "a", "Question": "Caudal fin yellow", "NextCouple": 2, "SpecCode": None}, {"KeyCode": 5, "CoupleNum": 1, "CouplePart": "b", "Question": "Caudal fin black", "NextCouple": None, "SpecCode": 8},
            {"KeyCode": 5, "CoupleNum": 2, "CouplePart": "a", "Question": "Body with three black bars", "NextCouple": None, "SpecCode": 7}]

    def steps(self, title="Key to the adults", rows=None):
        return idkeys.statements(rows or self.ROWS, {5: {"Description": title}}, {7, 8})

    def test_a_species_has_what_its_choice_and_the_ones_before_say(self):
        found = {enrich.in_words(row) for row in enrich.observation_rows(idkeys.read(self.steps()[7], {5: 1})[0])}
        self.assertIn("tail: yellow", found)
        self.assertTrue(any("black stripes" in x for x in found), found)
        self.assertEqual({enrich.in_words(row) for row in enrich.observation_rows(idkeys.read(self.steps()[8], {5: 1})[0])}, {"tail: black"})

    def test_keys_to_larvae_and_hedged_choices_are_left_out(self):
        self.assertEqual(self.steps("Key to the larvae of the genus"), {})
        self.assertEqual(idkeys.read([(5, "1a", 1, "Caudal fin usually yellow")], {})[0], [])
        self.assertEqual(idkeys.read([(5, "1a", 0, "Black spot present or absent")], {})[0], [])

    def test_a_range_and_a_distance_in_spots_say_nothing(self):
        for text in ("Snout short to very long, thick", "Dark spots separated by more than 2 spot diameters", "Swimbladder with 3 short horn-like extensions", "Naked area extending as a pair of horns, 1 on each side of midline"):
            self.assertEqual(idkeys.read([(5, "1a", 0, text)], {})[0], [], text)


class SecondaryTests(unittest.TestCase):
    """Keys and translated articles fill gaps; they never outweigh a plain description."""

    def key(self, row):
        return {**row, "evidence": [{"field": "key", "span": [0, 5], "key": 5, "couplet": "1a"}]}

    def kept(self, *rows, of=None):
        return [enrich.in_words(r) for r in enrich.set_aside(list(rows), of or record())[0]]

    def test_a_contradicting_colour_is_set_aside_and_a_new_part_is_kept(self):
        self.assertEqual(self.kept(colour(["blue"], "tail"), self.key(colour(["yellow"], "tail")), self.key(colour(["red"], "head"))), ["tail: blue", "head: red"])
        self.assertEqual(self.kept(self.key(colour(["yellow"], "tail")), of=record(distinguishingFeatures=["Black tail."])), [])

    def test_a_bare_marking_says_nothing(self):
        self.assertEqual(self.kept(self.key(pattern("spots", colours=[]))), [])
        self.assertEqual(self.kept(self.key(pattern("spots", colours=["red"]))), ["red spots"])

    def test_a_described_look_gets_no_new_kind_of_marking_from_a_loose_word(self):
        self.assertEqual(self.kept(pattern("patches", colours=["black"]), self.key(pattern("spots", colours=["black"])), self.key(pattern("patches", colours=["black"], region="side"))), ["black patches", "black patches on side"])
        self.assertEqual(self.kept(pattern("patches", colours=["black"]), self.key(pattern("spots", form="juvenile", colours=["black"]))), ["black patches", "[juvenile] black spots"])
        self.assertEqual(len(self.kept(pattern("patches", colours=["black"]), pattern("spots", colours=["black"]))), 2, "plain descriptions are never set aside")

    def test_a_long_snout_from_a_key_loses_to_a_blunt_head(self):
        feature = lambda value: {"kind": "feature", "value": value, "form": "main", "basis": "stated", "evidence": [{"field": "species.Comments", "span": [0, 5]}]}
        self.assertEqual(self.kept(feature("bluntHead"), self.key(feature("longSnout"))), ["feature: bluntHead"])
        self.assertEqual(len(self.kept(self.key(feature("longSnout")))), 1)

    def test_one_article_read_twice_is_one_source(self):
        german = {"field": "Beschreibung", "span": [0, 5], "article": "A", "language": "de"}
        by_hand = enrich.wikipedia_read({"sources": [{"url": "https://de.wikipedia.org/wiki/A"}]})
        self.assertEqual(by_hand, {"wikipedia": "de"})
        self.assertEqual(enrich.source_count({"evidence": [german, {"research": "x.json", "trait": 0, **by_hand}]}), 1)
        self.assertEqual(enrich.wikipedia_read({"sources": [{"url": "https://de.wikipedia.org/wiki/A"}, {"url": "https://australian.museum/a"}]}), {})


class TailTests(unittest.TestCase):
    def read(self, text):
        return {o["value"] for o in describe.read({"morphdat.AddChars": text})[0] if o["kind"] == "feature"}

    def test_the_outline_of_the_tail_is_read(self):
        self.assertEqual(self.read("Caudal fin deeply forked."), {"forkedTail"})
        self.assertEqual(self.read("Rounded caudal fin (Ref. 1)."), {"roundedTail"})
        self.assertEqual(self.read("Caudal fin slightly emarginate; scales large."), {"crescentTail"})

    def test_lobes_spots_ranges_and_denials_are_not_the_outline(self):
        for text in ("Rounded caudal fin lobes.", "Caudal fin lobes pointed.", "Caudal fin with a rounded black spot.", "Caudal fin rounded to slightly emarginate.", "Tail not forked."):
            self.assertEqual(self.read(text), set(), text)

    def test_the_record_and_agreement_decide(self):
        tail = lambda value, field="species.Comments": {"kind": "feature", "value": value, "form": "main", "basis": "stated", "evidence": [{"field": field, "span": [0, 5]}]}
        kept = lambda rows, **changes: [r["value"] for r in enrich.set_aside(rows, {**record(), **changes})[0]]
        fish = {"tailShape": None, "categories": ["fish"]}
        self.assertEqual(kept([tail("roundedTail")], **fish), ["roundedTail"])
        self.assertEqual(kept([tail("roundedTail"), tail("forkedTail")], **fish), [])
        self.assertEqual(kept([tail("roundedTail")], **{**fish, "tailShape": "forked"}), [])
        self.assertEqual(kept([tail("roundedTail")], **{**fish, "tailShape": "truncate"}), ["roundedTail"], "D-CC-46: another source settles it")
        self.assertEqual(kept([tail("roundedTail")], **{**fish, "categories": ["squid"]}), [])


class LimbTests(unittest.TestCase):
    def test_claws_legs_and_arms_keep_their_colour(self):
        self.assertIn("claws: blue", said("Claws blue."))
        self.assertIn("legs: red", said("Walking legs red."))
        self.assertIn("arms: white", said("Arms white."))
        self.assertFalse(any(x.startswith("body") for x in said("Claws blue.")))

    def test_only_an_animal_that_has_the_part_gets_it(self):
        crab = record(categories=["crustacean"])
        self.assertEqual(enrich.row_errors(colour(["blue"], "claws"), crab), [])
        self.assertEqual(enrich.row_errors(colour(["black"], "claws", edge=True), crab), [])
        self.assertTrue(any("has no claws" in e for e in enrich.row_errors(colour(["blue"], "claws"), record())))
        self.assertTrue(any("has no arms" in e for e in enrich.row_errors(colour(["blue"], "arms"), crab)))

    def test_markings_on_the_head_and_body_are_not_the_heads_alone(self):
        found = said("Dark spots on head and body.")
        self.assertIn("dark spots", found)
        self.assertNotIn("dark spots on head", found)


class TopicCoverageTests(unittest.TestCase):
    def readings(self):
        return {"species": ["a", "b", "c", "d"], "order": ["markings", "stripeColor", "claws"], "questions": {"markings": "M?", "stripeColor": "S?", "claws": "C?"},
                "topics": {"markings": [1, 2, 0, 1], "stripeColor": [4, 0, 0, 0], "claws": [-1, -1, 0, 1]}}

    def test_unknown_inapplicable_and_recorded_are_told_apart(self):
        state = topic_coverage.states(self.readings())
        self.assertEqual(state["markings"], {"a": 1, "b": 2, "c": "unknown", "d": 1})
        self.assertEqual(state["stripeColor"], {"a": 4, "b": "inapplicable", "c": "inapplicable", "d": "unknown"}, "a stripe's colour is asked only of a striped animal")
        self.assertEqual(state["claws"], {"a": "inapplicable", "b": "inapplicable", "c": "unknown", "d": 1})

    def test_a_question_divides_only_those_that_cannot_answer_alike(self):
        self.assertEqual(topic_coverage.separated_share([1, 1, 2]), 0.6667)
        self.assertEqual(topic_coverage.separated_share([1, 3, 2]), 0.3333)

    def test_the_report_counts(self):
        records = [record(n, categories=["crustacean"]) | {"id": i} for n, i in enumerate("abcd")]
        guided = {"scenarios": [{"species": "x", "initial": {"positionAmongAll": 9}, "questions": [{"topic": "markings", "answer": "Spots", "positionAmongAll": 3}, {"topic": "claws", "answer": "Not sure", "positionAmongAll": 3}]}]}
        rows = topic_coverage.cover(self.readings(), self.readings(), None, guided, records, [{"id": "c", "awaitingReview": ["f"]}], [("a", "b"), ("a", "d")])
        self.assertEqual((rows[0]["eligible"], rows[0]["recorded"], rows[0]["unknown"], rows[0]["awaitingReview"]), (4, 3, 1, 1))
        self.assertEqual((rows[0]["lookAlikesCompared"], rows[0]["lookAlikesSeparated"]), (2, 1))
        self.assertEqual(rows[0]["evaluation"], {"asked": 1, "answered": 1, "movedUp": 1, "movedDown": 0})
        self.assertEqual(rows[2]["evaluation"]["answered"], 0)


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


class PhotoTests(unittest.TestCase):
    """Colours an agent read from one photograph: they fill gaps and decide nothing."""
    def rows(self, reading, tinted=False):
        return enrich.photo_rows(reading, tinted, "1")

    def test_a_reading_keeps_part_edge_form_and_marking(self):
        body, edge, bars, young = self.rows("b=blue t!=yellow m=bars:black:side::2-3 form=juvenile b=red")
        self.assertEqual((body["region"], body["colours"], body["form"]), ("body", ["blue"], "main"))
        self.assertEqual((edge["region"], edge["edge"]), ("tail", True))
        self.assertEqual((bars["pattern"], bars["direction"], bars["count"], bars["region"]), ("stripes", "vertical", [2, 3], "side"))
        self.assertEqual(young["form"], "juvenile")

    def test_water_adds_blue_so_a_tinted_photograph_gives_none(self):
        self.assertEqual([r["region"] for r in self.rows("b=blue t=yellow", tinted=True)], ["tail"])

    def test_a_text_about_the_same_part_always_wins(self):
        photo = self.rows("b=red t=yellow")
        use, confirmed, against, unusable = enrich.beside_text(photo, [colour(["blue"])], record())
        self.assertEqual([r["region"] for r in use], ["tail"])
        self.assertEqual((len(confirmed), len(against), len(unusable)), (0, 1, 0))
        self.assertEqual(len(enrich.beside_text(photo, [colour(["red"])], record())[1]), 1)

    def test_a_photograph_of_an_unknown_sex_is_not_used_where_the_sexes_differ(self):
        use, _, _, unusable = enrich.beside_text(self.rows("b=red t=yellow"), [colour(["blue"], form="male"), colour(["green"], form="female")], record())
        self.assertEqual((use, len(unusable)), ([], 2))


class ColorCoverageTests(unittest.TestCase):
    def states(self, forms=(), photo=(), disputed=(), **fields):
        return color_coverage.survey(record(**fields), [{"form": "main", **f} for f in forms], {"photo": set(photo), "disputed": set(disputed)})

    def test_unknown_is_never_no(self):
        found = self.states()
        self.assertEqual({found[t] for t in ("general", "primary", "tail", "fins", "head", "pattern", "margin", "uniform")}, {"unknown"})
        self.assertEqual(found["stripes"], "inapplicable", "no stripes on record, so no stripe colour is missing")

    def test_where_a_colour_comes_from_decides_its_state(self):
        self.assertEqual(self.states([{"c": ["tail:yellow"]}])["tail"], "supported")
        self.assertEqual(self.states([{"c": ["tail:yellow"]}], photo=["tail"])["tail"], "uncertain")
        self.assertEqual(self.states([{"c": ["tail:dark"]}])["tail"], "uncertain")
        self.assertEqual(self.states([{"c": ["tail:yellow"]}], disputed=["tail"])["tail"], "conflicting")
        self.assertEqual(self.states([{"form": "juvenile", "c": ["tail:yellow"]}])["tail"], "variant")
        self.assertEqual(self.states(colors=["blue"])["primary"], "unplaced")

    def test_an_edge_is_not_the_colour_of_the_part(self):
        found = self.states([{"c": ["tail!:yellow"]}])
        self.assertEqual((found["tail"], found["margin"]), ("unknown", "supported"))

    def test_an_animal_without_fins_lacks_no_fin_colour(self):
        found = self.states(categories=["crustacean"])
        self.assertEqual((found["tail"], found["fins"], found["limbs"]), ("inapplicable", "inapplicable", "unknown"))

    def test_roles_follow_from_the_part_the_edge_and_the_form(self):
        roles = color_coverage.roles([{"form": "main", "c": ["body:blue", "tail:yellow", "fins!:black"], "p": ["spots:white:head"]}, {"form": "juvenile", "c": ["listed:red"]}])
        self.assertEqual({k: v for k, v in roles.items() if v}, {"dominant": 1, "tail": 1, "margin": 1, "pattern": 1, "accent": 1, "unspecified": 1, "variant-dependent": 1})


class LanguageTests(unittest.TestCase):
    def test_species_are_grouped_by_how_many_languages_describe_them(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "Languages.json"
            path.write_text(json.dumps({"species": {ID.format(1): ["en"], ID.format(2): ["de", "en"], ID.format(3): ["fr"]}}))
            with mock.patch.object(enrich, "KNOWN_IN", path):
                self.assertEqual(enrich.known_in(), {"1": [ID.format(1), ID.format(3)], "2": [ID.format(2)]})

    def test_a_language_only_partly_read_is_refused(self):
        with tempfile.TemporaryDirectory() as folder, self.assertRaises(SystemExit) as refused:
            enrich.read_languages(argparse.Namespace(cache=Path(folder), date="2026-12-28"))
        self.assertIn("weren't read", str(refused.exception))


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
        paths = {name: self.root / f"{name}.json" for name in ("CATALOGUE", "RUNTIME", "OBSERVATIONS", "ARTICLES", "INTEGRATED", "REGISTER", "DISTINCTIONS", "KEYS", "TRANSLATED")}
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

    def test_the_colour_coverage_report_is_up_to_date(self):
        with contextlib.redirect_stdout(io.StringIO()):
            color_coverage.main(["--check"])

    def test_the_look_alike_list_is_up_to_date(self):
        done = subprocess.run([sys.executable, "-B", str(enrich.HERE / "look_alikes.py"), "--check"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def test_every_often_confused_pair_is_listed_with_or_without_a_difference(self):
        names = {r["scientificName"] for r in enrich.catalogue()}
        wanted = {tuple(sorted(n.strip() for n in line.split("|"))) for line in enrich.CONFUSED.read_text().splitlines() if line.strip() and not line.startswith("#")}
        self.assertLessEqual({n for pair in wanted for n in pair}, names)
        rows = [json.loads(line) for line in (enrich.REPO / "Data/Identification/Enrichment/Distinctions.jsonl").read_text().splitlines()]
        self.assertEqual({tuple(sorted(row["names"])) for row in rows if row.get("oftenConfused")}, wanted)

    def test_a_photograph_reading_names_its_photograph_and_is_unreviewed(self):
        for line in (enrich.REPO / "Data/Identification/Enrichment/PhotoObservations.jsonl").read_text().splitlines():
            row = json.loads(line)
            self.assertEqual(row["review"], "unreviewed", row["name"])
            self.assertTrue(row["url"].startswith("https://www.inaturalist.org/photos/") and row["photographer"] and row["licence"], row["name"])
            for item in row["observations"]:
                self.assertEqual(item["basis"], "photo", row["name"])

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
