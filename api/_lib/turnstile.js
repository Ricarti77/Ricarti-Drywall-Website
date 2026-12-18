// Cloudflare Turnstile verification (server side). Every enquiry must carry a fresh, valid token.
//
//   TURNSTILE_SECRET_KEY        secret key from the Cloudflare widget (Vercel env var, marked Sensitive). Never in the repo.
//   RD_TURNSTILE_HOSTNAMES      optional comma list overriding the allowed hostnames below.
//   RD_TURNSTILE_FAIL_OPEN      optional "true": if Cloudflare itself cannot be reached, accept the enquiry and flag the
//                               office email instead of refusing it. Default is fail-closed (refuse).
//
// Results:
//   pass         token verified by Cloudflare: right hostname, right action, not expired, not used before.
//   fail         token missing, invalid, expired, reused, wrong hostname or wrong action  -> 403 'captcha'.
//   unavailable  Cloudflare unreachable (fail-closed)                                    -> 503 'captcha-unavailable'.
//   unverified   Cloudflare unreachable with RD_TURNSTILE_FAIL_OPEN=true                  -> accepted, email flagged.
//   misconfigured  production deployment without TURNSTILE_SECRET_KEY                   -> 503 'not-configured'.
//   off          preview/development without a secret (lets the preview be tested before the secret is added).
import { createHash } from 'node:crypto';

const URL = 'https://challenges.cloudflare.com/turnstile/v0/siteverify';
export const ACTION = 'estimate';
const PROD_HOSTS = ['ricartidrywall.ca', 'www.ricartidrywall.ca'];
// Preview deployments of this Vercel project end in "-ricarti.vercel.app" (team slug); allowed only outside production.
const PREVIEW_SUFFIX = '-ricarti.vercel.app';
const PREVIEW_HOSTS = ['ricarti-drywall-website.vercel.app'];

const secret = () => String(process.env.TURNSTILE_SECRET_KEY || '').trim();
const isProd = () => String(process.env.VERCEL_ENV || '').trim() === 'production';
export const turnstileOn = () => Boolean(secret());

export function hostAllowed(h) {
  h = String(h || '').toLowerCase();
  const custom = String(process.env.RD_TURNSTILE_HOSTNAMES || '').split(',').map(s => s.trim().toLowerCase()).filter(Boolean);
  if (custom.length) return custom.includes(h);
  if (PROD_HOSTS.includes(h)) return true;
  if (isProd()) return false;
  return PREVIEW_HOSTS.includes(h) || (h.startsWith('ricarti-drywall-website-') && h.endsWith(PREVIEW_SUFFIX));
}

// Tokens already accepted by this server instance (Cloudflare also refuses reuse: 'timeout-or-duplicate').
// A token is bound to the enquiry reference it was first used with, so a network retry of the SAME enquiry works
// (Cloudflare's idempotency_key = the reference), while the same token on any other enquiry is refused.
const used = new Map();
const USED_TTL = 10 * 60 * 1000;
const hash = t => createHash('sha256').update(t).digest('base64url');
function seen(h, ref) {
  const now = Date.now();
  for (const [k, v] of used) if (now - v.t > USED_TTL) used.delete(k);
  const v = used.get(h);
  return v && v.ref !== ref;
}

export async function verifyTurnstile(token, ip, fetchImpl = fetch, ref = '', action = ACTION) {
  if (!turnstileOn()) return isProd() ? { result: 'misconfigured', code: 'no-secret' } : { result: 'off' };
  if (!token || typeof token !== 'string' || token.length > 2048) return { result: 'fail', code: 'missing' };
  const h = hash(token);
  if (seen(h, ref)) return { result: 'fail', code: 'reused' };
  const body = new URLSearchParams({ secret: secret(), response: token });
  if (ip) body.set('remoteip', ip);
  if (ref) body.set('idempotency_key', ref);
  const ctl = new AbortController(); const t = setTimeout(() => ctl.abort(), 6000);
  let j;
  try {
    const r = await fetchImpl(URL, { method: 'POST', body, signal: ctl.signal });
    j = await r.json();
  } catch {
    const open = String(process.env.RD_TURNSTILE_FAIL_OPEN || '').trim().toLowerCase() === 'true';
    return open ? { result: 'unverified', code: 'siteverify-unreachable' } : { result: 'unavailable', code: 'siteverify-unreachable' };
  } finally { clearTimeout(t); }
  if (!j || j.success !== true) return { result: 'fail', code: ((j && j['error-codes']) || ['rejected']).join('|').slice(0, 60) };
  if (!hostAllowed(j.hostname)) return { result: 'fail', code: 'hostname:' + String(j.hostname || '').slice(0, 60) };
  if (j.action !== action) return { result: 'fail', code: 'action' };
  used.set(h, { ref, t: Date.now() });
  return { result: 'pass' };
}

export const _test = { used };
