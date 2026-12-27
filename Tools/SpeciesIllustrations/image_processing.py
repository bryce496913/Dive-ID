"""CX-006 non-destructive raster operations. No catalogue or file writes."""
from io import BytesIO
from PIL import Image, ImageCms, ImageOps
import numpy as np
from scipy import ndimage
from presentation import margins


def colour(im, specification=None):
    info = im.info
    meta = {k:info[k] for k in ('gamma','chromaticity','srgb') if k in info}
    icc = info.get('icc_profile')
    if icc is not None or 'icc_profile' in info:
        if not icc or meta:
            raise ValueError('Invalid or conflicting ICC')
        try:
            profile = ImageCms.ImageCmsProfile(BytesIO(icc))
            meta['icc'] = ImageCms.getProfileDescription(profile).strip()
            if profile.profile.xcolor_space.strip() != 'RGB':
                raise ValueError('Unsupported ICC space')
            rgb = ImageCms.profileToProfile(im.convert('RGB'), profile,
                                            ImageCms.createProfile('sRGB'), outputMode='RGB')
            rgb.putalpha(im.getchannel('A'))
        except Exception as exc:
            raise ValueError('Invalid or unsupported ICC') from exc
        delta = int(np.abs(np.asarray(im,dtype=np.int16)-np.asarray(rgb)).max())
        status = 'ICC_sRGB' if 'srgb' in meta['icc'].lower() and delta<=2 else 'ICC_alternative'
        return rgb, dict(status=status,metadata=meta,maxChannelDelta=delta,action='LittleCMS to sRGB')
    gamma = info.get('gamma',.45455)
    standard = (.3127,.329,.64,.33,.30,.60,.15,.06)
    chroma = info.get('chromaticity',standard)
    if 'srgb' in info:
        if (info['srgb'] not in range(4) or abs(gamma-.45455)>.00002 or
                not np.allclose(chroma,standard,atol=.00002)):
            raise ValueError('Conflicting sRGB declaration')
        status = 'declared_sRGB'
    elif meta:
        raise ValueError(f'Partial colour metadata requires review: {meta}')
    elif specification:
        if specification.get('space')!='sRGB' or not specification.get('evidence'):
            raise ValueError('Unsupported colour specification')
        status = 'documented_untagged'
        meta['specification'] = specification
    else:
        status = 'unknown_untagged'
    return im, dict(status=status,metadata=meta,action='unchanged RGB values')


def geometry(im, cfg):
    w,h = im.size
    result = {}
    for t in cfg['alpha']:
        try:
            l,u,r,b = margins(im,t)
        except ValueError:
            result[str(t)] = None
            continue
        low,high = cfg['margin']
        result[str(t)] = dict(bounds=[l,u,w-r,h-b], margins=[l,u,r,b],
                              occupancy=[(w-l-r)/w,(h-u-b)/h],
                              centerOffset=[(l-r)/2,(u-b)/2],
                              safe=all(low <= n/max(w,h) <= high for n in (l,u,r,b)))
    return result


def transparency(im,cfg):
    if im.mode != cfg['mode']:
        raise ValueError('Expected RGBA with alpha')
    a = np.asarray(im.getchannel('A'))
    if not a.any() or a.min()>0:
        raise ValueError('Empty subject or no transparent background')
    edge = np.concatenate((a[0],a[-1],a[1:-1,0],a[1:-1,-1]))
    mask = a>0
    labels,count = ndimage.label(mask,structure=np.ones((3,3)))
    detached = int(mask.sum()-np.bincount(labels.ravel())[1:].max())
    holes = int((ndimage.binary_fill_holes(mask) & ~mask).sum())
    faint = mask & (a<8)
    rgb = np.asarray(im)[:,:,:3][faint]
    return dict(bounds=geometry(im,cfg),edgePixels=int((edge>0).sum()),
                opaqueEdge=int((edge==255).sum()),components=int(count),
                outsideLargest=detached,enclosedTransparent=holes,
                faint=int(faint.sum()),possibleMatte=int(((rgb.min(1)>245)|(rgb.max(1)<10)).sum()))


def frame(im, fraction):
    box = im.getchannel('A').getbbox()
    if not box or not 0 <= fraction < .5:
        raise ValueError('Invalid framing input')
    content = im.crop(box)
    pad = round(max(content.size)*fraction/(1-2*fraction))
    return ImageOps.expand(content,pad),dict(sourceBox=box,pad=pad)


def resize(im, edge, cfg):
    if max(im.size)<edge:
        raise ValueError('Upscaling prohibited')
    size = tuple(round(edge*n/max(im.size)) for n in im.size)
    return im.convert('RGBa').resize(size,Image.Resampling[cfg['filter']]).convert('RGBA')


def encode(tile, profile, cfg):
    out = BytesIO()
    tile.info.clear()
    tile.save(out,format=cfg['output'],quality=profile['quality'],method=cfg['method'],
              lossless=profile.get('lossless',False),alpha_quality=100)
    data = out.getvalue()
    with Image.open(BytesIO(data)) as decoded:
        decoded.load()
        if (decoded.format!=cfg['output'] or decoded.size!=tile.size or
                decoded.mode!='RGBA' or decoded.getchannel('A').tobytes()!=tile.getchannel('A').tobytes()):
            raise ValueError('Encoding changed dimensions or alpha')
        # Compare visible values over the same neutral matte.
        def composite(im):
            return np.asarray(Image.alpha_composite(Image.new('RGBA',im.size,'#777777'),im),
                              dtype=np.float32)[:,:,:3]
        error = float(np.sqrt(np.mean((composite(tile)-composite(decoded))**2)))
    return data,round(error,4)
