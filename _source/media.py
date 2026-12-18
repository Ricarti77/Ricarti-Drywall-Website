"""Task 014: authentic Ricarti Drywall photography and video (owner folder "Ricarti Website 2027").
One entry per published image: web copies are resized only (no generative edits), EXIF/GPS removed.
Text is English here; translations live in the translation memories (added by tm_media.py)."""

# id: (source key in the review library, English caption/alt, focal point for 4:5 frames)
PHOTOS = {
 # Drywall Systems
 'drywall-skylight-shaft': ('02_IMG_7414', 'Skylight shaft boarded from scaffold, ready for taping.', '50% 35%'),
 'drywall-barrel-dormer': ('02_2025-10-17', 'Barrel-vaulted dormer in moisture-resistant board.', '50% 45%'),
 'drywall-shower-backer': ('02_IMG_9458', 'Tile-backer board in a shower, before tile.', '50% 50%'),
 'drywall-shower-foam': ('R02_shower_foam', 'Foam backer board in a shower, every fastener set with a washer, ready for tile.', '50% 50%'),  # cropped copy: blue sheet edge removed
 'drywall-curved-detail': ('02_2025-12-08', 'Installing a curved ceiling detail.', '50% 30%'),
 'drywall-vaulted-skylights': ('02_IMG_8597', 'Long vaulted ceiling with skylights, boarded.', '50% 40%'),
 # Insulation & Spray Foam
 'insulation-foam-basement': ('03_72427c81', 'Spray-foamed walls along a full basement run.', '50% 45%'),
 'insulation-foam-joists': ('03_552d84de', 'Spray foam between studs, below open joists.', '50% 45%'),
 'insulation-foam-room': ('03_c96d0ea9-c597-43f4-9af5-72002a5d2765', 'A foamed room, sealed and ready for board.', '50% 45%'),
 'insulation-foam-steel-grid': ('03_2025-10-16', 'Foamed walls under a steel ceiling grid.', '50% 40%'),
 'insulation-walls-joists': ('P02_IMG_4277', 'Insulated walls under open joists, before board.', '50% 50%'),
 # Level 4 & Level 5 Finishing
 'finishing-vault-skylights': ('01_2026-04-27_10_28_49', 'Vaulted ceiling with three skylights, finished smooth.', '50% 35%'),
 'finishing-stilts-skim': ('04_IMG_1488', 'Finisher on stilts applying a skim coat.', '50% 40%'),
 'finishing-pole-sanding': ('04_2025-12-23', 'Pole sanding between coats.', '50% 40%'),
 'finishing-skylight-vault': ('04_IMG_9213', 'Skylight vault with crisp, finished planes.', '50% 40%'),
 'finishing-tray-ceiling': ('04_IMG_7338', 'Tray ceiling, smooth and ready for paint.', '50% 40%'),
 # Architectural Finishing
 'arch-rotunda-dome': ('04_IMG_8614', 'Domed rotunda with a stained-glass oculus.', '50% 30%'),
 'arch-sunburst-ceiling': ('P04_IMG_3804', 'Sunburst coffered ceiling, finished and ready for paint.', '50% 30%'),
 'arch-quatrefoil': ('P04_IMG_3011', 'Quatrefoil ceiling coffer, coated and ready to sand.', '50% 50%'),
 'arch-groin-vault': ('05_IMG_2823', 'Groin-vault ceiling meeting arched windows.', '50% 40%'),
 'arch-sunburst': ('04_IMG_3013', 'Sunburst ceiling medallion, taped.', '50% 30%'),
 'arch-curved-stair': ('05_IMG_9789', 'Curved wall following a staircase.', '50% 45%'),
 'arch-niche-wall': ('R05_2025-08-07_9_50_15', 'Feature wall of arched niches and shelves, finished smooth.', '50% 35%'),
 'arch-tiered-ceiling': ('R05_2025-12-15_9_59_47', 'Tiered oval ceiling with layered rings, finished in drywall.', '50% 45%'),
 'arch-curve-measure': ('05_IMG_8684', 'Checking a curved detail with a tape measure.', '50% 45%'),
 # Glen Park Project (owner photos 9 Dec 2026; see add_glen.py)
 'glen-stair-guard': ('G12_IMG_0404', 'Curved guard walls around the stair opening, under the raked soffit.', '50% 50%'),
 'glen-stair-side': ('G12_IMG_0405', 'The staircase from the side: raked soffit, guard wall and rounded ends.', '50% 50%'),
 'glen-stair-long': ('G12_IMG_0406', 'The curved stair wall, seen along the length of the main floor.', '50% 50%'),
 # Acoustic & Soundproofing
 'acoustic-wall-assembly': ('06_IMG_0865', 'Acoustic wall assembly in progress on a shared wall.', '50% 50%'),
 'acoustic-cavities': ('P01_IMG_3483', 'Insulated wall cavities beside steel studs, Elderwood.', '50% 55%'),
 'acoustic-crew-board': ('06_IMG_0860', 'Crew installing sound-control board on a wall.', '50% 50%'),
 'acoustic-full-wall': ('06_IMG_0859', 'A full wall of sound-control board, before drywall.', '50% 45%'),
 'acoustic-long-room': ('06_IMG_8473', 'Sound-control board along the lower wall of a long room.', '50% 55%'),
 # Metal Stud Framing
 'framing-sunrise': ('07_IMG_2730', 'Steel stud framing at sunrise, behind a glass facade.', '45% 50%'),
 'framing-steel-room': ('07_IMG_3143', 'A steel-framed room, plumb and square.', '50% 50%'),
 'framing-ceiling-grid': ('07_IMG_2954', 'Steel ceiling grid, with studs staged on site.', '50% 45%'),
 'framing-laying-track': ('07_IMG_0448', 'Laying steel track, hard hat on.', '40% 55%'),
 'framing-basement-grid': ('01_2026-05-01', 'Basement walls and ceiling grid in steel.', '50% 40%'),
 # Builders
 'builders-open-floor': ('07_IMG_2741', 'Open floor with a steel ceiling grid and materials staged.', '50% 45%'),
 'builders-boom-delivery': ('02_2025-08-06', 'Board delivered by boom truck.', '50% 55%'),
 'builders-protected-floor': ('02_IMG_8477', 'Large floor boarded, with floors protected.', '50% 45%'),
 'builders-tray-finishing': ('04_IMG_6891', 'Long tray ceiling at the finishing stage.', '50% 40%'),
 'builders-commercial-ceilings': ('07_IMG_4343', 'Ceilings boarded in a commercial interior.', '50% 45%'),
 # Homeowners
 'home-vaulted-bedroom': ('04_2026-04-27_10_29_01', 'Vaulted bedroom in morning light.', '50% 45%'),
 'home-protected-hallway': ('01_2025-11-04', 'Finished hallway, floors still protected.', '50% 45%'),
 'home-sealed-room': ('04_2025-07-07_12_01_41', 'Room sealed with floor protection.', '50% 45%'),
 'home-lit-niches': ('01_2025-08-07', 'Lit arched niches, built in drywall.', '50% 40%'),
 'home-smooth-walls': ('04_IMG_8012', 'Smooth walls, ready for paint.', '50% 40%'),
 # Team & work in progress
 'team-stilts-pair': ('09_IMG_1489', 'Two finishers on stilts, taping a ceiling.', '50% 50%'),
 'team-precision-cut': ('05_2026-04-30', 'Prefab drywall, produced by our own crew.', '45% 40%'),
 'team-working-height': ('09_IMG_2137', 'Renovation with care: the room sealed against dust before the first board goes up.', '60% 35%'),
 'team-door-opening': ('04_2025-10-30_11_25_00', 'Finisher on stilts at a door opening.', '50% 40%'),
 # Portfolio collections (lightbox + covers)
 'pf-rotunda-scaffold': ('04_IMG_3808', 'Scaffold rising to the rotunda dome.', '50% 35%'),
 'pf-rotunda-window': ('01_IMG_8621', 'Rotunda with a round stained-glass window.', '50% 30%'),
 'pf-ceiling-curves': ('01_2025-10-09_12_17_36_PM', 'Intersecting curved ceiling.', '50% 30%'),
 'pf-ceiling-coffered-arch': ('01_2025-12-01', 'Coffered ceiling and arched opening.', '50% 30%'),
 'pf-ceiling-oval': ('01_2025-12-15_10_00_59', 'Tiered oval ceiling above an arched window.', '50% 25%'),
 'pf-ceiling-tray': ('01_2025-12-15_10_02_22', 'Stepped tray ceiling.', '50% 30%'),
 'pf-ceiling-coffers': ('04_2025-12-15_9_59_08', 'Coffered ceiling, taped.', '50% 30%'),
 'pf-ceiling-round': ('04_2025-12-15_9_59_47', 'Round tiered ceiling.', '50% 25%'),
 'pf-ceiling-quatrefoil': ('04_IMG_9912', 'Quatrefoil ceiling detail.', '50% 40%'),
 'pf-ceiling-beams': ('05_IMG_3188', 'Intersecting ceiling beams, seen from below.', '50% 45%'),
 'pf-sky-hallway': ('04_IMG_9200', 'Hallway beneath a skylight vault.', '50% 40%'),
 'pf-sky-well': ('02_IMG_9336', 'Skylight well, boarded.', '50% 40%'),
 'pf-sky-well-finished': ('02_IMG_9440', 'Skylight well with finished edges.', '50% 40%'),
 'pf-sky-vault-room': ('04_2026-04-27_10_28_53', 'Vaulted room with skylights.', '50% 35%'),
 'pf-steel-glass-wall': ('07_IMG_4849', 'Steel framing beside a two-storey glass wall.', '50% 45%'),
 'pf-steel-ceilings': ('07_IMG_4344', 'Ceilings boarded under the steel grid.', '50% 45%'),
 'pf-steel-corridor': ('07_IMG_5933', 'Long steel-stud corridor.', '50% 50%'),
}

