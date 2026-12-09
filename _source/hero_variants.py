"""Task 014-A: homepage hero variants built from authentic Ricarti Drywall photographs.

RD_HERO selects the variant at build time:
  base -> approved Concept D hero (unchanged)
  a    -> Option A, Architectural Editorial (graphite split screen + one vertical photograph)
  b    -> Option B, Cinematic Immersion (full-screen cross-fade of three photographs)

Image copies are produced by make_hero_images.py (resized, GPS/EXIF stripped, never upscaled,
never stretched). Originals stay on the owner's computer and are not stored in the repository.
"""
import os

VARIANT = os.environ.get('RD_HERO', 'base')
# Option B uses the retouched copies (Task 014-A.1); new names because /images is cached as immutable.
PFX = 'hero-rt' if VARIANT == 'b' else 'hero-rd'

# Authentic project photographs (owner's originals, Downloads/01 - Hero Images).
PHOTOS = [
    dict(n=1, w_h=(2268, 4032), when='In progress · October 2025', title='Intersecting curved ceiling',
         alt='Ceiling with intersecting curved bands and a central oval, in progress on a custom home by Ricarti Drywall, October 2025',
         pos='50% 40%'),
    dict(n=2, w_h=(3213, 5712), when='In progress · December 2025', title='Coffered ceiling and arched opening',
         alt='Coffered ceiling above an arched opening, in progress on a custom home by Ricarti Drywall, December 2025',
         pos='50% 34%'),
    dict(n=3, w_h=(3213, 5712), when='In progress · December 2025', title='Tiered oval ceiling',
         alt='Tiered oval ceiling above a tall arched window, in progress on a custom home by Ricarti Drywall, December 2025',
         pos='50% 30%'),
]

TEXT = '''<div class="rd-hero-txt">
<p class="rd-eyebrow">Drywall · Insulation · Architectural Finishing</p>
<h1><span class="rd-display">Perfection <em>Starts Here!</em></span><span class="rd-sub">Premium Drywall, Insulation &amp; Architectural Finishing.</span></h1>
</div>'''
FACTS = '<p class="rd-hero-facts"><span><b>Est. 2009</b> · family-owned</span><span><b>Level 4</b> standard · Level 5 on request</span><span>GTA · Hamilton · Waterloo Region · Simcoe County · Muskoka</span></p>'
CTA = '<p class="rd-hero-cta"><a class="rd-btn rd-btn-l" href="/estimate">Request an Estimate</a><a class="rd-btn-o rd-btn-ol" href="/estimate?type=builder">Builders — Send Your Drawings</a></p>'
GRID = '<div class="rd-hero-grid" aria-hidden="true">' + '<span></span>' * 12 + '</div>'


def _srcset(n, kind, widths, ext):
    return ', '.join('/images/HEROPFX-%d-%s-%d.%s %dw' % (n, kind, w, ext, w) for w in widths).replace('HEROPFX', PFX)


def _p_widths(p):
    return [w for w in (720, 1080, 1440) if w <= p['w_h'][0]]


def _picture(p, wide, eager, cls='rd-hero-img'):
    """wide=True: 16:9 crop on desktop + full vertical original on phones. wide=False: vertical only."""
    n, pw = p['n'], _p_widths(p)
    attrs = 'fetchpriority="high" decoding="async"' if eager else 'loading="lazy" decoding="async"'
    if wide:
        return ('<picture>'
                '<source media="(max-width: 700px)" type="image/avif" srcset="%s" sizes="100vw">'
                '<source media="(max-width: 700px)" srcset="%s" sizes="100vw">'
                '<source type="image/avif" srcset="%s" sizes="100vw">'
                '<img class="%s" src="/images/HEROPFX-%d-w-1600.jpg" srcset="%s" sizes="100vw" alt="%s" width="2160" height="1215" %s>'
                '</picture>') % (_srcset(n, 'p', pw, 'avif'), _srcset(n, 'p', pw, 'jpg'),
                                 _srcset(n, 'w', (1080, 1600, 2160), 'avif'), cls, n,
                                 _srcset(n, 'w', (1080, 1600, 2160), 'jpg'), p['alt'], attrs)
    w, h = 1440, 2560
    return ('<picture>'
            '<source type="image/avif" srcset="%s" sizes="(max-width: 700px) 100vw, 46vw">'
            '<img class="%s" src="/images/HEROPFX-%d-p-1080.jpg" srcset="%s" sizes="(max-width: 700px) 100vw, 46vw" alt="%s" width="%d" height="%d" style="object-position:%s" %s>'
            '</picture>') % (_srcset(n, 'p', pw, 'avif'), cls, n, _srcset(n, 'p', pw, 'jpg'), p['alt'], w, h, p['pos'], attrs)


