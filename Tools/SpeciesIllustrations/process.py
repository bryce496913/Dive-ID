"""Offline candidate processing. No generation, approval or integration commands."""
import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
from io import BytesIO
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import time

from PIL import Image, ImageOps, features, __version__ as pillow
from image_processing import colour, encode, frame, resize, transparency
from presentation import PACK, ROOT, SCIENCE, load, checksum
from prompts import CONTRACT_DIGESTS, digest, groups, require
from reference_prompt import DEFAULT, resolve
sys.path.insert(0, str(ROOT/'Tools'))
from AssetContract.contract import file_errors

REPORT = PACK.parent/'CX-006'
CONFIG = Path(__file__).with_name('processing.json')
ENGINE = 'cx006.1'
# Review decisions do not alter the pixel recipe or historical file identities.
POLICY = load(CONFIG.with_name('review_policy.json'))


def native_review(edge):
    if edge >= POLICY['preferredNative']:
        return 'meets preference'
    if edge >= POLICY['firstReviewMinimum']:
        return 'individual exception review'
    return 'separate native detail review'


def profile_review(profile):
    if profile == POLICY['standard']:
        return 'standard candidate'
    if profile == POLICY['reducedAfterVisualReview']:
        return 'reduced storage pending visual review'
    if profile == POLICY['experimentalIntermediate']:
        return 'experimental only, exclude from app'
    return 'comparison only'


def review_output(entry):
    """Reassess the presentation rule without changing the frozen measurement."""
    r = entry['source']
    rules = load(DEFAULT/'composition-rules.json')
    original = rules['groups'][r['group']]['presentationGroup']
    group = POLICY['presentationByAsset'].get(r['assetID'],original)
    findings = list(entry['issues'])
    if group != original:
        ratio = rules['ratios'][group]
        findings = [issue for issue in findings if issue!='group aspect ratio']
        if ratio and not ratio[0]<=entry['width']/entry['height']<=ratio[1]:
            findings.append('group aspect ratio')
    return dict(presentationGroup=group,issues=findings)


def pilot_records():
    science = {r['id']:r for r in load(SCIENCE/'scientific-register.json')}
    rows = []
    for r in load(PACK/'pilot-register.json'):
        key = r['id']
        record = {k:r[k] for k in ('id','speciesId','scientificName','commonName','variant',
                                    'view','group','revision','master','nativeSHA256','style')}
        record['assetID'] = f"illus:{r['speciesId']}:{r['variant']}:{r['view']}"
        record['review'] = science[key]['remainingUncertainty']
        record['current'] = {k:dict(path=str((PACK/r[k]).relative_to(ROOT)),sha256=r[k+'SHA256'])
                             for k in ('display','thumbnail')}
        generation, origin = PACK/key/'packet.json', PACK/key/'origin.json'
        if key == '08':
            generation = origin = SCIENCE/'08/r3/revision.json'
            try:
                lion = load(generation)
                for part in ('display','thumbnail','native'):
                    require(lion[part],'path sha256')
                if lion['revision']!=3 or not lion['review']:
                    raise ValueError('Missing correction')
            except (OSError,ValueError,KeyError,TypeError):
                # Never fall back to r2 when r3 data is unavailable.
                rows.append(dict(record,revision=3,generation=str(generation.relative_to(ROOT)),
                                 origin=str(generation.relative_to(ROOT)),generationSHA256='unavailable'))
                continue
            record.update(revision=lion['revision'],master=str((SCIENCE/lion['native']['path']).relative_to(ROOT)),
                          nativeSHA256=lion['native']['sha256'],review=record['review']+[lion['review']])
            record['current'] = {k:dict(path=str((SCIENCE/lion[k]['path']).relative_to(ROOT)),
                                        sha256=lion[k]['sha256']) for k in record['current']}
        for name,path in [('generation',generation),('origin',origin)]:
            record[name] = str(path.relative_to(ROOT))
            record[name+'SHA256'] = checksum(path) if path.is_file() else None
        rows.append(record)
    return rows


