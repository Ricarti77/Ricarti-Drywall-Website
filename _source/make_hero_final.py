"""Task 014 final hero media. Crops/resizes of authentic originals only; metadata stripped; no generative edits."""
import sys, json, subprocess, os
sys.path.insert(0, '/home/claude/lib'); from pick import full
from PIL import Image
R = '/home/claude/ricarti-drywall-website/images/'
def save(im, name, w, avif=True):
    r = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    r.save(R + '%s-%d.jpg' % (name, w), quality=80, optimize=True, progressive=True)
    if avif: r.save(R + '%s-%d.avif' % (name, w), quality=55)
def band(im, cy, ratio):
    W, H = im.size; h = int(W * ratio); t = int(min(max(cy * H - h / 2, 0), H - h)); return im.crop((0, t, W, t + h))
if 'img' in sys.argv:
    a = Image.open(full('P04_IMG_3804')).convert('RGB')
    import numpy as np
    def lift(im, axis):  # Task 014 final approval: centre/right ~10% brighter, left kept for text contrast
        f = np.asarray(im).astype(np.float32); n = f.shape[1] if axis == 'x' else f.shape[0]
        r = np.clip((np.arange(n) / n - .28) / .3, 0, 1) * .10 + 1
        f *= r[None, :, None] if axis == 'x' else r[::-1][:, None, None] * 0 + (1 + .10 * np.clip(1 - np.abs(np.arange(n) / n - .38) / .4, 0, 1))[:, None, None]
        return Image.fromarray(np.clip(f, 0, 255).astype(np.uint8))
    d = lift(band(a, .45, 9 / 16), 'x'); [save(d, 'ha2-d', w) for w in (1080, 1600, 2160)]
    m = lift(band(a, .42, 2.0), 'y'); [save(m, 'ha2-m', w) for w in (720, 1080)]
    for i, (k, cy) in enumerate((('P01_IMG_8888', .3), ('P01_IMG_6885', .42), ('P01_IMG_8010', .45)), 1):
        im = Image.open(full(k)).convert('RGB'); W, H = im.size
        r = 1800 / 960
        if H / W > r: c = band(im, cy, r)
        else: w2 = int(H / r); c = im.crop(((W - w2) // 2, 0, (W - w2) // 2 + w2, H))
        [save(c, 'hb-%d' % i, w) for w in (640, 960)]
if 'film' in sys.argv:
    v = json.load(open('/home/claude/lib/videos11.json'))
    clips = [('P04_IMG_2381', 18, 2.4, .5), ('P04_IMG_9457', 1, 2.6, .5), ('P04_IMG_0954', .5, 2.8, .32), ('P04_IMG_9636', 4, 2.4, .42), ('P04_IMG_8623', .2, 3.4, .32)]
    X = .4
    for tag, W, H in (('d', 1600, 900), ('m', 720, 1280)):
        args, fc = [], []
        for i, (k, s, d, cy) in enumerate(clips):
            args += ['-ss', str(s), '-t', str(d), '-i', v[k]['path']]
            crop = ('crop=iw:iw*9/16:0:min(max(ih*%s-iw*9/32\\,0)\\,ih-iw*9/16),' % cy) if tag == 'd' else ''
            fc.append('[%d:v]%sscale=%d:%d:flags=lanczos,fps=30,format=yuv420p,setsar=1,settb=AVTB[v%d]' % (i, crop, W, H, i))
        off, prev = 0, 'v0'
        for i in range(1, len(clips)):
            off += clips[i - 1][2] - X
            fc.append('[%s][v%d]xfade=transition=fade:duration=%s:offset=%s[x%d]' % (prev, i, X, round(off, 3), i)); prev = 'x%d' % i
        out = R + 'm/hc-film-%s.mp4' % tag
        subprocess.run(['ffmpeg', '-v', 'error', '-y'] + args + ['-filter_complex', ';'.join(fc), '-map', '[%s]' % prev, '-an', '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-preset', 'veryfast',
                        '-crf', '26' if tag == 'd' else '27', '-profile:v', 'high', '-movflags', '+faststart', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709',
                        '-map_metadata', '-1', out], check=True)
        print(tag, round(os.path.getsize(out) / 1e6, 2), 'MB')
        # poster = last clip (finished oculus), first frame of it
        k, s, d, cy = clips[-1]
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(s + 1), '-i', v[k]['path'], '-frames:v', '1', '/tmp/hcp.png'], check=True)
        p = Image.open('/tmp/hcp.png').convert('RGB')
        if tag == 'd':
            p = band(p, cy, 9 / 16); [save(p, 'hc-poster-d', w) for w in (1080, 1600)]
        else:
            save(p, 'hc-poster-m', 720)
