"""Reconcile the catalogue with immutable pilot and production-study evidence."""
from collections import Counter
from pathlib import Path
import csv
import json
from capture import BASE

from process import ROOT, checksum, load, pilot_records, verified, immutable
from reference_prompt import EXPORT, DEFAULT, image_input, resolve
from presentation import DEBUG, validate_debug
from AssetContract.contract import file_errors

PROGRESS = ROOT/'Data/SpeciesIllustrations/Progress'
FAMILIES = {
    'tang':'Acanthuridae', 'ornate':'Chaetodontidae Pomacanthidae',
    'labroid':'Labridae Scaridae', 'predator':'Serranidae Epinephelidae Lutjanidae',
    'benthic':'Gobiidae Blenniidae Gobiosocidae Tripterygiidae',
    'trigger':'Balistidae Monacanthidae', 'spiny':'Scorpaenidae Synanceiidae',
    'puffer':'Ostraciidae Tetraodontidae Diodontidae', 'irregular':'Antennariidae',
    'reef':'Pomacentridae Apogonidae Mullidae Haemulidae Nemipteridae',
    'flat':'Bothidae Soleidae Pleuronectidae Paralichthyidae Cynoglossidae',
    'moray':'Muraenidae', 'pipe':'Syngnathidae', 'long':'Sphyraenidae Fistulariidae',
    'crab':'Portunidae Cancridae Xanthidae Grapsidae', 'lobster':'Palinuridae Scyllaridae',
    'shrimp':'Alpheidae Palaemonidae Penaeidae Hippolytidae',
    'slug':'Chromodorididae Phyllidiidae Discodorididae Polyceridae Dorididae'
}
CATEGORY = {'seahorse':'horse','sea cucumber':'holothurian','sea urchin':'urchin',
            'horseshoe crab':'horseshoe','jellyfish':'jelly','sea squirt':'tunicate',
            **{k:k for k in ('shark','ray','turtle','eel','squid','octopus','worm')}}
PRIORITY = 'reef shark ray turtle moray eel ornate labroid tang predator benthic horse pipe'.split()


def classify(r):
    if r['category']=='seahorse':
        return 'horse'
    for group, families in FAMILIES.items():
        if r['family'] in families.split():
            return group
    return CATEGORY.get(r['category'],'unassigned')


def unique(rows):
    result={r['speciesId']:r for r in rows}
    if len(result)!=len(rows):
        raise ValueError('Duplicate species')
    return result


def pilots():
    rows=pilot_records()
    validate_debug(load(ROOT/'Tools/PilotIllustrations/selection.json')['pilots'],
                   load(DEBUG/'IllustrationManifest.json')['assets'])
    actual={a['speciesID']:a for a in load(DEBUG/'IllustrationManifest.json')['assets']}
    frozen=[]
    for r in rows:
        a=actual[r['speciesId']]
        verified(r['master'],r['nativeSHA256'])
        if a['revision']!=r['revision'] or a['assetID']!=r['assetID']:
            raise ValueError('New pilot revision needs its own decision')
        for k,v in r['current'].items():
            verified(v['path'],v['sha256'])
            if a[k]['sha256']!=v['sha256']:
                raise ValueError('Debug divergence')
        frozen.append({k:r[k] for k in ('id','speciesId','scientificName','assetID','revision',
                                          'master','nativeSHA256','current')})
    immutable(BASE/'D-CX-05.json',(json.dumps(frozen,indent=2)+'\n').encode())
    return unique(rows)


def rejected_original(folder):
    """A failed alpha check leaves a native and generation record but no Q90 pair."""
    rejected=load(folder/'rejected.json')
    original=load(verified(str((folder/'generation.json').relative_to(ROOT)),rejected['generationSHA256']))
    native=original['native']
    if (original['speciesId']!=folder.name or original['revision']!=1
            or not rejected['reason'].strip() or (folder/'checkpoint.json').exists()
            or native['path']!=str((folder/'native.png').relative_to(ROOT))):
        raise ValueError('Invalid rejected original')
    return verified(native['path'],native['sha256'])


