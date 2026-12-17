import test from 'node:test'; import assert from 'node:assert/strict';
import { req, res } from './helpers.js';
const h = (await import('../api/portal/enquiries.js')).default;
const get = async (deps, query = {}) => { const r = res(); const q = { ...req({}), method: 'GET', query }; await h(q, r, deps); return r; };
test('portal API: 404 in production and on Preview without the demo switch', async () => {
  assert.equal((await get({ env: 'production', demo: 'true' })).code, 404);
  assert.equal((await get({ env: 'preview', demo: 'false' })).code, 404);
});
test('portal API: Preview demo serves synthetic data only; downloads only for clean, accepted files', async () => {
  const l = await get({ env: 'preview', demo: 'true' });
  assert.equal(l.code, 200); assert.equal(l.body.mode, 'synthetic'); assert.ok(l.body.enquiries.every((e) => /DEMO\d$/.test(e.ref)));
  const d = await get({ env: 'preview', demo: 'true' }, { ref: 'RD-261205-DEMO2' });
  const [jpg, mov] = d.body.enquiry.files;
  assert.equal(jpg.downloadable, true); assert.equal(mov.downloadable, false);
  const d3 = await get({ env: 'preview', demo: 'true' }, { ref: 'RD-261211-DEMO3' });
  assert.ok(d3.body.enquiry.files.every((f) => f.downloadable === false));
  assert.equal((await get({ env: 'preview', demo: 'true' }, { ref: 'RD-000000-NOPE0' })).code, 404);
});
