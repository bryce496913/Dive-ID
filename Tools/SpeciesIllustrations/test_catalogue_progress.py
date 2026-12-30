import csv
import unittest

from catalogue_progress import expansion_holds, BASE, EXPORT, PROGRESS, load, pilots, unique, verify_checkpoint


class CatalogueProgressTests(unittest.TestCase):
    def test_duplicate(self):
        with self.assertRaises(ValueError):
            unique([{'speciesId':'one'}]*2)

    def test_coverage(self):
        with (PROGRESS/'primary.csv').open() as f:
            rows=unique(list(csv.DictReader(f)))
        self.assertEqual(rows.keys(),unique(load(EXPORT/'image_generation_queue.json')['requests']).keys())
        self.assertEqual({i for i,r in rows.items() if r['batch']=='deferred'},expansion_holds())
        for i in expansion_holds():
            self.assertEqual(rows[i]['status'],'blocked')
            self.assertFalse(rows[i]['master'])
        accepted=pilots()
        self.assertEqual(len(accepted),20)
        for sid,pilot in accepted.items():
            self.assertEqual(rows[sid]['batch'],'pilot')
            self.assertEqual(int(rows[sid]['revision']),pilot['revision'])
        for path in BASE.glob('*/order.json'):
            self.assertEqual(load(path),[s for s,r in rows.items() if r['batch']==path.parent.name])
        for path in BASE.rglob('checkpoint.json'):
            checkpoint=verify_checkpoint(path)
            row=rows[checkpoint['id']]
            self.assertEqual(row['batch'],checkpoint['batch'])
            self.assertEqual(row['eligible'],'False')
            self.assertEqual(row['human'],'pending')
            self.assertFalse(checkpoint['productionEligible'])

    def test_rejected_original_counts_without_export(self):
        from catalogue_progress import rejected_original
        folder=next((BASE/'009').glob('*/rejected.json')).parent
        self.assertEqual(rejected_original(folder),folder/'native.png')
        self.assertFalse((folder/'checkpoint.json').exists())
        with (PROGRESS/'primary.csv').open() as f:
            row=unique(list(csv.DictReader(f)))[folder.name]
        self.assertGreaterEqual(int(row['attempts']),2)
        self.assertNotEqual(row['revision'],'1')
        self.assertEqual(row['eligible'],'False')