def verify_checkpoint(path):
    data=load(path)
    r=data['inspection']['source']
    if data['id']!=r['speciesId'] or data['productionEligible'] or data['errors']:
        raise ValueError(path)
    verified(r['master'],r['nativeSHA256'])
    gen=load(verified(r['generation'],r['generationSHA256']))
    if gen['speciesId']!=data['id'] or gen['native']['sha256']!=r['nativeSHA256']:
        raise ValueError('Generation mismatch')
    if (load(path.parent/'packet.json')!={k:v for k,v in gen.items() if k!='native'}
            or gen['revision']!=r['revision'] or gen['native']['path']!=r['master']
            or data['humanReview']!='pending' or not data['scientificReview'].strip()):
        raise ValueError('Changed packet or review')
    for ref in gen['references']:
        verified(ref['path'],ref['sha256'])
    verified(gen['photo'],gen['photoSHA256'])
    if [f['key'] for f in data['outputs']]!=['display','thumbnail']:
        raise ValueError('Missing Q90 pair')
    for item in data['outputs']:
        folder=verified(item['path'],item['sha256']).parents[1]
        rec=load(folder/'record.json')
        if (rec['source']!=r or rec['processingID']!=item['processingID'] or
                rec['sha256']!=item['sha256'] or rec['parameters']['settings']['quality']!=90
                or rec['productionEligible'] or file_errors(rec,folder,item['key'])):
            raise ValueError('Changed processing record')
    alt=data['accessibility']
    if (alt['speciesId']!=r['speciesId'] or alt['revision']!=r['revision'] or
            alt['nativeSHA256']!=r['nativeSHA256'] or alt['status']!='DRAFT_PENDING_HUMAN_REVIEW' or
            alt['hashes']!=[f['sha256'] for f in data['outputs']] or not alt['text'].strip()):
        raise ValueError('Changed accessibility binding')
    return data


