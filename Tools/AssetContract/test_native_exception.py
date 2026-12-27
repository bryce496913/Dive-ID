"""Synthetic evidence in temporary directories only."""
import json
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

from test_asset_contract import Batch, CATALOGUE, contract


class NativeExceptionTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.batch = Batch(tmp.name)
        patcher = patch.object(contract, 'DECISIONS', Path(tmp.name))
        patcher.start()
        self.addCleanup(patcher.stop)
        self.asset = self.batch.record['assets'][0]
        self.rev = self.asset['revisions'][0]
        # Keep the synthetic chronology independent of the checkout date.
        for event in self.rev['history']:
            event['date'] = '2020-01-01'
        self.rev['provenance']['generatedDate'] = '2020-01-01'
        self.rev['approval']['approvedDate'] = '2020-01-01'
        self.rev['master'].update(width=1371, height=1147, sha256='a'*64)
        self.native = dict(width=1371, height=1147, sha256='a'*64, upscaled=False)
        self.rev['provenance']['nativeSource'] = self.native.copy()
        self.review = self.rev['nativeException'] = dict(
            decision='approved_native_exception', reviewerRole='human_owner',
            reviewedBy='Example Reviewer', reviewedDate='2020-01-01',
            decisionFile='synthetic-decision.json', ownerReply='Synthetic test only. Accept this size.',
            assetID=self.asset['assetID'], revision=1, native=self.native.copy(),
            displaySHA256=self.rev['display']['sha256'],
            thumbnailSHA256=self.rev['thumbnail']['sha256'],
            detailReview=dict(result='passed', findings='Eye markings remain distinct at native size.'),
            deviceReview=dict(result='passed', device='Example handset', os='iOS 18',
                              findings='Dark fin margins visible in row and on page.'))
        self.decision = contract.DECISIONS / self.review['decisionFile']
        self.decision.write_text(json.dumps(self.review))
        self.rev['approval']['fingerprint'] = contract.approval_fingerprint(self.asset, self.rev)

    def pending(self):
        del self.asset["revisions"][1:]
        self.rev['history'].pop()
        self.rev['approval'] = None

    def errors(self):
        return contract.validate_record(self.batch.record, CATALOGUE)[0]

    def test_reviewed_pending_and_approved_without_a_new_floor(self):
        self.assertEqual(self.errors(), [])
        self.assertEqual(self.batch.check(), [])
        self.pending()
        self.assertEqual(self.errors(), [])
        self.assertTrue(self.batch.check())

    def test_missing_and_incomplete(self):
        self.pending()
        for field in list(self.review):
            with self.subTest(field=field):
                value = self.review.pop(field)
                self.assertTrue(self.errors())
                self.review[field] = value
        del self.rev['provenance']['nativeSource']
        self.assertTrue(self.errors())
        del self.rev['nativeException']
        self.assertTrue(self.errors())

    def test_missing_changed_or_malformed_retained_decision(self):
        self.decision.unlink()
        self.assertTrue(self.batch.check())
        for content in ('{', '{}', json.dumps(dict(self.review, revision=True))):
            self.decision.write_text(content)
            self.assertTrue(self.errors())

    def test_mismatches_before_approval(self):
        self.pending()
        for obj, field, value in [
            (self.review, 'assetID', self.batch.record['assets'][1]['assetID']),
            (self.review, 'revision', 2), (self.review, 'displaySHA256', 'd'*64),
            (self.review, 'thumbnailSHA256', 'e'*64), (self.review, 'reviewedBy', ' Codex '),
            (self.review, 'reviewedBy', ' '), (self.review, 'reviewerRole', 'agent'),
            (self.review, 'decision', 'pending'), (self.review, 'decisionFile', 'pending'),
            (self.review, 'reviewedDate', '2019-12-31'), (self.review, 'reviewedDate', '2026-02-30'),
            (self.review, 'reviewedDate', '2020-01-02'),
            (self.review['detailReview'], 'result', 'failed'),
            (self.review['deviceReview'], 'findings', '  '),
            (self.review['deviceReview'], 'device', 'iPhone Simulator'),
            (self.review['deviceReview'], 'result', 'not_run'),
            (self.rev['master'], 'width', 1372), (self.rev['master'], 'height', 1148),
            (self.rev['master'], 'sha256', 'f'*64), (self.review['native'], 'upscaled', True),
            (self.rev['provenance']['nativeSource'], 'width', 1024),
        ]:
            with self.subTest(field=field, value=value):
                previous = obj[field]
                obj[field] = value
                self.decision.write_text(json.dumps(self.review))
                self.assertTrue(self.errors())
                obj[field] = previous

    def test_preferred_size_does_not_accept_a_carried_exception(self):
        self.pending()
        for item in (self.rev['master'], self.rev['provenance']['nativeSource'], self.review['native']):
            item['width'] = 2048
        self.decision.write_text(json.dumps(self.review))
        self.assertTrue(any('unexpected native exception' in e for e in self.errors()))
        del self.rev['nativeException']
        self.assertEqual(self.errors(), [])

    def test_changed_output_rejected_even_with_retained_decision(self):
        self.pending()
        for kind in ('display', 'thumbnail'):
            self.rev[kind]['sha256'] = 'c'*64
            self.assertTrue(any('stale '+kind in e for e in self.errors()))

    def test_cannot_inflate_to_preferred_size(self):
        self.pending()
        self.rev['master']['width'] = 2048
        self.assertTrue(self.errors())
        del self.rev['nativeException']
        self.assertTrue(self.errors())
        del self.rev['provenance']['nativeSource']
        self.rev['provenance']['edits'].append('Upscaled to 2048')
        self.assertTrue(self.errors())

    def test_approval_covers_decision_and_manifest_rechecks_records(self):
        self.review['deviceReview']['findings'] += ' Changed.'
        self.decision.write_text(json.dumps(self.review))
        self.assertTrue(any('changed since' in e for e in self.batch.check()))
        del self.rev['nativeException']
        self.assertTrue(any('2048' in e for e in self.batch.check()))

    def test_independent_gates(self):
        for check in self.rev['checks']:
            with self.subTest(check=check):
                self.rev['checks'][check] = 'failed'
                self.assertTrue(self.batch.check())
                self.rev['checks'][check] = 'passed'
        evidence = self.rev['evidence']
        self.rev['evidence'] = []
        self.assertTrue(self.batch.check())
        self.rev['evidence'] = evidence
        self.rev['approval'] = None
        self.assertTrue(self.batch.check())
