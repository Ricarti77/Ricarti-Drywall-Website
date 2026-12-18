// Owner portal (real mode): sign-in by one-time code, enquiry/file listing, on-demand scan finishing, and the file
// gate that only ever hands out a 5-minute link for a cleared file. No network, no AWS account needed.
import test from 'node:test'; import assert from 'node:assert/strict';
import { req, res, fakeS3 } from './helpers.js';
import { memoryStore, fileKey, enqKey, listEnquiry } from '../api/_lib/store.js';

process.env.RD_UPLOAD_SESSION_SECRET = 'x'.repeat(48);
process.env.RD_MAIL_TO = 'cris@ricartidrywall.ca';
const auth = (await import('../api/portal/auth.js')).default;
const enq = (await import('../api/portal/enquiries.js')).default;
const file = (await import('../api/portal/file.js')).default;
const { issueSession, COOKIE } = await import('../api/_lib/owner.js');
const { build } = await import('../api/_lib/email.js');
const { record } = await import('../api/_lib/crm.js');

const R = () => { const r = res(); r.end = () => r; return r; };
const on = { enabled: () => true };
const REF = 'RD-261218-ABCDE';
const cookie = () => COOKIE + '=' + issueSession();
const getReq = (query, headers = {}) => ({ ...req({}), method: 'GET', query, headers: { ...req({}).headers, ...headers } });

function seeded() {
  const store = memoryStore(), { s3, objects } = fakeS3();
  const meta = { ...enqKey(REF), status: 'notified', receivedAt: '2026-12-18T22:00:00Z', record: { customer_type: 'homeowner', contact: { name: 'Test Owner', email: 'a@b.ca', phone: '' }, project: { location: { raw: 'Toronto' } }, services: [] } };
  store.put(meta);
  const add = (i, name, ext, body, extra) => { const k = 'preview/' + REF + '/0' + i + '-' + name; objects.set(k, { body: Buffer.from(body, 'latin1'), tags: extra.tag ? [{ Key: 'GuardDutyMalwareScanStatus', Value: extra.tag }] : [] });
    store.put({ ...fileKey(REF, i), key: k, name, ext, size: body.length, status: 'uploaded', scan: extra.scan || 'pending', uploadedAt: new Date().toISOString(), ...(extra.scan === 'clean' ? {} : { gsi1pk: 'SCAN#pending', gsi1sk: new Date().toISOString() }) }); };
  add(1, 'plans.pdf', 'pdf', '%PDF-1.4 plans', { scan: 'clean', tag: 'NO_THREATS_FOUND' });
  add(2, 'site.jpg', 'jpg', '\xff\xd8\xff\xe0 photo', { tag: 'NO_THREATS_FOUND' });          // clean verdict not yet read
  add(3, 'bad.csv', 'csv', 'X5O!P%@AP EICAR', { tag: 'THREATS_FOUND' });                       // infected verdict not yet read
  add(4, 'later.png', 'png', '\x89PNG data', {});                                              // no verdict yet
  return { store, s3, objects };
}

test('portal: every endpoint is 404 while the portal is off', async () => {
  for (const h of [auth, enq, file]) { const r = R(); await h(getReq({ ref: REF, i: '1' }), r, { enabled: () => false, env: 'production' }); assert.equal(r.code, 404); }
});

test('portal sign-in: code goes only to the owner address, is single use, and sets a secure session cookie', async () => {
  const store = memoryStore(); const sent = [];
  const deps = { ...on, store, verifyTurnstile: async () => ({ result: 'pass' }), resendSend: async (m) => { sent.push(m); return { outcome: 'accepted', code: 'resend-200' }; } };
  let r = R(); await auth(getReq({}), r, deps); assert.equal(r.body.signedIn, false); assert.deepEqual(r.body.sentTo, ['c•••@ricartidrywall.ca']);
  r = R(); await auth({ ...req({ action: 'request', turnstile: 't' }), headers: { 'x-forwarded-for': '203.0.113.9' } }, r, deps); assert.equal(r.code, 403, 'no Origin -> refused');
  r = R(); await auth(req({ action: 'request', turnstile: 't', to: 'attacker@example.com' }), r, deps);
  assert.equal(r.code, 200); assert.equal(sent.length, 1); assert.deepEqual(sent[0].to, ['cris@ricartidrywall.ca'], 'recipient cannot be chosen');
  const code = /(\d{6})/.exec(sent[0].text)[1];
  r = R(); await auth(req({ action: 'request', turnstile: 't' }), r, deps); assert.equal(r.code, 429, 'second code in the same minute refused'); assert.equal(r.body.error, 'wait');
  r = R(); await auth(req({ action: 'verify', code: code === '000000' ? '111111' : '000000' }), r, deps); assert.equal(r.code, 401); assert.equal(r.body.triesLeft, 4);
  r = R(); await auth(req({ action: 'verify', code }), r, deps); assert.equal(r.code, 200);
  const c = r.headers['Set-Cookie']; assert.match(c, /^rd_owner=\d+\.[\w-]+\.[\w-]+; Path=\/; HttpOnly; Secure; SameSite=Lax; Max-Age=43200$/);
  r = R(); await auth(req({ action: 'verify', code }), r, deps); assert.equal(r.code, 401, 'code works once');
  r = R(); await auth(getReq({}, { cookie: c.split(';')[0] }), r, deps); assert.equal(r.body.signedIn, true);
  r = R(); await auth(getReq({}, { cookie: 'rd_owner=9999999999.forged.mac' }), r, deps); assert.equal(r.body.signedIn, false, 'forged cookie refused');
});

