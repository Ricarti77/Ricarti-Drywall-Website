# Ricarti Drywall website — development roadmap

Official cumulative branch: `preview/ricarti-dev` (backup: `preview/ricarti-website-development`).
Every task builds on the latest version of that branch. Nothing is merged into `main` without the owner's approval.
The live WordPress site (ricartidrywall.ca), DNS and Vercel security settings are never touched.

## Completed (awaiting approval to merge)
| Task | What | Status |
|---|---|---|
| 001 | Homepage hero: "Perfection Starts Here!", eyebrow, sub-headline, CTAs, vertical photo | Done |
| 002 | Original logo 30% larger, centred between nav and search | Done |
| 003 | Our Expertise — six services | Done |
| 004 | Selected Projects portfolio, filters, per-project galleries, `content/projects.json` | Done |
| 005 | Premium For Builders landing page | Done |
| 006 | Premium For Homeowners landing page | Done |
| 007 | Six individual service pages (EN + PT), shared navigation data | Done, awaiting approval |

---

## A. Advanced website navigation (planned, dedicated task)

**Requirements**
- Sticky header that stays reachable while scrolling.
- Elegant dropdown menus.
- Direct links to each service page and each project category.
- Section navigation (in-page) on longer pages.
- Responsive mobile navigation with expandable submenus.
- Keep the enlarged original logo exactly as it is (lettering, proportions, identity).
- Keep the existing site search.

**Already in place**
- Sticky header on every page (since the first build) with the search box and `/` or Ctrl+K shortcut.
- Mobile menu (single level) and a sticky Call / Estimate bar on phones.
- Logo enlarged and centred (Task 002).

**Dependencies — do first**
- ~~Individual service pages~~ — done in Task 007 (six pages, EN + PT). Spanish and French versions to follow.
- Shared navigation definition ready: `_source/content/navigation.json` (primary items, service children, project categories). Footer already uses it; Task 008 renders dropdowns from it.
- Project category pages or anchors (`/projects?category=…` or `/projects/<category>`), fed by `content/projects.json`.

**Architecture plan**
- One navigation definition (single data file) used by the desktop dropdowns, the mobile menu, the footer and every language.
- Desktop: hover **and** click/keyboard to open (Enter/Space, Escape closes, arrow keys), `aria-expanded`, no hover-only menus.
- Mobile: expandable sections (`<details>`/buttons with `aria-expanded`), large tap targets, works without JavaScript.
- Section navigation: generated from each long page's `h2` headings (sticky sub-nav on desktop, collapsed on phones).
- Header height and the centred-logo rule stay as they are; dropdown panels open below the header without shifting the logo.

---

## B. Multilingual website (planned, dedicated tasks)

**Languages (final list — replaces the earlier five-language plan)**
| Language | Variant | URL prefix | `hreflang` / `lang` | `og:locale` | Status |
|---|---|---|---|---|---|
| English | Canadian English — **default** | `/` | `en-CA` | `en_CA` | Live in preview |
| Portuguese | Brazilian Portuguese | `/pt/` | `pt-BR` | `pt_BR` | Live in preview |
| Spanish | Latin American Spanish | `/es/` | `es-419` | `es_LA` | Planned |
| French | Canadian French | `/fr/` | `fr-CA` | `fr_CA` | Planned |

Italian and Hebrew are no longer planned. `x-default` points to the English page.

**Requirements**
- Complete content in all four languages: pages, navigation, service pages, forms, buttons, SEO metadata (titles, descriptions, structured data, alt text) and form validation messages.
- Dedicated language URLs with reciprocal `hreflang` tags on every page.
- Elegant language selector in the header.
- Remember the visitor's language preference.
- Professionally written localized content (not word-for-word translation).

**Already in place**
- Translation memory system (`_source/i18n.py` + `tm_<lang>.json`): every English sentence is translated once; edits only need the changed sentences translated. Adding a language = adding its URL map, locale codes and `tm_<lang>.json`.
- Portuguese URLs are localized (e.g. `/pt/construtoras`, `/pt/orcamento`); Spanish and French will follow the same pattern.
- `hreflang` + `x-default` generated automatically; language links in the top bar, mobile menu and footer.
- Per-language search index and accent-aware site search.
- Portuguese form emails tagged `[PT]` so the owner knows which language to reply in.