def verified(path, expected):
    file = (ROOT/path).resolve()
    if not file.is_relative_to(ROOT) or checksum(file)!=expected:
        raise ValueError('Invalid path or checksum: '+str(path))
    return file


def validate_record(r):
    require(r,'id speciesId scientificName commonName variant group view assetID master nativeSHA256 style generation origin')
    if not re.fullmatch('[a-zA-Z0-9_-]+',r['id']) or r.get('approval') is not None or r.get('productionEligible'):
        raise ValueError('Invalid candidate record')
    if type(r['revision']) is not int or r['revision']<1:
        raise ValueError('Invalid revision')
    row,request = resolve(r['speciesId'])
    if any(r[k]!=row[k] for k in ('scientificName','commonName')):
        raise ValueError('Catalogue identity mismatch')
    if r['assetID']!=f"illus:{r['speciesId']}:{r['variant']}:{r['view']}" or not re.fullmatch(
            '[a-z0-9_-]+',r['variant']) or r['view']!=groups()[r['group']]['view']:
        raise ValueError('Asset identity or group view mismatch')
    gen = load(verified(r['generation'],r['generationSHA256']))
    origin = load(verified(r['origin'],r['originSHA256']))
    require(gen,'speciesId prompt')
    # Legacy packets predate native digests and explicit revision fields.
    packet = (ROOT/r['generation']).resolve()
    if packet.is_relative_to(PACK) or packet == SCIENCE/'08/r3/revision.json':
        pins = load(CONFIG.with_name('pilot-sources.json'))
        if pins.get(r['id'])!=digest(r):
            raise ValueError('Changed historical source mapping')
    elif (not gen.get('native',{}).get('sha256') or 'revision' not in gen or
          gen.get('variant')!=r['variant'] or gen.get('group')!=r['group'] or
          gen.get('view')!=r['view'] or 'review' not in r):
        raise ValueError('Incomplete source binding')
    if gen['speciesId']!=r['speciesId'] or gen.get('revision',r['revision'])!=r['revision']:
        raise ValueError('Generation identity mismatch')
    if gen.get('variant',request['variantKey'])!=r['variant']:
        if r['variant']!='adult_male' or 'male' not in gen['prompt'].lower():
            raise ValueError('Unsubstantiated variant')
    if gen.get('versions',gen).get('styleVersion')!=r['style']:
        raise ValueError('Style mismatch')
    if gen.get('promptSHA256') and hashlib.sha256(gen['prompt'].encode()).hexdigest()!=gen['promptSHA256']:
        raise ValueError('Changed prompt')
    if not origin.get('tool') and origin.get('reused')!=r['master']:
        raise ValueError('Missing origin')
    if gen.get('native',{}).get('sha256',r['nativeSHA256'])!=r['nativeSHA256']:
        raise ValueError('Generation digest mismatch')
    return verified(r['master'],r['nativeSHA256'])


def ingest(r,cfg,out=None,check=False):
    file = validate_record(r)
    with file.open('rb') as stream:
        header = stream.read(25)
    with Image.open(file) as source:
        if (source.format!=cfg['source'] or source.n_frames!=1 or source.mode!=cfg['mode']
                or header[24]!=8):
            raise ValueError('Need a single 8-bit RGBA PNG')
        source.load()
        managed,info = colour(source,r.get('colourSpecification'))
        im = managed.copy()
        if info.get('maxChannelDelta',0)>2 and out is not None:
            preview = Image.new('RGB',(1024,512),'#777777')
            for offset,original in [(0,source),(512,im)]:
                tile = ImageOps.contain(original,(512,512),Image.Resampling.LANCZOS)
                preview.paste(tile,(offset,0),tile)
            buf = BytesIO()
            preview.save(buf,format='PNG')
            sha = hashlib.sha256(buf.getvalue()).hexdigest()
            path = Path('colour')/r['id']/(sha+'.png')
            if check:
                if checksum(out/path)!=sha:
                    raise ValueError('Changed colour proof')
            else:
                immutable(out/path,buf.getvalue())
            info.update(comparison=str(path),sha256=sha)
    alpha = transparency(im,cfg)
    holds = ['fresh human review','scientific review','device review']
    if max(im.size)<cfg['minimumNative']:
        holds.append('native below 2048')
    if info['status'] in ('unknown_untagged','ICC_alternative'):
        holds.append('source colour review')
    if not alpha['bounds']['1']['safe']:
        holds.append('native margin')
    if alpha['edgePixels'] or alpha['outsideLargest'] or alpha['enclosedTransparent'] or alpha['possibleMatte']:
        holds.append('inspect edges, components and holes')
    return im,dict(source=r,size=im.size,bytes=file.stat().st_size,colour=info,alpha=alpha,
                   holds=holds,approval=None,productionEligible=False)