# id: (source video, start s, duration s, HDR?, English caption)
VIDEOS = {
 'v-drywall-stair-shaft': ('05 - Architectural Finishing/IMG_9090.MOV', 0, 6.2, False, 'Boarding an exclusive curved staircase: every sheet shaped to follow the sweep.'),
 'v-finishing-raking-light': ('04 - Taping & Level 5 Finishing/IMG_7491.MOV', 0, 10.8, False, 'Checking a finished wall under raking light.'),
 'v-arch-dome-crew': ('02 - Drywall Systems/Video 2025-10-15, 10 37 47 AM.mov', 0, 8.7, True, 'Crew finishing a domed ceiling from scaffold.'),
 'v-builders-sanding': ('11 – New Project Portfolio/Project 02 – Kingsway Crescent/IMG_6532.MOV', 3, 9, False, 'Sanding with dust extraction, Kingsway Crescent.'),
 'v-home-protection': ('11 – New Project Portfolio/Project 02 – Kingsway Crescent/IMG_5594.MOV', 0, 7, False, 'Rooms sealed and floors protected during finishing, Kingsway Crescent.'),
 'v-framing-steel-walk': ('11 – New Project Portfolio/Project 03 – Country Heights/IMG_3141.mov', 2, 8, False, 'Walking a steel-framed floor, Country Heights.'),
 'v-team-taping': ('04 - Taping & Level 5 Finishing/Video 2025-12-09, 11 58 09 AM.mov', 0, 10, True, 'Ceilings show everything. That is why we never rush them.'),
}