def _caption(p):
    return '<p class="rd-cap-k">%s</p><p class="rd-cap-t">%s</p>' % (p['when'], p['title'])


# ---------------------------------------------------------------- Option A
def section_a():
    p = PHOTOS[2]
    return '''<section class="rd-hero rd-hero-a" aria-label="Introduction">
%(grid)s
<div class="rd-ha-in">
<div class="rd-ha-copy">
%(text)s
<div class="rd-ha-meta">%(facts)s%(cta)s</div>
</div>
<figure class="rd-ha-fig">
<div class="rd-ha-frame">%(pic)s<div class="rd-ha-veil" aria-hidden="true"></div></div>
<figcaption class="rd-ha-cap"><span class="rd-ha-idx" aria-hidden="true">01</span><div>%(cap)s</div></figcaption>
</figure>
</div>
</section>''' % dict(grid=GRID, text=TEXT, facts=FACTS, cta=CTA, pic=_picture(p, wide=False, eager=True), cap=_caption(p))


CSS_A = '''
.rd-hero-a{height:auto;min-height:100vh;min-height:100svh;max-height:none;background:var(--ink)}
.rd-hero-a .rd-hero-grid span:nth-child(n+7){border-color:transparent}
.rd-ha-in{position:relative;max-width:1440px;margin:0 auto;padding:clamp(128px,15vh,168px) var(--pad) clamp(40px,6vh,72px);display:grid;grid-template-columns:minmax(0,1.08fr) minmax(0,.92fr);gap:clamp(40px,6vw,104px);align-items:end;min-height:100vh;min-height:100svh;box-sizing:border-box}
.rd-ha-copy{display:flex;flex-direction:column;justify-content:flex-end;min-width:0}
.rd-hero-a .rd-hero-txt{padding-bottom:0}
.rd-hero-a .rd-display{font-size:clamp(60px,8.2vw,138px)}
.rd-ha-meta{margin-top:clamp(36px,6vh,64px);padding-top:24px;border-top:1px solid rgba(241,237,230,.18);display:flex;flex-direction:column;gap:22px}
.rd-hero-a .rd-hero-facts{flex-direction:column;gap:6px}
.rd-hero-a .rd-hero-cta{margin:0}
.rd-ha-fig{margin:0;position:relative;align-self:stretch;display:flex;flex-direction:column;justify-content:flex-end;min-width:0}
.rd-ha-frame{position:relative;height:min(76svh,860px);min-height:460px;overflow:hidden;background:#151514}
.rd-ha-frame::after{content:"";position:absolute;inset:0;border:1px solid rgba(168,134,90,.38);pointer-events:none}
.rd-ha-frame picture,.rd-ha-frame .rd-hero-img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block}
.rd-ha-veil{position:absolute;inset:0;background:linear-gradient(180deg,rgba(14,14,14,.32) 0%,rgba(14,14,14,0) 22%,rgba(14,14,14,0) 70%,rgba(14,14,14,.38) 100%)}
.rd-ha-fig::before{content:"";position:absolute;top:-14px;right:-14px;width:72px;height:72px;border-top:1px solid var(--bronze);border-right:1px solid var(--bronze);opacity:.7}
.rd-ha-cap{display:flex;gap:18px;align-items:baseline;margin-top:16px;color:var(--dim);font-size:12.5px;letter-spacing:.04em}
.rd-ha-idx{font:300 22px/1 var(--serif);color:var(--bronze)}
.rd-cap-k{margin:0;text-transform:uppercase;letter-spacing:.14em;font-size:11px;color:var(--bronze)}
.rd-cap-t{margin:4px 0 0;color:var(--warm);font:400 15px/1.3 var(--serif);letter-spacing:0}
@media (prefers-reduced-motion:no-preference){
 .rd-hero-a .rd-hero-img{animation:rdSettle 16s var(--ease) both}
 .rd-ha-fig{animation:rdRise 1.1s var(--ease) both}
 @keyframes rdRise{from{opacity:0;transform:translateY(18px)}to{opacity:1;transform:none}}
}
@media (max-width:1000px){.rd-ha-in{grid-template-columns:1fr 1fr;gap:40px}.rd-hero-a .rd-display{font-size:clamp(52px,8.6vw,96px)}}
@media (max-width:700px){
 .rd-hero-a{min-height:0}
 .rd-hero-a .rd-hero-grid{display:none}
 .rd-ha-in{display:flex;flex-direction:column-reverse;padding:0;min-height:0;gap:0}
 .rd-ha-fig::before{display:none}
 .rd-ha-frame{height:auto;min-height:0;aspect-ratio:4/5;max-height:70svh;width:100%}
 .rd-ha-frame::after{display:none}
 .rd-ha-veil{background:linear-gradient(180deg,rgba(14,14,14,.62) 0%,rgba(14,14,14,0) 26%,rgba(14,14,14,0) 62%,rgba(14,14,14,.82) 100%)}
 .rd-ha-cap{position:absolute;left:var(--pad);right:var(--pad);bottom:16px;margin:0;color:var(--warm)}
 .rd-ha-copy{padding:28px var(--pad) 28px}
 .rd-hero-a .rd-display{font-size:clamp(50px,15vw,64px)}
 .rd-ha-meta{margin-top:24px;padding-top:18px}
 .rd-hero-a .rd-hero-facts{display:flex;font-size:13px}
 .rd-hero-a .rd-hero-cta{display:none}
}
'''

