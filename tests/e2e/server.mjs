// Local end-to-end harness: real estimate page + real /api/uploads handlers, in-memory store, fake S3 behind presigned URLs.
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const ROOT = new URL('../..', import.meta.url).pathname.replace(/\/$/, '');
Object.assign(process.env, { RD_UPLOADS_ENABLED: 'true', RD_S3_BUCKET: 'test-bucket', RD_DDB_TABLE: 't', AWS_ROLE_ARN: 'arn:aws:iam::1:role/x',
  RD_UPLOAD_SESSION_SECRET: 'x'.repeat(40), RD_ALLOWED_HOSTS: '127.0.0.1' });
const { S3Client } = await import(ROOT + '/node_modules/@aws-sdk/client-s3/dist-cjs/index.js');
const sign = (await import(ROOT + '/api/uploads/sign.js')).default;
const config = (await import(ROOT + '/api/uploads/config.js')).default;
const { memoryStore } = await import(ROOT + '/api/_lib/store.js');
const store = memoryStore();
const s3 = new S3Client({ region: 'ca-central-1', endpoint: 'http://127.0.0.1:8787/s3', forcePathStyle: true, credentials: { accessKeyId: 'AKIDTEST', secretAccessKey: 'test' } });
const objects = new Map(), uploads = new Map(); let n = 0, failOnce = new Set(['2']);
export const log = [];
s3.send = async (cmd) => { const i = cmd.input, nm = cmd.constructor.name; log.push(nm);
  switch (nm) {
    case 'CreateMultipartUploadCommand': { const id = 'up' + (++n); uploads.set(id, { key: i.Key, parts: new Map() }); return { UploadId: id }; }
    case 'ListPartsCommand': return { Parts: [...uploads.get(i.UploadId).parts.entries()].map(([PartNumber, b]) => ({ PartNumber, ETag: '"e' + PartNumber + '"', Size: b.length })) };
    case 'CompleteMultipartUploadCommand': { const u = uploads.get(i.UploadId);
      for (const p of i.MultipartUpload.Parts) if (p.ETag !== '"e' + p.PartNumber + '"') throw new Error('bad etag ' + p.ETag);
      objects.set(i.Key, Buffer.concat(i.MultipartUpload.Parts.map((p) => u.parts.get(p.PartNumber)))); uploads.delete(i.UploadId); return {}; }
    case 'AbortMultipartUploadCommand': uploads.delete(i.UploadId); return {};
    case 'HeadObjectCommand': return { ContentLength: objects.get(i.Key).length };
    case 'GetObjectCommand': { const b = objects.get(i.Key); const m = /^bytes=(\d*)-(\d*)$/.exec(i.Range || ''); let o = b;
      if (m) o = m[1] === '' ? b.subarray(Math.max(0, b.length - Number(m[2]))) : b.subarray(Number(m[1]), m[2] === '' ? b.length : Number(m[2]) + 1);
      return { Body: { transformToByteArray: async () => new Uint8Array(o) } }; }
    case 'DeleteObjectCommand': objects.delete(i.Key); return {};
    default: throw new Error('fake s3 ' + nm);
  } };
const enquiries = [];
const body = (req) => new Promise((r) => { const c = []; req.on('data', (d) => c.push(d)); req.on('end', () => r(Buffer.concat(c))); });
const fake = () => { const r = { code: 200, h: {}, b: null }; r.status = (c) => (r.code = c, r); r.json = (b) => (r.b = b, r); r.setHeader = (k, v) => (r.h[k] = v); return r; };
http.createServer(async (req, res) => {
  const u = new URL(req.url, 'http://127.0.0.1:8787');
  try {
    if (u.pathname.startsWith('/s3/')) {                      // presigned UploadPart
      const pn = u.searchParams.get('partNumber'), id = u.searchParams.get('uploadId'), buf = await body(req);
      if (failOnce.has(pn)) { failOnce.delete(pn); res.writeHead(500); return res.end('injected failure'); }
      if (Number(req.headers['content-length']) !== buf.length) { res.writeHead(400); return res.end('len'); }
      uploads.get(id).parts.set(Number(pn), buf); res.writeHead(200, { ETag: '"e' + pn + '"' }); return res.end();
    }
    if (u.pathname === '/api/uploads/config') { const r = fake(); req.method = 'GET'; config(req, r); res.writeHead(r.code, { 'content-type': 'application/json' }); return res.end(JSON.stringify(r.b)); }
    if (u.pathname === '/api/uploads/sign') { const b = JSON.parse((await body(req)).toString() || '{}'); const r = fake();
      await sign({ method: 'POST', body: b, headers: { ...req.headers, origin: 'http://127.0.0.1', 'x-forwarded-for': '203.0.113.9' } }, r,
        { store, aws: { s3, bucket: 'test-bucket' }, verifyTurnstile: async () => ({ result: 'ok' }) });
      log.push('sign:' + b.action + ':' + r.code); res.writeHead(r.code, { 'content-type': 'application/json' }); return res.end(JSON.stringify(r.b)); }
    if (u.pathname === '/api/enquiry') { const b = JSON.parse((await body(req)).toString()); enquiries.push(b); res.writeHead(200, { 'content-type': 'application/json' }); return res.end(JSON.stringify({ status: 'accepted' })); }
    if (u.pathname === '/__state') { res.writeHead(200, { 'content-type': 'application/json' }); return res.end(JSON.stringify({ log, enquiries, objects: [...objects].map(([k, v]) => [k, v.length]) })); }
    let p = path.join(ROOT, decodeURIComponent(u.pathname)); if (fs.existsSync(p) && fs.statSync(p).isDirectory()) p = path.join(p, 'index.html');
    if (!fs.existsSync(p)) { res.writeHead(404); return res.end(); }
    const ext = path.extname(p); res.writeHead(200, { 'content-type': { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.png': 'image/png', '.jpg': 'image/jpeg', '.woff2': 'font/woff2' }[ext] || 'application/octet-stream' });
    fs.createReadStream(p).pipe(res);
  } catch (e) { console.error(e); res.writeHead(500); res.end(String(e)); }
}).listen(8787, () => console.log('ready'));