# Existing site photos kept on service pages (already translated): (file, alt, caption)
KEEP = {
 'brule-06': ('brule-06.jpg', 'Closed-cell spray foam applied between roof rafters, Brule'),
 'stanton-05': ('stanton-05.jpg', 'Mineral wool sound insulation behind steel resilient channel on a sloped ceiling, Stanton'),
 'svc-acoustic': ('svc-acoustic.jpg', 'A long wall of mineral wool sound insulation behind steel resilient channels, Stanton'),
}

WIDTHS = (640, 960, 1280)
_dims = {}

def _load_dims():
    import json, os
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'content', 'media_dims.json')
    if os.path.exists(p):
        _dims.update(json.load(open(p)))

_load_dims()

def esc(s):
    import html
    return html.escape(s, quote=True)

def pic(pid, sizes='(max-width: 700px) 80vw, 30vw', eager=False, cls='rd-m-img'):
    """<picture> with AVIF + JPEG at several widths; native vertical aspect, framed by CSS."""
    if pid in KEEP:
        f, alt = KEEP[pid]
        load = 'fetchpriority="high"' if eager else 'loading="lazy" decoding="async"'
        return '<img class="%s" src="/images/%s" alt="%s" width="900" height="1600" %s>' % (cls, f, esc(alt), load)
    src, alt, pos = PHOTOS[pid]
    w, h = _dims.get(pid, (1280, 1707))
    ws = [x for x in WIDTHS if x <= w] or [w]
    ss = lambda ext: ', '.join('/images/m/%s-%d.%s %dw' % (pid, x, ext, x) for x in ws)
    load = 'fetchpriority="high"' if eager else 'loading="lazy" decoding="async"'
    return ('<picture><source type="image/avif" srcset="%s" sizes="%s">'
            '<img class="%s" src="/images/m/%s-%d.jpg" srcset="%s" sizes="%s" alt="%s" width="%d" height="%d" style="object-position:%s" %s></picture>'
            % (ss('avif'), sizes, cls, pid, ws[min(1, len(ws) - 1)], ss('jpg'), sizes, esc(alt), ws[-1], round(ws[-1] * h / w), pos, load))

