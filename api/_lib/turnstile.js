// Cloudflare Turnstile verification (server side).
// - TURNSTILE_SECRET_KEY not set  -> 'off' (form works exactly as before; used until the owner creates the widget).
// - token missing or rejected     -> 'fail' (the enquiry is refused with code 'captcha').
// - Cloudflare unreachable/timeout -> 'unverified' (the enquiry is accepted and the office email is flagged),
//   so a Cloudflare outage never costs a genuine lead.
const URL = 'https://challenges.cloudflare.com/turnstile/v0/siteverify';
export const turnstileOn = () => Boolean(String(process.env.TURNSTILE_SECRET_KEY || '').trim());
export async function verifyTurnstile(token, ip, fetchImpl = fetch) {
  if (!turnstileOn()) return { result: 'off' };
  if (!token || typeof token !== 'string' || token.length > 2048) return { result: 'fail', code: 'missing' };
  const body = new URLSearchParams({ secret: String(process.env.TURNSTILE_SECRET_KEY).trim(), response: token });
  if (ip) body.set('remoteip', ip);
  const ctl = new AbortController(); const t = setTimeout(() => ctl.abort(), 5000);
  try {
    const r = await fetchImpl(URL, { method: 'POST', body, signal: ctl.signal });
    const j = await r.json();
    if (j && j.success) {
      const host = String(process.env.RD_TURNSTILE_HOSTNAMES || '').split(',').map(s => s.trim()).filter(Boolean);
      if (host.length && j.hostname && !host.includes(j.hostname)) return { result: 'fail', code: 'hostname' };
      return { result: 'pass' };
    }
    return { result: 'fail', code: ((j && j['error-codes']) || ['rejected']).join('|').slice(0, 60) };
  } catch {
    return { result: 'unverified', code: 'siteverify-unreachable' };
  } finally { clearTimeout(t); }
}
