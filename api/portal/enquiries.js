// GET /api/portal/enquiries[?ref=RD-...] — private owner portal data (Task 010-B).
//   Real mode (RD_PORTAL_ENABLED=true): owner session cookie required (api/portal/auth.js). Lists enquiries and, for one
//     enquiry, its files with their security status. Files still waiting for a verdict are checked on the spot
//     (same logic as the scan-check job), so the owner always sees the current state. Nothing here exposes a file:
//     downloads go through /api/portal/file, which re-checks the status and issues a 5-minute link.
//   Demo mode (Preview + RD_PORTAL_DEMO=true, real mode off): synthetic data only.
//   Anything else: 404.
import { DEMO, downloadable as demoDownloadable } from '../_lib/portal-demo.js';
import { portalEnabled, signedIn } from '../_lib/owner.js';
import { getStore, files as storedFiles, listEnquiry } from '../_lib/store.js';
import { finishScan } from '../_lib/scan.js';
import { ENQUIRY_ID } from '../uploads/_rules.js';

export const clearForDownload = (f) => f.status === 'uploaded' && f.scan === 'clean';
const PREVIEW = new Set(['pdf', 'jpg', 'jpeg', 'png', 'mp4']);

function fileView(f) {
  const index = Number(String(f.sk).replace('FILE#', ''));
  const state = f.status === 'infected' ? 'infected' : f.status === 'rejected' ? 'rejected' : f.status === 'scan-failed' ? 'scan-failed'
    : f.status === 'uploaded' ? (f.scan === 'clean' ? 'clean' : 'scanning') : f.status;   // uploading / removed
  return { index, name: f.name, size: f.size, ext: f.ext, state, scan: f.scan || '', reason: f.reason || '', downloadable: clearForDownload(f),
    preview: clearForDownload(f) && PREVIEW.has(f.ext), uploadedAt: f.uploadedAt || '', scannedAt: f.scannedAt || '' };
}

function summary(meta) {
  const r = meta.record || {};
  return { ref: String(meta.pk).replace('ENQ#', ''), status: meta.status, receivedAt: meta.receivedAt || r.received_at || '',
    customer_type: r.customer_type || '', name: (r.contact && r.contact.name) || '', company: (r.contact && r.contact.company) || '',
    location: (r.project && r.project.location && (r.project.location.raw || r.project.location)) || '' };
}

function demo(req, res) {
  const ref = String((req.query && req.query.ref) || '');
  const shape = (e) => ({ ...e, files: e.files.map((f) => ({ ...f, downloadable: demoDownloadable(f) })) });
  if (ref) {
    const e = DEMO.find((x) => x.ref === ref);
    if (!e) { res.status(404).json({ error: 'not-found' }); return; }
    res.status(200).json({ mode: 'synthetic', enquiry: shape(e) }); return;
  }
  res.status(200).json({ mode: 'synthetic', enquiries: DEMO.map((e) => ({ ref: e.ref, status: e.status, receivedAt: e.receivedAt, customer_type: e.customer_type,
    name: e.contact.name, location: e.project.location, files: e.files.length, attention: e.files.some((f) => !demoDownloadable(f)) || e.status !== 'notified' })) });
}

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  const real = (deps.enabled || portalEnabled)();
  const env = deps.env || process.env.VERCEL_ENV, isDemo = (deps.demo ?? process.env.RD_PORTAL_DEMO) === 'true';
  if (!real) { if (env === 'preview' && isDemo && req.method === 'GET') return demo(req, res); res.status(404).json({ error: 'not-found' }); return; }
  if (req.method !== 'GET') { res.status(405).json({ error: 'method' }); return; }
  if (!(deps.signedIn || signedIn)(req)) { res.status(401).json({ error: 'sign-in' }); return; }
  const store = deps.store !== undefined ? deps.store : await getStore();
  if (!store) { res.status(503).json({ error: 'store-off' }); return; }

  const ref = String((req.query && req.query.ref) || '');
  if (ref) {
    if (!ENQUIRY_ID.test(ref)) { res.status(400).json({ error: 'ref' }); return; }
    const meta = await store.get('ENQ#' + ref, 'META');
    if (!meta || meta.status === 'draft') { res.status(404).json({ error: 'not-found' }); return; }
    let rows = (await storedFiles(store, ref)).filter((f) => f.status !== 'removed' && f.status !== 'uploading');
    if (rows.some((f) => f.status === 'uploaded' && f.scan !== 'clean')) {       // finish pending checks now
      const { s3, bucket } = deps.aws || await (await import('../_lib/aws.js')).clients();
      for (const f of rows) if (f.status === 'uploaded' && f.scan !== 'clean') await finishScan(f, { store, s3, bucket, now: deps.now });
      rows = (await storedFiles(store, ref)).filter((f) => f.status !== 'removed' && f.status !== 'uploading');
    }
    try { await listEnquiry(store, ref, meta.receivedAt); } catch { /* list entry is a convenience only */ }
    const r = meta.record || {};
    res.status(200).json({ mode: 'live', enquiry: { ...summary(meta), contact: r.contact || {}, project: { ...(r.project || {}), location: summary(meta).location },
      services: r.services || [], lang: r.preferred_language || '', files: rows.map(fileView) } });
    return;
  }
  const list = await store.listIndex('ENQUIRIES', 50, { newestFirst: true });
  const metas = (await Promise.all(list.map((x) => store.get('ENQ#' + x.ref, 'META')))).filter(Boolean);
  res.status(200).json({ mode: 'live', enquiries: metas.map(summary) });
}
