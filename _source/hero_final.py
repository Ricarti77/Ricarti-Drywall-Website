"""Task 014 final: three homepage hero concepts, each on its own preview branch.

RD_HERO2 selects the concept at build time (unset = approved Concept D hero, unchanged):
  a -> single exceptional photograph  (Mississauga Heights, sunburst coffered ceiling)
  b -> one ceiling, three stages        (Elderwood: steel framing -> taped -> finished)
  c -> cinematic site film              (Mississauga Heights: framing to finished oculus, real clips, cuts only)
All media are authentic Ricarti Drywall photographs/video from the owner's folder, resized/cropped only.
The Concept D text, slogan, facts bar, CTAs, grid lines and header are untouched."""
import os, html
V = os.environ.get('RD_HERO2', 'a')  # Task 014 final: Option A approved (RD_HERO2=d rebuilds the original Concept D hero)
esc = lambda s: html.escape(s, quote=True)

A_ALT = 'Sunburst coffered ceiling, finished and ready for paint, at Mississauga Heights in Mississauga, Ontario'
A_CAP = 'Mississauga Heights, Mississauga · sunburst coffered ceiling'
B_ALTS = ['Steel framing for a round ceiling, Elderwood', 'The same round ceiling boarded and taped, Elderwood', 'The same round ceiling finished smooth, Elderwood']
B_STAGES = ['Steel framing', 'Taped', 'Finished']
B_CAP = 'One ceiling, three stages · Elderwood'
C_CAP = 'Filmed on site · Mississauga Heights'
C_LABEL = 'Ricarti Drywall crew on site, from framing to the finished stained-glass oculus, Mississauga Heights'

def _pic(name, ws, alt, w, h, eager, pos='50% 50%', mobile=None):
    ss = lambda n, ext, wl: ', '.join('/images/%s-%d.%s %dw' % (n, x, ext, x) for x in wl)
    m = ''
    if mobile:
        mn, mws = mobile
        m = ('<source media="(max-width: 700px)" type="image/avif" srcset="%s" sizes="100vw"><source media="(max-width: 700px)" srcset="%s" sizes="100vw">'
             % (ss(mn, 'avif', mws), ss(mn, 'jpg', mws)))
    load = 'fetchpriority="high" decoding="async"' if eager else 'loading="lazy" decoding="async"'
    return ('<picture>%s<source type="image/avif" srcset="%s" sizes="100vw"><img class="rd-hero-img" src="/images/%s-%d.jpg" srcset="%s" sizes="100vw" alt="%s" width="%d" height="%d" style="object-position:%s" %s></picture>'
            % (m, ss(name, 'avif', ws), name, ws[1], ss(name, 'jpg', ws), esc(alt), w, h, pos, load))

def hero(default):
    if V == 'a':
        return (_pic('ha2-d', (1080, 1600, 2160), A_ALT, 2160, 1215, True, '50% 50%', mobile=('ha2-m', (720, 1080)))
)  # Task 014 final: no visible project caption on the approved hero (kept in alt text)
    if V == 'b':
        panels = ''.join('<figure class="rd-hb-p rd-hb-%d"><picture><source type="image/avif" srcset="/images/hb-%d-640.avif 640w, /images/hb-%d-960.avif 960w" sizes="(max-width: 700px) 100vw, 34vw">'
                         '<img src="/images/hb-%d-960.jpg" srcset="/images/hb-%d-640.jpg 640w, /images/hb-%d-960.jpg 960w" sizes="(max-width: 700px) 100vw, 34vw" alt="%s" width="960" height="1800" %s></picture>'
                         '<figcaption><span class="rd-hb-n">%02d</span>%s</figcaption></figure>'
                         % (i, i, i, i, i, i, esc(B_ALTS[i - 1]), 'fetchpriority="high" decoding="async"' if i == 3 else 'decoding="async"', i, B_STAGES[i - 1]) for i in (1, 2, 3))
        return '<div class="rd-hb">%s</div><p class="rd-h2-cap">%s</p>' % (panels, B_CAP)
    if V == 'c':
        poster = _pic('hc-poster-d', (1080, 1600), C_LABEL, 1600, 900, True, mobile=('hc-poster-m', (720,)))
        return ('<div class="rd-hc" data-hc>%s<video class="rd-hc-v" muted playsinline loop preload="none" aria-label="%s" data-d="/images/m/hc-film-d.mp4" data-m="/images/m/hc-film-m.mp4"></video>'
                '<button type="button" class="rd-vid-btn rd-hc-btn"><span class="rd-vid-pause">Pause video</span><span class="rd-vid-play">Play video</span></button></div>'
                '<p class="rd-h2-cap" aria-hidden="true">%s</p>' % (poster, esc(C_LABEL), C_CAP))
    return default

