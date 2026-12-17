// POST /api/uploads/sign — secure, resumable uploads straight from the browser to a PRIVATE S3 bucket (Task 010-B).
// Files never pass through this function, never reach GitHub and are never publicly readable.
//
// Actions (JSON body { action, ... }):
//   session   { enquiry, turnstile }                         -> { session }   Turnstile checked once per enquiry
//   start     { session, enquiry, index, name, size, type }  -> { uploadId, key, partSize, urls[] }
//   resume    { session, enquiry, index }                    -> { done[], urls[] }   re-signs only the missing parts
//   complete  { session, enquiry, index, parts[{n, etag}] }  -> { status: 'uploaded' | 'rejected', reason? }
//   remove    { session, enquiry, index }                    -> { status: 'removed' }
//
// Limits are enforced three times: in the browser, here before any link is issued, and after upload (size and content).
// Every signed link is bound to one part, its exact length and 10 minutes.
import crypto from 'node:crypto';
import { enabled, allowedOrigin, config, checkFile, checkSet, objectKey, partCount, safeName, STORED_TYPE,
  ENQUIRY_ID, MAX_FILES, PART_SIZE, LINK_SECONDS, SESSION_SECONDS, PER_IP_DAY } from './_rules.js';
import { clientKey, rateLimited } from '../_lib/guard.js';
import { verifyTurnstile } from '../_lib/turnstile.js';
import { getStore, ensureDraft, files as listFiles, fileKey, Conflict } from '../_lib/store.js';
import { checkContent } from '../_lib/filecheck.js';

const send = (res, http, body) => { res.status(http).json(body); };

export function sessionToken(enquiry, client, secret, exp = Math.floor(Date.now() / 1000) + SESSION_SECONDS) {
  const mac = crypto.createHmac('sha256', secret).update(`${enquiry}.${client}.${exp}`).digest('base64url');
  return `${exp}.${mac}`;
}
export function sessionValid(token, enquiry, client, secret, nowSec = Math.floor(Date.now() / 1000)) {
  const [exp, mac] = String(token || '').split('.');
  if (!exp || !mac || Number(exp) < nowSec) return false;
  const want = crypto.createHmac('sha256', secret).update(`${enquiry}.${client}.${exp}`).digest('base64url');
  return want.length === mac.length && crypto.timingSafeEqual(Buffer.from(want), Buffer.from(mac));
}

// Signs one UploadPart link per part, each bound to its exact Content-Length.
async function signParts(s3, bucket, key, uploadId, size, numbers) {
  const [{ UploadPartCommand }, { getSignedUrl }] = await Promise.all([import('@aws-sdk/client-s3'), import('@aws-sdk/s3-request-presigner')]);
  const total = partCount(size);
  return Promise.all(numbers.map(async (n) => {
    const len = n < total ? PART_SIZE : size - PART_SIZE * (total - 1);
    const url = await getSignedUrl(s3, new UploadPartCommand({ Bucket: bucket, Key: key, UploadId: uploadId, PartNumber: n, ContentLength: len }),
      { expiresIn: LINK_SECONDS, signableHeaders: new Set(['content-length']) });
    return { n, len, url };
  }));
}

async function readRange(s3, bucket, key, range) {
  const { GetObjectCommand } = await import('@aws-sdk/client-s3');
  const r = await s3.send(new GetObjectCommand({ Bucket: bucket, Key: key, Range: range }));
  return Buffer.from(await r.Body.transformToByteArray());
}

