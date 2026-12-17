// Test helpers: fake request/response, a fake S3 bucket and a tiny ZIP builder. No network, no AWS account needed.
import { S3Client } from '@aws-sdk/client-s3';

export function req(body, headers = {}) {
  return { method: 'POST', body, headers: { origin: 'https://ricartidrywall.ca', 'content-type': 'application/json', 'x-forwarded-for': '203.0.113.7', ...headers } };
}
export function res() {
  const r = { code: 0, body: null, headers: {} };
  r.status = (c) => { r.code = c; return r; };
  r.json = (b) => { r.body = b; return r; };
  r.setHeader = (k, v) => { r.headers[k] = v; };
  return r;
}

// In-memory S3: multipart uploads, objects, ranges, tags, deletes. Presigning uses the real SDK with dummy credentials.
export function fakeS3() {
  const s3 = new S3Client({ region: 'ca-central-1', credentials: { accessKeyId: 'AKIDTEST', secretAccessKey: 'test' } });
  const objects = new Map(), uploads = new Map(); let n = 0;
  s3.send = async (cmd) => {
    const i = cmd.input, name = cmd.constructor.name;
    switch (name) {
      case 'CreateMultipartUploadCommand': { const id = 'up' + (++n); uploads.set(id, { key: i.Key, parts: new Map() }); return { UploadId: id }; }
      case 'ListPartsCommand': return { Parts: [...uploads.get(i.UploadId).parts.entries()].map(([PartNumber, b]) => ({ PartNumber, ETag: '"e' + PartNumber + '"', Size: b.length })) };
      case 'CompleteMultipartUploadCommand': {
        const u = uploads.get(i.UploadId);
        const body = Buffer.concat(i.MultipartUpload.Parts.map((p) => u.parts.get(p.PartNumber)));
        objects.set(i.Key, { body, tags: [] }); uploads.delete(i.UploadId); return {};
      }
      case 'AbortMultipartUploadCommand': uploads.delete(i.UploadId); return {};
      case 'HeadObjectCommand': return { ContentLength: objects.get(i.Key).body.length };
      case 'GetObjectCommand': {
        const b = objects.get(i.Key).body; let out = b;
        const m = /^bytes=(\d*)-(\d*)$/.exec(i.Range || '');
        if (m) out = m[1] === '' ? b.subarray(Math.max(0, b.length - Number(m[2]))) : b.subarray(Number(m[1]), m[2] === '' ? b.length : Number(m[2]) + 1);
        return { Body: { transformToByteArray: async () => new Uint8Array(out) } };
      }
      case 'PutObjectTaggingCommand': objects.get(i.Key).tags = i.Tagging.TagSet; return {};
      case 'GetObjectTaggingCommand': return { TagSet: objects.get(i.Key).tags || [] };
      case 'DeleteObjectCommand': objects.delete(i.Key); return {};
      default: throw new Error('fake s3: ' + name);
    }
  };
  // What the browser would do with a signed part link.
  s3.putPart = (uploadId, partNumber, buf) => uploads.get(uploadId).parts.set(partNumber, buf);
  return { s3, objects, uploads };
}

// Minimal ZIP with the given entry names (central directory + end record), enough for the macro check.
export function zipWith(names) {
  const local = Buffer.from([0x50, 0x4b, 0x03, 0x04, ...Array(26).fill(0)]);
  const cd = Buffer.concat(names.map((nm) => {
    const name = Buffer.from(nm); const h = Buffer.alloc(46);
    h.writeUInt32LE(0x02014b50, 0); h.writeUInt16LE(name.length, 28); return Buffer.concat([h, name]);
  }));
  const eocd = Buffer.alloc(22); eocd.writeUInt32LE(0x06054b50, 0); eocd.writeUInt16LE(names.length, 8); eocd.writeUInt16LE(names.length, 10);
  eocd.writeUInt32LE(cd.length, 12); eocd.writeUInt32LE(local.length, 16);
  return Buffer.concat([local, cd, eocd]);
}
