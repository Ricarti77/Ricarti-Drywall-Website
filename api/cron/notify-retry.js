// GET /api/cron/notify-retry — resends office emails for enquiries saved as notify_pending (Task 010-A).
// Called by Vercel Cron (see vercel.json) with "Authorization: Bearer <CRON_SECRET>". Safe to run repeatedly:
// each send reuses the enquiry's idempotency key, and an enquiry is retried at most MAX_ATTEMPTS times
// (then it stays visible in the owner portal as "email failed").
import { getStore, markNotified } from '../_lib/store.js';
import { sendOffice, sendAck } from '../_lib/notify.js';

export const MAX_ATTEMPTS = 8;
// Wait at least this long after attempt n before trying again: 2, 4, 8 ... minutes, capped at 6 hours.
export const backoffMs = (n) => Math.min(6 * 3600e3, 2 ** Math.max(1, n) * 60e3);

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  const secret = String(process.env.CRON_SECRET || '');
  if (!deps.skipAuth && (!secret || req.headers.authorization !== `Bearer ${secret}`)) { res.status(401).json({ error: 'auth' }); return; }
  const store = deps.store || await getStore();
  if (!store) { res.status(200).json({ skipped: 'store-off' }); return; }
  const now = deps.now || Date.now();
  const due = (await store.pendingNotify(25)).filter((e) => e.sk === 'META' && (e.attempts || 0) < MAX_ATTEMPTS
    && now - Date.parse(e.gsi1sk || e.receivedAt || 0) >= ((e.attempts || 0) === 0 ? 2 * 60e3 : backoffMs(e.attempts)));
  const results = [];
  for (const e of due) {
    const ref = e.pk.slice(4);
    let out;
    try { out = await sendOffice(e.record, {}, deps); } catch { out = { outcome: 'failed', code: 'exception' }; }
    await markNotified(store, ref, out.outcome, out.code);
    if (out.outcome === 'accepted') await sendAck(e.record, {}, deps);
    results.push({ ref, outcome: out.outcome });
    console.log(JSON.stringify({ ref, event: 'notify-retry', outcome: out.outcome, code: out.code, attempt: (e.attempts || 0) + 1 }));
  }
  res.status(200).json({ checked: due.length, results });
}
