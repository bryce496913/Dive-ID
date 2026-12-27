"""Rebuild CX-006 review sheets and storage statistics from verified records."""
import argparse
from collections import defaultdict
from statistics import mean, median
from PIL import Image, ImageDraw, ImageFont, ImageOps
from process import REPORT, ROOT, CONFIG, load, checksum, verified, pilot_records
from image_processing import resize, geometry
from pilot import save

# Native diagnostic areas expressed as fractions of the full display canvas.
DETAILS = {'02':(.15,.42),'03':(.68,.11),'05':(.34,.25),'08':(.37,.29),
           '12':(.42,.22),'14':(.51,.73),'18':(.22,.26)}


def collect(out, rows):
    files = defaultdict(dict)
    records = defaultdict(dict)
    sources = {r['id']:r for r in rows}
    for r in rows:
        verified(r['master'],r['nativeSHA256'])
        for key,item in r['current'].items():
            files[r['id']]['current-'+key] = verified(item['path'],item['sha256'])
    for path in sorted(out.glob('*/*/*/record.json')):
        a = load(path)
        k = a['source']['id']
        name = a['parameters']['profile']+'-'+a['rendition']
        if name in files[k]:
            raise ValueError('Select a single processing run per profile and subject')
        f = path.parent/a['path']
        if (a['source']!=sources[k] or a['approval'] is not None or a['productionEligible']
                or not f.resolve().is_relative_to(path.parent.resolve()) or checksum(f)!=a['sha256']):
            raise ValueError(f)
        files[k][name] = f
        records[k][name] = a
    return files,records