HC_JS = '''<script>(function(){var w=document.querySelector('[data-hc]');if(!w)return;var v=w.querySelector('video'),b=w.querySelector('.rd-hc-btn'),R=matchMedia('(prefers-reduced-motion: reduce)').matches;
var M=matchMedia('(max-width: 700px)').matches;v.src=M?v.dataset.m:v.dataset.d;function set(p){w.classList.toggle('is-paused',!p);w.classList.toggle('is-playing',p)}set(false);
b.addEventListener('click',function(){if(v.paused){v.play().then(function(){set(true)}).catch(function(){})}else{v.pause();set(false)}});
if(!R){v.preload='auto';v.play().then(function(){set(true)}).catch(function(){})}})();</script>'''

def js():
    return HC_JS if V == 'c' else ''

CSS_A = '''
.rd-h2-cap{position:absolute;right:var(--pad);top:clamp(108px,15vh,150px);margin:0;font-size:11px;letter-spacing:.16em;text-transform:uppercase;color:rgba(241,237,230,.78);z-index:2;text-shadow:0 1px 6px rgba(0,0,0,.45)}
@media (max-width:700px){.rd-h2-cap{top:auto;bottom:calc(100% - 132px);left:var(--pad);right:auto;font-size:10px}}
'''
CSS_B = CSS_A + '''
.rd-hb{position:absolute;inset:0;display:grid;grid-template-columns:repeat(3,1fr);gap:3px;background:var(--ink)}
.rd-hb-p{margin:0;position:relative;overflow:hidden}
.rd-hb-p img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block}
.rd-hb-1 img{object-position:50% 20%}.rd-hb-2 img{object-position:50% 34%}.rd-hb-3 img{object-position:50% 32%}
.rd-hb-p figcaption{position:absolute;left:24px;top:clamp(108px,15vh,150px);font-size:12px;letter-spacing:.14em;text-transform:uppercase;color:var(--warm);text-shadow:0 1px 8px rgba(0,0,0,.6);display:flex;gap:10px;align-items:baseline}
.rd-hb-n{color:var(--bronze);font-variant-numeric:tabular-nums}
.rd-hero-shade.rd-hb-shade{background:linear-gradient(90deg,rgba(14,14,14,.6) 0%,rgba(14,14,14,.18) 45%,rgba(14,14,14,0) 70%),linear-gradient(180deg,rgba(14,14,14,.55) 0%,rgba(14,14,14,0) 24%,rgba(14,14,14,0) 46%,rgba(14,14,14,.9) 100%)}
.rd-hb ~ .rd-h2-cap{top:calc(clamp(108px,15vh,150px) + 30px)}
@media (max-width:700px){
 .rd-hb{display:block}
 .rd-hb-p{position:absolute;inset:0;opacity:0;animation:rdHb 12s infinite}
 .rd-hb-2{animation-delay:4s}.rd-hb-3{animation-delay:8s}
 .rd-hb-p figcaption{left:var(--pad);top:132px}
 .rd-hb ~ .rd-h2-cap{top:160px;bottom:auto}
}
@keyframes rdHb{0%{opacity:0}6%{opacity:1}33%{opacity:1}39%{opacity:0}100%{opacity:0}}
@media (max-width:700px) and (prefers-reduced-motion:reduce){.rd-hb-p{animation:none}.rd-hb-3{opacity:1}}
'''
CSS_C = CSS_A + '''
.rd-hc{position:absolute;inset:0;background:var(--ink)}
.rd-hc picture,.rd-hc .rd-hero-img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block}
.rd-hc-v{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block;opacity:0;transition:opacity .8s ease}
.rd-hc.is-playing .rd-hc-v{opacity:1}
.rd-hc-btn{right:var(--pad);bottom:auto;top:calc(clamp(108px,15vh,150px) + 28px);z-index:3}
.rd-hc.is-paused .rd-hc-btn::before{width:0;height:0;border-style:solid;border-width:6px 0 6px 10px;border-color:transparent transparent transparent currentColor;margin-left:3px}
.rd-hc:not(.is-paused) .rd-vid-play,.rd-hc.is-paused .rd-vid-pause{display:none}
@media (max-width:700px){.rd-hc-btn{top:150px;right:var(--pad)}}
'''

def css():
    return {'a': CSS_A, 'b': CSS_B, 'c': CSS_C}.get(V, '')

def shade_class():
    return ' rd-hb-shade' if V == 'b' else ''

