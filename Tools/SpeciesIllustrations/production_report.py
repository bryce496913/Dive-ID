"""Build compact review sheets and reports for active CX-008 batches."""
from collections import Counter
from pathlib import Path
from statistics import mean
from PIL import Image,ImageDraw,ImageFont
from catalogue_progress import rejected_original, queue, csv_write, BASE, PROGRESS, ROOT, load, verified
from processing_report import composite
from reference_prompt import DEFAULT


def sheet(path, items, columns=3):
    w,h=402,288
    canvas=Image.new('RGB',(w*columns,h*((len(items)+columns-1)//columns)),'#17162a')
    d=ImageDraw.Draw(canvas)
    font=ImageFont.truetype('DejaVuSans.ttf',15)
    small=ImageFont.truetype('DejaVuSans.ttf',12)
    for j,(title,subtitle,img,bg) in enumerate(items):
        x,y=(j%columns)*w,(j//columns)*h
        with Image.open(img) as f:
            tile=composite(f,(w-8,218) if bg!='thumb' else (196,140),
                           'white' if bg=='white' else 'plate')
        canvas.paste(tile,(x+(w-tile.width)//2,y+(220-tile.height)//2))
        d.text((x+9,y+221),title,font=font,fill='white')
        d.text((x+9,y+245),subtitle,font=small,fill='#c6c4ed')
    canvas.save(path,quality=91,subsampling=0)


def batch_report(batch, rows, pilots):
    folder=BASE/batch
    lines=[f'# CX-008 / {batch} · Review candidates','',
           '[Plate](plate.jpg) · [White](light.jpg) · [Thumbnail](thumb.jpg) · [Style comparison](style.jpg) · [Review CSV](review.csv)','',
           'Every revision awaits human review. Scientific notes are AI-assisted. The candidate folders contain the source packets, native PNGs and checkpoint records with alpha measurements, processing hashes and draft accessibility text.','',
           'Species | Revision | Files | Review','---|---|---|---']
    items=[]
    revisions=[]
    issues=[]
    reviews=[]
    for r in rows:
        sid=r['speciesId']
        name=r['scientificName']
        if r['processing']!='Q90 validated':
            lines.append(f"{name} | — | — | {r['issues'] or r['status']}")
            continue
        root=(ROOT/r['master']).parent
        rec=load(root/'checkpoint.json')
        title=f"{batch}  {name}  r{r['revision']}"
        subtitle=f"{r['commonName']} · Pending review\n{sid}"
        notes=', '.join(k['key']+' '+i for k in rec['outputs'] for i in k['issues'])
        files=' · '.join(f"[{k}]({(ROOT/r[k]).relative_to(folder)})" for k in ('master','display','thumbnail'))
        lines.append(f"[{name}]({sid}/) | {r['revision']} | {files} | {notes or 'Pair passes'} · {rec['scientificReview']}")
        items.append((title,subtitle,r))
        if notes:
            issues.append((name,notes,ROOT/r['thumbnail'],'thumb'))
        if int(r['revision'])>1:
            if (folder/sid/'rejected.json').exists():
                previous=rejected_original(folder/sid)
                label='Rejected native · failed processing'
            else:
                previous=ROOT/load(folder/sid/'checkpoint.json')['outputs'][0]['path']
                label='Previous'
            revisions.extend([(name+' r1',label,previous,'plate'),
                              (title,'New review required',ROOT/r['display'],'plate')])
        reviews.append(dict(batch=batch,speciesId=sid,commonName=r['commonName'],scientificName=name,
                            revision=r['revision'],masterSHA256=rec['accessibility']['nativeSHA256'],
                            displaySHA256=rec['outputs'][0]['sha256'],thumbnailSHA256=rec['outputs'][1]['sha256'],
                            draftAlt=rec['accessibility']['text'],scientific=rec['scientificReview'],
                            technical=r['issues'],human='PENDING',eligible=False))
    if not items:
        return
    for name,bg in [('plate','plate'),('light','white'),('thumb','thumb')]:
        sheet(folder/(name+'.jpg'),[(a,b,ROOT/r['thumbnail' if bg=='thumb' else 'display'],bg)
                                  for a,b,r in items])
    if issues:
        sheet(folder/'issues.jpg',issues)
        lines.extend(['','[Margin and encoding flags](issues.jpg)'])
    if revisions:
        sheet(folder/'changes.jpg',revisions,2)
        lines.extend(['','[Revision comparisons](changes.jpg)'])
    group=items[0][2]['group']
    pilot=next((p for p in pilots if p['group']==group),pilots[0])
    compare=[('Hybrid master','D-CX-02',DEFAULT/'master-reference.png','plate'),
             (pilot['scientificName'],'Accepted pilot',ROOT/pilot['display'],'plate')]
    if batch!='001':
        compare.append(('Batch 001','Earlier study',BASE/'001'/load(BASE/'001/order.json')[0]/'native.png','plate'))
    compare.extend((a,b,ROOT/r['display'],'plate') for a,b,r in items[::max(1,len(items)//4)])
    sheet(folder/'style.jpg',compare)
    csv_write(folder/'review.csv',reviews)
    (folder/'README.md').write_text('\n'.join(lines)+'\n')


def report(rows):
    deferred=sum(r['batch']=='deferred' for r in rows)
    rows=[r for r in rows if r['batch']!='deferred']
    pilots=[r for r in rows if r['batch']=='pilot']
    generated=[r for r in rows if r['master']]
    new=[r for r in generated if r['batch']!='pilot']
    reviewed=[r for r in new if r['processing']=='Q90 validated']
    batches=sorted(set(r['batch'] for r in reviewed))
    for b in batches:
        batch_report(b,[r for r in rows if r['batch']==b],pilots)
    summaries=[]
    for key in ('batch','group','family','regions'):
        count=Counter()
        done=Counter()
        for r in rows:
            for value in (r[key].split('|') if key=='regions' else [r[key]]):
                count[value or 'unknown']+=1
                done[value or 'unknown']+=bool(r['master'])
        for v,n in sorted(count.items()):
            summaries.append(dict(dimension=key,value=v,total=n,generated=done[v],remaining=n-done[v],approved=0))
    csv_write(BASE/'coverage.csv',summaries)
    active=[r for r in rows if r['status'] in ('candidate generated','research complete','requested')]
    sizes=[sum((ROOT/r[k]).stat().st_size for k in ('display','thumbnail')) for r in reviewed]
    natives=[(ROOT/r['master']).stat().st_size for r in new]
    archive=sum(f.stat().st_size for f in BASE.rglob('native.png'))
    remain=len(rows)-len(generated)
    pilotbytes=sum((ROOT/r['master']).stat().st_size for r in pilots)
    lines=['# CX-008 · Catalogue checkpoint','',
           ' · '.join(f"[Batch {b}]({b}/)" for b in batches),
           '', '[Coverage by batch, family, group and region](coverage.csv) · [Pilot acceptance](D-CX-05.json) · [Progress](../../../Data/SpeciesIllustrations/Progress/primary.csv)','',
           f"**{len(generated)} of {len(rows)} generated ({len(generated)/len(rows):.2%}). {remain} primary images remaining.**",
           '',f"Separate from the illustration orders, {deferred} draft species await owner direction (CC-007I.1-R1). The full export contains {len(rows)+deferred} species.",
           '',f"{len(pilots)} accepted pilots in Debug. {len(new)} new primary candidates, {len(reviewed)} Q90 pairs structurally validated. All {len(reviewed)} await human review. No production approvals or production integrations (0%).",
           '',f"{len(generated)} have independent scientific and technical review holds. {sum(r['status']=='blocked' for r in rows)} additional requests await description or photo evidence. Unassigned groups need anatomical classification. Approval counts refer to the current empty production inventory.",
           '',f"Mean new attempts {mean(int(r['attempts']) for r in new):.2f}. New archived PNGs including revisions {archive:,} bytes. Existing pilot masters {pilotbytes:,} bytes. Selected new Q90 pairs {sum(sizes):,} bytes, mean {mean(sizes):,.0f}.",
           '',f"Remaining estimate at this sample mix, excluding corrections and variants, {remain*mean(natives)/1e9:.2f} GB masters and {remain*mean(sizes)/1e6:.1f} MB pairs.",
           '',f"Next actionable row {active[0]['batch']} / {active[0]['scientificName']} / {active[0]['speciesId']}." if active else 'Resolve outstanding holds.',
           '', 'Run `python3 -B Tools/SpeciesIllustrations/production_report.py` from the repository root to verify and resume. See [operator notes](../../../Docs/assets/CX-008.md).']
    (BASE/'README.md').write_text('\n'.join(lines)+'\n')


if __name__=='__main__':
    report(queue())
