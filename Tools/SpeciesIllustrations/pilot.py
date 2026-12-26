"""Rebuild CX-005 review WebPs and index without submitting generations."""
import json
import time
from PIL import Image
from reference_prompt import ROOT, load, checksum, assemble
from reference_sheets import measure

PACK = ROOT/'Reports/IllustrationReview/CX-005'


def save(path, value):
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False)+'\n')


def inspect(path):
    result = measure(path)
    w, h = result['size']
    x, y, u, v = result['alphaBounds']
    result['margins'] = [round(n/max(w,h), 4) for n in (x,y,w-u,h-v)]
    result['safe'] = all(.03 <= n <= .06 for n in result['margins'])
    return result


def process(folder):
    start = time.monotonic()
    origin = load(folder/'origin.json')
    research = load(folder/'research.json')
    packet = load(folder/'packet.json')
    if 'reused' not in origin and packet != assemble(research):
        raise ValueError('stale packet')
    src = ROOT/origin['reused'] if 'reused' in origin else folder/'native.png'
    from reference_prompt import groups
    variant = 'adult_male' if folder.name in ('05','06') else 'adult'
    view = groups()[research['group']]['view']
    revision = 2 if (folder/'r1').exists() else 1
    stem = f"{research['speciesId']}-illus-{variant}-{view}-r{revision}"
    files = {'display': PACK/'display'/(stem+'.webp'),
             'thumbnail': PACK/'thumbnails'/(stem+'-thumb.webp')}
    report = folder/'technical.json'
    if report.exists() and load(report)['processing']=='cx005.3':
        record = load(report)
        for name, path in [('native',src),*files.items()]:
            if checksum(path) != record[name]['sha256']:
                raise ValueError(f'Changed bytes at {path}, create a separate revision')
        return record
    record = dict(source=str(src.relative_to(ROOT)), native=inspect(src),
                  processing='cx005.3', colour='sRGB assumed if untagged')
    with Image.open(src) as im:
        assert im.mode == 'RGBA' and im.getchannel('A').getextrema()[0] == 0
        x,y,u,v = im.getbbox()
        pad = round(max(u-x,v-y)/23)
        framed = im.crop((x-pad,y-pad,u+pad,v+pad))
    for key, edge, limit in [('display',1024,300000),('thumbnail',256,40000)]:
        path = files[key]
        path.parent.mkdir(exist_ok=True)
        size = tuple(round(edge*n/max(framed.size)) for n in framed.size)
        if min(size) < edge/4:
            raise ValueError('Extreme aspect ratio')
        tile = framed.resize(size,Image.Resampling.LANCZOS)
        if edge == 1024:
            framed = tile
        if key == 'thumbnail':
            # Faint isolated pixels can disappear during reduction. Recenter
            # the surviving nonzero alpha without thresholding membranes.
            x,y,u,v = tile.getbbox()
            if not all(8 <= n <= 15 for n in (x,y,size[0]-u,size[1]-v)):
                content = tile.crop((x,y,u,v))
                scale = min((n-18)/m for n,m in zip(size,content.size))
                fitted = content.resize(tuple(round(n*scale) for n in content.size),
                                        Image.Resampling.LANCZOS)
                tile = Image.new('RGBA',size)
                tile.paste(fitted,tuple((n-m)//2 for n,m in zip(size,fitted.size)))
        for quality in (90,87,84,80):
            tile.save(path,quality=quality,method=4)
            if path.stat().st_size <= limit:
                break
        metric = inspect(path)
        assert tuple(metric['size']) == size and metric['mode']=='RGBA'
        record[key] = dict(metric, quality=quality, withinLimit=metric['bytes']<=limit)
    record['seconds'] = round(time.monotonic()-start,3)
    save(report,record)
    return record


if __name__ == '__main__':
    progress = {}
    for folder in sorted(PACK.glob('[0-9][0-9]')):
        if not (folder/'origin.json').exists():
            progress[folder.name] = 'planned'
            continue
        result = process(folder)
        progress[folder.name] = result['native']['sha256']
        print(folder.name, result['native']['size'],result['native']['alpha8'],
              *[(result[k]['bytes'],result[k]['safe']) for k in ('display','thumbnail')])
    save(PACK/'progress.json',progress)
