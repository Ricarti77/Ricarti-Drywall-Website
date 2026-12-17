import test from 'node:test';
import assert from 'node:assert/strict';
import sign from '../api/uploads/sign.js';
import enquiry from '../api/enquiry.js';
import retry from '../api/cron/notify-retry.js';
import { memoryStore } from '../api/_lib/store.js';
import { PART_SIZE } from '../api/uploads/_rules.js';
import { req, res, fakeS3 } from './helpers.js';

process.env.RD_UPLOAD_SESSION_SECRET = 'x'.repeat(40);
process.env.RESEND_API_KEY = 're_testtesttest';
const REF = 'RD-261217-ABCDE';
const on = () => true;
const pass = async () => ({ result: 'pass' });

let setupCount = 0;
function setup() {
  const store = memoryStore(); const { s3, objects } = fakeS3();
  const deps = { enabled: on, store, aws: { s3, bucket: 'test-bucket' }, verifyTurnstile: pass };
  const ip = '198.18.' + (++setupCount) + '.1';
  const call = async (body, extra = {}) => { const r = res(); await sign(req(body, { 'x-forwarded-for': ip, ...extra }), r, deps); return r; };
  return { store, s3, objects, deps, call };
}
async function session(call) { const r = await call({ action: 'session', enquiry: REF, turnstile: 't' }); assert.equal(r.code, 200); return r.body.session; }
async function upload(call, s3, sess, index, name, buf, type) {
  const st = await call({ action: 'start', session: sess, enquiry: REF, index, name, size: buf.length, type });
  if (st.code !== 200) return st;
  st.body.urls.forEach((u) => s3.putPart(st.body.uploadId, u.n, buf.subarray((u.n - 1) * PART_SIZE, (u.n - 1) * PART_SIZE + u.len)));
  return call({ action: 'complete', session: sess, enquiry: REF, index, parts: st.body.urls.map((u) => ({ n: u.n, etag: 'e' + u.n })) });
}
const form = (over = {}) => ({ id: REF, customer_type: 'builder', contact: { name: 'Test Builder', company: 'Test Co', email: 'test@example.com', phone: '416-555-0100' },
  project: { type: 'custom-home', location: 'Toronto, ON', timeline: 'asap', description: 'Drywall for a custom home.' }, services: ['drywall-installation'],
  preferred_language: 'en-CA', elapsed_ms: 9000, turnstile: 'tok', attachments: [], ...over });