export default async function handler(req, res, deps = {}) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Robots-Tag', 'noindex');
  if (req.method !== 'POST') return send(res, 405, { error: 'method' });
  if (!(deps.enabled || enabled)()) return send(res, 503, { error: 'uploads-not-enabled' });
  if (!allowedOrigin(req.headers.origin)) return send(res, 403, { error: 'origin' });
  let b = req.body;
  if (typeof b === 'string') { if (b.length > 20000) return send(res, 413, { error: 'too-large' }); try { b = JSON.parse(b || '{}'); } catch { return send(res, 400, { error: 'json' }); } }
  b = b || {};
  const enquiry = String(b.enquiry || '');
  if (!ENQUIRY_ID.test(enquiry)) return send(res, 400, { error: 'enquiry' });

  const client = clientKey(req);
  const secret = config().sessionSecret;
  const store = deps.store || await getStore();
  const aws = deps.aws || await (await import('../_lib/aws.js')).clients();
  const { s3, bucket } = aws;

  if (b.action === 'session') {
    if (rateLimited('s:' + client)) return send(res, 429, { error: 'rate-limited' });
    const ip = String(req.headers['x-real-ip'] || req.headers['x-forwarded-for'] || '').split(',')[0].trim();
    const ts = await (deps.verifyTurnstile || verifyTurnstile)(b.turnstile, ip, undefined, enquiry);
    if (ts.result === 'fail') return send(res, 403, { error: 'captcha' });
    if (ts.result === 'unavailable' || ts.result === 'misconfigured') return send(res, 503, { error: 'captcha-unavailable' });
    const draft = await ensureDraft(store, enquiry, client);
    if (draft.status !== 'draft') return send(res, 409, { error: 'already-submitted' });
    return send(res, 200, { session: sessionToken(enquiry, client, secret), expires: SESSION_SECONDS });
  }

  if (!sessionValid(b.session, enquiry, client, secret)) return send(res, 401, { error: 'session' });
  const draft = await store.get('ENQ#' + enquiry, 'META');
  if (!draft || draft.status !== 'draft') return send(res, 409, { error: 'already-submitted' });
  const index = Number(b.index);
  if (!Number.isInteger(index) || index < 1 || index > MAX_FILES) return send(res, 400, { error: 'index' });
  const fk = fileKey(enquiry, index);

  if (b.action === 'start') {
    const size = Number(b.size);
    const bad = checkFile({ name: b.name, size, type: b.type });
    if (bad) return send(res, bad === 'size' ? 413 : 415, { error: bad });
    const existing = (await listFiles(store, enquiry)).filter((f) => f.status !== 'removed' && f.status !== 'rejected' && f.sk !== fk.sk);
    const setErr = checkSet([...existing, { name: b.name, size }]);
    if (setErr) return send(res, 413, { error: setErr });
    try { await store.add('QUOTA#' + client, 'DAY#' + new Date().toISOString().slice(0, 10), { bytes: size, files: 1 }, PER_IP_DAY); }
    catch (e) { if (e instanceof Conflict) return send(res, 429, { error: 'daily-limit' }); throw e; }
    const { ext } = safeName(b.name);
    const key = objectKey(enquiry, index, b.name);
    const { CreateMultipartUploadCommand } = await import('@aws-sdk/client-s3');
    const mp = await s3.send(new CreateMultipartUploadCommand({ Bucket: bucket, Key: key, ContentType: STORED_TYPE[ext],
      Metadata: { enquiry, index: String(index) }, Tagging: 'state=pending' }));
    const prior = await store.get(fk.pk, fk.sk);
    if (prior && !['removed', 'rejected'].includes(prior.status)) return send(res, 409, { error: 'index-used' });
    try {
      await (prior ? store.put.bind(store) : store.putNew.bind(store))({ ...fk, status: 'uploading', key, uploadId: mp.UploadId, name: String(b.name).slice(0, 200), ext, size,
        startedAt: new Date().toISOString(), expiresAt: Math.floor(Date.now() / 1000) + 86400 });
    } catch (e) { if (e instanceof Conflict) return send(res, 409, { error: 'index-used' }); throw e; }
    const urls = await signParts(s3, bucket, key, mp.UploadId, size, Array.from({ length: partCount(size) }, (_, i) => i + 1));
    return send(res, 200, { uploadId: mp.UploadId, key, partSize: PART_SIZE, urls });
  }

  const f = await store.get(fk.pk, fk.sk);
  if (!f) return send(res, 404, { error: 'file' });

  if (b.action === 'resume') {
    if (f.status !== 'uploading') return send(res, 409, { error: 'state:' + f.status });
    const { ListPartsCommand } = await import('@aws-sdk/client-s3');
    const lp = await s3.send(new ListPartsCommand({ Bucket: bucket, Key: f.key, UploadId: f.uploadId }));
    const done = (lp.Parts || []).map((p) => ({ n: p.PartNumber, etag: p.ETag, size: p.Size }));
    const have = new Set(done.map((p) => p.n));
    const missing = Array.from({ length: partCount(f.size) }, (_, i) => i + 1).filter((n) => !have.has(n));
    return send(res, 200, { done, urls: await signParts(s3, bucket, f.key, f.uploadId, f.size, missing) });
  }

  if (b.action === 'complete') {
    if (f.status !== 'uploading') return send(res, 200, { status: f.status });
    const parts = Array.isArray(b.parts) ? b.parts.map((p) => ({ PartNumber: Number(p.n), ETag: String(p.etag || '') })) : [];
    if (parts.length !== partCount(f.size)) return send(res, 400, { error: 'parts' });
    const { CompleteMultipartUploadCommand, HeadObjectCommand, DeleteObjectCommand, PutObjectTaggingCommand } = await import('@aws-sdk/client-s3');
    await s3.send(new CompleteMultipartUploadCommand({ Bucket: bucket, Key: f.key, UploadId: f.uploadId,
      MultipartUpload: { Parts: parts.sort((a, z) => a.PartNumber - z.PartNumber) } }));
    const head = await s3.send(new HeadObjectCommand({ Bucket: bucket, Key: f.key }));
    let verdict = Number(head.ContentLength) === f.size ? null : 'size-mismatch';
    if (!verdict) {
      const first = await readRange(s3, bucket, f.key, 'bytes=0-4095');
      const tail = (f.ext === 'docx' || f.ext === 'xlsx') ? await readRange(s3, bucket, f.key, `bytes=-${Math.min(65536, f.size)}`) : null;
      const c = checkContent(f.ext, first, tail);
      if (!c.ok) verdict = c.reason;
    }
    if (verdict) {
      await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: f.key }));
      await store.update(fk.pk, fk.sk, { status: 'rejected', reason: verdict, uploadId: undefined });
      return send(res, 422, { status: 'rejected', reason: verdict });
    }
    await s3.send(new PutObjectTaggingCommand({ Bucket: bucket, Key: f.key, Tagging: { TagSet: [{ Key: 'state', Value: 'uploaded' }] } }));
    await store.update(fk.pk, fk.sk, { status: 'uploaded', uploadedAt: new Date().toISOString(), uploadId: undefined, scan: 'pending' });
    return send(res, 200, { status: 'uploaded' });
  }

  if (b.action === 'remove') {
    const { AbortMultipartUploadCommand, DeleteObjectCommand } = await import('@aws-sdk/client-s3');
    if (f.uploadId) { try { await s3.send(new AbortMultipartUploadCommand({ Bucket: bucket, Key: f.key, UploadId: f.uploadId })); } catch { /* already gone */ } }
    else await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: f.key }));
    await store.update(fk.pk, fk.sk, { status: 'removed', uploadId: undefined });
    return send(res, 200, { status: 'removed' });
  }

  return send(res, 400, { error: 'action' });
}
