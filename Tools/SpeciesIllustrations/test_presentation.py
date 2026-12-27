import unittest

from PIL import Image
from presentation import OUT, ROOT, centered_shift, checksum, layout, load, margins


class PresentationTests(unittest.TestCase):
    def test_faint_edges(self):
        im = Image.new('RGBA',(16,10))
        im.paste((255,255,255,255),(6,2,14,8))
        im.putpixel((0,5),(255,255,255,1))
        strict, visible = margins(im,1), margins(im,8)
        self.assertEqual(strict,[0,2,2,2])
        self.assertEqual(visible,[6,2,2,2])
        self.assertEqual(centered_shift({'margins':{'1':strict,'8':visible}}),[0,0])

    def test_layout(self):
        self.assertEqual(layout((1024,512),64,3),('thumbnail',(255,192),9))
        self.assertEqual(layout((1024,512),96,3),('display',(384,288),9))
        self.assertEqual(layout((512,1024),0,3),('display',(1083,1203),24))
        self.assertEqual(layout((1024,512),120,2),layout((1024,512),108,2))

    def test_proof_inventory(self):
        rows = load(OUT/'measurements.json')
        self.assertEqual(len(rows),20)
        self.assertEqual(len({r['speciesId'] for r in rows}),20)
        self.assertEqual([(r['id'],r['debugRevision'],r['revision']) for r in rows
                          if r['debugRevision']!=r['revision']],[('08',2,3)])
        for r in rows:
            self.assertFalse(r['productionEligible'])
            self.assertEqual(len(r['layouts']),10)
            for key in ('native','display','thumbnail'):
                record = r[key]
                self.assertEqual(checksum(ROOT/record['path']),record['sha256'])
                with Image.open(ROOT/record['path']) as im:
                    for t in (1,8,128):
                        self.assertEqual(margins(im,t),record['margins'][str(t)])
