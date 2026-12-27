"""Record one reviewed image without modifying pilot or production approvals."""
from datetime import date
from pathlib import Path
import argparse
import json

from pilot import save
from process import ROOT, REPORT, load, checksum, run, verified, immutable
from reference_prompt import resolve

BASE = REPORT.parent/'CX-008'


def capture(batch, sid, source, alt, notes, revision=1):
    folder = BASE/batch/sid
    if revision>1:
        folder=folder/f'r{revision}'
    packet = folder/'packet.json'
    gen = load(packet)
    species,request = resolve(sid)
    if (gen['revision']!=revision or gen['speciesId']!=sid or gen['blockers'] or gen['appearanceSHA256']!=species['appearanceSHA256']
            or gen['variant']!=request['variantKey'] or not alt.strip() or not notes.strip()):
        raise ValueError('Review source, study and variant')
    for ref in gen['references']:
        verified(ref['path'],ref['sha256'])
    verified(gen['photo'],gen['photoSHA256'])
    native = folder/'native.png'
    if source.resolve()!=native.resolve():
        immutable(native,source.read_bytes())
    gen.update(native=dict(path=str(native.relative_to(ROOT)),sha256=checksum(native)))
    generation = folder/'generation.json'
    if generation.exists():
        if load(generation)!=gen:
            raise ValueError('Changed generation. Retain prior revision.')
    else:
        save(generation,gen)
    row = {k:gen[k] for k in ('speciesId','variant','group','view','revision')}
    row.update(id=sid,assetID=f"illus:{sid}:{row['variant']}:{row['view']}",
               scientificName=species['scientificName'],commonName=species['commonName'],
               master=gen['native']['path'],nativeSHA256=gen['native']['sha256'],
               style=gen['versions']['styleVersion'],review=[notes])
    for field in ('generation','origin'):
        row[field]=str(generation.relative_to(ROOT))
        row[field+'SHA256']=checksum(generation)
    result = next(run([row],['contract'],[],BASE/batch/'exports'))
    result.pop('seconds')
    if result['errors']:
        raise ValueError(result['errors'])
    for item in result['outputs']:
        path=BASE/batch/'exports/contract'/sid/item['processingID'][:16]
        entry=load(path/'record.json')
        item['path']=str((path/entry['path']).relative_to(ROOT))
        item['bytes']=entry['bytes']
        item['size']=[entry['width'],entry['height']]
    result.update(batch=batch,processed=str(date.today()),scientificReview=notes,
                  humanReview='pending',visualReview='AI inspected, pending human comparison',
                  accessibility=dict(speciesId=sid,revision=gen['revision'],text=alt,
                    status='DRAFT_PENDING_HUMAN_REVIEW',nativeSHA256=row['nativeSHA256'],
                    hashes=[i['sha256'] for i in result['outputs']]))
    checkpoint=folder/'checkpoint.json'
    if checkpoint.exists():
        result['processed']=load(checkpoint)['processed']
    immutable(checkpoint,(json.dumps(result,indent=2,ensure_ascii=False)+'\n').encode())
    return result


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for field in ('batch','species','native','alt','notes'):
        parser.add_argument(field)
    parser.add_argument('--revision',type=int,default=1)
    args=parser.parse_args()
    if not args.batch.isdigit() or args.species not in load(BASE/args.batch/'order.json'):
        parser.error('Unknown batch or species')
    print(capture(args.batch,args.species,Path(args.native),args.alt,args.notes,args.revision)['outputs'])