# Editorial captions (owner request 2026-12-03): shown under the photo; the alt text stays descriptive.
CAPTIONS = {
 'drywall-shower-foam': 'Foam board, fastened right: a washer at every screw, ready for tile.',
 'team-door-opening': 'The headlamp finds every flaw. We find it first.',
 'team-stilts-pair': 'Two finishers, one standard. Ceilings are where a finish proves itself.',
}

def caption(pid):
    if pid in CAPTIONS: return esc(CAPTIONS[pid])
    return esc(KEEP[pid][1] if pid in KEEP else PHOTOS[pid][1])

def pic_wide(pid, sizes, widths=(640, 960, 1280, 1920)):
    """Landscape photo with a 1920 px step for large editorial layouts."""
    src, alt, pos = PHOTOS[pid]; w, h = _dims.get(pid, (1920, 1080))
    ss = lambda ext: ', '.join('/images/m/%s-%d.%s %dw' % (pid, x, ext, x) for x in widths)
    return ('<picture><source type="image/avif" srcset="%s" sizes="%s"><img class="rd-m-img" src="/images/m/%s-1280.jpg" srcset="%s" sizes="%s" alt="%s" width="1920" height="%d" loading="lazy" decoding="async"></picture>'
            % (ss('avif'), sizes, pid, ss('jpg'), sizes, esc(alt), round(1920 * h / w)))

def fig(pid, sizes='(max-width: 700px) 80vw, 25vw', eager=False):
    return '<figure class="rd-m-fig">%s<figcaption class="rd-cap">%s</figcaption></figure>' % (pic(pid, sizes, eager), caption(pid))

def video(vid):
    cap = VIDEOS[vid][4]
    return ('<figure class="rd-vid" data-vid><div class="rd-vid-f"><video muted playsinline loop preload="none" poster="/images/m/%s-poster.jpg" width="720" height="1280" aria-label="%s">'
            '<source src="/images/m/%s.mp4" type="video/mp4"></video>'
            '<button type="button" class="rd-vid-btn"><span class="rd-vid-pause">Pause video</span><span class="rd-vid-play">Play video</span></button></div>'
            '<figcaption class="rd-cap">%s</figcaption></figure>') % (vid, esc(cap), vid, esc(cap))

def motion(vid, kicker='In motion', heading='See the work <em>in motion.</em>', text='A few seconds from an active Ricarti Drywall job site, filmed by our own team.'):
    return ('<section class="rd-wrap rd-sec rd-motion" aria-labelledby="motion-h-%s"><div class="rd-motion-in">'
            '<div><p class="rd-kicker">%s</p><h2 id="motion-h-%s" class="rd-h2">%s</h2><p class="rd-muted rd-motion-p">%s</p></div>%s</div></section>'
            % (vid, kicker, vid, heading, text, video(vid)))

