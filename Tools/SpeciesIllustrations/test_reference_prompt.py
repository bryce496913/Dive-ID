import unittest

from reference_prompt import DEFAULT, assemble, groups, image_input, load, resolve, ROOT

PACK = ROOT / 'Reports/IllustrationReview/CX-004'


class ReferenceTests(unittest.TestCase):
    def test_inventory(self):
        rows = load(PACK/'CX-005-pilot.json')
        self.assertEqual(15, len({r['speciesId'] for r in rows}))
        for row in rows:
            master, request = resolve(row['speciesId'])
            self.assertEqual(row['description'], master['description'])
            self.assertEqual(request['identitySHA256'], row['identitySHA256'])
            self.assertEqual(request['appearanceSHA256'], row['appearanceSHA256'])
            self.assertIn(row['template'], groups())

    def test_group_coverage(self):
        rules = load(DEFAULT/'composition-rules.json')
        self.assertEqual(set(groups()), set(rules['groups']))
        for rule in rules['groups'].values():
            self.assertIn(rule['presentationGroup'], rules['ratios'])
            self.assertTrue(rule['material'])

    def test_controls(self):
        for key in ('reef', 'tang', 'shark'):
            study = load(PACK/(key+'.json'))
            packet = assemble(study)
            self.assertIn(study['scientificName'], packet['prompt'])
            self.assertIsNone(packet['approval'])
            self.assertEqual('STUDY_ONLY', packet['readiness'])
            self.assertEqual(packet, load(PACK/key/'packet.json'))
            self.assertTrue(set(study['productionHolds']) <= set(packet['warnings']))
            for change in (dict(reviewEvidence=None), dict(uncertainties=['unknown']), dict(evidence=[])):
                self.assertEqual('BLOCKED', assemble(dict(study, **change))['readiness'])
            self.assertEqual(packet, assemble(study))
            self.assertNotIn('1200', packet['output'])

    def test_substitution(self):
        study = load(PACK/'reef.json')
        with self.assertRaises(ValueError):
            assemble(dict(study, variant='juvenile'))
        with self.assertRaises(ValueError):
            assemble(dict(study, scientificName='Other species'))
        with self.assertRaises(ValueError):
            assemble(dict(study, groupReference={'kind':'photograph'}))

    def test_modified_bytes(self):
        with self.assertRaises(ValueError):
            image_input('style', dict(source='Reports/IllustrationReview/CX-003/review/A/master.png',
                                      sha256='0'*64))

    def test_verified_input(self):
        path = 'Reports/IllustrationReview/CX-003/review/C'
        native = load(ROOT/path/'generation-record.json')['native']
        # Byte verification only, no reference selection or model call.
        self.assertEqual(image_input('test', dict(source=path+'/master.png',
                                                  sha256=native['sha256']))['role'], 'test')

    def test_missing_reference(self):
        with self.assertRaises(ValueError):
            image_input('style', dict(source='missing.png', sha256='0'*64))

    def test_originals(self):
        from reference_prompt import checksum
        spec = load(DEFAULT/'master-reference.json')
        self.assertIsNone(spec['productionApproval'])
        self.assertEqual(spec['sha256'], checksum(PACK.parent/'CX-003/review/B/master.png'))
        for key in ('master','reef','tang','shark'):
            record = load(PACK/key/'generation-record.json')
            self.assertEqual(record['native']['sha256'], checksum(ROOT/record['source']))
            self.assertIsNone(record['approval'])
            for name in ('display','thumbnail'):
                self.assertEqual(record[name]['sha256'], checksum(PACK/key/(name+'.webp')))
