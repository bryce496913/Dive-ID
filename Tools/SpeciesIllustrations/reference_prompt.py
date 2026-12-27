"""Build offline, versioned illustration study packets from CC-002A exports."""
import argparse
import hashlib
import json
from functools import lru_cache
from pathlib import Path

from prompts import ROOT, STYLES, groups, load, require, digest, CONTRACT_DIGESTS

DEFAULT = STYLES / 'marine-naturalist-1.0/r1'
EXPORT = ROOT / 'exports/species'


def checksum(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


@lru_cache
def sources():
    master = load(EXPORT / 'species_master_export.json')['species']
    queue = load(EXPORT / 'image_generation_queue.json')['requests']
    return tuple({r['speciesId']: r for r in rows} for rows in (master, queue))


def resolve(sid):
    master, queue = sources()
    row, request = master[sid], queue[sid]
    for field in ('scientificName', 'commonName', 'identitySHA256', 'appearanceSHA256'):
        if row[field] != request[field]:
            raise ValueError('export mismatch: ' + field)
    return row, request


def image_input(role, entry):
    require(entry, 'source sha256')
    path = (ROOT / entry['source']).resolve()
    if not path.is_relative_to(ROOT) or path.suffix.lower() not in ('.png', '.webp'):
        raise ValueError('expected a local illustration')
    if any(name in path.parts for name in ('archive', 'DiveID', 'SpeciesPhotos', 'PhotoEvaluation')):
        raise ValueError('protected imagery')
    if not path.is_file() or checksum(path) != entry['sha256']:
        raise ValueError('missing or changed reference')
    return dict(role=role, path=str(path.relative_to(ROOT)), sha256=entry['sha256'])


def assemble(study, folder=DEFAULT):
    spec = load(folder / 'master-reference.json')
    rules = load(folder / 'composition-rules.json')
    template = (folder / 'master-prompt.md').read_text()
    require(study, 'speciesId scientificName commonName group researchRevision')
    row, req = resolve(study['speciesId'])
    if any(study[k] != row[k] for k in ('scientificName', 'commonName')):
        raise ValueError('identity conflict')
    if study['variant'] != req['variantKey']:
        raise ValueError('only the requested primary variant is supported')
    group = groups()[study['group']]
    rule = rules['groups'][group['id']]
    blockers = []
    warnings = list(req['dataQualityWarnings']) + study.get('productionHolds', [])
    refs = []
    if checksum(ROOT / 'Docs/assets/ASSET_CONTRACT.md') not in CONTRACT_DIGESTS:
        blockers.append('Technical contract changed')
    if spec['status'] != 'selected' or not spec['selectionEvidence']:
        blockers.append('Owner must identify the exact master')
    else:
        require(spec, 'selectionEvidence rendering lighting finish')
        refs.append(image_input('collection finish only', spec))
    for name, role in [('groupReference', 'group presentation only'),
                       ('revisionSource', 'preserve successful traits of this revision')]:
        if study.get(name):
            item = study[name]
            if item.get('kind') != 'illustration' or not item.get('rightsEvidence'):
                raise ValueError('illustration input permission required')
            if name == 'groupReference' and (not item.get('decision') or item.get('group') != group['id']):
                raise ValueError('missing group decision or mismatch')
            if name == 'revisionSource' and (item.get('speciesId') != row['speciesId'] or not study.get('correction')):
                raise ValueError('revision mismatch')
            refs.append(image_input(role, item))
    evidence = study.get('evidence', [])
    if not evidence or not set(evidence) <= set(req['referenceIds'] + [req['referencePhotoId']]):
        blockers.append('Missing or unmapped evidence')
    if not study.get('diagnostics') or not study.get('reviewEvidence') or study.get('uncertainties'):
        blockers.append('Target diagnostics require independent review')
    if req['generationReadiness'] != 'READY_FOR_RESEARCH':
        blockers.append('Resolve catalogue gaps')
    presentation = f"{rule['presentationGroup']}, {group['view']}, {group['orientation']}, {group['posture']}"
    if study.get('presentation') and study['presentation'] != presentation:
        if not study.get('exceptionEvidence'):
            blockers.append('Unsourced presentation exception')
        presentation = study['presentation']
    roles = [f"Image {i}: {ref['role']}" for i, ref in enumerate(refs, 1)]
    roles.append('Target evidence is supplied as text only. Never copy reference biology.')
    parameters = {k: value or '[unresolved]' for k, value in spec.items()}
    parameters.update({k: row[k] for k in ('speciesId','scientificName','commonName','description')})
    parameters.update(roles=' '.join(roles), material=rule['material'], variant=req['variantKey'],
                      biology=study.get('diagnostics') or '[missing diagnostic review]',
                      checks=group['check'], risk=group['risk'] + ' and ' + group['exclude'],
                      presentation=presentation, correction=study.get('correction') or '',
                      output=rules['output'])
    prompt = template.format_map(parameters)
    return dict(speciesId=row['speciesId'], references=refs, evidence=evidence, prompt=prompt,
                versions={k:spec[k] for k in ('styleVersion','referenceRevision','promptVersion',
                                              'processingVersion','anatomicalVersion')},
                researchRevision=study['researchRevision'], researchDigest=digest(study),
                appearanceSHA256=req['appearanceSHA256'], identitySHA256=req['identitySHA256'],
                promptSHA256=hashlib.sha256(prompt.encode()).hexdigest(), output=rules['output'],
                readiness='BLOCKED' if blockers else 'STUDY_ONLY', approval=None,
                blockers=blockers, warnings=warnings + study.get('uncertainties', []))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dry-run', required=True, action='store_true')
    parser.add_argument('--reference', type=Path, default=DEFAULT)
    parser.add_argument('study', type=Path)
    args = parser.parse_args()
    try:
        result = assemble(load(args.study), args.reference)
    except (TypeError, ValueError, KeyError, OSError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, ensure_ascii=False, indent=2))
    raise SystemExit(int(bool(result['blockers'])))
