"""301 redirect map: old WordPress site (ricartidrywall.ca) -> new site.

    python3 redirects.py            check every destination exists in the built site, print the table
    python3 redirects.py --apply    LAUNCH ONLY, with owner approval: write the confirmed rules into vercel.json

Rules marked 'pending' are proposals and are never written to vercel.json. The 61 blog posts are added from the
WordPress export with wp_inventory.py (it prints rows in this format) after the owner reviews the classification.
Each old path is listed with and without the trailing slash, so a visitor reaches the new page in one hop.
"""
import json, os, sys

ROOT = '/home/claude/ricarti-drywall-website/'

# (old path, new path, status, note)  status: confirmed | pending
RULES = [
    # pages found on the live site
    ('/about-us', '/#about', 'confirmed', 'About page -> About section on the new home page'),
    ('/services-ricarti-drywall', '/#services', 'confirmed', 'Services overview -> Services section'),
    ('/projects', '/#projects', 'confirmed', 'Projects page -> Selected projects'),
    ('/contact-us', '/estimate', 'confirmed', 'Contact -> estimate and contact page'),
    ('/landing-page', '/homeowners', 'confirmed', 'Old landing page (drywall repair & small renovations for homeowners)'),
    # all 65 blog posts from the live post-sitemap.xml (read 2026-12-03); 'proposed' until the owner approves the map
    ('/batt-insulation-installation-service', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/professional-drywall-taping-and-finishing', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/when-is-a-level-5-drywall-finish-worth-it', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/soundproof-insulation-for-walls', '/soundproofing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/insulate-basement-walls-before-drywall', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/basement-drywall-finishing-contractor', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/office-drywall-partition-installation', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/tenant-improvement-drywall-contractor', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/fire-rated-drywall-installation', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/spray-foam-versus-fiberglass', '/journal/spray-foam-vs-batt-insulation', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/choosing-drywall-and-insulation-contractor', '/journal/questions-to-ask-a-drywall-contractor', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/drywall-installation-cost-toronto', '/journal/what-a-drywall-subcontractor-needs-to-price-your-project', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/steel-framing-contractor-toronto', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/drywall-paint-ready-finish', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/commercial-interior-buildout-guide', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/best-insulation-for-condos', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/paper-tape-versus-mesh-tape', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-inspect-drywall-seams', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/what-is-thermal-bridging', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/when-should-walls-be-insulated', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/wood-versus-steel-studs', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/blown-insulation-versus-batts', '/journal/spray-foam-vs-batt-insulation', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-plan-interior-framing', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/best-insulation-for-exterior-walls', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/best-drywall-materials-for-bathrooms', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/vapor-barriers-where-they-belong-in-a-wall', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/where-moisture-resistant-drywall-works-best', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/custom-home-insulation', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/best-wall-finishing-options', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/commercial-drywall-specifications', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-avoid-drywall-cracks', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/spray-foam-reviews-what-actually-matters', '/journal/spray-foam-vs-batt-insulation', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/why-drywall-cracks-after-renovation', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/preventing-drywall-nail-pops', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/condo-acoustic-retrofit', '/soundproofing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/best-rim-joist-insulation', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/can-spray-foam-trap-moisture', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/top-signs-wall-moisture', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/open-cell-versus-closed-cell-foam', '/journal/spray-foam-vs-batt-insulation', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/paint-ready-wall-checklist', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/best-soundproofing-materials-for-apartments', '/journal/soundproofing-a-room', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/when-to-replace-water-damaged-drywall', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-choose-drywall-thickness', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-soundproof-shared-walls', '/journal/soundproofing-a-room', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-reduce-room-echo', '/journal/soundproofing-a-room', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/professional-ceiling-damage-restoration-work', '/journal/lath-and-plaster-repair-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/drywall-cracks-what-they-mean', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/efficient-home-retrofit-inside-walls', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-long-does-drywall-take', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/drywall-moisture-prevention-guide', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/mineral-wool-versus-fiberglass', '/journal/spray-foam-vs-batt-insulation', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/why-drywall-joints-show', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/sound-rated-partition-guide', '/soundproofing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-schedule-renovation-trades', '/journal/questions-to-ask-a-drywall-contractor', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-estimate-insulation-needs', '/journal/what-a-drywall-subcontractor-needs-to-price-your-project', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-finish-drywall-corners', '/drywall-finishing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/what-insulation-blocks-traffic-noise', '/journal/soundproofing-a-room', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/can-drywall-hide-uneven-studs', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/drywall-versus-cement-board', '/drywall-installation-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/commercial-framing-systems-built-to-perform', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/insulation-versus-air-sealing', '/insulation-spray-foam-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/how-to-frame-partitions', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/light-gauge-framing-guide', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/warehouse-office-conversion', '/metal-stud-framing-toronto', 'approved', 'old blog post (live sitemap 2026-12-03)'),
    ('/acoustic-partition-design', '/soundproofing-toronto', 'approved', 'old blog post (published by Soro 2026-12-04)'),
    ('/drywall-versus-plaster-walls', '/journal/lath-and-plaster-repair-toronto', 'approved', 'old blog post (published by Soro 2026-12-06)'),
    ('/mineral-wool-reviews-installation', '/journal/spray-foam-vs-batt-insulation', 'approved', 'old blog post (published by Soro 2026-12-08)'),
    # WordPress archives and machine URLs
    ('/category/:slug*', '/journal', 'confirmed', 'Category archives'),
    ('/tag/:slug*', '/journal', 'confirmed', 'Tag archives'),
    ('/author/:slug*', '/', 'confirmed', 'Author archives'),
    ('/blog', '/journal', 'confirmed', 'Posts page (listed in the live sitemap)'),
    ('/elementor-hf/:slug*', '/', 'confirmed', 'Elementor header/footer templates'),
    ('/feed', '/journal', 'confirmed', 'RSS feed'),
    ('/comments/feed', '/journal', 'confirmed', 'Comments feed'),
    ('/elementor-56', '/', 'confirmed', 'Home page internal slug'),
    ('/metform-form/:slug*', '/estimate', 'confirmed', 'Old form endpoints'),
    ('/author-sitemap.xml', '/sitemap.xml', 'confirmed', 'Yoast author sitemap'),
    ('/elementor-hf-sitemap.xml', '/sitemap.xml', 'confirmed', 'Yoast template sitemap'),
    ('/sitemap_index.xml', '/sitemap.xml', 'confirmed', 'Yoast sitemap index'),
    ('/wp-sitemap.xml', '/sitemap.xml', 'confirmed', 'WordPress core sitemap'),
    ('/post-sitemap.xml', '/sitemap.xml', 'confirmed', 'Yoast post sitemap'),
    ('/page-sitemap.xml', '/sitemap.xml', 'confirmed', 'Yoast page sitemap'),
]

