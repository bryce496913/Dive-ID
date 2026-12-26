"""Render pilot comparison sheets from the exact indexed exports."""
from PIL import Image, ImageDraw, ImageFont, ImageOps
from pilot import PACK, ROOT, load
from reference_prompt import DEFAULT
import textwrap


def sheet(name, rows, columns=4):
    thumb = name == 'thumbnails'
    issues = name == 'issues'
    w,h = (500,370) if thumb else (540,470) if issues else (480,372)
    size = w*columns,h*((len(rows)+columns-1)//columns)
    image = Image.new('RGB',size,'white')
    draw = ImageDraw.Draw(image)
    ink = '#182540' if name in ('light','grid') else 'white'
    if name == 'grid':
        for y in range(0,size[1],16):
            for x in range(y%32,size[0],32):
                draw.rectangle((x,y,x+15,y+15),'#dedede')
    elif name != 'light':
        for y in range(size[1]):
            color = tuple(round(a+(b-a)*y/size[1]) for a,b in zip((46,20,69),(31,10,51)))
            draw.line((0,y,size[0],y),'black' if name=='black' else color)
    title = ImageFont.truetype('DejaVuSans-Bold.ttf',21)
    sub = ImageFont.truetype('DejaVuSans.ttf',18)
    for i,r in enumerate(rows):
        x,y = i%columns*w,i//columns*h
        prefix = r['id']+'   '+r['commonName']+'   ·   r'+str(r['revision'])
        draw.text((x+18,y+14),prefix,ink,title)
        draw.text((x+18,y+43),r['scientificName'],ink,sub)
        path = PACK/r['thumbnail' if thumb else 'display']
        with Image.open(path) as im:
            for cx,width,height in ([(46,64,64),(152,128,128),(360,256,256)]
                                     if thumb else [(w//2,w-20,284)]):
                tile = ImageOps.contain(im,(width,height),Image.Resampling.LANCZOS)
                image.paste(tile,(x+cx-tile.width//2,y+210-tile.height//2),tile)
                if thumb:
                    draw.text((x+cx,y+340),str(width),ink,sub,anchor='mt')
        if issues:
            lines = textwrap.wrap(r['severity']+'  '+r['issue']+' '+r['action'],52)
            draw.multiline_text((x+16,y+355),'\n'.join(lines),ink,sub)
    image.save(PACK/(name+'.png'))


if __name__ == '__main__':
    rows = load(PACK/'pilot-register.json')
    for theme in ('collection','light','black','grid','thumbnails','issues'):
        sheet(theme,rows)
    for i in range(4):
        sheet('batch-'+str(i+1),rows[i*5:i*5+5],3)
    master = dict(rows[0],id='MASTER',display=str(DEFAULT/'master-reference.png'))
    sheet('reference',[master,rows[3],rows[6],rows[12],rows[16]],3)