def csv_write(path,rows):
    temp=path.with_suffix('.tmp')
    with temp.open('w',newline='') as stream:
        writer=csv.DictWriter(stream,fieldnames=list(rows[0]),lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    temp.replace(path)


def expansion_holds():
    """CC-007I.1-R1 reserves these UUIDs outside numbered illustration orders."""
    with (ROOT/'Reports/Identification/CC-007I.1/ExpansionIllustrations.csv').open() as f:
        return {r['speciesId'] for r in csv.DictReader(f)}


def queue():
    deferred=expansion_holds()
    image_input('Hybrid',load(DEFAULT/'master-reference.json'))
    master=unique(load(EXPORT/'species_master_export.json')['species'])
    requests=unique(load(EXPORT/'image_generation_queue.json')['requests'])
    if master.keys()!=requests.keys():
        raise ValueError('Catalogue and requests diverged')
    accepted=pilots()
    PROGRESS.mkdir(exist_ok=True,parents=True)
    path=PROGRESS/'primary.csv'
    previous={}
    if path.exists():
        with path.open() as f:
            previous=unique(list(csv.DictReader(f)))
    first=load(BASE/'001/order.json')
    if len(set(first))!=len(first) or set(first)&accepted.keys():
        raise ValueError('Bad opening batch')
    def rank(sid):
        r=master[sid]
        group=classify(r)
        priority=PRIORITY.index(group) if group in PRIORITY else len(PRIORITY)
        return (requests[sid]['generationReadiness']!='READY_FOR_RESEARCH',
                not requests[sid]['referencePhotoId'],priority,r['family'] or '',r['scientificName'],sid)
    order=list(previous) if previous else list(accepted)+first
    order.extend(sorted(master.keys()-set(order),key=rank))
    holds={p.parent.name:load(p) for p in BASE.glob('*/research-holds.json')}
    result=[]
    variants=[]
    slot=0
    for sid in order:
        if sid not in master:
            old=previous[sid]
            old.update(status='identity review',issues='Absent from export',eligible=False)
            result.append(old)
            if old['batch'] not in ('pilot','deferred'):
                slot+=1
            continue
        r,q=resolve(sid)
        old=previous.get(sid,{})
        pilot=accepted.get(sid)
        if not pilot and sid not in deferred:
            slot+=1
        batch='pilot' if pilot else f'{1+(slot-1)//25:03}'
        variant=pilot['variant'] if pilot else q['variantKey']
        row=dict(speciesId=sid,scientificName=r['scientificName'],commonName=r['commonName'],
                 family=r['family'],group=pilot['group'] if pilot else classify(r),
                 regions='|'.join(r['regions']),variant=variant,batch=batch,
                 research='not started',status='requested',processing='none',scientificQA='pending',
                 technicalQA='pending',visualQA='pending',human='pending',eligible=False,
                 revision=0,attempts=0,master='',display='',thumbnail='',issues='',processed='',
                 identity=r['identitySHA256'],appearance=r['appearanceSHA256'])
        for v in q['availableVariants']:
            if v['variantKey']!=variant:
                variants.append(dict(speciesId=sid,variant=v['variantKey'],status='future review'))
        if sid in deferred:
            row.update(batch='deferred', status='blocked', research='needs evidence',
                       issues='CC-007I.1-R1 draft awaiting owner direction')
        elif pilot:
            row.update(research='pilot',status='integrated debug',processing='existing',scientificQA='review',
                       technicalQA='held',visualQA='D-CX-05 accepted',human='visual only',
                       revision=pilot['revision'],attempts=pilot['revision'],master=pilot['master'],
                       display=pilot['current']['display']['path'],thumbnail=pilot['current']['thumbnail']['path'],
                       issues='CX-005A and CX-006 release holds')
        else:
            folder=BASE/batch/sid
            if (folder/'packet.json').exists():
                row.update(research='AI study',status='research complete')
            if (folder/'native.png').exists():
                row.update(status='candidate generated',attempts=1,revision=1,master=str((folder/'native.png').relative_to(ROOT)))
            checkpoints=[verify_checkpoint(p) for p in sorted(folder.glob('**/checkpoint.json'))]
            if any(c['id']!=sid or c['batch']!=batch for c in checkpoints):
                raise ValueError(folder)
            rejected=(folder/'rejected.json').exists()
            if rejected:
                rejected_original(folder)
            if checkpoints:
                data=max(checkpoints,key=lambda d:d['inspection']['source']['revision'])
                source=data['inspection']['source']

                notes=[k['key']+' '+issue for k in data['outputs'] for issue in k['issues']]
                row.update(status='awaiting human review',processing='Q90 validated',scientificQA='review',
                           technicalQA='held',visualQA='AI inspected',revision=source['revision'],
                           attempts=len(checkpoints)+int(rejected),master=source['master'],group=source['group'],
                           display=data['outputs'][0]['path'],thumbnail=data['outputs'][1]['path'],
                           issues=' | '.join(notes+data['inspection']['holds']+[data['scientificReview']]),
                           processed=data['processed'])
            elif sid in holds.get(batch,{}):
                row.update(status='blocked',research='needs evidence',issues=holds[batch][sid])
            elif q['generationReadiness']!='READY_FOR_RESEARCH' or not q['referencePhotoId']:
                row.update(status='blocked',research='needs evidence',
                           issues=q['generationReadiness'] if q['generationReadiness']!='READY_FOR_RESEARCH' else 'source photo needed')
        if old and (old['identity']!=row['identity'] or old['appearance']!=row['appearance']
                    or old['status']=='identity review'):
            row.update(status='identity review',issues='Reconcile changed identity or appearance. '+row['issues'])
        if old.get('master') and not row['master']:
            raise ValueError('Missing previously recorded master '+sid)
        result.append(row)
    csv_write(path,result)
    if variants:
        csv_write(PROGRESS/'secondary.csv',variants)
    return result


if __name__=='__main__':
    rows=queue()
    print(Counter(r['status'] for r in rows))
    print(next(((r['batch'],r['scientificName'],r['speciesId']) for r in rows
                if r['status'] in ('candidate generated','research complete','requested')),None))
