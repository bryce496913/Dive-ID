import unittest
from pilot import PACK, ROOT, load, process, checksum
from reference_prompt import resolve


class PilotTests(unittest.TestCase):
    def test_review_set(self):
        rows = load(PACK/'pilot-register.json')
        self.assertEqual(len(rows), 20)
        self.assertEqual(len({r['speciesId'] for r in rows}), 20)
        for r in rows:
            folder = PACK/r['id']
            with self.subTest(pilot=r['id']):
                master, queue = resolve(r['speciesId'])
                research = load(folder/'research.json')
                self.assertEqual(research['catalogue'], master)
                self.assertEqual(research['queue'], queue)
                review = load(folder/'review.json')
                self.assertEqual(r, {k:review[k] for k in r})
                self.assertEqual(load(folder/'qa-report.json')['sha256'], r['nativeSHA256'])
                self.assertEqual(load(folder/'packet.json')['speciesId'],r['speciesId'])
                self.assertEqual(checksum(ROOT/r['master']),r['nativeSHA256'])
                self.assertFalse(r['humanDecision'])
                self.assertTrue((folder/'technical.json').is_file())
                metrics = process(folder)
                for key, edge, cap in [('display',1024,300000),('thumbnail',256,40000)]:
                    self.assertEqual(checksum(PACK/r[key]), r[key+'SHA256'])
                    self.assertEqual(max(metrics[key]['size']),edge)
                    self.assertLessEqual((PACK/r[key]).stat().st_size,cap)
                self.assertTrue(metrics['display']['safe'])
                if r['revision']==2:
                    self.assertEqual(research['revisionSource']['sha256'],
                                     load(folder/'r1/technical.json')['native']['sha256'])
