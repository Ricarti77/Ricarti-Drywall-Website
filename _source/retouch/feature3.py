"""Homepage feature: Mississauga Heights oval coffered ceiling over the arched window (IMG_3021). Crop, light grade, gentle sharpening only."""
import sys; sys.path.insert(0, '/home/claude/lib'); from pick import full
from PIL import Image, ImageFilter, ImageEnhance
im = Image.open(full('P04_IMG_3021')).convert('RGB'); W, H = im.size
h = int(W * 9 / 16); t = int(.36 * H - h / 2); c = im.crop((0, t, W, t + h))
c = ImageEnhance.Brightness(c).enhance(1.04); c = ImageEnhance.Contrast(c).enhance(1.06)
R = '/home/claude/ricarti-drywall-website/images/'
for w in (1440, 2160, 2880):
    r = c.resize((w, round(h * w / W)), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 40, 2))
    r.save(R + 'feat-mh-%d.jpg' % w, quality=80, optimize=True, progressive=True); r.save(R + 'feat-mh-%d.avif' % w, quality=55)