CSS = '''
.rd-feat{display:grid;grid-template-columns:minmax(0,7fr) minmax(0,5fr);gap:clamp(32px,5vw,80px);align-items:start}
.rd-feat figure{margin:0;min-width:0}
.rd-feat img{width:100%;height:auto;aspect-ratio:16/9;object-fit:cover;display:block;background:#e9e4dc}
.rd-feat-p{margin:20px 0 0;font-size:17px;line-height:1.65;max-width:52ch}
.rd-feat-list{list-style:none;margin:24px 0 0;padding:0;border-top:1px solid var(--hair)}
.rd-feat-list li{padding:12px 0;border-bottom:1px solid var(--hair);font-size:15px}
.rd-feat-note{margin:18px 0 0;font-size:14px;line-height:1.6;color:var(--muted)}
.rd-feat-cta{margin:22px 0 0}
.rd-feat-side{margin-top:clamp(24px,3vw,40px)!important}
.rd-feat-txt{position:sticky;top:120px}
@media (max-width:900px){.rd-feat{grid-template-columns:1fr}.rd-feat-txt{position:static;order:-1}}
.rd-m-fig{margin:0;min-width:0}
.rd-m-fig .rd-m-img,.rd-m-fig img{width:100%;aspect-ratio:4/5;object-fit:cover;display:block;background:#e9e4dc}
.rd-m-strip{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:16px}
.rd-motion-in{display:grid;grid-template-columns:minmax(0,5fr) minmax(0,7fr);gap:40px clamp(40px,6vw,104px);align-items:center}
.rd-motion-p{margin:20px 0 0;max-width:420px;font-size:16px;line-height:1.65}
.rd-vid{margin:0;justify-self:start;width:min(100%,360px)}
.rd-vid-f{position:relative;aspect-ratio:9/16;background:#1E1D1B;overflow:hidden}
.rd-vid video{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block}
.rd-vid-btn{position:absolute;right:12px;bottom:12px;width:40px;height:40px;border-radius:50%;border:1px solid rgba(241,237,230,.5);background:rgba(30,29,27,.55);color:#F1EDE6;cursor:pointer;font-size:0;padding:0;display:grid;place-items:center;-webkit-backdrop-filter:blur(6px);backdrop-filter:blur(6px)}
.rd-vid-btn:hover,.rd-vid-btn:focus-visible{border-color:#A8865A}
.rd-vid-btn:focus-visible{outline:2px solid #A8865A;outline-offset:2px}
.rd-vid-btn::before{content:"";width:9px;height:11px;border-left:2px solid currentColor;border-right:2px solid currentColor;box-sizing:border-box}
.rd-vid.is-paused .rd-vid-btn::before{width:0;height:0;border-style:solid;border-width:6px 0 6px 10px;border-color:transparent transparent transparent currentColor;margin-left:3px}
.rd-vid-btn span{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap}
.rd-vid:not(.is-paused) .rd-vid-play,.rd-vid.is-paused .rd-vid-pause{display:none}
.rd-vid .rd-cap{margin-top:10px}
@media (max-width:900px){.rd-motion-in{grid-template-columns:1fr}.rd-vid{width:min(100%,340px)}}
@media (max-width:700px){
 .rd-m-strip{display:grid;grid-auto-flow:column;grid-template-columns:none;grid-auto-columns:72%;overflow-x:auto;scroll-snap-type:x mandatory;gap:12px;padding-bottom:6px;-webkit-overflow-scrolling:touch}
 .rd-m-strip>*{scroll-snap-align:start}
}
'''

VIDEO_JS = '''<script>(function(){var R=matchMedia('(prefers-reduced-motion: reduce)').matches;document.querySelectorAll('[data-vid]').forEach(function(f){var v=f.querySelector('video'),b=f.querySelector('.rd-vid-btn'),user=false;
function set(p){f.classList.toggle('is-paused',!p)}set(false);
b.addEventListener('click',function(){user=true;if(v.paused){v.play();set(true)}else{v.pause();set(false)}});
if(R||!('IntersectionObserver' in window))return;
new IntersectionObserver(function(es){es.forEach(function(e){if(user)return;if(e.isIntersecting){v.play().then(function(){set(true)}).catch(function(){})}else{v.pause();set(false)}})},{threshold:.35}).observe(f)})})();</script>'''