def immutable(path,data):
    """Publish complete bytes atomically. Never replace a conflicting file."""
    path.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as tmp:
        temp = Path(tmp.name)
        try:
            tmp.write(data)
            tmp.close()
            try:
                os.link(temp,path)
            except FileExistsError:
                if path.read_bytes()!=data:
                    raise ValueError('Immutable output conflict: '+str(path))
        finally:
            temp.unlink(missing_ok=True)


def issues(r,limit,size,length,alpha):
    problems = []
    if length>limit.get('limit',length):
        problems.append('byte cap')
    if min(size)<limit['minShort']:
        problems.append('short edge')
    if not alpha['bounds']['1']['safe']:
        problems.append('strict margins')
    rules = load(DEFAULT/'composition-rules.json')
    group = rules['groups'][r['group']]['presentationGroup']
    ratio = rules['ratios'][group]
    if ratio and not ratio[0]<=size[0]/size[1]<=ratio[1]:
        problems.append('group aspect ratio')
    return problems


def render(im,r,cfg,profile,key,out,check=False):
    spec = cfg['profiles'][profile]
    params = {k:v for k,v in cfg.items() if k!='profiles'}
    params.update(profile=profile,settings=spec,engine=ENGINE,pillow=pillow,webp=features.version('webp'))
    token = digest([r,params,key])
    stem = f"{r['speciesId']}-illus-{r['variant']}-{r['view']}-r{r['revision']}"
    folder = out/profile/r['id']/token[:16]
    name = {'display':'display/'+stem,'thumbnail':'thumbnails/'+stem+'-thumb',
            'medium':'experimental/'+stem+'-512'}[key]+'.webp'
    target,meta = folder/name,folder/'record.json'
    if not target.resolve().is_relative_to(out.resolve()) or not meta.resolve().is_relative_to(out.resolve()):
        raise ValueError('Output escapes staging')
    limit = cfg['renditions'][key]
    if meta.exists():
        entry = load(meta)
        if (entry['processingID']!=token or entry['parameters']!=params or entry['source']!=r or
                entry['path']!=name or entry['rendition']!=key or entry['approval'] is not None or
                entry['productionEligible'] is not False):
            raise ValueError('Changed record')
        if target.exists():
            problems = file_errors(entry,folder,key)
            if problems:
                raise ValueError(str(problems))
            with Image.open(target) as decoded:
                decoded.load()
                alpha = transparency(decoded,cfg)
                if (max(decoded.size)!=limit['edge'] or not entry['alphaPreservedByCodec']
                        or alpha['bounds']!=entry['alpha']['bounds']
                        or issues(r,limit,decoded.size,entry['bytes'],alpha)!=entry['issues']):
                    raise ValueError('Invalid decoded alpha')
            return entry
    if check:
        raise ValueError('Missing output or record: '+str(target))
    canvas, framing = frame(im,spec['pad'])
    tile = resize(canvas,limit['edge'],cfg)
    data,error = encode(tile,spec,cfg)
    alpha = transparency(tile,cfg)
    problems = issues(r,limit,tile.size,len(data),alpha)
    entry = dict(source=r,parameters=params,processingID=token,rendition=key,framing=framing,
                 width=tile.width,height=tile.height,path=name,bytes=len(data),format='webp',
                 sha256=hashlib.sha256(data).hexdigest(),alpha=alpha,alphaPreservedByCodec=True,
                 neutralRGB_RMSE=error,issues=problems,approval=None,productionEligible=False,
                 createdUTC=datetime.now(timezone.utc).isoformat())
    if meta.exists():
        if entry['sha256']!=load(meta)['sha256']:
            raise ValueError('Non-reproducible recovery')
        entry=load(meta)
    immutable(target,data)
    if file_errors(entry,folder,key):
        raise ValueError('Contract WebP validation failed')
    immutable(meta,(json.dumps(entry,indent=2,ensure_ascii=False)+'\n').encode())
    return entry