def helmet(default):
    if V == 'a':
        return ('<link rel="preload" as="image" type="image/avif" imagesrcset="/images/ha2-m-720.avif 720w, /images/ha2-m-1080.avif 1080w" imagesizes="100vw" media="(max-width: 700px)" fetchpriority="high">\n'
                '<link rel="preload" as="image" type="image/avif" imagesrcset="/images/ha2-d-1080.avif 1080w, /images/ha2-d-1600.avif 1600w, /images/ha2-d-2160.avif 2160w" imagesizes="100vw" media="(min-width: 701px)" fetchpriority="high">')
    if V == 'b':
        return '<link rel="preload" as="image" type="image/avif" imagesrcset="/images/hb-3-640.avif 640w, /images/hb-3-960.avif 960w" imagesizes="(max-width: 700px) 100vw, 34vw" fetchpriority="high">'
    if V == 'c':
        return ('<link rel="preload" as="image" type="image/avif" imagesrcset="/images/hc-poster-m-720.avif 720w" imagesizes="100vw" media="(max-width: 700px)" fetchpriority="high">\n'
                '<link rel="preload" as="image" type="image/avif" imagesrcset="/images/hc-poster-d-1080.avif 1080w, /images/hc-poster-d-1600.avif 1600w" imagesizes="100vw" media="(min-width: 701px)" fetchpriority="high">')
    return default

def og(default):
    return {'a': 'ha2-d-1600.jpg', 'b': 'hb-3-960.jpg', 'c': 'hc-poster-d-1600.jpg'}.get(V, default)

# translations (pt, es, fr, it) for the visible hero text added by the concepts
TEXT = {
 A_CAP: ('Mississauga Heights, Mississauga · teto em caixotão com desenho de sol', 'Mississauga Heights, Mississauga · techo de casetón con diseño en sol', 'Mississauga Heights, Mississauga · plafond à caisson en soleil', 'Mississauga Heights, Mississauga · soffitto a cassettone a raggiera'),
 B_CAP: ('Um teto, três etapas · Elderwood', 'Un techo, tres etapas · Elderwood', 'Un plafond, trois étapes · Elderwood', 'Un soffitto, tre fasi · Elderwood'),
 C_CAP: ('Filmado na obra · Mississauga Heights', 'Filmado en obra · Mississauga Heights', 'Filmé sur le chantier · Mississauga Heights', 'Girato in cantiere · Mississauga Heights'),
 'Steel framing': ('Estrutura metálica', 'Estructura metálica', 'Ossature métallique', 'Struttura metallica'),
 'Taped': ('Com fita', 'Encintado', 'Bandes posées', 'Nastrato'),
 'Finished': ('Acabado', 'Terminado', 'Fini', 'Finito'),
 A_ALT: ('Teto em caixotão com desenho de sol, acabado e pronto para pintura, em Mississauga Heights, Mississauga, Ontário', 'Techo de casetón con diseño en sol, terminado y listo para pintar, en Mississauga Heights, Mississauga, Ontario', 'Plafond à caisson en soleil, fini et prêt à peindre, à Mississauga Heights, Mississauga, Ontario', 'Soffitto a cassettone a raggiera, finito e pronto per la pittura, a Mississauga Heights, Mississauga, Ontario'),
 B_ALTS[0]: ('Estrutura metálica de um teto redondo, Elderwood', 'Estructura metálica de un techo redondo, Elderwood', 'Ossature métallique d’un plafond rond, Elderwood', 'Struttura metallica di un soffitto tondo, Elderwood'),
 B_ALTS[1]: ('O mesmo teto redondo com placas e fita, Elderwood', 'El mismo techo redondo con placa y encintado, Elderwood', 'Le même plafond rond, panneaux posés et tirés, Elderwood', 'Lo stesso soffitto tondo con lastre e nastratura, Elderwood'),
 B_ALTS[2]: ('O mesmo teto redondo com acabamento liso, Elderwood', 'El mismo techo redondo con acabado liso, Elderwood', 'Le même plafond rond, fini lisse, Elderwood', 'Lo stesso soffitto tondo, rifinito liscio, Elderwood'),
 C_LABEL: ('Equipe da Ricarti Drywall na obra, da estrutura ao óculo em vitral acabado, Mississauga Heights', 'Equipo de Ricarti Drywall en obra, de la estructura al óculo de vitral terminado, Mississauga Heights', 'L’équipe Ricarti Drywall sur le chantier, de l’ossature à l’oculus en vitrail fini, Mississauga Heights', 'La squadra Ricarti Drywall in cantiere, dalla struttura all’oculo in vetro colorato finito, Mississauga Heights'),
}