def exists(dest):
    p = dest.split('#')[0].split('?')[0].strip('/')
    return p == '' or os.path.exists(ROOT + p + '/index.html') or os.path.exists(ROOT + p)

def expand(rules, only_confirmed=True):
    # www.ricartidrywall.ca -> https://ricartidrywall.ca (canonical), 301, approved by the owner 2026-12-08
    out = [{'source': '/:path*', 'has': [{'type': 'host', 'value': 'www.ricartidrywall.ca'}],
            'destination': 'https://ricartidrywall.ca/:path*', 'statusCode': 301}]
    for src, dst, status, _ in rules:
        if only_confirmed and status not in ('confirmed', 'approved'):
            continue
        srcs = [src] if ':' in src or src.endswith('.xml') else [src, src + '/']
        for s in srcs:
            out.append({'source': s, 'destination': dst, 'statusCode': 301})   # owner asked for 301 (permanent)
    return out

if __name__ == '__main__':
    bad = [(s, d) for s, d, _, _ in RULES if not exists(d)]
    for s, d, st, n in RULES:
        print('%-48s -> %-34s %-9s %s' % (s, d, st, n))
    print('destinations missing:', bad or 'none')
    if '--apply' in sys.argv or '--preview' in sys.argv:
        if bad: sys.exit('refusing: missing destinations')
        vj = json.load(open(ROOT + 'vercel.json'))
        vj['redirects'] = expand(RULES, only_confirmed='--preview' not in sys.argv)  # --preview: include proposed rules, for testing on the preview branch
        json.dump(vj, open(ROOT + 'vercel.json', 'w'), indent=2)
        print('vercel.json: %d redirect rules written' % len(vj['redirects']))
