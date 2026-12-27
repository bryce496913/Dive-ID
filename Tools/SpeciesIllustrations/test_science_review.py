"""Check CX-005A against the frozen CX-005 candidates and Debug inventory."""
import csv
import unittest

from presentation import validate_debug

from pilot import PACK, ROOT, checksum, inspect, load

REVIEW = PACK.parent/'CX-005A'
DEBUG = ROOT/'Data/SpeciesIllustrations/Integration'


class ScientificReviewTests(unittest.TestCase):
    def test_originals_and_drafts(self):
        rows = load(REVIEW/'scientific-register.json')
        drafts = load(REVIEW/'alternative-text.json')
        pilot = load(PACK/'pilot-register.json')
        selection = load(ROOT/'Tools/PilotIllustrations/selection.json')['pilots']
        assets = load(DEBUG/'PilotIllustrations/IllustrationManifest.json')['assets']
        validate_debug(selection,assets)
        by_species = {a['speciesID']:a for a in assets}
        with (DEBUG/'pilot-inventory.csv').open() as stream:
            for item,chosen in zip(csv.DictReader(stream),selection,strict=True):
                self.assertEqual(item['pilot'],chosen['id'])
                self.assertEqual(item['speciesID'],chosen['speciesID'])
                self.assertEqual(item['revision'],str(chosen['revision']))
                for key in ('display','thumbnail'):
                    expected = by_species[item['speciesID']][key]
                    self.assertEqual(item[key],expected['path'])
                    self.assertEqual(item[key+'SHA256'],expected['sha256'])
        self.assertEqual(len(rows), 20)
        self.assertEqual(len(drafts), 21)
        for row, source in zip(rows, pilot, strict=True):
            with self.subTest(pilot=row['id']):
                for k in ('id','speciesId','scientificName','revision','variant','view'):
                    self.assertEqual(row[k],source[k])
                self.assertEqual(row['taxonomy']['acceptedName'], row['scientificName'])
                self.assertFalse(row['productionEligible'])
                self.assertEqual(row['humanReview'],'PENDING')
                self.assertTrue(row['assessments'])
                self.assertTrue(all((ROOT/path).is_file() for path in row['evidence']))
                self.assertEqual(checksum(ROOT/source['master']),row['nativeSHA256'])
                for key in ('display','thumbnail'):
                    digest = row[key+'SHA256']
                    self.assertEqual(checksum(PACK/source[key]),digest)
                self.check_draft(drafts,row)

    def check_draft(self, drafts, row):
        draft, = [d for d in drafts if (d['speciesId'],d['revision']) ==
                  (row['speciesId'],row['revision'])]
        self.assertEqual(draft['status'],'DRAFT_PENDING_HUMAN_REVIEW')
        self.assertIsNone(draft['approval'])
        self.assertTrue(draft['alternativeText'].startswith('Illustration of '))
        for key in ('native','display','thumbnail'):
            self.assertEqual(draft[key+'SHA256'],row[key+'SHA256'])

    def test_revision(self):
        prev = load(PACK/'pilot-register.json')[7]
        r = load(REVIEW/'08/r3/revision.json')
        self.assertEqual(r['input'],prev['master'])
        self.assertEqual(r['speciesId'],prev['speciesId'])
        self.assertEqual(r['previousRevision'],prev['revision'])
        self.assertEqual(r['revision'],prev['revision']+1)
        self.assertIsNone(r['humanDecision'])
        self.assertFalse(r['productionEligible'])
        for key in ('native','display','thumbnail'):
            self.assertEqual(r['previous'][key],prev[key+'SHA256'])
            path = REVIEW/r[key]['path']
            actual = inspect(path)
            self.assertEqual(actual['sha256'],r[key]['sha256'])
            self.assertNotEqual(actual['sha256'],r['previous'][key])
            self.assertEqual(actual['mode'],'RGBA')
            r[key+'SHA256'] = actual['sha256']
            if key != 'native':
                self.assertTrue(actual['safe'])
                self.assertEqual(max(actual['size']),1024 if key=='display' else 256)
                self.assertLessEqual(actual['bytes'],300000 if key=='display' else 40000)
        self.check_draft(load(REVIEW/'alternative-text.json'),r)