# ---------------------------------------------------------------- Option B
SLIDE = 7  # seconds per photograph
FACTS_B = FACTS.replace('<span><b>Level 4</b> standard · Level 5 on request</span>', '<span>Specialists in <b>Level 4 &amp; Level 5</b> Finishing</span>')

def section_b():
    layers, bars = [], []
    for i, p in enumerate(PHOTOS):
        layers.append('<div class="rd-hbl rd-hbl-%d">%s</div>' % (i + 1, _picture(p, wide=True, eager=(i == 0))))
        bars.append('<li class="rd-hb rd-hb-%d"><span class="rd-hb-n">%02d</span><span class="rd-hb-bar"><i></i></span><div class="rd-hb-cap">%s</div></li>' % (i + 1, i + 1, _caption(p)))
    return '''<section class="rd-hero rd-hero-b" aria-label="Introduction">
<div class="rd-hb-stage">%(layers)s</div>
<div class="rd-hero-shade" aria-hidden="true"></div>
%(grid)s
<div class="rd-hero-in">
%(text)s
<div class="rd-hero-bar">%(facts)s%(cta)s</div>
</div>
<div class="rd-hb-ctl">
<ol class="rd-hb-list">%(bars)s</ol>
<button class="rd-hb-pause" type="button" aria-pressed="false" aria-label="Pause the background slideshow"><span aria-hidden="true"></span></button>
</div>
<script>(function(){var s=document.currentScript.closest('.rd-hero-b'),b=s.querySelector('.rd-hb-pause');b.addEventListener('click',function(){var p=s.classList.toggle('is-paused');b.setAttribute('aria-pressed',p?'true':'false')})})();</script>
</section>''' % dict(layers=''.join(layers), grid=GRID, text=TEXT, facts=FACTS_B, cta=CTA, bars=''.join(bars))