test('portal sign-in: 5 wrong attempts lock the code; captcha failure refused', async () => {
  const store = memoryStore(); let text = '';
  const deps = { ...on, store, verifyTurnstile: async () => ({ result: 'pass' }), resendSend: async (m) => { text = m.text; return { outcome: 'accepted' }; } };
  await auth(req({ action: 'request', turnstile: 't' }, { 'x-forwarded-for': '198.51.100.1' }), R(), deps);
  const code = /(\d{6})/.exec(text)[1], wrong = code === '123456' ? '654321' : '123456';
  for (let k = 0; k < 5; k++) await auth(req({ action: 'verify', code: wrong }, { 'x-forwarded-for': '198.51.100.' + (10 + k) }), R(), deps);
  const r = R(); await auth(req({ action: 'verify', code }, { 'x-forwarded-for': '198.51.100.99' }), r, deps); assert.equal(r.code, 401, 'locked after 5 wrong codes');
  const r2 = R(); await auth(req({ action: 'request', turnstile: 'x' }, { 'x-forwarded-for': '198.51.100.50' }), r2, { ...deps, verifyTurnstile: async () => ({ result: 'fail' }) }); assert.equal(r2.code, 403);
});

test('portal data: sign-in required; pending scans are finished on the spot (clean kept, infected deleted)', async () => {
  const { store, s3, objects } = seeded();
  const deps = { ...on, store, aws: { s3, bucket: 'b' } };
  let r = R(); await enq(getReq({ ref: REF }), r, deps); assert.equal(r.code, 401);
  r = R(); await enq(getReq({ ref: REF }, { cookie: cookie() }), r, deps);
  assert.equal(r.code, 200);
  const st = Object.fromEntries(r.body.enquiry.files.map((f) => [f.name, [f.state, f.downloadable, f.preview]]));
  assert.deepEqual(st, { 'plans.pdf': ['clean', true, true], 'site.jpg': ['clean', true, true], 'bad.csv': ['infected', false, false], 'later.png': ['scanning', false, false] });
  assert.ok(!objects.has('preview/' + REF + '/03-bad.csv'), 'infected file deleted');
  r = R(); await enq(getReq({}, { cookie: cookie() }), r, deps);
  assert.deepEqual(r.body.enquiries.map((e) => e.ref), [REF], 'listed after first view');
  r = R(); await enq(getReq({ ref: 'RD-000000-NQPEX' }, { cookie: cookie() }), r, deps); assert.equal(r.code, 404);
});

test('portal file: 5-minute link only for cleared files; nothing for scanning, infected or missing files', async () => {
  const { store, s3 } = seeded();
  const deps = { ...on, store, aws: { s3, bucket: 'b' } };
  let r = R(); await file(getReq({ ref: REF, i: '1', mode: 'view' }), r, deps); assert.equal(r.code, 401);
  r = R(); await file(getReq({ ref: REF, i: '1', mode: 'view' }, { cookie: cookie() }), r, deps);
  assert.equal(r.code, 302); const u = new URL(r.headers.Location);
  assert.equal(u.searchParams.get('X-Amz-Expires'), '300');
  assert.match(u.searchParams.get('response-content-disposition'), /^inline; filename="plans\.pdf"/);
  assert.equal(u.searchParams.get('response-content-type'), 'application/pdf');
  assert.equal(r.headers['Referrer-Policy'], 'no-referrer');
  r = R(); await file(getReq({ ref: REF, i: '1', mode: 'download' }, { cookie: cookie() }), r, deps);
  assert.match(new URL(r.headers.Location).searchParams.get('response-content-disposition'), /^attachment;/);
  for (const i of ['2', '3', '4']) { r = R(); await file(getReq({ ref: REF, i, mode: 'download' }, { cookie: cookie() }), r, deps); assert.equal(r.code, 403, 'file ' + i + ' not cleared yet / infected'); }
  r = R(); await file(getReq({ ref: REF, i: '9' }, { cookie: cookie() }), r, deps); assert.equal(r.code, 404);
  r = R(); await file(getReq({ ref: '../etc', i: '1' }, { cookie: cookie() }), r, deps); assert.equal(r.code, 400);
});

