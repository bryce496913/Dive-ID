import hashlib
import tempfile
import unittest
from pathlib import Path

from PIL import Image, PngImagePlugin

from prompts import DATA, REPORT, STYLES, build, groups, load
from inspect_candidate import inspect


class PromptTests(unittest.TestCase):
    def setUp(self):
        self.record = load(DATA / "Research/ocellaris.json")

    def test_groups(self):
        self.assertEqual(len(groups()), 34)
        for group in groups().values():
            p = self.record["presentation"].copy()
            p.update(group=group["id"], view=group["view"],
                     orientation=group["orientation"], posture=group["posture"])
            self.assertIn(group["check"], build(self.record, presentation=p)["prompt"])

    def test_records(self):
        for path in (DATA / "Research").glob("*.json"):
            run = build(load(path))
            self.assertEqual(run["readiness"], "BLOCKED")
            self.assertEqual(run, load(REPORT / "dry-runs" / path.name))

    def test_control(self):
        fixed = set()
        renders = set()
        for letter in "ABCD":
            run = build(self.record, letter)
            self.assertEqual(run, load(REPORT / "CX-003" / (letter+".json")))
            first, rest = run["prompt"].split("\n", 1)
            fixed.add(rest)
            renders.add(first)
            self.assertIsNone(run["approval"])
        self.assertEqual((len(fixed), len(renders)), (1, 4))

    def test_invalid(self):
        with self.assertRaises(ValueError):
            build(self.record, variant="juvenile")
        self.record["identity"]["acceptedName"] = "Wrong name"
        with self.assertRaises(ValueError):
            build(self.record)
        del self.record["identity"]
        with self.assertRaises(KeyError):
            build(self.record)

    def test_missing_templates(self):
        with self.assertRaises(ValueError):
            build(self.record, style={})
        with self.assertRaises(ValueError):
            build(self.record, contract={})
        self.record["presentation"]["group"] = "missing"
        with self.assertRaises(KeyError):
            build(self.record)

    def test_conflict(self):
        self.record["presentation"]["orientation"] = "right"
        self.assertTrue(any("conflict" in w for w in build(self.record)["warnings"]))

    def test_no_approval(self):
        self.record["approval"] = "approved"
        with self.assertRaises(ValueError):
            build(self.record)

    def test_experiment_only(self):
        # Synthetic text for gate coverage only. Never persisted.
        d = self.record
        d["review"].update(status="complete", readiness="cleared", reviewer="fixture", missing=None)
        d["identification"].update(uncertainties=None, distinguish="fixture", differences="fixture")
        for section in ("morphology", "coloration"):
            for key in d[section]:
                d[section][key] = "fixture"
        d["presentation"]["override"] = "fixture"
        d["references"][1]["stage"] = "adult"
        self.assertEqual(build(d)["readiness"], "EXPERIMENT_ONLY")
        self.assertEqual(build(d, mode="production")["readiness"], "BLOCKED")
        d["references"] = []
        self.assertEqual(build(d)["readiness"], "BLOCKED")

    def test_edit(self):
        edit = load(DATA / "correction.json")
        self.assertEqual(build(self.record, revision=edit), load(REPORT / "dry-runs/revision.json"))
        edit["next"] = edit["previous"]
        with self.assertRaises(ValueError):
            build(self.record, revision=edit)


class CandidateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.meta = load(REPORT / "CX-003/A-plan.json")
        self.path = self.root / Path(self.meta["path"]).name
        self.meta["provenance"].update(generatedBy="synthetic fixture", generatedDate="2026-12-26")

    def check(self, size=(1200, 900), mode="RGBA", alpha=255, inset=100, fmt="PNG"):
        im = Image.new(mode, size)
        im.paste((255, 255, 255, alpha) if mode == "RGBA" else "white",
                 (inset, inset, size[0]-inset, size[1]-inset))
        info = PngImagePlugin.PngInfo()
        info.add(b"sRGB", b"\x00")
        im.save(self.path, format=fmt, pnginfo=info)
        self.meta["sha256"] = hashlib.sha256(self.path.read_bytes()).hexdigest()
        return inspect(self.path, self.meta, root=self.root)

    def test_clear_and_translucent(self):
        for a in (1, 255):
            self.assertEqual(self.check(alpha=a)["result"], "PASS")

    def test_geometry(self):
        self.assertIn("empty", self.check(alpha=0)["errors"])
        self.assertIn("aspect", self.check(size=(400, 400))["errors"])
        self.assertIn("safe margin", self.check(inset=5)["errors"])
        self.assertIn("occupied corner", self.check(inset=0)["warnings"])

    def test_format(self):
        self.assertIn("expected RGBA", self.check(mode="RGB")["errors"])
        self.assertIn("expected single 8-bit PNG", self.check(mode="RGB", fmt="JPEG")["errors"])

    def test_provenance(self):
        self.meta["approval"] = "fake"
        self.assertIn("candidate cannot assert approval", self.check()["errors"])
        self.meta["assetVersion"] = 2
        self.assertIn("revision linkage", self.check()["errors"])
        del self.meta["provenance"]
        self.assertEqual(self.check()["result"], "FAIL")

    def test_location(self):
        self.assertEqual(inspect(self.path, self.meta, root=self.root)["result"], "FAIL")
        self.check()
        self.assertEqual(inspect(self.path, self.meta)["result"], "FAIL")
        (self.root / "copy").write_bytes(self.path.read_bytes())
        self.assertEqual(self.check()["result"], "REVIEW_REQUIRED")
        self.path = self.root / "bad.png"
        self.assertIn("filename", self.check()["errors"])
        self.meta["speciesID"] = "unknown"
        self.assertEqual(self.check()["result"], "FAIL")

    def test_thumbnail(self):
        self.path = self.path.with_name(self.path.stem + "-thumb.png")
        self.check(size=(300, 300), inset=15)
        self.assertEqual(inspect(self.path, self.meta, "thumbnail", self.root)["result"], "PASS")

    def test_unreadable_and_oversized(self):
        for payload in (b"not an image", b"a"*5000001):
            self.path.write_bytes(payload)
            self.meta["sha256"] = hashlib.sha256(payload).hexdigest()
            self.assertEqual(inspect(self.path, self.meta, root=self.root)["result"], "FAIL")

    def test_changed_pixels(self):
        self.check()
        self.meta["sha256"] = "a"*64
        self.assertIn("file digest", inspect(self.path, self.meta, root=self.root)["errors"])
