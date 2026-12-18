// POST /api/enquiry — validates an estimate enquiry, records it durably (Task 010-A), emails it to the office through Resend
// (Reply-To = the customer) and, once the office copy is accepted, sends the customer a short acknowledgement.
//
// With the durable store switched on (uploads enabled): the enquiry is saved in DynamoDB BEFORE any email. If the email
// fails, the enquiry stays notify_pending and api/cron/notify-retry.js sends it later; the visitor is told it was received.
// A second submit of the same reference returns the first result and sends nothing again, on every server instance.
// With the store off (today's production): behaviour is exactly as before (email-only, per-instance duplicate guard).
// Responds { status: 'accepted' | 'failed' | 'uncertain', ref, code }. Logs carry only the reference, outcome and codes.
import { allowedOrigin } from './uploads/_rules.js';
import { validate, REF } from './_lib/validate.js';
import { clientKey, rateLimited, previous, remember, spamSignals } from './_lib/guard.js';
import { record, dispatch } from './_lib/crm.js';
import { configured as graphConfigured } from './_lib/graph.js';
import { configured as resendConfigured } from './_lib/resend.js';
import { verifyTurnstile } from './_lib/turnstile.js';
import { getStore, recordEnquiry, markNotified, listEnquiry, files as storedFiles } from './_lib/store.js';
import { portalEnabled, portalBase } from './_lib/owner.js';
import { provider, sendOffice, sendAck } from './_lib/notify.js';