def run(rows,profiles,keys,out,mode='process',dry=False,cfg=None):
    cfg = cfg or load(CONFIG)
    if cfg['contract']!='1.0' or cfg['mode']!='RGBA' or cfg['source']!='PNG' or cfg['output']!='WEBP' or cfg['colour']!='sRGB':
        raise ValueError('Unsupported contract or format')
    if checksum(ROOT/'Docs/assets/ASSET_CONTRACT.md') not in CONTRACT_DIGESTS:
        raise ValueError('Reconcile changed contract')
    rows = [r if isinstance(r,dict) else {} for r in rows]
    duplicates = {k:Counter(str(r.get(k)) for r in rows) for k in ('id','assetID','nativeSHA256')}
    for r in rows:
        start = time.monotonic()
        result = dict(id=r.get('id'),outputs=[],errors=[],productionEligible=False)
        try:
            for field,counts in duplicates.items():
                if counts[str(r.get(field))]>1:
                    raise ValueError('Duplicate or conflicting '+field)
            im,result['inspection'] = ingest(r,cfg,None if dry or mode=='inspect' else out,mode=='validate')
            result['decision'] = POLICY['decision']
            result['nativeReview'] = native_review(max(im.size))
            for profile in profiles:
                spec = cfg['profiles'][profile]
                if profile=='current':
                    for current in r['current'].values():
                        verified(current['path'],current['sha256'])
                    continue
                for key in ([spec['only']] if 'only' in spec else ['display','thumbnail']):
                    if keys and key not in keys:
                        continue
                    if dry or mode=='inspect':
                        result['outputs'].append([profile,key])
                    else:
                        entry = render(im,r,cfg,profile,key,out,mode=='validate')
                        result['outputs'].append(dict(profile=profile,key=key,sha256=entry['sha256'],
                                                      usage=profile_review(profile),
                                                      processingID=entry['processingID'],
                                                      historicalIssues=entry['issues'],**review_output(entry)))
        except Exception as exc:
            result['errors'].append(f'{type(exc).__name__}: {exc}')
        result['seconds'] = round(time.monotonic()-start,4)
        yield result


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode',choices=['inspect','process','validate'])
    parser.add_argument('--records',type=Path)
    parser.add_argument('--ids',nargs='+')
    parser.add_argument('--profiles',nargs='+',choices=list(load(CONFIG)['profiles']),default=[POLICY['standard']])
    parser.add_argument('--only',choices=['display','thumbnail','medium'])
    parser.add_argument('--dry-run',action='store_true')
    parser.add_argument('--out',type=Path,default=REPORT/'candidates')
    args = parser.parse_args()
    rows = load(args.records) if args.records else pilot_records()
    if not isinstance(rows,list) or not rows:
        parser.error('Expected a nonempty list of source records')
    if args.only and not any(args.only in ([spec['only']] if 'only' in spec else ['display','thumbnail'])
                             for name,spec in load(CONFIG)['profiles'].items()
                             if name in args.profiles and name!='current'):
        parser.error('No selected profile produces this rendition')
    if args.ids:
        rows = [r for r in rows if isinstance(r,dict)]
        if set(args.ids)-{r.get('id') for r in rows}:
            parser.error('Unknown ID')
        rows = [r for r in rows if r.get('id') in args.ids]
    if args.out.resolve().is_relative_to(ROOT) and not args.out.resolve().is_relative_to(REPORT):
        parser.error('Use CX-006 or an external staging directory')
    failed = False
    for item in run(rows,args.profiles,[args.only] if args.only else [],args.out,args.mode,args.dry_run):
        print(json.dumps(item),flush=True)
        failed |= bool(item['errors'])
    raise SystemExit(int(failed))
