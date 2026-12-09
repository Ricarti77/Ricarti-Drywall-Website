"""Hero A, retouched source (ceiling openings removed; see _source/retouch/hero_holes.py).
Identical crop + brightness as the approved hero (make_hero_final.py), written as ha3-* (new names: /images is cached immutable)."""
import numpy as np
from PIL import Image
R = '/home/claude/ricarti-drywall-website/images/'
a = Image.open('/home/claude/lib/full/P04_IMG_3804_retouched.jpg').convert('RGB')
def save(im, name, w):
    r = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    r.save(R + '%s-%d.jpg' % (name, w), quality=80, optimize=True, progressive=True)
    r.save(R + '%s-%d.avif' % (name, w), quality=55)
def band(im, cy, ratio):
    W, H = im.size; h = int(W * ratio); t = int(min(max(cy * H - h / 2, 0), H - h)); return im.crop((0, t, W, t + h))
def lift(im, axis):
    f = np.asarray(im).astype(np.float32); n = f.shape[1] if axis == 'x' else f.shape[0]
    r = np.clip((np.arange(n) / n - .28) / .3, 0, 1) * .10 + 1
    f *= r[None, :, None] if axis == 'x' else r[::-1][:, None, None] * 0 + (1 + .10 * np.clip(1 - np.abs(np.arange(n) / n - .38) / .4, 0, 1))[:, None, None]
    return Image.fromarray(np.clip(f, 0, 255).astype(np.uint8))
d = lift(band(a, .45, 9 / 16), 'x'); [save(d, 'ha4-d', w) for w in (1080, 1600, 2160)]
m = lift(band(a, .42, 2.0), 'y'); [save(m, 'ha4-m', w) for w in (720, 1080)]
print('ok')
