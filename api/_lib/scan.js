// Finishes the security checks of ONE uploaded file. Used by the scan-check job and, on demand, by the owner portal,
// so the owner always sees the latest verdict (and Preview, where Vercel does not run scheduled jobs, works too).
//
// The upload role may not read a file until GuardDuty has tagged it NO_THREATS_FOUND (enforced by the bucket policy,
// not by this code). So the file-type check (magic bytes) runs only on files already marked clean.
//   NO_THREATS_FOUND  -> read the first 4 KB (and the ZIP directory for DOCX/XLSX); wrong content -> delete, "rejected"
//   THREATS_FOUND     -> delete the file (its old version stays unreadable and is purged by lifecycle), status "infected"
//   anything else     -> status "scan-failed": kept, never downloadable, shown to the owner for review
//   no tag yet        -> left as is; after 2 hours marked "scan-failed" (scan-timeout)
// Any AWS error leaves the file pending (fail closed: never downloadable).
import { checkContent } from './filecheck.js';

export const SCAN_TIMEOUT_MS = 2 * 3600e3;
export const TAG = 'GuardDutyMalwareScanStatus';

export async function finishScan(f, { store, s3, bucket, now = Date.now(), cmds }) {
  const { GetObjectTaggingCommand, GetObjectCommand, DeleteObjectCommand } = cmds || await import('@aws-sdk/client-s3');
  const done = (fields) => store.update(f.pk, f.sk, { ...fields, gsi1pk: undefined, gsi1sk: undefined, scannedAt: new Date(now).toISOString() });
  const range = async (r) => Buffer.from(await (await s3.send(new GetObjectCommand({ Bucket: bucket, Key: f.key, Range: r }))).Body.transformToByteArray());
  let verdict = '';
  try {
    const t = await s3.send(new GetObjectTaggingCommand({ Bucket: bucket, Key: f.key }));
    verdict = ((t.TagSet || []).find((x) => x.Key === TAG) || {}).Value || '';
  } catch (e) { return { key: f.key, error: e && e.name }; }
  if (!verdict) {
    if (now - Date.parse(f.uploadedAt || f.gsi1sk || 0) > SCAN_TIMEOUT_MS) { await done({ scan: 'scan-timeout', status: 'scan-failed' }); return { key: f.key, scan: 'scan-timeout' }; }
    return { key: f.key, scan: 'pending' };
  }
  if (verdict === 'NO_THREATS_FOUND') {
    const head = await range('bytes=0-4095');
    const tail = (f.ext === 'docx' || f.ext === 'xlsx') ? await range(`bytes=-${Math.min(65536, f.size)}`) : null;
    const c = checkContent(f.ext, head, tail);
    if (c.ok) await done({ scan: 'clean' });
    else { await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: f.key })); await done({ scan: 'clean', status: 'rejected', reason: c.reason }); }
    return { key: f.key, scan: 'clean', content: c.ok ? 'ok' : c.reason };
  }
  if (verdict === 'THREATS_FOUND') {
    await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: f.key }));
    await done({ scan: 'threats-found', status: 'infected' });
    return { key: f.key, scan: 'threats-found' };
  }
  await done({ scan: verdict.toLowerCase(), status: 'scan-failed' });   // UNSUPPORTED, ACCESS_DENIED, FAILED
  return { key: f.key, scan: verdict };
}
