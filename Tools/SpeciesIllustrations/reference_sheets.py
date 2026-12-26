"""Rebuild CX-004 review derivatives from untouched originals with Pillow."""
import json
from PIL import Image, ImageDraw, ImageFont, ImageOps
from reference_prompt import ROOT, DEFAULT, load, checksum, assemble

PACK = ROOT / 'Reports/IllustrationReview/CX-004'


def measure(path):
    with Image.open(path) as im:
        im.load()
        return dict(size=im.size, mode=im.mode, bytes=path.stat().st_size,
                    sha256=checksum(path), icc=bool(im.info.get('icc_profile')),
                    alphaBounds=im.getbbox(),
                    alpha8=im.getchannel('A').point(lambda a: 255 if a >= 8 else 0).getbbox())


def proof(key, study):
    folder = PACK/key
    folder.mkdir(exist_ok=True)
    source = DEFAULT/'master-reference.png' if key == 'master' else folder/'native.png'
    packet = assemble(study)
    if key != 'master' and (packet != load(folder/'packet.json') or packet['blockers']):
        raise ValueError('Generation packet changed')
    record = dict(source=str(source.relative_to(ROOT)), native=measure(source),
                  tool='image_gen', model=None, seed=None, approval=None,
                  processing=packet['versions']['processingVersion'],
                  generation=load(DEFAULT/'master-reference.json')['origin']
                  if key == 'master' else 'packet.json')
    x, y, u, v = record['native']['alpha8']
    pad = round((u-x)/18)
    with Image.open(source) as im:
        framed = im.crop((x-pad, y-pad, u+pad, v+pad))
    for name, width, limit in [('display', 1024, 300000), ('thumbnail', 256, 40000)]:
        path = folder/(name+'.webp')
        framed.resize((width, round(width*framed.height/framed.width)),
                      Image.Resampling.LANCZOS).save(path, quality=90, method=6)
        record[name] = measure(path)
        if record[name]['bytes'] > limit or (width == 1024 and record[name]['size'][1] < 256):
            raise ValueError(path)
    (folder/'generation-record.json').write_text(json.dumps(record, indent=2)+'\n')


def sheet(theme, rows):
    small = theme == 'thumbnails'
    w, h = (960, 800) if small else (1600, 1100)
    out = Image.new('RGB', (w, h), 'white')
    draw = ImageDraw.Draw(out)
    if theme == 'dark':
        for y in range(h):
            draw.line((0, y, w, y), tuple(round(a+(b-a)*y/(h-1))
                      for a, b in zip((46,20,69), (31,10,51))))
    elif theme == 'grid':
        for y in range(0, h, 20):
            for x in range(y % 40, w, 40):
                draw.rectangle((x,y,x+19,y+19), '#dedede')
    elif theme in ('black','thumbnails'):
        draw.rectangle((0,0,w,h), 'black')
    ink = '#15263b' if theme in ('light','grid') else 'white'
    font = ImageFont.truetype('DejaVuSans.ttf', 19 if small else 25)
    sub = ImageFont.truetype('DejaVuSans.ttf', 16 if small else 21)
    for i, (key, title, study) in enumerate(rows):
        x, y = (25, i*200+70) if small else (i%2*800+42, i//2*550+24)
        draw.text((x,y), title, ink, font)
        draw.text((x,y+34), study['commonName']+'  /  '+study['scientificName'], ink, sub)
        with Image.open(PACK/key/('thumbnail.webp' if small else 'display.webp')) as im:
            for cx, cy, width in ([(440, y+25,64),(567,y+25,128),(790,y+25,256)]
                                  if small else [(x+358,y+288,760)]):
                tile = ImageOps.contain(im, (width, 164 if small else 436), Image.Resampling.LANCZOS)
                out.paste(tile, (cx-tile.width//2,cy-tile.height//2), tile)
                if small and not i:
                    draw.text((cx,4), str(width)+' px', ink, sub, anchor='mt')
    out.save(PACK/(theme+'.png'))


if __name__ == '__main__':
    rows = []
    for key, title in zip(('master','reef','tang','shark'),
                          ('MASTER   /   CX-003 B','A   /   Same species',
                           'B   /   Colour and markings','C   /   Body structure')):
        study = load(PACK/(('reef' if key == 'master' else key)+'.json'))
        proof(key, study)
        rows.append((key, title, study))
    for theme in ('dark','light','black','grid','thumbnails'):
        sheet(theme, rows)