_T = SLIDE * len(PHOTOS)
CSS_B = '''
.rd-cap-k{margin:0;text-transform:uppercase;letter-spacing:.12em;font-size:9.5px;color:var(--bronze)}
.rd-cap-t{margin:3px 0 0;color:var(--warm);font:400 12.5px/1.3 var(--serif);letter-spacing:0}
.rd-hb-stage{position:absolute;inset:0;overflow:hidden}
.rd-hbl{position:absolute;inset:0;opacity:0}
.rd-hbl-1{opacity:1}
.rd-hbl picture,.rd-hbl .rd-hero-img{position:absolute;inset:0;width:100%%;height:100%%;object-fit:cover;display:block}
.rd-hero-b .rd-hero-shade{background:linear-gradient(90deg,rgba(14,14,14,.84) 0%%,rgba(14,14,14,.7) 26%%,rgba(14,14,14,.38) 46%%,rgba(14,14,14,.08) 64%%,rgba(14,14,14,0) 80%%),linear-gradient(180deg,rgba(14,14,14,.5) 0%%,rgba(14,14,14,0) 16%%,rgba(14,14,14,0) 62%%,rgba(14,14,14,.72) 100%%)}
.rd-hb-ctl{position:absolute;right:var(--pad);top:clamp(132px,18vh,190px);display:flex;flex-direction:column;align-items:flex-end;gap:11px;z-index:2;padding:14px 14px 13px;background:rgba(14,14,14,.46);-webkit-backdrop-filter:blur(8px);backdrop-filter:blur(8px);border:1px solid rgba(241,237,230,.1)}
.rd-hb-list{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:10px;width:198px}
.rd-hb{display:grid;grid-template-columns:auto 1fr;column-gap:12px;align-items:center;color:var(--dim)}
.rd-hb-n{font:300 11.5px/1 var(--serif);color:var(--warm);opacity:.55}
.rd-hb-bar{position:relative;height:1px;background:rgba(241,237,230,.22);overflow:hidden}
.rd-hb-bar i{position:absolute;inset:0;background:var(--bronze);transform:scaleX(0);transform-origin:left}
.rd-hb-cap{grid-column:2;max-height:0;overflow:hidden;opacity:0}
.rd-hb-1 .rd-hb-cap{max-height:72px;opacity:1;padding-top:6px}.rd-hb-1 .rd-hb-bar i{transform:scaleX(1)}.rd-hb-1 .rd-hb-n{opacity:1}
.rd-hb-pause{width:28px;height:28px;border:1px solid rgba(241,237,230,.35);background:rgba(14,14,14,.3);border-radius:50%%;cursor:pointer;display:grid;place-items:center;padding:0}
.rd-hb-pause:hover,.rd-hb-pause:focus-visible{border-color:var(--bronze)}
.rd-hb-pause span{width:8px;height:8px;border-left:2px solid var(--warm);border-right:2px solid var(--warm);box-sizing:border-box}
.rd-hero-b.is-paused .rd-hb-pause span{width:0;height:0;border-style:solid;border-width:5px 0 5px 9px;border-color:transparent transparent transparent var(--warm);margin-left:2px}
@media (prefers-reduced-motion:no-preference){
 .rd-hbl{animation:rdHl %(t)ds linear infinite both}
 .rd-hbl-1{animation-delay:-1s}.rd-hbl-2{animation-delay:%(d2)ds}.rd-hbl-3{animation-delay:%(d3)ds}
 .rd-hbl .rd-hero-img{animation:rdDrift %(t)ds linear infinite both}
 .rd-hbl-1 .rd-hero-img{animation-delay:-1s}.rd-hbl-2 .rd-hero-img{animation-delay:%(d2)ds}.rd-hbl-3 .rd-hero-img{animation-delay:%(d3)ds}
 @keyframes rdHl{0%%{opacity:0}4.8%%{opacity:1}33.3%%{opacity:1}38.1%%{opacity:0}100%%{opacity:0}}
 @keyframes rdDrift{0%%{transform:scale(1.07)}38.1%%{transform:scale(1)}100%%{transform:scale(1)}}
 .rd-hb .rd-hb-bar i{animation:rdBar %(t)ds linear infinite both}
 .rd-hb .rd-hb-cap{animation:rdCap %(t)ds linear infinite both}
 .rd-hb .rd-hb-n{animation:rdNum %(t)ds linear infinite both}
 .rd-hb-1 i,.rd-hb-1 .rd-hb-cap,.rd-hb-1 .rd-hb-n{animation-delay:-1s!important}
 .rd-hb-2 i,.rd-hb-2 .rd-hb-cap,.rd-hb-2 .rd-hb-n{animation-delay:%(d2)ds!important}
 .rd-hb-3 i,.rd-hb-3 .rd-hb-cap,.rd-hb-3 .rd-hb-n{animation-delay:%(d3)ds!important}
 @keyframes rdBar{0%%{transform:scaleX(0)}36%%{transform:scaleX(1)}38.1%%{transform:scaleX(1)}38.2%%{transform:scaleX(0)}100%%{transform:scaleX(0)}}
 @keyframes rdCap{0%%{opacity:0;max-height:0;padding-top:0}4.8%%{opacity:1;max-height:72px;padding-top:6px}33.3%%{opacity:1;max-height:72px;padding-top:6px}38.1%%{opacity:0;max-height:0;padding-top:0}100%%{opacity:0;max-height:0;padding-top:0}}
 @keyframes rdNum{0%%{opacity:.55}4.8%%{opacity:1}33.3%%{opacity:1}38.1%%{opacity:.55}100%%{opacity:.55}}
 .rd-hero-b.is-paused .rd-hbl,.rd-hero-b.is-paused .rd-hbl .rd-hero-img,.rd-hero-b.is-paused .rd-hb i,.rd-hero-b.is-paused .rd-hb-cap,.rd-hero-b.is-paused .rd-hb-n{animation-play-state:paused}
}
@media (prefers-reduced-motion:reduce){.rd-hb-pause{display:none}.rd-hb-2,.rd-hb-3{display:none}}
@media (max-width:1000px){.rd-hb-ctl{top:auto;bottom:150px}}
@media (max-width:700px){
 .rd-hb-ctl{bottom:auto;top:96px;right:var(--pad);gap:10px;padding:0;background:none;border:0;-webkit-backdrop-filter:none;backdrop-filter:none}
 .rd-hb-list{width:auto;flex-direction:row;gap:8px}
 .rd-hb{grid-template-columns:auto;row-gap:6px}
 .rd-hb-n{display:none}.rd-hb-bar{width:28px}.rd-hb-cap{display:none}
 .rd-hb-ctl{flex-direction:row;align-items:center}
 .rd-hb-pause{width:30px;height:30px}
 .rd-hero-b .rd-hero-shade{background:linear-gradient(180deg,rgba(14,14,14,.66) 0%%,rgba(14,14,14,.1) 18%%,rgba(14,14,14,.2) 42%%,rgba(14,14,14,.92) 78%%,rgba(14,14,14,.96) 100%%)}
}
''' % dict(t=_T, d2=SLIDE - 1, d3=2 * SLIDE - 1)


def section():
    return {'a': section_a, 'b': section_b}[VARIANT]().replace('HEROPFX', PFX)


def css():
    return {'a': CSS_A, 'b': CSS_B}[VARIANT]


def og_image():
    return PFX + ('-3-p-1080.jpg' if VARIANT == 'a' else '-1-w-1600.jpg')


def helmet():
    if VARIANT == 'a':
        p = PHOTOS[2]
        return ('<link rel="preload" as="image" type="image/avif" imagesrcset="%s" imagesizes="(max-width: 700px) 100vw, 46vw" fetchpriority="high">'
                % _srcset(p['n'], 'p', _p_widths(p), 'avif'))
    p = PHOTOS[0]
    return ('<link rel="preload" as="image" type="image/avif" imagesrcset="%s" imagesizes="100vw" media="(max-width: 700px)" fetchpriority="high">\n'
            '<link rel="preload" as="image" type="image/avif" imagesrcset="%s" imagesizes="100vw" media="(min-width: 701px)" fetchpriority="high">'
            % (_srcset(1, 'p', _p_widths(p), 'avif'), _srcset(1, 'w', (1080, 1600, 2160), 'avif')))
