// Shared rules for enquiry uploads (Task 010-B). Keep in step with the estimate page (_source/estimate.js).
// Storage: a PRIVATE Amazon S3 bucket in ca-central-1, reached only with short-lived credentials (Vercel OIDC).
// Nothing here is secret; bucket, table and role come from environment variables.

const MB = 1024 * 1024;
export const GB = 1024 * MB;

// Approved by the CEO on 17 Dec 2026 (in principle): 25 files and 1 GB per enquiry.
export const MAX_FILES = 25;
export const MAX_TOTAL = 1 * GB;
export const MAX_VIDEOS = 3;
export const PER_IP_DAY = { bytes: 2 * GB, files: 60 };
export const PART_SIZE = 16 * MB;            // multipart part size; 1 GB = 64 parts
export const LINK_SECONDS = 10 * 60;         // every signed upload link expires after 10 minutes
export const SESSION_SECONDS = 2 * 60 * 60;  // an upload session lasts at most 2 hours

// Per-type limits (CEO proposal of 17 Dec 2026, validated in the Task 010 completion report).
// mime: values browsers send for the type; '' and application/octet-stream are accepted where browsers often send them,
// because every file is checked again by its first bytes after upload (api/_lib/filecheck.js).
export const TYPES = {
  pdf:  { group: 'drawing',  max: 250 * MB, mime: ['application/pdf', '', 'application/octet-stream'] },
  dwg:  { group: 'drawing',  max: 100 * MB, mime: ['image/vnd.dwg', 'image/x-dwg', 'application/acad', 'application/dwg', 'application/x-dwg', '', 'application/octet-stream'] },
  dxf:  { group: 'drawing',  max: 100 * MB, mime: ['image/vnd.dxf', 'application/dxf', 'application/x-dxf', 'text/plain', '', 'application/octet-stream'] },
  jpg:  { group: 'photo',    max: 30 * MB,  mime: ['image/jpeg', 'image/jpg', ''] },
  jpeg: { group: 'photo',    max: 30 * MB,  mime: ['image/jpeg', 'image/jpg', ''] },
  png:  { group: 'photo',    max: 30 * MB,  mime: ['image/png', ''] },
  heic: { group: 'photo',    max: 30 * MB,  mime: ['image/heic', 'image/heif', ''] },
  heif: { group: 'photo',    max: 30 * MB,  mime: ['image/heic', 'image/heif', ''] },
  mp4:  { group: 'video',    max: 500 * MB, mime: ['video/mp4', ''] },
  mov:  { group: 'video',    max: 500 * MB, mime: ['video/quicktime', 'video/mp4', ''] },
  docx: { group: 'document', max: 30 * MB,  mime: ['application/vnd.openxmlformats-officedocument.wordprocessingml.document', '', 'application/octet-stream'] },
  xlsx: { group: 'document', max: 30 * MB,  mime: ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', '', 'application/octet-stream'] },
  csv:  { group: 'document', max: 30 * MB,  mime: ['text/csv', 'application/vnd.ms-excel', 'text/plain', ''] },
};
// The content type each file is stored with, whatever the browser sent.
export const STORED_TYPE = {
  pdf: 'application/pdf', dwg: 'image/vnd.dwg', dxf: 'image/vnd.dxf', jpg: 'image/jpeg', jpeg: 'image/jpeg', png: 'image/png',
  heic: 'image/heic', heif: 'image/heif', mp4: 'video/mp4', mov: 'video/quicktime',
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', csv: 'text/csv',
};

export const ENQUIRY_ID = /^RD-\d{6}-[A-Z2-9]{5}$/;
export const KEY = /^(pending|preview)\/RD-\d{6}-[A-Z2-9]{5}\/\d{2}-[A-Za-z0-9._-]{1,80}$/;
// Folder per environment: Preview writes only under preview/, production only under pending/ (separate IAM roles).
export const keyPrefix = () => (String(process.env.RD_S3_PREFIX || '').trim() === 'preview' ? 'preview' : 'pending');

const env = (k) => String(process.env[k] || '').trim();
export const config = () => ({
  bucket: env('RD_S3_BUCKET'), table: env('RD_DDB_TABLE'), roleArn: env('AWS_ROLE_ARN'),
  region: env('RD_AWS_REGION') || 'ca-central-1', /* AWS_REGION is reserved on Vercel */ sessionSecret: env('RD_UPLOAD_SESSION_SECRET'),
});

// Uploads stay OFF unless the owner has set every variable below on the Vercel environment in question.
export function enabled() {
  const c = config();
  return env('RD_UPLOADS_ENABLED').toLowerCase() === 'true' && !!(c.bucket && c.table && c.roleArn && c.sessionSecret.length >= 32);
}

// Only pages on our own domains may ask for upload links.
export function allowedOrigin(origin) {
  if (!origin) return false;
  try {
    const h = new URL(origin).hostname;
    const extra = env('RD_ALLOWED_HOSTS').split(',').map((s) => s.trim()).filter(Boolean);
    return h === 'ricartidrywall.ca' || h === 'www.ricartidrywall.ca' || /^ricarti-drywall-website-[a-z0-9-]+\.vercel\.app$/.test(h) || extra.includes(h);
  } catch { return false; }
}

export function safeName(name) {
  const base = String(name || 'file').normalize('NFKD').replace(/[\u0300-\u036f]/g, '');
  const m = /\.([a-z0-9]+)$/i.exec(base);
  const ext = m ? m[1].toLowerCase() : '';
  const stem = base.replace(/\.[^.]*$/, '').replace(/[^A-Za-z0-9._-]+/g, '-').replace(/^[-.]+|[-.]+$/g, '').slice(0, 60) || 'file';
  return { ext, file: stem + (ext ? '.' + ext : '') };
}

// Checks one file against its type rules. Returns null when allowed, or an error code.
export function checkFile({ name, size, type }) {
  const { ext } = safeName(name);
  const rule = TYPES[ext];
  if (!rule) return 'type';
  if (type !== undefined && type !== null && !rule.mime.includes(String(type).toLowerCase())) return 'type';
  const n = Number(size);
  if (!Number.isInteger(n) || n < 1) return 'size';
  if (n > rule.max) return 'size';
  return null;
}

// Checks a whole enquiry's list of files (already-accepted files plus the new one).
export function checkSet(files) {
  if (files.length > MAX_FILES) return 'count';
  const total = files.reduce((a, f) => a + Number(f.size || 0), 0);
  if (total > MAX_TOTAL) return 'total';
  const videos = files.filter((f) => (TYPES[safeName(f.name).ext] || {}).group === 'video').length;
  if (videos > MAX_VIDEOS) return 'videos';
  return null;
}

export function objectKey(enquiry, index, name) {
  return `${keyPrefix()}/${enquiry}/${String(index).padStart(2, '0')}-${safeName(name).file}`;
}

// Parts needed for a file of `size` bytes.
export const partCount = (size) => Math.max(1, Math.ceil(Number(size) / PART_SIZE));
