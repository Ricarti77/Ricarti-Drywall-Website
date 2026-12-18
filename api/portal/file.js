// GET /api/portal/file?ref=RD-...&i=N&mode=view|download — opens ONE project file for the signed-in owner.
// Checks, in order: portal on, owner session, file exists, file cleared (uploaded + GuardDuty clean + content check ok).
// Then it answers with a redirect to a link that S3 honours for 5 minutes only. The bucket policy enforces the same
// rule independently: S3 refuses any file not tagged NO_THREATS_FOUND, whatever this code does.
// No public URL exists, and the 5-minute link is never stored or emailed.
import { portalEnabled, signedIn, ownerLog } from '../_lib/owner.js';
import { getStore, fileKey } from '../_lib/store.js';
import { ENQUIRY_ID, STORED_TYPE, MAX_FILES } from '../uploads/_rules.js';
import { clearForDownload } from './enquiries.js';

export const LINK_SECONDS = 300;
const INLINE = new Set(['pdf', 'jpg', 'jpeg', 'png', 'mp4']);   // what browsers display safely; everything else downloads

export function disposition(kind, name) {
  const ascii = String(name).replace(/[^\x20-\x7E]/g, '_').replace(/["\\]/g, '_').slice(0, 150) || 'file';
  return `${kind}; filename="${ascii}"; filename*=UTF-8''${encodeURIComponent(String(name).slice(0, 150))}`;
}

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  res.setHeader('Referrer-Policy', 'no-referrer');
  if (!(deps.enabled || portalEnabled)()) { res.status(404).json({ error: 'not-found' }); return; }
  if (req.method !== 'GET') { res.status(405).json({ error: 'method' }); return; }
  if (!(deps.signedIn || signedIn)(req)) { res.status(401).json({ error: 'sign-in' }); return; }
  const q = req.query || {}, ref = String(q.ref || ''), i = Number(q.i), mode = q.mode === 'download' ? 'download' : 'view';
  if (!ENQUIRY_ID.test(ref) || !Number.isInteger(i) || i < 1 || i > MAX_FILES) { res.status(400).json({ error: 'bad-request' }); return; }
  const store = deps.store !== undefined ? deps.store : await getStore();
  if (!store) { res.status(503).json({ error: 'store-off' }); return; }
  const k = fileKey(ref, i);
  const f = await store.get(k.pk, k.sk);
  if (!f) { res.status(404).json({ error: 'not-found' }); return; }
  if (!clearForDownload(f)) { ownerLog({ action: 'file-refused', ref, i, status: f.status, scan: f.scan || '' }); res.status(403).json({ error: 'not-cleared', status: f.status, scan: f.scan || '' }); return; }
  const inline = mode === 'view' && INLINE.has(f.ext);
  const { s3, bucket } = deps.aws || await (await import('../_lib/aws.js')).clients();
  const [{ GetObjectCommand }, { getSignedUrl }] = deps.presign || await Promise.all([import('@aws-sdk/client-s3'), import('@aws-sdk/s3-request-presigner')]);
  const url = await getSignedUrl(s3, new GetObjectCommand({ Bucket: bucket, Key: f.key,
    ResponseContentDisposition: disposition(inline ? 'inline' : 'attachment', f.name),
    ResponseContentType: inline ? STORED_TYPE[f.ext] : 'application/octet-stream',
    ResponseCacheControl: 'private, no-store' }), { expiresIn: LINK_SECONDS });
  ownerLog({ action: inline ? 'file-view' : 'file-download', ref, i });
  res.setHeader('Location', url);
  res.status(302).end();
}
