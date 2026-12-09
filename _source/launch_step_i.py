"""Step I (owner-approved 9 Dec 2026): turn the noindex pre-launch build into the indexable launch build.
Idempotent. Run from the repo root: python3 _source/launch_step_i.py"""
import os, re, json
R = '.'
NOINDEX = '<meta content="noindex, nofollow" name="robots"/>'
SEARCH = {'search', 'pt/busca', 'es/buscar', 'fr/recherche', 'it/cerca'}
DATES = {
 'privacy': ('Effective on the launch of this website.', 'Effective December 9, 2026.'),
 'pt/privacidade': ('Em vigor a partir do lançamento deste site.', 'Em vigor desde 9 de dezembro de 2026.'),
 'es/privacidad': ('Vigente desde el lanzamiento de este sitio web.', 'Vigente desde el 9 de diciembre de 2026.'),
 'fr/confidentialite': ('En vigueur dès le lancement de ce site.', 'En vigueur depuis le 9 décembre 2026.'),
 'it/privacy': ('In vigore dal lancio di questo sito.', 'In vigore dal 9 dicembre 2026.'),
}
changed = {'meta_removed': 0, 'search_follow': 0, 'dates': 0}
for root, ds, fs in os.walk(R):
    ds[:] = [d for d in ds if d not in ('_source', '.git', 'node_modules', 'api')]
    for f in fs:
        if not f.endswith('.html') or f == '404.html' and root == R: continue
        p = os.path.join(root, f); rel = os.path.relpath(root, R).replace(os.sep, '/')
        s = open(p, encoding='utf-8').read(); o = s
        if rel in SEARCH:
            if NOINDEX in s: s = s.replace(NOINDEX, '<meta content="noindex, follow" name="robots"/>'); changed['search_follow'] += 1
        elif NOINDEX in s:
            s = s.replace(NOINDEX + '\n', '').replace(NOINDEX, ''); changed['meta_removed'] += 1
        if rel in DATES and DATES[rel][0] in s:
            s = s.replace(DATES[rel][0], DATES[rel][1]); changed['dates'] += 1
        if s != o: open(p, 'w', encoding='utf-8').write(s)
# robots.txt
open('robots.txt', 'w').write(open('_source/robots.launch.txt').read())
# vercel.json: production domain indexable; every other host (vercel.app previews) and /api stay noindex
vj = json.load(open('vercel.json'))
hs = [h for h in vj['headers'] if not (h['source'] == '/(.*)' and any(x['key'] == 'X-Robots-Tag' for x in h['headers']) and 'missing' not in h)]
if not any(h.get('missing') for h in hs):
    hs.insert(0, {'source': '/(.*)', 'missing': [{'type': 'host', 'value': 'ricartidrywall.ca'}],
                  'headers': [{'key': 'X-Robots-Tag', 'value': 'noindex, nofollow'}]})
if not any(h['source'] == '/api/(.*)' for h in hs):
    hs.insert(1, {'source': '/api/(.*)', 'headers': [{'key': 'X-Robots-Tag', 'value': 'noindex, nofollow'}]})
vj['headers'] = hs
open('vercel.json', 'w').write(json.dumps(vj, indent=2, ensure_ascii=False) + '\n')
# sitemap: add the five Privacy Policy pages
sm = open('sitemap.xml', encoding='utf-8').read()
P = [('en-CA', '/privacy'), ('pt-BR', '/pt/privacidade'), ('es-419', '/es/privacidad'), ('fr-CA', '/fr/confidentialite'), ('it-IT', '/it/privacy')]
B = 'https://ricartidrywall.ca'
if B + '/privacy</loc>' not in sm:
    alts = ''.join(' <xhtml:link rel="alternate" hreflang="%s" href="%s%s"/>\n' % (l, B, u) for l, u in P) + ' <xhtml:link rel="alternate" hreflang="x-default" href="%s/privacy"/>' % B
    add = ''.join('<url><loc>%s%s</loc><lastmod>2026-12-09</lastmod>\n%s</url>\n' % (B, u, alts) for _, u in P)
    sm = sm.replace('</urlset>', add + '</urlset>')
    open('sitemap.xml', 'w', encoding='utf-8').write(sm)
print(changed)