def composite(im, size, bg):
    w,h = size
    result = Image.new('RGB',size,bg if bg!='plate' else 'black')
    if bg=='plate':
        d = ImageDraw.Draw(result)
        for y in range(h):
            d.line((0,y,w,y),tuple(round(a+(b-a)*y/(h-1)) for a,b in
                                   zip((90,72,112),(74,58,96))))
    tile = ImageOps.contain(im,size,Image.Resampling.LANCZOS)
    result.paste(tile,((w-tile.width)//2,(h-tile.height)//2),tile)
    return result


def grid(path, headers, lines, w,h):
    canvas = Image.new('RGB',(w*len(headers),50+(h+40)*len(lines)),'#161528')
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.truetype('DejaVuSans.ttf',17)
    for j,title in enumerate(headers):
        draw.text((j*w+10,14),title,'#b1e2e8',font)
    for i,(title,tiles) in enumerate(lines):
        y=50+i*(h+40)
        draw.text((10,y),title,'white',font)
        for j,tile in enumerate(tiles):
            canvas.paste(tile,(j*w,y+26))
    canvas.save(path)


def sheets(rows, files, root):
    for name,subjects,keys,w,h in [
        ('display',rows,['current-display','contract-display','frame-display'],440,232),
        ('thumbnail',rows,['current-thumbnail','contract-thumbnail','thumb-thumbnail'],256,176),
        ('alpha',rows,['black','#1F0A33','#2E1445','plate','white'],240,148),
        ('compression',[r for r in rows if r['id'] in DETAILS],
         ['compact-display','contract-display','fine-display','lossless-display'],296,220),
        ('small-detail',[r for r in rows if r['id'] in DETAILS],
         ['compact-thumbnail','contract-thumbnail','fine-thumbnail','lossless-thumbnail'],256,184)]:
        lines=[]
        for r in subjects:
            k=r['id']
            tiles=[]
            for key in keys:
                bg = key if name=='alpha' else ('white' if name=='thumbnail' else 'plate')
                file = files[k]['contract-display' if name=='alpha' else key]
                with Image.open(file) as im:
                    if name=='compression':
                        x,y=DETAILS[k]
                        left=max(0,min(im.width-w,round(im.width*x-w/2)))
                        top=max(0,min(im.height-h,round(im.height*y-h/2)))
                        im=im.crop((left,top,left+w,top+h))
                    tiles.append(composite(im,(w,h),bg))
            lines.append((k+'   '+r['commonName']+'   /   r'+str(r['revision']),tiles))
        grid(root/(name+'.png'),keys,lines,w,h)
    lines=[]
    for index in (10,11,12):
        r=rows[index]
        tiles=[]
        with Image.open(ROOT/r['master']) as im:
            for edge in (2048,1536):
                source = resize(im,edge,load(CONFIG))
                tile = resize(source,1024,load(CONFIG))
                tiles.append(composite(tile.crop((0,0,512,340)),(512,340),'plate'))
        lines.append((r['id']+'   '+r['commonName'],tiles))
    grid(root/'resolution.png',['2048 → 1024','1536 → 1024'],lines,512,340)


def stats(values):
    return dict(total=sum(values),mean=mean(values),median=median(values),
                smallest=min(values),largest=max(values))


def report(rows,files,records,root):
    totals = defaultdict(list)
    memory = defaultdict(list)
    comparison = ['# Thumbnail margins at alpha ≥1, in pixels (left, top, right, bottom)','',
                  'ID | Selected | Direct q90 | Frame trial','---|---|---|---']
    lines=['# Pilot processing results','',
           'Display and thumbnail links open q90 candidates. Margins are left, top, right, bottom in display pixels. See each record for the thumbnail and other thresholds. All sources are untagged and all candidates held.','',
           'ID | Species | Native | Alpha ≥1 | Alpha ≥8 | Display | Thumbnail | Derived checks',
           '---|---|---|---|---|---|---|---']
    for r in rows:
        k=r['id']
        for name,f in dict(files[k],master=ROOT/r['master']).items():
            totals[name].append(f.stat().st_size)
            with Image.open(f) as im:
                memory[name].append(im.width*im.height*4)
                if name=='master':
                    size='×'.join(map(str,im.size))
        with Image.open(files[k]['current-thumbnail']) as baseline:
            original = geometry(baseline,load(CONFIG))['1']['margins']
        comparison.append(' | '.join([k,str(original)]+[
            str(records[k][p+'-thumbnail']['alpha']['bounds']['1']['margins'])
            for p in ('contract','frame')]))
        d=records[k]['contract-display']
        bounds=d['alpha']['bounds']
        links=[]
        issues=[]
        for key in ('display','thumbnail'):
            name='contract-'+key
            f=files[k][name]
            links.append(f'[{f.stat().st_size} B]({f.relative_to(root)})')
            issues.extend(key+' '+issue for issue in records[k][name]['issues'])
        lines.append(' | '.join([k,r['scientificName'],size,*[str(bounds[t]['margins'])
                              for t in ('1','8')],*links,', '.join(issues) or 'pass']))
    (root/'margins.md').write_text('\n'.join(comparison)+'\n')
    (root/'pilot.md').write_text('\n'.join(lines)+'\n')
    pairs = {p:sum(totals[p+'-display']+totals[p+'-thumbnail'])/len(rows)
             for p in ('current','contract','compact')}
    pairs['contract+medium']=pairs['contract']+mean(totals['medium-medium'])
    save(root/'storage.json',dict(compressedBytes={n:stats(v) for n,v in totals.items()},
         decodedRGBABytes={n:stats(v) for n,v in memory.items()},meanPairBytes=pairs,
         projectionsMB={n:{p:round(b*n/1e6,3) for p,b in pairs.items()}
                        for n in (384,1000,2500,5000,10000)}))
    for profile in ('compact','contract','fine','lossless'):
        for key in ('display','thumbnail'):
            data=[records[k][profile+'-'+key] for k in DETAILS]
            print(profile,key,round(mean(a['bytes'] for a in data)),round(mean(a['neutralRGB_RMSE'] for a in data),3))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=type(REPORT),default=REPORT)
    args=parser.parse_args()
    rows=pilot_records()
    files,records=collect(args.root/'candidates',rows)
    report(rows,files,records,args.root)
    sheets(rows,files,args.root)
