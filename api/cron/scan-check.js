// GET /api/cron/scan-check — reads GuardDuty's verdict for uploaded files and finishes the checks (Task 010-B).
// Called by Vercel Cron with "Authorization: Bearer <CRON_SECRET>". Safe to run repeatedly.
//
// Why here: the upload role may not read a file until GuardDuty has tagged it NO_THREATS_FOUND (enforced by the
// bucket policy, not by this code). So the file-type check (magic bytes) runs only on files already marked clean.
//   NO_THREATS_FOUND  -> read the first 4 KB (and the ZIP directory for DOCX/XLSX); wrong content -> delete, "rejected"
//   THREATS_FOUND     -> delete the file (its old version is purged by lifecycle), status "infected"
//   anything else     -> status "scan-failed": kept, never downloadable, shown to the owner for review
//   no tag yet        -> left for the next run; after 2 hours marked "scan-failed" (scan-timeout)
import { getStore } from '../_lib/store.js';
import { checkContent } from '../_lib/filecheck.js';

export const SCAN_TIMEOUT_MS = 2 * 3600e3;

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  const secret = String(process.env.CRON_SECRET || '');
  if (!deps.skipAuth && (!secret || req.headers.authorization !== `Bearer ${secret}`)) { res.status(401).json({ error: 'auth' }); return; }
  const store = deps.store || await getStore();
  if (!store) { res.status(200).json({ skipped: 'store-off' }); return; }
  const { s3, bucket } = deps.aws || await (await import('../_lib/aws.js')).clients();
  const { GetObjectTaggingCommand, GetObjectCommand, DeleteObjectCommand } = await import('@aws-sdk/client-s3');
  const range = async (key, r) => Buffer.from(await (await s3.send(new GetObjectCommand({ Bucket: bucket, Key: key, Range: r }))).Body.transformToByteArray());
  const now = deps.now || Date.now();
  const results = [];
  for (const f of await store.listIndex('SCAN#pending', 25)) {
    const done = (fields) => store.update(f.pk, f.sk, { ...fields, gsi1pk: undefined, gsi1sk: undefined, scannedAt: new Date(now).toISOString() });
    let verdict = '';
    try {
      const t = await s3.send(new GetObjectTaggingCommand({ Bucket: bucket, Key: f.key }));
      verdict = ((t.TagSet || []).find((x) => x.Key === 'GuardDutyMalwareScanStatus') || {}).Value || '';
    } catch (e) { results.push({ key: f.key, error: e && e.name }); continue; }      // fail closed: stays pending, never readable
    if (!verdict) {
      if (now - Date.parse(f.uploadedAt || f.gsi1sk || 0) > SCAN_TIMEOUT_MS) { await done({ scan: 'scan-timeout', status: 'scan-failed' }); results.push({ key: f.key, scan: 'scan-timeout' }); }
      continue;
    }
    if (verdict === 'NO_THREATS_FOUND') {
      const head = await range(f.key, 'bytes=0-4095');
      const tail = (f.ext === 'docx' || f.ext === 'xlsx') ? await range(f.key, `bytes=-${Math.min(65536, f.size)}`) : null;
      const c = checkContent(f.ext, head, tail);
      if (c.ok) await done({ scan: 'clean' });
      else { await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: f.key })); await done({ scan: 'clean', status: 'rejected', reason: c.reason }); }
      results.push({ key: f.key, scan: 'clean', content: c.ok ? 'ok' : c.reason });
    } else if (verdict === 'THREATS_FOUND') {
      await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: f.key }));
      await done({ scan: 'threats-found', status: 'infected' });
      results.push({ key: f.key, scan: 'threats-found' });
    } else {
      await done({ scan: verdict.toLowerCase(), status: 'scan-failed' });   // UNSUPPORTED, ACCESS_DENIED, FAILED
      results.push({ key: f.key, scan: verdict });
    }
  }
  for (const r of results) console.log(JSON.stringify({ event: 'scan-check', ...r }));
  res.status(200).json({ checked: results.length, results });
}