const switchedOff = () => String(process.env.RD_ENQUIRY_ENABLED || '').trim().toLowerCase() === 'false';
const reply = (res, http, status, ref, code) => { res.status(http).json({ status, ref: ref || null, code }); };
const log = (o) => console.log(JSON.stringify(o));

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex');
  const mailer = deps.mailer || provider();
  const ready = mailer === 'graph' ? graphConfigured() : resendConfigured();
  if (req.method !== 'POST') return reply(res, 405, 'failed', null, 'method');
  if (!allowedOrigin(req.headers.origin)) return reply(res, 403, 'failed', null, 'origin');
  if (!String(req.headers['content-type'] || '').includes('application/json')) return reply(res, 415, 'failed', null, 'content-type');
  let b = req.body;
  if (typeof b === 'string') { if (b.length > 24000) return reply(res, 413, 'failed', null, 'too-large'); try { b = JSON.parse(b); } catch { return reply(res, 400, 'failed', null, 'json'); } }
  if (JSON.stringify(b || {}).length > 24000) return reply(res, 413, 'failed', null, 'too-large');
  const ref = b && REF.test(String(b.id || '')) ? b.id : null;

  if (b && b._honey) return reply(res, 400, 'failed', ref, 'rejected');
  if (switchedOff() || !ready) return reply(res, 503, 'failed', ref, 'not-configured');

  const { errors, data } = validate(b);
  if (errors.length) return reply(res, 422, 'failed', ref, 'invalid:' + errors.join(','));

  // Store: optional. Any store failure falls back to today's email-only path, so an AWS problem never blocks an enquiry.
  let store = null;
  try { store = deps.store !== undefined ? deps.store : await getStore(); } catch (e) { log({ ref: data.id, event: 'store-unavailable', code: e && e.name }); }

  const prev = previous(data.id);
  if (prev && prev.outcome !== 'failed') { log({ ref: data.id, event: 'duplicate', outcome: prev.outcome }); return reply(res, 200, prev.outcome, data.id, 'duplicate'); }
  if (store) {
    try {
      const cur = await store.get('ENQ#' + data.id, 'META');
      if (cur && cur.status !== 'draft') { log({ ref: data.id, event: 'duplicate', stored: cur.status }); return reply(res, 200, 'accepted', data.id, 'duplicate'); }
    } catch (e) { log({ ref: data.id, event: 'store-error', step: 'lookup', code: e && e.name }); store = null; }
  }

  if (rateLimited(clientKey(req))) return reply(res, 429, 'failed', data.id, 'rate-limited');
  const flags = spamSignals(data, Number(b.elapsed_ms));
  if (flags.tooFast) return reply(res, 400, 'failed', data.id, 'too-fast');

  // Cloudflare Turnstile: mandatory server-side verification (see _lib/turnstile.js). Runs before anything is saved or sent.
  const ipHdr = String(req.headers['x-real-ip'] || req.headers['x-forwarded-for'] || '').split(',')[0].trim();
  const ts = await (deps.verifyTurnstile || verifyTurnstile)(b.turnstile, ipHdr, undefined, data.id);
  if (ts.result !== 'pass' && ts.result !== 'off') log({ ref: data.id, event: 'captcha', result: ts.result, code: ts.code });
  if (ts.result === 'fail') return reply(res, 403, 'failed', data.id, 'captcha');
  if (ts.result === 'unavailable') return reply(res, 503, 'failed', data.id, 'captcha-unavailable');
  if (ts.result === 'misconfigured') return reply(res, 503, 'failed', data.id, 'not-configured');
  if (ts.result === 'unverified') flags.captchaUnverified = true;

  // Attachments: with the store on, the list comes from the server's own upload records, never from the browser.
  if (store) {
    try {
      const rows = await storedFiles(store, data.id);
      const good = rows.filter((f) => f.status === 'uploaded' || f.status === 'clean');
      data.attachments = good.map((f) => ({ ref: f.key, name: f.name, size: f.size, type: f.ext, status: f.scan === 'clean' ? 'clean' : 'scanning' }));
      const claimed = new Set((b.attachments || []).map((a) => a && a.ref));
      const missing = [...claimed].filter((k) => k && !good.some((f) => f.key === k));
      if (missing.length) data.attachments_not_received.push(...missing.map((k) => ({ name: String(k).split('/').pop(), size: 0, type: '', reason: 'not-found' })));
    } catch (e) { log({ ref: data.id, event: 'store-error', step: 'files', code: e && e.name }); store = null; }
  }

  const portal = store && portalEnabled() ? portalBase(req) : '';     // base address for the VIEW PROJECT FILES button
  const rec = record(data, { channel: mailer === 'graph' ? 'microsoft-graph' : 'resend', stored: !!store, ...(portal ? { portal } : {}) });

  // Durable record BEFORE any email.
  if (store) {
    try {
      const r = await recordEnquiry(store, data.id, rec);
      if (!r.fresh) { log({ ref: data.id, event: 'duplicate', stored: r.existing && r.existing.status }); return reply(res, 200, 'accepted', data.id, 'duplicate'); }
      // Submitted: remove the 24-hour draft expiry from every attached file row, so TTL can never delete them.
      for (const f of await storedFiles(store, data.id)) if (f.expiresAt !== undefined && f.status !== 'removed') await store.update(f.pk, f.sk, { expiresAt: undefined, submittedAt: new Date().toISOString() });
      try { await listEnquiry(store, data.id); } catch (e) { log({ ref: data.id, event: 'store-error', step: 'list', code: e && e.name }); }
    } catch (e) { log({ ref: data.id, event: 'store-error', step: 'record', code: e && e.name }); store = null; }
  }

  remember(data.id, 'uncertain');                       // a parallel retry of the same reference must not send twice
  const t0 = Date.now();
  let out;
  try { out = await sendOffice(rec, flags, { ...deps, mailer }); } catch { out = { outcome: 'failed', code: 'exception' }; }
  remember(data.id, out.outcome);
  if (store) { try { await markNotified(store, data.id, out.outcome, out.code); } catch (e) { log({ ref: data.id, event: 'store-error', step: 'mark', code: e && e.name }); } }

  let ack = 'skipped';
  if (out.outcome === 'accepted') ack = await sendAck(rec, flags, { ...deps, mailer });
  let crm = { crm: 'skipped' };
  if (out.outcome === 'accepted') { try { crm = await dispatch(rec); } catch { crm = { crm: 'error' }; } }
  log({ ref: data.id, event: 'enquiry', outcome: out.outcome, code: out.code, ms: Date.now() - t0, type: data.customer_type, stored: !!store,
    lang: data.preferred_language, region: rec.project.routing.region, files: data.attachments.length, crm: crm.crm, ack, provider: mailer });

  // Stored enquiries are safe even when the email failed: the retry job sends it, so the visitor is told it was received.
  if (store && out.outcome !== 'accepted') return reply(res, 200, 'accepted', data.id, 'stored-notify-pending');
  const http = out.outcome === 'accepted' ? 200 : out.outcome === 'uncertain' ? 202 : 502;
  return reply(res, http, out.outcome, data.id, out.code);
}
