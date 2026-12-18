// /api/portal/auth — owner sign-in for the private project-files portal (see api/_lib/owner.js for the model).
//   GET                                   -> { signedIn, sentTo }          (masked owner address, never the full list)
//   POST { action: 'request', turnstile } -> emails a one-time code to the owner address(es) only
//   POST { action: 'verify', code }       -> sets the session cookie
//   POST { action: 'logout' }             -> clears it
import { portalEnabled, owners, signedIn, issueSession, sessionCookie, sameSite, hashCode, newCode, maskEmail,
  CODE_SECONDS, CODE_TRIES, CODES_PER_DAY, ownerLog } from '../_lib/owner.js';
import { verifyTurnstile } from '../_lib/turnstile.js';
import { clientKey, rateLimited } from '../_lib/guard.js';
import { getStore, Conflict } from '../_lib/store.js';
import { layout, paragraph, sectionTitle, C, SERIF } from '../_lib/brand.js';
import { send as resendSend } from '../_lib/resend.js';

const CODE_KEY = { pk: 'AUTH#owner', sk: 'CODE' };
const json = (res, http, body) => { res.status(http).json(body); };

function codeEmail(code) {
  const body = sectionTitle('Owner portal sign-in')
    + paragraph('Use this code to open the private project files on ricartidrywall.ca:')
    + '<tr><td style="padding:18px 32px 0 32px"><p style="margin:0;font-family:' + SERIF + ';font-size:34px;line-height:40px;letter-spacing:8px;color:' + C.charcoal + '">' + code + '</p></td></tr>'
    + paragraph('It expires in 10 minutes and works once. If you did not ask for it, ignore this email: nobody can sign in without it.', { size: 13, lh: 19, color: C.stone });
  return {
    subject: 'Ricarti Drywall — owner portal sign-in code ' + code,
    html: layout({ lang: 'en', title: 'Owner portal sign-in', preheader: 'Your sign-in code: ' + code, body, footerNote: 'Sent by the owner portal on ricartidrywall.ca' }),
    text: 'Ricarti Drywall owner portal\n\nSign-in code: ' + code + '\n\nIt expires in 10 minutes and works once. If you did not ask for it, ignore this email.',
  };
}

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  if (!(deps.enabled || portalEnabled)()) return json(res, 404, { error: 'not-found' });
  if (req.method === 'GET') return json(res, 200, { signedIn: signedIn(req), sentTo: owners().map(maskEmail) });
  if (req.method !== 'POST') return json(res, 405, { error: 'method' });
  if (!sameSite(req)) return json(res, 403, { error: 'origin' });
  let b = req.body; if (typeof b === 'string') { try { b = JSON.parse(b || '{}'); } catch { return json(res, 400, { error: 'json' }); } }
  b = b || {};
  const store = deps.store !== undefined ? deps.store : await getStore();
  if (!store) return json(res, 503, { error: 'store-off' });
  const now = deps.now || Date.now();

  if (b.action === 'logout') { res.setHeader('Set-Cookie', sessionCookie('', 0)); ownerLog({ action: 'logout' }); return json(res, 200, { signedIn: false }); }

  if (b.action === 'request') {
    if (rateLimited('owner:' + clientKey(req))) return json(res, 429, { error: 'rate-limited' });
    const ip = String(req.headers['x-real-ip'] || req.headers['x-forwarded-for'] || '').split(',')[0].trim();
    const ts = await (deps.verifyTurnstile || verifyTurnstile)(b.turnstile, ip, undefined, 'owner-' + Math.floor(now / 60000), 'portal');
    if (ts.result !== 'pass' && ts.result !== 'off') return json(res, ts.result === 'fail' ? 403 : 503, { error: 'captcha' });
    const prev = await store.get(CODE_KEY.pk, CODE_KEY.sk);
    if (prev && now - Date.parse(prev.sentAt) < 45e3) return json(res, 429, { error: 'wait', retryIn: 45 });
    try { await store.add('AUTH#owner', 'DAY#' + new Date(now).toISOString().slice(0, 10), { n: 1 }, { n: CODES_PER_DAY }); }
    catch (e) { if (e instanceof Conflict) return json(res, 429, { error: 'daily-limit' }); throw e; }
    const code = newCode();
    await store.put({ ...CODE_KEY, hash: hashCode(code), exp: now + CODE_SECONDS * 1000, tries: 0, sentAt: new Date(now).toISOString() });
    const m = codeEmail(code);
    const r = await (deps.resendSend || resendSend)({ to: owners(), subject: m.subject, html: m.html, text: m.text, tags: [{ name: 'kind', value: 'owner-code' }] });
    ownerLog({ action: 'code-sent', outcome: r.outcome });
    if (r.outcome === 'failed') return json(res, 502, { error: 'email' });
    return json(res, 200, { sent: true, sentTo: owners().map(maskEmail), expiresIn: CODE_SECONDS });
  }

  if (b.action === 'verify') {
    if (rateLimited('owner:' + clientKey(req))) return json(res, 429, { error: 'rate-limited' });
    const code = String(b.code || '').replace(/\D/g, '');
    const cur = await store.get(CODE_KEY.pk, CODE_KEY.sk);
    if (!cur || !cur.hash || now > cur.exp || cur.tries >= CODE_TRIES) { ownerLog({ action: 'verify', outcome: 'expired' }); return json(res, 401, { error: 'expired' }); }
    if (code.length !== 6 || hashCode(code) !== cur.hash) {
      await store.update(CODE_KEY.pk, CODE_KEY.sk, { tries: (cur.tries || 0) + 1 });
      ownerLog({ action: 'verify', outcome: 'wrong' });
      return json(res, 401, { error: 'wrong', triesLeft: Math.max(0, CODE_TRIES - (cur.tries || 0) - 1) });
    }
    await store.update(CODE_KEY.pk, CODE_KEY.sk, { hash: undefined, usedAt: new Date(now).toISOString() });   // single use
    const token = issueSession(Math.floor(now / 1000));
    if (!token) return json(res, 503, { error: 'not-configured' });
    res.setHeader('Set-Cookie', sessionCookie(token));
    ownerLog({ action: 'signed-in' });
    return json(res, 200, { signedIn: true });
  }
  return json(res, 400, { error: 'action' });
}