test('office email: VIEW PROJECT FILES button only with stored files and a portal address', () => {
  const d = { schema: 'ricarti.enquiry.v1', id: REF, submitted_at: new Date().toISOString(), customer_type: 'homeowner', contact: { name: 'T', company: '', email: 'a@b.ca', phone: '' },
    project: { type: '', location: 'Toronto', timeline: '', description: '' }, services: [], preferred_language: 'en', lead_source: {}, consent: { marketing_opt_in: false },
    attachments: [{ ref: 'preview/' + REF + '/01-plans.pdf', name: 'plans.pdf', size: 1000 }], attachments_not_received: [], crm: {} };
  const withPortal = build(record(d, { stored: true, portal: 'https://ricartidrywall.ca' }), {});
  assert.ok(withPortal.html.includes('VIEW PROJECT FILES') && withPortal.html.includes('https://ricartidrywall.ca/portal?ref=' + REF));
  assert.ok(withPortal.text.includes('View project files (sign-in required): https://ricartidrywall.ca/portal?ref=' + REF));
  assert.ok(!build(record(d, { stored: true }), {}).html.includes('VIEW PROJECT FILES'));
  assert.ok(!build(record({ ...d, attachments: [] }, { stored: true, portal: 'https://ricartidrywall.ca' }), {}).html.includes('VIEW PROJECT FILES'));
});

test('portal sign-in limits hold across server instances (shared table, concurrent requests)', async () => {
  const store = memoryStore(); let text = '';
  const mk = (ip) => ({ ...on, store, verifyTurnstile: async () => ({ result: 'pass' }), resendSend: async (m) => { text = m.text; return { outcome: 'accepted' }; } });
  // Issuance: 10 different "instances" (fresh in-memory rate limiters do not matter: the counter is in the table) in one minute -> 1 code
  const t0 = Date.parse('2026-12-19T10:00:00Z');
  const rs = await Promise.all(Array.from({ length: 10 }, (_, k) => { const r = R(); return auth(req({ action: 'request', turnstile: 't' }, { 'x-forwarded-for': '192.0.2.' + k }), r, { ...mk(), now: t0 + k }).then(() => r.code); }));
  assert.deepEqual(rs.filter((c) => c === 200).length, 1, 'exactly one code per minute');
  // Daily cap: one code per minute for 12 minutes -> 10 codes, then refused
  let ok = 1;
  for (let m = 1; m <= 11; m++) { const r = R(); await auth(req({ action: 'request', turnstile: 't' }, { 'x-forwarded-for': '192.0.2.' + (50 + m) }), r, { ...mk(), now: t0 + m * 60000 }); if (r.code === 200) ok++; else assert.equal(r.body.error, 'daily-limit'); }
  assert.equal(ok, 10, 'at most 10 codes a day');
  // Attempts: 8 concurrent wrong guesses -> at most 5 counted, the rest refused as expired; then the right code is refused too
  const code = /(\d{6})/.exec(text)[1], wrong = code === '111111' ? '222222' : '111111';
  const now = t0 + 11 * 60000 + 1000;
  const codes = await Promise.all(Array.from({ length: 8 }, (_, k) => { const r = R(); return auth(req({ action: 'verify', code: wrong }, { 'x-forwarded-for': '198.18.0.' + k }), r, { ...mk(), now }).then(() => r.body.error); }));
  assert.equal(codes.filter((e) => e === 'wrong').length, 5); assert.equal(codes.filter((e) => e === 'expired').length, 3);
  const r = R(); await auth(req({ action: 'verify', code }, { 'x-forwarded-for': '198.18.1.1' }), r, { ...mk(), now }); assert.equal(r.code, 401, 'locked after 5 attempts');
});

test('portal sign-in: a correct code works once even when sent twice at the same moment', async () => {
  const store = memoryStore(); let text = '';
  const deps = { ...on, store, verifyTurnstile: async () => ({ result: 'pass' }), resendSend: async (m) => { text = m.text; return { outcome: 'accepted' }; } };
  await auth(req({ action: 'request', turnstile: 't' }, { 'x-forwarded-for': '203.0.113.60' }), R(), deps);
  const code = /(\d{6})/.exec(text)[1];
  const out = await Promise.all([1, 2].map((k) => { const r = R(); return auth(req({ action: 'verify', code }, { 'x-forwarded-for': '203.0.113.7' + k }), r, deps).then(() => r.code); }));
  assert.deepEqual(out.sort(), [200, 401]);
});