**Changes needed when implementing**
- English tags: switch `en` → `en-CA` (and Canadian spelling check across English copy).
- Language selector: replace the plain "EN · PT" links with a compact selector (current language + menu), visible on desktop and mobile.
- Language preference: save the visitor's explicit choice (cookie/localStorage, no personal data). On later visits to an English page, offer or apply the saved language. Never auto-redirect search engines or first-time visitors by IP or browser language (Google guidance) — every language stays crawlable at its own URL.
- Form validation messages: replace the browser's default messages with localized messages for all four languages (required fields, email format, file size/type).
- Footer translation note: adjust per language; English remains the reference version.
- Remove the unused `it` and `he` entries from the old language list in `chrome.py`.
- Localized URL slugs for `/es/` and `/fr/`, localized structured data (`inLanguage`, `areaServed`), and per-language sitemaps at launch.
- Professional review: each language reviewed by a native speaker before launch (Brazilian Portuguese, Latin American Spanish, Canadian French).

---

## Pending owner confirmations (collected from earlier tasks)
- Project cities/neighbourhoods, project types, years, services actually performed (Task 004).
- WSIB registration and insurance amount; or remove those mentions (Tasks 001–005).
- Builder FAQ figures: capacity, payment terms, deficiency turnaround (Task 005).
- Crew face permission (Thompson photo held back).
- Final photo selection — all current photos are provisional.
- Form activation: first test submission + click the "Activate" email at cris@ricartidrywall.ca.
- Header/phone-bar button wording ("Get an estimate" vs "Request an Estimate").
- Known SEO bug to fix: the phone menu is picked up as an FAQ question in structured data.

## Future (mentioned, not scheduled)
- Full drawing upload (multiple/large files) and CRM integration for builder leads.
- Content management system for projects and photos (structure ready in `content/projects.json`).
- Professional photography of finished high-end projects.
- Old blog posts migration (needs the WordPress export) and 301 redirects at launch.
- Launch checklist: remove `noindex`, add sitemap, connect domain (only with owner approval).

---

## Service page URLs (Task 007) and WordPress migration plan

| Service | English URL | Portuguese URL |
|---|---|---|
| 01 Drywall Systems | `/drywall-installation-toronto` | `/pt/instalacao-de-drywall-toronto` |
| 02 Insulation & Spray Foam | `/insulation-spray-foam-toronto` | `/pt/isolamento-e-espuma-projetada-toronto` |
| 03 Level 4 & Level 5 Finishing | `/drywall-finishing-toronto` (unchanged) | `/pt/acabamento-de-drywall-toronto` (unchanged) |
| 04 Architectural Finishing | `/architectural-drywall-finishing-toronto` | `/pt/acabamentos-arquitetonicos-toronto` |
| 05 Acoustic & Soundproofing | `/soundproofing-toronto` | `/pt/isolamento-acustico-toronto` |
| 06 Metal Stud Framing | `/metal-stud-framing-toronto` | `/pt/estrutura-em-perfis-de-aco-toronto` |

Spanish (`/es/…`) and French (`/fr/…`) service URLs will use localized slugs in the same pattern.

**Proposed 301 redirects at launch (old WordPress URL → new URL)**
| Old URL (ricartidrywall.ca) | New URL |
|---|---|
| `/services-ricarti-drywall/` | `/#services` (or `/drywall-installation-toronto`) |
| `/about-us/` | `/` (until an About page exists) |
| `/projects/` | `/#projects` |
| `/contact-us/` | `/estimate` |
| `/landing-page/` | `/` |
| 61 old blog posts | matching Journal articles where they exist, otherwise `/journal` — needs the WordPress export to map one by one |

Redirects go in `vercel.json` (`redirects`, permanent) at launch only, with owner approval.