test('upload links are signed per part with their exact length', async () => {
  const { call } = setup(); const sess = await session(call);
  const r = await call({ action: 'start', session: sess, enquiry: REF, index: 1, name: 'set.pdf', size: PART_SIZE * 2 + 5, type: 'application/pdf' });
  assert.equal(r.code, 200); assert.equal(r.body.urls.length, 3); assert.equal(r.body.urls[2].len, 5);
  assert.match(r.body.urls[0].url, /X-Amz-SignedHeaders=content-length%3Bhost/); assert.match(r.body.urls[0].url, /X-Amz-Expires=600/);
  assert.match(r.body.key, /^pending\/RD-261217-ABCDE\/01-set\.pdf$/);
});
test('content is checked only after the scan: clean PDF kept, disguised executable deleted, infected file deleted', async () => {
  const { call, s3, objects, store } = setup(); const sess = await session(call);
  assert.equal((await upload(call, s3, sess, 1, 'plans.pdf', Buffer.from('%PDF-1.7\n...'), 'application/pdf')).body.status, 'uploaded');
  assert.equal((await upload(call, s3, sess, 2, 'plans2.pdf', Buffer.from('MZ\x90 not a pdf'), 'application/pdf')).body.status, 'uploaded');
  assert.equal((await upload(call, s3, sess, 3, 'site.jpg', Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2]), 'image/jpeg')).body.status, 'uploaded');
  assert.equal((await store.get('ENQ#' + REF, 'FILE#01')).gsi1pk, 'SCAN#pending');
  assert.deepEqual(objects.get('pending/RD-261217-ABCDE/01-plans.pdf').tags, []);           // upload sets no tags
  const scan = (await import('../api/cron/scan-check.js')).default;
  const run = async () => { const r = res(); await scan(req({}), r, { skipAuth: true, store, aws: { s3, bucket: 'test-bucket' } }); return r.body; };
  assert.equal((await run()).checked, 0);                                                   // not scanned yet: nothing read
  const tag = (k, v) => { objects.get('pending/RD-261217-ABCDE/' + k).tags = [{ Key: 'GuardDutyMalwareScanStatus', Value: v }]; };
  tag('01-plans.pdf', 'NO_THREATS_FOUND'); tag('02-plans2.pdf', 'NO_THREATS_FOUND'); tag('03-site.jpg', 'THREATS_FOUND');
  assert.equal((await run()).checked, 3);
  const f1 = await store.get('ENQ#' + REF, 'FILE#01'), f2 = await store.get('ENQ#' + REF, 'FILE#02'), f3 = await store.get('ENQ#' + REF, 'FILE#03');
  assert.equal(f1.scan, 'clean'); assert.equal(f1.status, 'uploaded'); assert.equal(f1.gsi1pk, undefined);
  assert.equal(f2.status, 'rejected'); assert.equal(f2.reason, 'executable'); assert.ok(!objects.has('pending/RD-261217-ABCDE/02-plans2.pdf'));
  assert.equal(f3.status, 'infected'); assert.ok(!objects.has('pending/RD-261217-ABCDE/03-site.jpg'));
});
test('no links without a valid session; wrong origin refused', async () => {
  const { call } = setup();
  assert.equal((await call({ action: 'start', session: '999.bad', enquiry: REF, index: 1, name: 'a.pdf', size: 10 })).code, 401);
  assert.equal((await call({ action: 'session', enquiry: REF, turnstile: 't' }, { origin: 'https://evil.example' })).code, 403);
});
test('limits: type, size, 26th file, daily quota', async () => {
  const { call, store } = setup(); const sess = await session(call);
  assert.equal((await call({ action: 'start', session: sess, enquiry: REF, index: 1, name: 'x.exe', size: 10 })).body.error, 'type');
  assert.equal((await call({ action: 'start', session: sess, enquiry: REF, index: 1, name: 'x.jpg', size: 31 * 1024 * 1024, type: 'image/jpeg' })).body.error, 'size');
  for (let i = 1; i <= 25; i++) await store.put({ pk: 'ENQ#' + REF, sk: 'FILE#' + String(i).padStart(2, '0'), status: 'uploaded', name: i + '.pdf', size: 1 });
  assert.equal((await call({ action: 'start', session: sess, enquiry: REF, index: 25, name: 'more.pdf', size: 10, type: 'application/pdf' })).code, 409);
  const s2 = setup(); const sess2 = await session(s2.call);
  await s2.store.add('QUOTA#' + 'x', 'DAY#x', { bytes: 1, files: 1 }, { bytes: 2, files: 2 });
  const day = new Date().toISOString().slice(0, 10);
  const { clientKey } = await import('../api/_lib/guard.js');
  const ck = clientKey(req({}, { 'x-forwarded-for': '198.18.' + setupCount + '.1' }));
  await s2.store.add('QUOTA#' + ck, 'DAY#' + day, { bytes: 2 * 1024 ** 3 - 5, files: 1 }, { bytes: 2 * 1024 ** 3, files: 60 });
  assert.equal((await s2.call({ action: 'start', session: sess2, enquiry: REF, index: 1, name: 'a.pdf', size: 10, type: 'application/pdf' })).body.error, 'daily-limit');
});
test('interrupted upload resumes: only missing parts are re-signed', async () => {
  const { call, s3 } = setup(); const sess = await session(call);
  const buf = Buffer.alloc(PART_SIZE * 2 + 10, 1); buf.write('%PDF-1.4');
  const st = await call({ action: 'start', session: sess, enquiry: REF, index: 1, name: 'big.pdf', size: buf.length, type: 'application/pdf' });
  s3.putPart(st.body.uploadId, 1, buf.subarray(0, PART_SIZE));          // connection lost after part 1
  const rs = await call({ action: 'resume', session: sess, enquiry: REF, index: 1 });
  assert.deepEqual(rs.body.urls.map((u) => u.n), [2, 3]);
});
test('enquiry is stored before email; failed email -> accepted, notify_pending, then retried', async () => {
  const { call, s3, store } = setup(); const sess = await session(call);
  await upload(call, s3, sess, 1, 'plans.pdf', Buffer.from('%PDF-1.7\n'), 'application/pdf');
  let sent = 0;
  const failing = async () => { sent++; return { outcome: 'failed', code: 'resend-500' }; };
  const r = res();
  await enquiry(req(form({ attachments: [{ ref: 'pending/RD-261217-ABCDE/01-plans.pdf', name: 'plans.pdf', size: 9, type: 'application/pdf' }] })), r,
    { store, verifyTurnstile: pass, resendSend: failing });
  assert.equal(r.code, 200); assert.equal(r.body.status, 'accepted'); assert.equal(r.body.code, 'stored-notify-pending');
  const meta = await store.get('ENQ#' + REF, 'META');
  assert.equal(meta.status, 'notify_pending'); assert.equal(meta.record.attachments.length, 1); assert.equal(meta.record.attachments[0].name, 'plans.pdf');
  // Submitted files lose the draft expiry, so DynamoDB TTL can never remove them; the enquiry record never had one.
  assert.equal((await store.get('ENQ#' + REF, 'FILE#01')).expiresAt, undefined); assert.equal(meta.expiresAt, undefined);
  // Retry job, 10 minutes later, with email working again.
  let ok = 0; const working = async () => { ok++; return { outcome: 'accepted', code: 'sent' }; };
  const rr = res();
  await retry({ headers: {} }, rr, { skipAuth: true, store, resendSend: working, now: Date.now() + 10 * 60e3 });
  assert.equal(rr.body.results[0].outcome, 'accepted');
  assert.equal((await store.get('ENQ#' + REF, 'META')).status, 'notified');
});
test('double submit sends once, on any instance', async () => {
  const store = memoryStore(); let sent = 0;
  const ok = async () => { sent++; return { outcome: 'accepted', code: 'sent' }; };
  const body = form({ id: 'RD-261217-QWERT' });
  const r1 = res(); await enquiry(req(body), r1, { store, verifyTurnstile: pass, resendSend: ok });
  const before = sent;
  const { _items } = store;
  const r2 = res(); await enquiry(req(body, { 'x-forwarded-for': '198.51.100.9' }), r2, { store, verifyTurnstile: pass, resendSend: ok });
  assert.equal(r2.body.code, 'duplicate'); assert.equal(sent, before);
  assert.ok(_items.size >= 1);
});
test('store off: behaviour unchanged (failed email -> 502)', async () => {
  const r = res();
  await enquiry(req(form({ id: 'RD-261217-ZXCVB' })), r, { store: null, verifyTurnstile: pass, resendSend: async () => ({ outcome: 'failed', code: 'resend-500' }) });
  assert.equal(r.code, 502); assert.equal(r.body.status, 'failed');
});
test('store failure falls back to email-only, never blocks the enquiry', async () => {
  const broken = { get: async () => { throw Object.assign(new Error('down'), { name: 'ServiceUnavailable' }); } };
  const r = res();
  await enquiry(req(form({ id: 'RD-261217-HJKLM' })), r, { store: broken, verifyTurnstile: pass, resendSend: async () => ({ outcome: 'accepted', code: 'sent' }) });
  assert.equal(r.code, 200); assert.equal(r.body.status, 'accepted');
});
test('Preview writes only under preview/; production only under pending/', async () => {
  const { objectKey, KEY } = await import('../api/uploads/_rules.js');
  process.env.RD_S3_PREFIX = 'preview'; const k = objectKey(REF, 1, 'a.pdf');
  delete process.env.RD_S3_PREFIX; const p = objectKey(REF, 1, 'a.pdf');
  assert.equal(k, 'preview/' + REF + '/01-a.pdf'); assert.equal(p, 'pending/' + REF + '/01-a.pdf');
  assert.ok(KEY.test(k) && KEY.test(p)); assert.ok(!KEY.test('other/' + REF + '/01-a.pdf'));
});
test('OIDC claims route: 404 outside Preview; never returns the token', async () => {
  const h = (await import('../api/oidc-claims.js')).default;
  const tok = 'x.' + Buffer.from(JSON.stringify({ iss: 'https://oidc.vercel.com/ricarti', aud: 'https://vercel.com/ricarti', sub: 'owner:ricarti:project:ricarti-drywall-website:environment:preview' })).toString('base64url') + '.sig';
  const a = res(); await h(req({}), a, { env: 'production', token: tok }); assert.equal(a.code, 404);
  const b = res(); await h(req({}), b, { env: 'preview', token: tok });
  assert.equal(b.body.claims.sub, 'owner:ricarti:project:ricarti-drywall-website:environment:preview'); assert.ok(!JSON.stringify(b.body).includes('.sig'));
});
