// GET /api/portal/enquiries[?ref=RD-...] — private owner portal data (Task 010-B, owner view).
// Development stage: answers ONLY on Preview with RD_PORTAL_DEMO=true, and only with synthetic data. Everywhere else 404.
// Real data is served only after Microsoft 365 (Entra ID) sign-in is added and approved; no customer data flows here yet.
import { DEMO, downloadable } from '../_lib/portal-demo.js';

export default function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  const env = deps.env || process.env.VERCEL_ENV, demo = (deps.demo ?? process.env.RD_PORTAL_DEMO) === 'true';
  if (env !== 'preview' || !demo) { res.status(404).json({ error: 'not-found' }); return; }
  if (req.method !== 'GET') { res.status(405).json({ error: 'method' }); return; }
  const ref = String((req.query && req.query.ref) || '');
  const shape = (e) => ({ ...e, files: e.files.map((f) => ({ ...f, downloadable: downloadable(f) })) });
  if (ref) {
    const e = DEMO.find((x) => x.ref === ref);
    if (!e) { res.status(404).json({ error: 'not-found' }); return; }
    res.status(200).json({ mode: 'synthetic', enquiry: shape(e) }); return;
  }
  res.status(200).json({ mode: 'synthetic', enquiries: DEMO.map((e) => ({ ref: e.ref, status: e.status, receivedAt: e.receivedAt, customer_type: e.customer_type,
    name: e.contact.name, location: e.project.location, files: e.files.length, attention: e.files.some((f) => !downloadable(f)) || e.status !== 'notified' })) });
}