## CRM entry points (prepared in Task 008, not connected)
- `window.RD_CRM = {provider:'gohighlevel', enabled:false}` in assets/site.js. Nothing is sent externally.
- CTAs carry `data-cta` (estimate, builder-inquiry, call, email, whatsapp) and `data-cta-loc` (header, menu, footer, mbar…).
- Clicks push to `window.rdLeadEvents` and dispatch a `rd:lead` CustomEvent; first/last touch, landing page and referrer kept in sessionStorage `rd_lead`.
- The estimate form (#rd-form) adds hidden fields: lead_type (estimate-request | builder-inquiry | drawing-upload), lead_entry, landing_page, referrer.
- To connect later: listen for `rd:lead`, set enabled:true and map the hidden fields to the GoHighLevel form/webhook.

## Languages
- Live: EN-CA (default, x-default), PT-BR (/pt/), ES-419 (/es/), FR-CA (/fr/), IT-IT (/it/). 19 pages per language.
- Pipeline: build English → `i18n.py build <lang>` from tm_<lang>.json (translation memory) → `i18n.py relink` (language switchers, hreflang, sitemap.xml).
- Adding a language: add a URL map in i18n.URLS, HTML_LANG/OG_LOCALE/KINDS/HOME_TITLE, LANG_NAMES, chrome.LANGS, the site.js string tables (search, lightbox, stemming), and a tm_<lang>.json.
- Language preference: stored only when a visitor clicks a language link (localStorage rd_lang). Only the bare English homepage, on a fresh visit from outside the site, sends that visitor to their chosen homepage; ?lang=en always shows English. No location or browser-language redirects.
- Terminology flagged for human review: see the Task 009 report.

## Enquiries and private uploads (Task 010)
- /estimate (and /pt/orcamento, /es/cotizacion, /fr/soumission, /it/preventivo): two paths (homeowner / builder), built by build/est.py + build/estimate.js.
- Delivery: JSON POST to FormSubmit's AJAX endpoint for cris@ricartidrywall.ca (same destination as before). Success is shown only when FormSubmit answers success:true.
  FormSubmit must be activated for this address and domain (first submission sends an activation email to cris@).
- Payload: schema ricarti.enquiry.v1 (customer_type, contact, project, services, preferred_language, lead_source incl. Task 008 first/last touch + UTM,
  consent, attachments[] private references, attachments_not_received[]). Sent as the "CRM payload (JSON)" field and dispatched as rd:lead after success.
- Uploads: api/uploads/config.js + api/uploads/sign.js (Vercel Functions). OFF until the owner:
  1. creates a PRIVATE Vercel Blob store (Storage > Create > Blob > access Private) and connects it to this project (adds BLOB_READ_WRITE_TOKEN);
  2. sets RD_UPLOADS_ENABLED=true (Preview and/or Production) and redeploys;
  3. sends one real test enquiry with a PDF and confirms it under Storage > enquiries/.
  Files go browser -> private store through one 10-minute presigned PUT per file (type and exact size enforced). Never in GitHub, never public.
- GoHighLevel later: send the same payload to an inbound webhook from a server function; attach files by issuing short signed GET URLs or copying into GHL.

## SEO and WordPress migration (Task 011)
- Language home URLs have no trailing slash (/pt, /es, /fr, /it), matching vercel.json trailingSlash:false, so canonicals, hreflang and the sitemap point at final URLs.
- noindex is a build switch: preview builds always carry <meta name="robots" content="noindex, nofollow">; RD_LAUNCH=1 ./make.sh drops it (owner-approved launch only).
  Search pages stay noindex, follow and out of the sitemap. Titles over 65 characters lose the " | Ricarti Drywall" suffix.
- Redirects: build/redirects.py (map + checker; --apply writes vercel.json at launch only). Blog inventory: build/wp_inventory.py export.xml [gsc.csv] > inventory.csv.
- Launch files: _source/robots.launch.txt replaces robots.txt; remove the X-Robots-Tag header block from vercel.json; .vercelignore keeps _source out of deployments.

## Enquiry delivery (Task 010-A): Vercel Function + Microsoft 365
- FormSubmit removed. The form POSTs JSON to /api/enquiry (same origin). The function validates everything again, applies
  honeypot / minimum fill time / link heuristics / per-instance rate limit (5 per 10 min per hashed IP) / per-reference
  duplicate guard, then sends ONE email to cris@ricartidrywall.ca through Microsoft Graph sendMail (no automatic retries).
- Replies: accepted (Graph 202 — accepted by Microsoft, not proof of inbox delivery), failed (definitely not sent),
  uncertain (timeout / 429 / 5xx: may still arrive; visitor keeps the same reference and is asked not to resend).
- Logs: reference, outcome, codes, timing, type, language, region only. No names, emails, phone numbers or text.
- Environment (Vercel, Sensitive): RD_ENQUIRY_ENABLED=true, MS_TENANT_ID, MS_CLIENT_ID, MS_CLIENT_SECRET (or
  MS_CERT_PRIVATE_KEY + MS_CERT_THUMBPRINT), RD_MAIL_SENDER=cris@ricartidrywall.ca, optional RD_MAIL_TO, RD_RATE_SALT.
- Exchange Online: RBAC for Applications, role "Application Mail.Send" scoped to the one mailbox; no Mail.Send consent in Entra.
- CRM prep: api/_lib/crm.js builds ricarti.enquiry.v2 (classification, province/city/postal code, ON/BC routing,
  consent) and GoHighLevel / JobTread shapes. dispatch() does nothing until CRM_PROVIDER is set in Task 012+.


## Task 010-A — Resend integration (2026-11-27)
- /api/enquiry now sends through Resend (server-side RESEND_API_KEY only). From: Ricarti Drywall <estimates@notifications.ricartidrywall.ca>; To: cris@ricartidrywall.ca (RD_MAIL_TO overrides); Reply-To: the customer's validated email.
- Customer acknowledgement in EN/PT/ES/FR/IT after the office copy is accepted; skipped for spam-flagged enquiries; RD_ACK_ENABLED=false turns it off.
- Separate idempotency keys: owner/<ref> and ack/<ref>.
- Enabled automatically when RESEND_API_KEY is present; RD_ENQUIRY_ENABLED=false is the kill switch (needs a redeploy). Microsoft Graph kept, used only if MAIL_PROVIDER=graph.
- Privacy notice on /estimate (all 5 languages) now names Resend (United States) and the confirmation email.
- Still pending (approved architecture): DynamoDB record-before-send with durable retries, Turnstile, Vercel WAF rate-limit rule, owner page with Microsoft sign-in. Uploads stay disabled (Task 010-B).
- NOT complete until the owner confirms a real enquiry arrived in cris@ricartidrywall.ca.
- 2026-11-26: first real enquiry delivered (RD-261126-GXY5A). Office email redesigned (Concept D, inline CID logo, sections, Reply to Customer button, plain-text part); raw CRM JSON removed from the email (record still built internally, not stored). Location status: ontario / ontario-unconfirmed / outside-ontario / requires-verification. Branded acknowledgement in 5 languages.
- 2026-11-26: logo showed broken in Outlook (inline CID image). Header is now an HTML wordmark (no image); RD_EMAIL_LOGO_URL can point to a public PNG later. Phones formatted 647-482-1139. Outlook's 3-hour difference = mailbox time zone set to Pacific (body time is correct Toronto time).

---

## Pre-launch sequence (owner, 2026-11-27)
- 2026-11-28: exclusive priority — move ricartidrywall.ca from the brother's GoDaddy account to the Ricarti Drywall GoDaddy account (DNS records preserved; no nameserver or record changes).
- Then: Task 014 (review original photographs), then Task 016 (after approval).
- Task 010-A stays paused at Infrastructure Verification V1 (AWS Budget alerts). Launch-critical reliability/security items must still be completed before publication.
- Targets: visually complete preview 2026-12-02; launch around 2026-12-10, subject to approval and testing.
- No production changes, DNS changes, merges into main or paid services without explicit owner approval.

## Task 014 — Photography & content (direction approved in principle, 2026-11-27)
- Spec: "Task 014 — Creative Direction & Photography Checklist" (Claude doc), revision 2 + approved decisions.
- Positioning: premium construction contractor; "our craftsmanship helps make those homes beautiful". Audience: custom home builders, architects, general contractors, discerning homeowners.
- Balance: 50% construction process / 30% technical detail / 20% completed architecture.
- Homepage hero: cinematic transition of the same space across construction stages where authentic matching photos exist; otherwise one exceptional authentic construction photo.
- Preview targets: 30–40 authentic photos; 3–5 project galleries; 5–10 photos per project; Frame-to-Finish galleries wherever matching photos exist. Layouts must stay sophisticated with fewer images.
- Never fabricate construction stages or alter photos to represent work not performed; no stock/AI images presented as Ricarti work.
- Concept D, original logo, typography, palette and 5 languages unchanged.
- After launch: full photo library, advanced before/after galleries, professional photography.
- Future operational initiative: Project Documentation Standard (anchor views + stage photos on every job), potentially integrated with JobTread.

## Task 016 — Social media & direct communication (documented 2026-11-27; implement after the domain transfer and owner approval)
- Goal: visitors can reach the official profiles and contact Ricarti Drywall directly.
- Channels:
  - WhatsApp Business — click-to-chat (wa.me) with pre-filled message. EN source: "Hello Ricarti Drywall! I would like to discuss an upcoming project." Translated per page language (PT/ES/FR/IT), brand name unchanged.
  - Instagram — official business profile.
  - Facebook — official business page.
  - LinkedIn — founder's professional profile (Cris Ricarti), chosen for its professional history, credibility and industry network. The new Ricarti Drywall company page will be developed gradually and may be added later.
- Placement: footer, contact section/estimate page, mobile navigation; plus a discreet floating WhatsApp button (desktop + mobile; must not cover the cookie notice, form buttons or the mobile call bar; hidden while the estimate form is focused on small screens).
- Design: elegant monochrome icons (inline SVG, no third-party scripts or icon fonts) in Concept D charcoal/bronze; bronze on hover/focus; 44×44 px minimum touch targets.
- Accessibility: accessible names per language (e.g. "Ricarti Drywall on Instagram (opens in a new tab)"), visible focus states, decorative SVGs aria-hidden, rel="noopener noreferrer".
- Single source of truth: one central config (`_source/content/social.json`) read by chrome.py and every page template. Each entry carries: id, url, owner type (company | founder), label key (translated in all 5 languages), icon, and whether it appears in structured data.
- Approved destinations (owner, 2026-11-27) — use only these:
  | Channel | URL | Owner type | Structured data | Status |
  |---|---|---|---|---|
  | WhatsApp | https://wa.me/16474821139 (+ ?text= pre-filled message, URL-encoded) | company | no (contact channel) | Approved; final conversation test pending |
  | Instagram | https://www.instagram.com/ricarti_drywall/ | company | Organization `sameAs` | Approved and tested |
  | Facebook | https://www.facebook.com/ricartidrywall | company | Organization `sameAs` | Approved and tested |
  | LinkedIn | https://www.linkedin.com/in/cris-ricarti-59a49830/ | founder | NOT in Organization `sameAs`; never described as the company page. If used at all, only as the founder Person's own `sameAs` | Approved |
- LinkedIn labelling: visible label and accessible name identify it as the founder's profile, e.g. "Cris Ricarti, Founder — LinkedIn" (translated: PT "Cris Ricarti, fundador", ES "Cris Ricarti, fundador", FR "Cris Ricarti, fondateur", IT "Cris Ricarti, fondatore"). Icon may sit with the others but with that label/tooltip.
- Future: when the Ricarti Drywall company LinkedIn page is ready and approved, add it as a separate "company" entry (then eligible for Organization `sameAs`); the founder profile can remain.
- Analytics: keep existing data-cta attributes (whatsapp, instagram, facebook, linkedin) for click tracking; no personal data.
- Out of scope now: GoHighLevel, paid APIs (WhatsApp Cloud API), chat widgets, AI automation, automated replies. CRM integration and centralized communications come in a later phase (Task 012+).
- Acceptance: links verified on desktop/iOS/Android in all 5 languages; WhatsApp opens the app (mobile) or WhatsApp Web (desktop) with the pre-filled message; no layout shift; Lighthouse accessibility unchanged or better.

## Task 016 — implemented on preview/task-016-social (2026-12-02), awaiting approval
- Central config: _source/content/social.json (URLs, owner type, structured-data role, WhatsApp messages in 5 languages). chrome.py reads it; social_lang.py localizes the WhatsApp pre-filled message per language after translation.
- Placement: footer contact column (icon row), mobile/desktop menu panel (icon row), estimate page "Prefer a quick message?" (icons + labels), discreet floating WhatsApp button (expands on hover/focus; above the mobile call bar; hidden on the estimate form page; hidden in print).
- Accessibility: 44–48 px targets, translated accessible names + tooltips, "(opens in a new tab)", visible focus ring, decorative SVGs aria-hidden, rel="noopener noreferrer". No third-party scripts.
- Structured data: Organization sameAs = Instagram + Facebook only; LinkedIn only on the founder Person (Cris Ricarti), never as the company page.
- Not included: GoHighLevel, paid APIs, chat widgets, automation. WhatsApp final conversation test still pending (owner).
- 2026-12-02 refinement: borderless standalone brand icons (25 px, ivory → bronze on hover, 46 px click area, focus ring only for keyboard), localized "Connect with us" heading in footer, menu and estimate page (graphite icons on the light estimate page for contrast); floating WhatsApp button unchanged.
- 2026-12-02 header test: compact icons (17.5 px, ivory → bronze, thin separator) after "Request an Estimate". Shown from 1360 px (EN/PT/IT) and 1440 px (ES); hidden in French (the longer French labels leave only ~20 px next to the logo) and on smaller screens, where the icons stay in the menu. Logo stays exactly centred at every width tested (1100–1920 px, 5 languages).

## Task 014 — photography & video implementation (preview/task-014-photography, 2026-12-02), awaiting review
- Built on preview/concept-d after Task 016 was integrated (fast-forward). Homepage hero unchanged.
- Source: owner folder "Ricarti Website 2027" (photos converted from HEIC for review with _source/heic2jpg.py; originals untouched, not in the repo).
- media.py is the single list of published photos/videos (id → source, English caption = alt, focal point). make_media.py writes /images/m/<id>-{640,960,1280}.{avif,jpg}: resized only, metadata (incl. GPS) removed; one privacy blur (partial licence plate on the boom-truck photo). make_video.py writes 720×1280 silent H.264 loops (HDR→SDR tone-mapped) + posters.
- Service pages: new hero + 4-photo strip (4:5 frames, swipe row on phones) for all six; "In motion" video on Drywall Systems, Level 4 & 5 Finishing and Architectural Finishing.
- Builders: new hero + "Organized sites, at any scale" strip. Homeowners: new hero + "Respect for your home" strip. Homepage: new "On site — The hands behind the finish" section (4 photos + taping clip) below the practice statement.
- Portfolio: four new collections first (Domed Rotunda, Architectural Ceilings, Skylights & Vaults, Steel-Framed Interior) — grouped by type of work, no location; owner to confirm jobs/locations/permissions. Existing projects kept.
- Videos autoplay muted only when visible, never with reduced motion; pause/play button; no third-party players.
- Not used: IMG_5964 (private items), 7330C145 (logo burned in), stud-cutting clip (PPE unconfirmed), delivery clip (licence plate / weak), church exterior (no interiors yet).
- Translations: tm_media.py (captions/alt, section text, derived counts) in PT/ES/FR/IT.

## Task 014 — final consolidation (preview/task-014-final, 2026-12-02), final visual review candidate
- Hero Option A approved by the owner (Mississauga Heights, sunburst coffered ceiling): centre/right ~10% brighter, left gradient kept; facts bar now "Specialists in Level 4 & Level 5 Finishing" (5 languages). Built by default (hero_final.py, RD_HERO2=a); RD_HERO2=d rebuilds the original Concept D hero. Options B and C kept as backups on preview/hero-final-b and preview/hero-final-c.
- Portfolio: six projects (Mississauga Heights, Kingsway Crescent, Elderwood, Country Heights, Ellis Park, Sorauren), 69 photos, 5-language captions/descriptions/alt. Kent removed permanently at the owner's request; Brule, Stanton, Lauther, Thompson and the four collections unpublished (data kept), and none of their photos or names appear on any page.
- Homepage feature is now Mississauga Heights (only work visible in the photographs is described; owner to confirm scope).
- Retouched copies (originals untouched): Elderwood cover (reframed, floor debris removed, tonal), Sorauren cover (reframed, tonal), homepage feature (crop, tonal, light sharpening). Scripts in _source/retouch.
- Not merged into Concept D or main. No production, DNS, email or paid-service changes.

## TASK 017 — Instagram Growth, Lead Generation & AI Marketing Automation (documented only, 2026-12-02)
- Goal: attract genuine customers through Instagram and turn interest into qualified enquiries.
- Scope to define: content calendar from the Task 014 Instagram inventory (Reels, carousels, transformations, technical demos, ads); profile and highlight structure; lead capture from Instagram to the estimate form / WhatsApp; optional AI-assisted drafting of captions and replies with human approval; reporting.
- Requirements: crew and client publication permissions first; no fabricated or AI-generated imagery presented as Ricarti work; no automated posting, paid campaigns or paid tools without explicit owner approval.
- Status: not started. Nothing published or activated.

## TASK 018 — Digital Performance, SEO & Qualified Lead Optimization (documented only, 2026-12-02)
- Goal: measurable commercial results from the website: more genuine local enquiries, fewer spam and fraudulent submissions.
- Scope to define: local SEO (Google Business Profile alignment, service-area pages, structured data review); Core Web Vitals and image/video performance; spam and fraud filtering on the estimate form (honeypot, rate limiting, validation, optional challenge); conversion tracking (estimate submissions, calls, WhatsApp, email clicks) with privacy-respecting analytics; lead qualification fields and reporting.
- Requirements: no paid services or new tracking scripts without owner approval; privacy notice updated before any analytics goes live.
- Status: not started.

## Task 014 — owner confirmation of project information (2026-12-02)
- Client publication permission CONFIRMED for all six projects: Mississauga Heights (Mississauga), Kingsway Crescent (Etobicoke), Elderwood (Toronto), Country Heights (Richmond Hill), Ellis Park (Toronto), Sorauren (Toronto, renovation).
- Confirmed scopes recorded in content/projects.json (services_performed, 5 languages via _source/confirmed.py) and shown as "Services" on each project; city shown under each project name; ItemList/CreativeWork structured data on the homepage (city only, no addresses or client details).
- The general scopes do not confirm who executed individual elements (domes, decorative panel mouldings): copy describes what the photographs show.
- Still open: crew member consent for photos and videos showing faces; confirmation that construction-stage sequences show the same room (Hero B Elderwood ceiling, Elderwood arched window before/after, Sorauren attic).

## FINAL APPROVED HERO SECTION (owner, 2026-12-02) — locked
- Approved checkpoint: branch `preview/checkpoint-hero-approved-2026-12-02` at commit e89f4d2 (read-only reference; continue work on preview/task-014-final). A Git tag could not be pushed from this environment (blocked by the access policy); the tag `hero-final-approved-2026-12-02` exists only in the local working copy.
- Photograph: Hero Option A, Mississauga Heights sunburst coffered ceiling (images/ha2-d-*, ha2-m-*; centre/right ~10% brighter, left gradient for text). No grid lines, no visible project caption; project named only in the image alt text (5 languages) and the portfolio.
- Text: eyebrow "Drywall · Insulation · Steel Framing · Architectural Finishing"; slogan "Perfection Starts Here!" (English in all languages); subtitle "Premium Drywall, Insulation, Steel Framing & Architectural Finishing."; facts bar "Est. 2009 · family-owned · Specialists in Level 4 & Level 5 Finishing · GTA · Hamilton · Kitchener–Cambridge · Muskoka"; buttons "Request an Estimate" and "Builders — Send Your Drawings". Translations in tm_*.json.
- Rule: NO further visual or content changes to the Hero Section without the owner's explicit approval.
- Backups kept: preview/hero-final-b (one ceiling, three stages) and preview/hero-final-c (site film); original Concept D hero rebuildable with RD_HERO2=d.
- Not merged into Concept D or main; production unchanged.

## Final pre-launch phase (owner, 2026-12-03) — target Saturday 5 Dec 2026, subject to validation
- Historical Google reviews HIDDEN sitewide (homepage, Reviews, Builders, Homeowners) until Google resolves GBP support case 7-3682000042514; content kept in pages.py (REVIEWS, SHOW_REVIEWS), builders_page.py / homeowners_page.py (HIDDEN_REVIEW). No review count or rating published. Google Business Profiles are not to be modified.
- Cloudflare Turnstile approved as a pre-launch requirement. Code ready and inactive: widget renders when content/turnstile.json has the public site key; /api/enquiry verifies when Vercel has TURNSTILE_SECRET_KEY (optional RD_TURNSTILE_HOSTNAMES). Cloudflare outage -> enquiry accepted and flagged "[Security check unavailable]"; missing/failed check -> refused with a translated message.
- Redirect map prepared from the live sitemap (read-only, 2026-12-03): 6 pages + /blog + 65 posts -> service pages / Journal (build/redirects.py, posts 'proposed' until owner approval). Applied only at the domain cutover.
- Production deployment is separated from the domain cutover: (1) merge -> production on the vercel.app address, still noindex, real tests with Production env vars; (2) domain cutover later: add domain in Vercel, change only apex A + www CNAME, then remove noindex + apply redirects.
- Enquiry failure handling while AWS persistence is deferred: see "Enquiry failure-handling procedure" in the launch plan.
- WordPress hosting kept active for at least 30 days after launch (rollback path).

## Task 011 — WordPress migration & DNS cutover plan (2026-12-03)
- WordPress XML export (2026-12-03) covers only 7 pages + 3 posts (base URL 1245637.us16.myftpupload.com); the LIVE site has 64 posts (10 Aug–2 Dec 2026, still auto-publishing). Inventory built from the live sitemap and post pages (read-only). Full WordPress backup (files + DB, 1.04 GB) kept by the owner.
- 157 redirect rules in vercel.json on preview/task-014-final, tested (pages, posts, archives, feeds, Yoast sitemaps, Elementor/MetForm URLs; unknown URLs stay 404). The 64 post rules are 'proposed' until owner approval; the launch build writes only approved rules (redirects.py --apply).
- DNS cutover: change ONLY @ A (now 160.153.0.198) and www CNAME (now @) to the values Vercel shows; all other 24 records (Microsoft 365, Resend, SPF, DKIM, DMARC, Google verification, GoDaddy) unchanged; nameservers stay at GoDaddy. Lower TTL to 600 the day before; rollback = restore the two old values. Backup: owner's zone export 2026-12-03.
- Open: pause the blog auto-publishing before cutover; confirm Search Console domain property access (2 google-site-verification TXT records exist) and export Pages (3 months) to decide which posts to migrate as Journal articles (option B).
- Observation (not changed): SPF authorises only secureserver.net with -all; Microsoft 365 DKIM + DMARC p=none carry delivery. Optional separate email task.

## LAUNCH — 9 Dec 2026 (Task 015, approved by the owner 13:05 EST)
- Live: https://ricartidrywall.ca. DNS switched 06:37 EST (only @ A + www CNAME); indexing enabled 12:03 EST.
- Production: commit 71e84b2, deployment dpl_E9QoYnfFHVcLPpNdpMrDqUPrtDyz. Launch transform recorded in _source/launch_step_i.py
  (noindex removed from 95 pages; search + 404 stay noindex, follow; X-Robots-Tag kept on preview hosts and /api;
  robots.txt allows crawling except /api/; sitemap 95 URLs incl. privacy; Privacy Policy effective 9 Dec 2026).
- Rollback: Instant Rollback to dpl_8YTZjMMYZ34kS3wtra2suGnRu6pZ (390cc44, noindex) or backup/production-390cc44;
  older: backup/production-1715825 / -663e08a / -9f0b1a3 / backup/original-main-c681f25; DNS back: @ A 160.153.0.198, www CNAME @.
- Validation: Step G (live forms/email) PASS; Step H audit PASS (3 non-blocking warnings); Step I done.
  PageSpeed (owner): Performance 100/100/100/99 (home m/d, estimate m/d), SEO 100 on all four; this is the performance baseline.
- Search Console: Domain property verified; sitemap submitted, 95 pages discovered; homepage live test "URL is available to Google".
- Task 015 closes when the post-deployment enquiry test is confirmed.
- Docs: Final Website Readiness Report, Launch Closeout Report, Launch Execution & Rollback Runbook, Tasks 010-A/B assessment.

## Next phase — Digital Transformation (each phase needs owner approval)
- A. Post-launch stabilization (Task 018 part 1, Dec 2026–Jan 2027): indexing monitoring (incl. homepage indexing request),
  crawl/redirect/404 checks, DNS TTL back to 1 h, optional DMARC reporting, WordPress hosting decision after 8 Jan 2027.
- B. Search & conversion optimization (Task 018 part 2): shorter titles/descriptions, contrast decision (slogan, form hints),
  logo aspect ratio + responsive logo, image formats (~233 KiB desktop), forced reflow site.js:167, font/critical path,
  render-blocking CSS, /api/uploads/config on the estimate critical path (with Task 010), CSP report-only first,
  real-user Core Web Vitals, Google Business Profile alignment after the support case.
- C. Tasks 010-A/010-B (deferred): DynamoDB enquiry store, owner portal (Microsoft 365), S3 uploads + GuardDuty; limits agreed in
  principle: 25 files, 1 GB/enquiry; drawings 150 MB, documents 50 MB, spreadsheets 25 MB, photos 30 MB, videos 500 MB (max 3).
  Existing AWS resources (account 137806983223, ca-central-1 bucket, ricarti-enquiries-preview) preserved; start with a read-only audit.
- D. Task 012: GoHighLevel CRM, then JobTread.
- E. Task 017 and later: Instagram growth, privacy-respecting analytics, AI drawing analysis and takeoffs.
## Task 014 — released to production 10 Dec 2026 (owner-approved; the two Glen Park videos are deferred)
- Founding year corrected by the owner: established 2011 (not 2009). Updated across all 5 languages, metadata, JSON-LD foundingDate, search indexes and build sources.
- Glen Park added (title "Glen Park" per owner): Selected Projects #02 (4-photo gallery, cover IMG_0403), featured section on Architectural Finishing (IMG_0404, IMG_0405), one photo on Builders (IMG_0406, replaces the duplicate acoustic photo). Source: _source/add_glen.py; re-run it after any make_portfolio.py run.
- Rollback point before release: backup/production-71e84b2 (deployment dpl_E9QoYnfFHVcLPpNdpMrDqUPrtDyz).

## Tasks 010-A / 010-B — implementation resumed (17 Dec 2026, branch preview/task-010-storage-uploads)
- Scope approved by the CEO (17 Dec): durable enquiries, email retry, S3 uploads, malware scanning, owner portal, 5 languages.
- Server code (dormant until AWS variables are set): api/uploads/_rules.js (25 files, 1 GB, PDF 250 MB, DWG/DXF 100 MB,
  photos 30 MB, video 500 MB max 3, Office/CSV 30 MB, 2 GB and 60 files per visitor per day), api/uploads/sign.js
  (Turnstile-checked session, S3 multipart with per-part signed links bound to Content-Length, resume, content check, remove),
  api/_lib/filecheck.js (magic bytes, macro-free Office), api/_lib/store.js (DynamoDB record-before-email; works with the
  existing single-key table via RD_DDB_KEY=enquiryId), api/cron/notify-retry.js (Vercel Cron every 10 min, CRON_SECRET).
- Store off = production behaviour unchanged. Store failure = automatic fallback to email-only.
- Tests: node --test tests/*.test.js (no AWS needed). Infrastructure: infra/aws/website-uploads.yaml (OIDC role, GuardDuty
  plan on pending/, budget USD 5/10/20) ; Gate A script infra/aws/ricarti-gate-a.sh (never writes the bucket lifecycle; existing rules kept). Deployed only after approval.
- Env (per Vercel environment): RD_UPLOADS_ENABLED, RD_S3_BUCKET, RD_DDB_TABLE, RD_DDB_KEY, AWS_ROLE_ARN, AWS_REGION,
  RD_UPLOAD_SESSION_SECRET (>= 32 chars, Sensitive), CRON_SECRET.
- Still to build: estimate-page upload client for multipart/resume, owner portal (Microsoft 365), privacy texts.
