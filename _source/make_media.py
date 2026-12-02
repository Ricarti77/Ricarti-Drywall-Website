"""Build web copies for media.py: resized only, EXIF/GPS dropped (Pillow saves without metadata)."""
import sys, os, json
sys.path.insert(0, '/home/claude/lib'); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pick import full
from PIL import Image
import media
OUT = '/home/claude/ricarti-drywall-website/images/m'; os.makedirs(OUT, exist_ok=True)
dims = {}
# Privacy redactions (fractions of width/height): licence plates, house numbers.
REDACT = {'builders-boom-delivery': [(0.0, 0.57, 0.07, 0.645)]}
from PIL import ImageFilter
for pid, (src, alt, pos) in media.PHOTOS.items():
    im = Image.open(full(src)).convert('RGB'); W, H = im.size; dims[pid] = (W, H)
    for (a, b, c, d) in REDACT.get(pid, []):
        box = (int(a * W), int(b * H), int(c * W), int(d * H)); im.paste(im.crop(box).filter(ImageFilter.GaussianBlur(28)), box)
    for w in media.WIDTHS:
        if w > W: continue
        r = im.resize((w, round(H * w / W)), Image.LANCZOS)
        r.save(f'{OUT}/{pid}-{w}.jpg', quality=78, optimize=True, progressive=True)
        r.save(f'{OUT}/{pid}-{w}.avif', quality=52)
json.dump(dims, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'content', 'media_dims.json'), 'w'), indent=0)
print(len(dims), 'photos')
