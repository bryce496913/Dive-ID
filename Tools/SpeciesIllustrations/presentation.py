"""Offline CX-005B measurements and proofs. Never writes to the app or source packs."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps
from pilot import PACK, ROOT, checksum, load, save

SCIENCE = PACK.parent/'CX-005A'
OUT = PACK.parent/'CX-005B'
DEBUG = ROOT/'Data/SpeciesIllustrations/Integration/PilotIllustrations'


def margins(im, threshold):
    box = im.getchannel('A').point(lambda a: 255 if a >= threshold else 0).getbbox()
    if not box:
        raise ValueError('No visible subject')
    x, y, right, bottom = box
    return [x, y, im.width-right, im.height-bottom]


def measure(path, digest):
    if checksum(path) != digest:
        raise ValueError(f'Source changed: {path}')
    with Image.open(path) as im:
        im.load()
        if im.mode != 'RGBA' or im.getchannel('A').getextrema()[0]:
            raise ValueError(f'Expected transparent RGBA: {path}')
        tags = sorted(set(im.info) & {'icc_profile','srgb','gamma','chromaticity'})
        edges = {str(t): margins(im,t) for t in (1,8,128)}
        return dict(path=str(path.relative_to(ROOT)), sha256=digest, size=im.size,
                    bytes=path.stat().st_size, format=im.format, colourMetadata=tags,
                    margins=edges, safe={t: all(.03 <= m/max(im.size) <= .06 for m in values)
                                         for t,values in edges.items()})


def sources():
    lion = load(SCIENCE/'08/r3/revision.json')
    for row in load(PACK/'pilot-register.json'):
        result = {k:row[k] for k in ('id','speciesId','commonName','revision','variant','view')}
        result.update(debugRevision=row['revision'], productionEligible=False)
        for key in ('native','display','thumbnail'):
            path = ROOT/row['master'] if key=='native' else PACK/row[key]
            digest = row[key+'SHA256']
            if key != 'native' and checksum(path) != digest:
                raise ValueError(f'Historical mismatch: {path}')
            if row['id']=='08':
                if lion['speciesId'] != row['speciesId'] or lion['previous'][key]!=digest:
                    raise ValueError('Lionfish lineage mismatch')
                result['revision'] = lion['revision']
                path, digest = SCIENCE/lion[key]['path'], lion[key]['sha256']
            result[key] = measure(path,digest)
        yield result


def validate_debug(selection, assets, root=DEBUG):
    """Only explicitly selected, known pilot identities and revisions."""
    history = load(PACK/'pilot-register.json')
    known = {(r['id'],r['revision']):r for r in history}
    lion = load(SCIENCE/'08/r3/revision.json')
    corrected = next(r for r in history if r['id']=='08').copy()
    if lion['speciesId'] != corrected['speciesId'] or lion['revision'] != 3:
        raise ValueError('Invalid correction')
    for key in ('display','thumbnail'):
        corrected[key+'SHA256'] = lion[key]['sha256']
        corrected[key] = str(Path(lion[key]['path']).relative_to('08/r3'))
    known['08',3] = corrected
    by_species = {a['speciesID']:a for a in assets}
    if (len(assets)!=len(history) or len(by_species)!=len(history) or
            sorted(s['id'] for s in selection)!=sorted(r['id'] for r in history)):
        raise ValueError('Incomplete or duplicate pilot')
    for item in selection:
        row = known.get((item['id'],item['revision']))
        asset = by_species.get(item['speciesID'])
        if (not row or not asset or row['speciesId']!=item['speciesID'] or
                asset['revision']!=item['revision'] or asset['scientificName']!=row['scientificName'] or
                asset['assetID']!=f"illus:{row['speciesId']}:{row['variant']}:{row['view']}"):
            raise ValueError('Unknown pilot identity or revision')
        for key in ('display','thumbnail'):
            file = asset[key]
            if (file['path']!=row[key] or file['sha256']!=row[key+'SHA256'] or
                    checksum(root/row[key])!=file['sha256']):
                raise ValueError('Debug mismatch: '+row[key])


def layout(size, height, scale):
    if height:
        h = min(height,108)
        w = round(4*h/3)
        key = 'thumbnail' if (w-6)*scale/1.1 <= 256 else 'display'
        return key, (w*scale,h*scale), 3*scale
    return 'display', (361*scale,round(min(361/.9,345*size[1]/size[0]+16)*scale)), 8*scale


def plate(row, height=0, scale=1, colour=None, offset=(0,0), medium=False):
    key, (w,h), pad = layout(row['display']['size'],height,scale)
    if medium:
        key = 'display'
    with Image.open(ROOT/row[key]['path']) as im:
        if height and key == 'display':
            im.thumbnail((512,512),Image.Resampling.LANCZOS)
        tile = ImageOps.contain(im,(w-2*pad,h-2*pad),Image.Resampling.LANCZOS)
    image = Image.new('RGB',(w,h),colour or 'black')
    if not colour:
        draw = ImageDraw.Draw(image)
        for y in range(h):
            draw.line((0,y,w,y),tuple(round(a+(b-a)*y/(h-1))
                                     for a,b in zip((90,72,112),(74,58,96))))
    x = (w-tile.width)//2+round(offset[0]*tile.width/row[key]['size'][0])
    y = (h-tile.height)//2+round(offset[1]*tile.height/row[key]['size'][1])
    l,t,r,b = margins(tile,8)
    strict = margins(tile,1)
    if min(x+strict[0],y+strict[1],w-x-tile.width+strict[2],h-y-tile.height+strict[3])<0:
        raise ValueError('Clipping')
    image.paste(tile,(x,y),tile)
    return image, dict(file=key,platePx=[w,h],subjectPx=[tile.width-l-r,tile.height-t-b],
                       marginsPx=[x+l,y+t,w-x-tile.width+r,h-y-tile.height+b])


def centered_shift(record):
    # Translate only inside the existing raster. Keep even the faintest nonzero pixel.
    l,t,r,b = record['margins']['8']
    left,top,right,bottom = record['margins']['1']
    return [max(-left,min(right,round((r-l)/2))), max(-top,min(bottom,round((b-t)/2)))]


def sheet(name, rows, views, columns, cell, headers):
    cw,ch = cell
    canvas = Image.new('RGB',(columns*cw,((len(rows)+columns-1)//columns)*ch),'#151323')
    draw = ImageDraw.Draw(canvas)
    title = ImageFont.truetype('DejaVuSans-Bold.ttf',18)
    label = ImageFont.truetype('DejaVuSans.ttf',16)
    for i,row in enumerate(rows):
        x,y = i%columns*cw,i//columns*ch
        draw.text((x+15,y+10),f"{row['id']}   {row['commonName']}   /   r{row['revision']}",'#ffffff',title)
        for j,view in enumerate(views):
            image,_ = plate(row,**view(row))
            mid = x+round((j+.5)*cw/len(views))
            draw.text((mid,y+45),headers[j],'#c1b9d4',label,anchor='mm')
            canvas.paste(image,(mid-image.width//2,y+58+(ch-68-image.height)//2))
    canvas.save(OUT/(name+'.png'))


def build():
    OUT.mkdir(exist_ok=True)
    rows = list(sources())
    for row in rows:
        row['layouts'] = {f'{height or "page"}@{scale}x':plate(row,height,scale)[1]
                          for height in (64,72,96,108,0) for scale in (2,3)}
        row['trialShiftDisplayPx'] = centered_shift(row['display'])
    save(OUT/'measurements.json',rows)
    sheet('rows',rows,[lambda r:dict(height=64,scale=3,colour='black'),
                       lambda r:dict(height=64,scale=3),
                       lambda r:dict(height=64,scale=3,colour='white')],
          2,(822,270),['Black','CC-004 • 3×','White'])
    sheet('pages',rows,[lambda r:{}],4,(390,472),['361 pt • layout preview'])
    focus = [r for r in rows if r['id'] in ('02','03','12','14','18')]
    sheet('detail-trial',focus,[lambda r:dict(height=64,scale=3),
                                lambda r:dict(height=64,scale=3,medium=True),
                                lambda r:dict(height=96,scale=3)],
          1,(1200,362),['64 pt • thumbnail','64 pt • medium trial','96 pt • medium'])
    sheet('contrast',focus,[lambda r:dict(colour='black'),lambda r:{},lambda r:dict(colour='white')],
          1,(1140,472),['Black','CC-004','White'])
    sheet('alignment',[r for r in rows if r['id'] in ('05','15')],
          [lambda r:dict(scale=2),lambda r:dict(scale=2,offset=r['trialShiftDisplayPx'])],
          1,(1500,880),['Current • 2×','Preview only • centered at alpha ≥ 8'])
    for r in rows:
        print(r['id'], r['display']['margins']['8'],r['trialShiftDisplayPx'],
              r['layouts']['64@3x']['subjectPx'],r['thumbnail']['safe']['1'],
              r['display']['safe']['8'],r['native']['colourMetadata'])


if __name__ == '__main__':
    build()
