"""Offline pipeline regression checks. All writes go to temporary staging."""
import shutil
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from PIL import Image, ImageCms
from image_processing import colour, frame, resize, transparency
from presentation import DEBUG, ROOT, checksum, load, validate_debug
from process import CONFIG, pilot_records, run, validate_record, verified


class ProcessingTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.out = Path(tmp.name)/'trial'
        self.cfg = load(CONFIG)
        self.rows = pilot_records()

    def test_identity_and_provenance(self):
        r = self.rows[0]
        for change in [dict(revision=0),dict(revision=3),dict(speciesId=self.rows[1]['speciesId']),
                       dict(origin='missing'),dict(generationSHA256='bad'),dict(nativeSHA256='bad'),
                       dict(scientificName='wrong'),dict(productionEligible=True),dict(approval='yes')]:
            with self.subTest(change=change), self.assertRaises((ValueError,FileNotFoundError)):
                validate_record(dict(r,**change))
        with self.assertRaises(FileNotFoundError):
            verified('absent-master.png',r['nativeSHA256'])

    def test_dry_and_isolated_errors(self):
        a,b,c = self.rows[:3]
        items = list(run([a,a,dict(b,origin='missing'),c],['contract'],[],self.out,dry=True))
        self.assertEqual([bool(i['errors']) for i in items],[True,True,True,False])
        self.assertEqual(len(items[3]['outputs']),2)
        self.assertFalse(self.out.exists())

    def test_batch_single_recovery_and_immutability(self):
        rows = self.rows[:2]
        def execute(records,keys=()):
            results = list(run(records,['contract'],keys,self.out,cfg=self.cfg))
            for result in results:
                self.assertFalse(result['errors'],result['errors'])
            return [result['outputs'] for result in results]
        original = execute(rows)
        files = list(self.out.rglob('*.webp'))
        self.assertEqual(len(files),4)
        before = {p:checksum(p) for p in files}
        for p in files:
            with Image.open(p) as im:
                self.assertEqual(max(im.size),256 if '-thumb' in p.name else 1024)
        self.assertEqual(execute(rows),original)
        self.assertEqual(set(files),set(self.out.rglob('*.webp')))
        thumb, = self.out.glob('contract/01/*/thumbnails/*webp')
        thumb.unlink()
        self.assertEqual(execute(rows[:1],['thumbnail'])[0],[original[0][1]])
        self.cfg['profiles']['contract']['quality'] = 81
        execute(rows[:1],['thumbnail'])
        self.assertEqual(len(list(self.out.rglob('*.webp'))),5)
        self.assertEqual({p:checksum(p) for p in files},before)
        for meta in self.out.rglob('record.json'):
            self.assertIsNone(load(meta)['approval'])
            self.assertFalse(load(meta)['productionEligible'])
        for r in rows:
            self.assertEqual(checksum(ROOT/r['master']),r['nativeSHA256'])
        thumb.write_bytes(b'changed')
        self.assertTrue(next(run(rows[:1],['contract'],['thumbnail'],self.out))['errors'])
        self.assertEqual(thumb.read_bytes(),b'changed')

    def test_alpha(self):
        for fill in ['white',(0,0,0,0)]:
            with self.assertRaises(ValueError):
                transparency(Image.new('RGBA',(16,16),fill),self.cfg)
        im = Image.new('RGBA',(32,32),(0,255,0,0))
        im.paste((255,0,0,255),(8,8,24,24))
        im.putpixel((1,2),(255,0,0,1))
        im.putpixel((11,11),(0,0,0,0))
        info = transparency(im,self.cfg)
        self.assertEqual(info['outsideLargest'],1)
        self.assertEqual(info['enclosedTransparent'],1)
        self.assertNotEqual(info['bounds']['1'],info['bounds']['8'])
        canvas,meta = frame(im,.045)
        self.assertEqual(canvas.getpixel((meta['pad'],meta['pad']))[3],1)
        self.assertEqual(im.getpixel((1,2))[3],1)
        self.assertFalse(resize(im,16,self.cfg).getchannel('G').getbbox())
        with self.assertRaises(ValueError):
            resize(im,64,self.cfg)

    def test_colour(self):
        im = Image.new('RGBA',(3,3),(27,33,56,17))
        self.assertEqual(colour(im)[1]['status'],'unknown_untagged')
        self.assertEqual(colour(im,dict(space='sRGB',evidence='spec'))[1]['status'],'documented_untagged')
        for info in [dict(icc_profile=b'bad'),dict(gamma=.7),dict(srgb=0,gamma=.9)]:
            im.info=info
            with self.assertRaises(ValueError):
                colour(im)
        im.info=dict(srgb=0)
        self.assertEqual(colour(im)[1]['status'],'declared_sRGB')
        im.info=dict(icc_profile=ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes())
        result,info = colour(im)
        self.assertEqual(info['status'],'ICC_sRGB')
        self.assertEqual(result.getpixel((0,0))[3],17)

    def test_debug_explicit_revision(self):
        selection = load(ROOT/'Tools/PilotIllustrations/selection.json')['pilots']
        assets = load(DEBUG/'IllustrationManifest.json')['assets']
        shutil.copytree(DEBUG,self.out)
        row = self.rows[7]
        chosen = next(s for s in selection if s['id']=='08')
        asset = next(a for a in assets if a['speciesID']==row['speciesId'])
        chosen['revision']=asset['revision']=3
        for key,item in row['current'].items():
            source = ROOT/item['path']
            path = Path(source.parent.name)/source.name
            shutil.copyfile(source,self.out/path)
            asset[key].update(path=str(path),sha256=item['sha256'])
        validate_debug(selection,assets,self.out)
        chosen['revision']=asset['revision']=4
        with self.assertRaises(ValueError):
            validate_debug(selection,assets,self.out)
        chosen['revision']=asset['revision']=3
        asset['display']['sha256']='unlisted'
        with self.assertRaises(ValueError):
            validate_debug(selection,assets,self.out)

    def test_owner_policy(self):
        from process import POLICY, native_review, profile_review, review_output
        profiles = self.cfg['profiles']
        self.assertEqual(profiles[POLICY['standard']]['quality'],90)
        self.assertEqual(profiles[POLICY['reducedAfterVisualReview']]['quality'],80)
        self.assertTrue(profiles[POLICY['experimentalIntermediate']]['experimental'])
        self.assertIn('visual review',profile_review('compact'))
        self.assertIn('exclude from app',profile_review('medium'))
        self.assertEqual(native_review(2048),'meets preference')
        for edge in (1536,1774,2047):
            self.assertEqual(native_review(edge),'individual exception review')
        self.assertEqual(native_review(1371),'separate native detail review')
        findings = ['group aspect ratio','strict margins']
        entry = dict(source=self.rows[8],width=1024,height=701,issues=list(findings))
        self.assertEqual(review_output(entry),dict(presentationGroup='landscape',issues=['strict margins']))
        self.assertEqual(entry['issues'],findings)
        self.assertEqual(review_output(dict(entry,width=701))['issues'][-1],'group aspect ratio')
        other = dict(self.rows[8],assetID='another-view')
        self.assertEqual(review_output(dict(entry,source=other))['issues'],findings)

    def test_contract_amendment_and_replay(self):
        from unittest.mock import patch
        from prompts import CC002, CX006_R1, CONTRACT_DIGESTS, draft_profile
        active = ROOT/'Docs/assets/ASSET_CONTRACT.md'
        self.assertEqual(checksum(active),CX006_R1)
        self.assertEqual(CONTRACT_DIGESTS,{CC002,CX006_R1})
        self.assertNotEqual(CC002,CX006_R1)
        self.assertTrue(draft_profile())
        # Simulate a frozen checkout and an unreviewed change independently
        # of the installed image codec. Any other checksum must fail closed.
        for sha in (CC002, '0'*64):
            with patch('process.checksum',side_effect=lambda path: sha if path==active else checksum(path)):
                result = run(self.rows[:1],['contract'],[],self.out,dry=True)
                if sha == CC002:
                    self.assertEqual(next(result)['errors'],[])
                else:
                    with self.assertRaisesRegex(ValueError,'Reconcile'):
                        next(result)
