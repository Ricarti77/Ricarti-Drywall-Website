// GET /api/cron/scan-check — reads GuardDuty's verdict for uploaded files and finishes the checks (Task 010-B).
// Called by Vercel Cron with "Authorization: Bearer <CRON_SECRET>". Safe to run repeatedly.
// The per-file logic (verdict, content check, delete on threat) lives in api/_lib/scan.js and is shared with the portal.
import { getStore } from '../_lib/store.js';
import { finishScan, SCAN_TIMEOUT_MS } from '../_lib/scan.js';

export { SCAN_TIMEOUT_MS };

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  const secret = String(process.env.CRON_SECRET || '');
  if (!deps.skipAuth && (!secret || req.headers.authorization !== `Bearer ${secret}`)) { res.status(401).json({ error: 'auth' }); return; }
  const store = deps.store || await getStore();
  if (!store) { res.status(200).json({ skipped: 'store-off' }); return; }
  const { s3, bucket } = deps.aws || await (await import('../_lib/aws.js')).clients();
  const now = deps.now || Date.now();
  const results = [];
  for (const f of await store.listIndex('SCAN#pending', 25)) {
    const r = await finishScan(f, { store, s3, bucket, now });
    if (r.scan !== 'pending') results.push(r);
  }
  for (const r of results) console.log(JSON.stringify({ event: 'scan-check', ...r }));
  res.status(200).json({ checked: results.length, results });
}
