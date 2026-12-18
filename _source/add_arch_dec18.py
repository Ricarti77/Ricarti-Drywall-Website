"""Task 010 side update (18 Dec 2026): two new owner photos in "05 - Architectural Finishing"
(Photo 2025-08-07 9.50.15 = arched niche wall; Photo 2025-12-15 9.59.47 = tiered oval ceiling).
Converted Display P3 -> sRGB, cropped only (niche: floor protection removed; ceiling: crew member and doorway removed),
resized to 640/960/1280 JPEG q78 + AVIF q52, all metadata stripped. Placed on the Architectural Finishing page (5 languages):
the photo strip grows from 4 to 6 and shows 3 per row on desktop (2 even rows), unchanged swipe strip on mobile.
Idempotent: patches the built pages, media.py, service_pages.py, media dims and translation memories."""
import json, re, os
R = '/home/claude/ricarti-drywall-website'
PAGES = {'en': 'architectural-drywall-finishing-toronto', 'fr': 'fr/finitions-architecturales-toronto', 'es': 'es/acabados-arquitectonicos-toronto',
         'pt': 'pt/acabamentos-arquitetonicos-toronto', 'it': 'it/finiture-architettoniche-toronto'}
NEW = [('arch-niche-wall', 1831, '50% 35%', 'R05_2025-08-07_9_50_15', (2268, 4032), {
          'en': 'Feature wall of arched niches and shelves, finished smooth.',
          'fr': 'Mur d’accent avec niches arquées et tablettes, fini lisse.',
          'es': 'Muro decorativo con nichos en arco y repisas, con acabado liso.',
          'pt': 'Parede de destaque com nichos em arco e prateleiras, com acabamento liso.',
          'it': 'Parete d’accento con nicchie ad arco e mensole, rifinita liscia.'}),
       ('arch-tiered-ceiling', 1600, '50% 45%', 'R05_2025-12-15_9_59_47', (3213, 5712), {
          'en': 'Tiered oval ceiling with layered rings, finished in drywall.',
          'fr': 'Plafond ovale à paliers avec anneaux superposés, fini en gypse.',
          'es': 'Plafón ovalado escalonado con anillos superpuestos, terminado en drywall.',
          'pt': 'Teto oval escalonado com anéis sobrepostos, executado em drywall.',
          'it': 'Soffitto ovale a gradoni con anelli sovrapposti, realizzato in cartongesso.'})]
SIZES = '(max-width: 700px) 72vw, 31vw'
CSS_ANCHOR = '@media (max-width:700px){.rd-s-apps .rd-m-strip{grid-template-columns:none}}'
CSS_ADD = '\n@media (min-width:701px){.rd-s-apps .rd-m-strip.rd-m-strip-6{grid-template-columns:repeat(3,minmax(0,1fr))}}'
def fig(pid, h, pos, alt):
    s = lambda ext: ', '.join(f'/images/m/{pid}-{w}.{ext} {w}w' for w in (640, 960, 1280))
    return (f'<figure class="rd-m-fig"><picture><source sizes="{SIZES}" srcset="{s("avif")}" type="image/avif">'
            f'<img alt="{alt}" class="rd-m-img" decoding="async" height="{h}" loading="lazy" sizes="{SIZES}" src="/images/m/{pid}-960.jpg" '
            f'srcset="{s("jpg")}" style="object-position:{pos}" width="1280"/></source></picture><figcaption class="rd-cap">{alt}</figcaption></figure>')
for lang, d in PAGES.items():
    p = f'{R}/{d}/index.html'; s = open(p, encoding='utf-8').read()
    if 'arch-niche-wall' not in s:
        a = s.index('<div class="rd-s-photos rd-m-strip">'); b = s.index('</div>', a)
        strip = s[a:b]
        figs = re.findall(r'<figure class="rd-m-fig">.*?</figure>', strip); assert len(figs) == 4, (lang, len(figs))
        new = [fig(pid, h, pos, caps[lang]) for pid, h, pos, _, _, caps in NEW]
        figs = [figs[0], new[0], figs[1], new[1], figs[2], figs[3]]   # finished pieces alternate with work-in-progress shots
        body = '<div class="rd-s-photos rd-m-strip rd-m-strip-6">' + ''.join(figs).replace('sizes="(max-width: 700px) 72vw, 23vw"', f'sizes="{SIZES}"')
        s = s[:a] + body + s[b:]
        assert s.count(CSS_ANCHOR) == 1, lang
        s = s.replace(CSS_ANCHOR, CSS_ANCHOR + CSS_ADD)
        open(p, 'w', encoding='utf-8').write(s); print('patched', d)
# source data, for future rebuilds
mp = f'{R}/_source/media.py'; m = open(mp, encoding='utf-8').read()
if 'arch-niche-wall' not in m:
    m = m.replace(" 'arch-curve-measure':", ''.join(f" '{pid}': ('{key}', '{caps['en']}', '{pos}'),\n" for pid, h, pos, key, dim, caps in NEW) + " 'arch-curve-measure':", 1)
    open(mp, 'w', encoding='utf-8').write(m)
sp = f'{R}/_source/service_pages.py'; t = open(sp, encoding='utf-8').read()
t = t.replace("photos=['arch-groin-vault', 'arch-quatrefoil', 'arch-curved-stair', 'arch-curve-measure']",
              "photos=['arch-groin-vault', 'arch-niche-wall', 'arch-quatrefoil', 'arch-tiered-ceiling', 'arch-curved-stair', 'arch-curve-measure']")
open(sp, 'w', encoding='utf-8').write(t)
dp = f'{R}/_source/content/media_dims.json'; dims = json.load(open(dp))
for pid, h, pos, key, dim, caps in NEW: dims[pid] = list(dim)
json.dump(dims, open(dp, 'w'), indent=0, ensure_ascii=False)
for lang in ('fr', 'es', 'pt', 'it'):
    tp = f'{R}/_source/tm_{lang}.json'; tm = json.load(open(tp, encoding='utf-8'))
    for *_, caps in NEW: tm['segments'][caps['en']] = caps[lang]
    json.dump(tm, open(tp, 'w', encoding='utf-8'), indent=1, ensure_ascii=False)
