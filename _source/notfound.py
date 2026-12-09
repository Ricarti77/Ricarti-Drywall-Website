# Branded "page not found" page (Vercel serves /404.html for any unknown address).
# One page for all languages: a short message in EN, PT, ES, FR, IT with links to each home page and the estimate form.
# Always noindex (also in the launch build) and no canonical.
import os, re, shutil
import build, pages

ROOT = '/home/claude/ricarti-drywall-website'

CSS = '''
.rd-404{padding:clamp(64px,10vw,120px) 0 clamp(72px,10vw,120px)}
.rd-404 .rd-eyebrow{display:block;font:600 12px/1.4 var(--sans,inherit);letter-spacing:.22em;text-transform:uppercase;color:var(--bronze,#A8865A);margin:0 0 18px}
.rd-404 h1{font-family:var(--serif,Georgia,serif);font-weight:300;font-size:clamp(40px,6vw,72px);line-height:1.05;margin:0 0 18px}
.rd-404 h1 em{color:var(--bronze,#A8865A)}
.rd-404 p.lead{max-width:560px;font-size:18px;line-height:1.6;margin:0 0 30px}
.rd-404-acts{display:flex;flex-wrap:wrap;gap:12px;margin:0 0 44px}
.rd-404-acts a{display:inline-block;padding:14px 24px;border:1px solid var(--ink,#161616);text-decoration:none;color:var(--ink,#161616);font-weight:600}
.rd-404-acts a.primary{background:var(--ink,#161616);color:#fff}
.rd-404-langs{list-style:none;padding:24px 0 0;margin:0;border-top:1px solid var(--line,#D8D1C5);display:grid;gap:10px;grid-template-columns:repeat(auto-fit,minmax(220px,1fr))}
.rd-404-langs a{color:inherit;text-decoration:none;border-bottom:1px solid var(--bronze,#A8865A)}
.rd-404-langs span{display:block;font-size:12px;letter-spacing:.14em;text-transform:uppercase;color:var(--muted,#6B665E);margin-bottom:2px}
'''

LANGS = [
    ('PT', 'Página não encontrada.', '/pt', 'Ir para a página inicial'),
    ('ES', 'Página no encontrada.', '/es', 'Ir a la página de inicio'),
    ('FR', 'Page introuvable.', '/fr', 'Aller à l’accueil'),
    ('IT', 'Pagina non trovata.', '/it', 'Vai alla home page'),
]

def main():
    langs = ''.join('<li><span>%s</span>%s <a href="%s">%s</a></li>' % (c, t, u, a) for c, t, u, a in LANGS)
    body = ('<main id="main" class="rd-404"><div class="rd-wrap">'
            '<span class="rd-eyebrow">Error 404</span>'
            '<h1>This page has <em>moved</em> or no longer exists.</h1>'
            '<p class="lead">The address may be from our previous website. Everything we do is on the new site: '
            'insulation, steel framing, drywall and Level 4 / Level 5 finishing across Toronto and the GTA.</p>'
            '<div class="rd-404-acts"><a class="primary" href="/">Go to the home page</a>'
            '<a href="/estimate">Request an estimate</a><a href="/journal">Read the Journal</a></div>'
            '<ul class="rd-404-langs">' + langs + '</ul>'
            '</div></main>')
    helmet = '<meta name="robots" content="noindex, follow">'
    build.write_page('/404-page', 'Page not found | Ricarti Drywall', 'This page has moved or no longer exists.',
                     pages.shell('/404', body, ig=False), helmet=helmet, css=pages.HOME_CSS + CSS)
    src = os.path.join(ROOT, '404-page', 'index.html')
    h = open(src, encoding='utf-8').read()
    h = re.sub(r'<link rel="canonical"[^>]*>\n?', '', h)
    h = re.sub(r'<link rel="alternate" hreflang[^>]*>\n?', '', h)
    h = re.sub(r'<script type="application/ld\+json">.*?</script>\n?', '', h, flags=re.S)
    if h.count('name="robots"') > 1:                      # keep only our explicit noindex, follow
        h = re.sub(r'<meta name="robots" content="noindex, nofollow">\n?', '', h)
    open(os.path.join(ROOT, '404.html'), 'w', encoding='utf-8').write(h)
    shutil.rmtree(os.path.join(ROOT, '404-page'))
    print('404.html written')

if __name__ == '__main__':
    main()
