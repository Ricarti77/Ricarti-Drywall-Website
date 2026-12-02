"""Task 014 final: web copies for the six new projects + projects.json update.
Originals are untouched; copies are resized only, metadata (EXIF/GPS) dropped by Pillow."""
import sys, os, json
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, '/home/claude/lib'); sys.path.insert(0, HERE)
from pick import full
from PIL import Image
import curation
REPO = '/home/claude/ricarti-drywall-website/images'
OUT = REPO + '/m'
WIDTHS = (640, 960, 1280)
dims = json.load(open(os.path.join(HERE, 'content', 'media_dims.json')))
DO_IMG = '--no-img' not in sys.argv

RETOUCHED = {'elderwood', 'sorauren'}  # covers from /home/claude/retouch (reframed + graded; Elderwood floor debris removed)
entries = []
for p in curation.PROJECTS:
    photos = []
    for n, (key, cap) in enumerate(p['photos'], 1):
        pid = 'pj-%s-%02d' % (p['id'], n)
        im = Image.open(full(key)).convert('RGB'); W, H = im.size; dims[pid] = (W, H)
        if DO_IMG:
            for w in WIDTHS:
                r = im.resize((w, round(H * w / W)), Image.LANCZOS)
                r.save(f'{OUT}/{pid}-{w}.jpg', quality=78, optimize=True, progressive=True)
                if w == 1280: r.save(f'{OUT}/{pid}-{w}.avif', quality=52)
        photos.append({'file': 'm/%s-1280.jpg' % pid, 'src': key, 'caption': {'en': cap[0], 'pt': cap[1], 'es': cap[2], 'fr': cap[3], 'it': cap[4]}})
    key, y = p['cover']
    if DO_IMG:
        im = Image.open(full(key)).convert('RGB'); W, H = im.size
        h = int(W * 1.25); t = int(min(max(y * H - h / 2, 0), H - h)); c = im.crop((0, t, W, t + h))
        for w, suf in ((1000, ''), (600, '-600')):
            c.resize((w, int(w * 1.25)), Image.LANCZOS).save(f'{REPO}/pf2-{p["id"]}{suf}.jpg', quality=80, optimize=True, progressive=True)
    L = ('en', 'pt', 'es', 'fr', 'it')
    entries.append({
        'id': p['id'], 'name': p['name'], 'published': True,
        'location': {'street': p['name'], 'neighbourhood': None, 'city': None, 'city_verified': False},
        'project_type': None, 'client_type': None, 'builder': None, 'year': None, 'services_performed': None,
        'documented_work': p['work'],
        'summary': dict(zip(L, p['summary'])),
        'cover': {'file': ('pf3-%s.jpg' if p['id'] in RETOUCHED else 'pf2-%s.jpg') % p['id'], 'file_small': ('pf3-%s-600.jpg' if p['id'] in RETOUCHED else 'pf2-%s-600.jpg') % p['id'], 'src': key, 'alt': dict(zip(L, p['cover_alt']))},
        'photos': photos,
        'notes': p['notes'] + ' PENDING OWNER CONFIRMATION before launch (Task 014 final).',
    })

f = os.path.join(HERE, 'content', 'projects.json'); d = json.load(open(f))
old = [x for x in d['projects'] if x['id'] not in {e['id'] for e in entries} and x['id'] != 'kent']  # Kent deleted at owner's request
for x in old:
    if x.get('published'):
        x['published'] = False
        x['notes'] = (x.get('notes') or '') + ' Unpublished in Task 014 final (kept as backup; its photos belong to the six new projects or are superseded).'
d['projects'] = entries + old
if not any(c['key'] == 'framing' for c in d['categories']):
    d['categories'].insert(1, {'key': 'framing', 'en': curation.CAT_FRAMING[0], 'pt': curation.CAT_FRAMING[1]})
import confirmed; confirmed.apply(d)
json.dump(d, open(f, 'w'), ensure_ascii=False, indent=1)
json.dump(dims, open(os.path.join(HERE, 'content', 'media_dims.json'), 'w'), indent=0)
print(len(entries), 'projects,', sum(len(e['photos']) for e in entries), 'photos')
