// Owner sign-in for the private project-files portal (Task 010-B).
//
// How it works: the portal asks for a one-time code, which is emailed ONLY to the office address(es) in
// RD_PORTAL_OWNERS (default: the office address that receives enquiries). Nobody can choose where the code goes,
// so access follows control of the Microsoft 365 mailbox. A correct code sets a signed, HttpOnly, Secure session
// cookie for 12 hours. Codes: 6 digits, 10 minutes, single use, 5 attempts, at most 10 per day, stored only as a hash.
//
//   RD_PORTAL_ENABLED     "true" turns the real portal on (per environment). Off = 404 everywhere.
//   RD_PORTAL_OWNERS      optional comma list of owner email addresses (default RD_MAIL_TO or cris@ricartidrywall.ca)
//   RD_PORTAL_SECRET      optional; else derived from RD_UPLOAD_SESSION_SECRET (separate purpose label)
import crypto from 'node:crypto';
import { officeAddress } from './resend.js';
import { hostAllowed } from './turnstile.js';

export const COOKIE = 'rd_owner';
export const SESSION_SECONDS = 12 * 3600;
export const CODE_SECONDS = 600;
export const CODE_TRIES = 5;
export const CODES_PER_DAY = 10;

const env = (k) => String(process.env[k] || '').trim();
export const portalEnabled = () => env('RD_PORTAL_ENABLED').toLowerCase() === 'true';
export const owners = () => (env('RD_PORTAL_OWNERS') || officeAddress()).split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);

function key() {
  const base = env('RD_PORTAL_SECRET') || env('RD_UPLOAD_SESSION_SECRET');
  if (base.length < 32) return null;
  return crypto.createHash('sha256').update('ricarti-owner-portal-session:' + base).digest();
}
const mac = (k, s) => crypto.createHmac('sha256', k).update(s).digest('base64url');
const same = (a, b) => a.length === b.length && crypto.timingSafeEqual(Buffer.from(a), Buffer.from(b));

export function issueSession(nowSec = Math.floor(Date.now() / 1000)) {
  const k = key(); if (!k) return null;
  const exp = nowSec + SESSION_SECONDS, id = crypto.randomBytes(9).toString('base64url');
  return `${exp}.${id}.${mac(k, `${exp}.${id}`)}`;
}
export function sessionValid(token, nowSec = Math.floor(Date.now() / 1000)) {
  const k = key(); if (!k) return false;
  const [exp, id, m] = String(token || '').split('.');
  if (!exp || !id || !m || !(Number(exp) > nowSec)) return false;
  return same(mac(k, `${exp}.${id}`), m);
}
export function readCookie(req, name = COOKIE) {
  const raw = String((req.headers && req.headers.cookie) || '');
  for (const part of raw.split(';')) { const [k, ...v] = part.trim().split('='); if (k === name) return v.join('='); }
  return '';
}
export const signedIn = (req) => sessionValid(readCookie(req));
export function sessionCookie(token, maxAge = SESSION_SECONDS) {
  return `${COOKIE}=${token}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=${maxAge}`;
}

// POSTs must come from this site (Origin check) — protects sign-in and sign-out against cross-site requests.
export function sameSite(req) {
  const o = String(req.headers.origin || '');
  if (!o) return false;
  try { const u = new URL(o); return u.protocol === 'https:' && hostAllowed(u.hostname); } catch { return false; }
}

export const hashCode = (code) => crypto.createHash('sha256').update('ricarti-owner-code:' + code).digest('base64url');
export const newCode = () => String(crypto.randomInt(0, 1e6)).padStart(6, '0');
export function maskEmail(e) { const [u, d] = String(e).split('@'); return (u ? u[0] : '') + '•••@' + (d || ''); }

// Base address of the portal for links in the office email: the site the enquiry came from, if it is ours.
export function portalBase(req) {
  if (env('VERCEL_ENV') === 'production') return 'https://ricartidrywall.ca';
  const h = String((req && req.headers && (req.headers['x-forwarded-host'] || req.headers.host)) || '').split(',')[0].trim().toLowerCase();
  return h && hostAllowed(h) ? 'https://' + h : '';
}

export const ownerLog = (o) => console.log(JSON.stringify({ event: 'owner-portal', ...o }));
