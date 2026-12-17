// Content checks after upload: the first bytes of a file must match its extension, and Office files must not carry macros.
// Malware scanning itself is done by Amazon GuardDuty; this check refuses disguised files before anything else sees them.
//
//   head: Buffer with the first 4 KB of the object.
//   tail: Buffer with the last 64 KB (only needed for DOCX and XLSX, to read the ZIP directory).
// Returns { ok: true } or { ok: false, reason }.

const ascii = (b, start, end) => b.subarray(start, end).toString('latin1');
const startsWith = (b, bytes) => bytes.every((x, i) => b[i] === x);

function isoBrand(head) {
  // ISO base media (MP4, MOV, HEIC): bytes 4..8 are 'ftyp', followed by the major brand.
  if (head.length < 12 || ascii(head, 4, 8) !== 'ftyp') return null;
  return ascii(head, 8, 12);
}

// Reads the names in a ZIP central directory found in `tail`. Enough for DOCX/XLSX, whose directory is small.
export function zipNames(tail) {
  const sig = 0x06054b50;
  let eocd = -1;
  for (let i = tail.length - 22; i >= Math.max(0, tail.length - 65557); i--) {
    if (tail.readUInt32LE(i) === sig) { eocd = i; break; }
  }
  if (eocd < 0) return null;
  const size = tail.readUInt32LE(eocd + 12);
  const start = eocd - size;
  if (start < 0) return null;                       // directory larger than the tail we read
  const names = [];
  let p = start;
  while (p + 46 <= eocd && tail.readUInt32LE(p) === 0x02014b50) {
    const n = tail.readUInt16LE(p + 28), x = tail.readUInt16LE(p + 30), c = tail.readUInt16LE(p + 32);
    names.push(tail.subarray(p + 46, p + 46 + n).toString('utf8'));
    p += 46 + n + x + c;
  }
  return names;
}

export function checkContent(ext, head, tail) {
  if (!head || !head.length) return { ok: false, reason: 'empty' };
  // Executables, scripts and archives are never accepted, whatever their name says.
  if (startsWith(head, [0x4d, 0x5a]) || startsWith(head, [0x7f, 0x45, 0x4c, 0x46]) || ascii(head, 0, 2) === '#!') return { ok: false, reason: 'executable' };
  switch (ext) {
    case 'pdf':
      return ascii(head, 0, 1024).includes('%PDF-') ? { ok: true } : { ok: false, reason: 'signature' };
    case 'png':
      return startsWith(head, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]) ? { ok: true } : { ok: false, reason: 'signature' };
    case 'jpg': case 'jpeg':
      return startsWith(head, [0xff, 0xd8, 0xff]) ? { ok: true } : { ok: false, reason: 'signature' };
    case 'heic': case 'heif': {
      const b = isoBrand(head);
      return b && /^(heic|heix|heim|heis|hevc|hevx|mif1|msf1|avif)$/.test(b) ? { ok: true } : { ok: false, reason: 'signature' };
    }
    case 'mp4': case 'mov': {
      const b = isoBrand(head);
      if (b) return { ok: true };
      const atom = ascii(head, 4, 8);                 // older QuickTime files start with other atoms
      return ['moov', 'mdat', 'wide', 'free', 'skip', 'pnot'].includes(atom) ? { ok: true } : { ok: false, reason: 'signature' };
    }
    case 'dwg':
      return /^AC10\d\d$/.test(ascii(head, 0, 6)) || /^AC1\.[0-9]/.test(ascii(head, 0, 5)) ? { ok: true } : { ok: false, reason: 'signature' };
    case 'dxf': {
      if (ascii(head, 0, 22) === 'AutoCAD Binary DXF\r\n\x1a\0'.slice(0, 22)) return { ok: true };
      const t = ascii(head, 0, 512).replace(/^\uFEFF/, '');
      if (head.includes(0)) return { ok: false, reason: 'signature' };
      return /^\s*(0\s*\r?\n\s*SECTION|999\s*\r?\n)/.test(t) ? { ok: true } : { ok: false, reason: 'signature' };
    }
    case 'csv': {
      if (head.includes(0)) return { ok: false, reason: 'binary' };
      return { ok: true };
    }
    case 'docx': case 'xlsx': {
      if (!startsWith(head, [0x50, 0x4b, 0x03, 0x04])) return { ok: false, reason: 'signature' };
      const names = tail ? zipNames(tail) : null;
      if (!names) return { ok: false, reason: 'unreadable' };
      if (names.some((n) => /vbaProject\.bin$/i.test(n) || /\.(exe|dll|js|vbs|bat|cmd|ps1|scr)$/i.test(n))) return { ok: false, reason: 'macro' };
      const part = ext === 'docx' ? 'word/' : 'xl/';
      return names.some((n) => n.startsWith(part)) ? { ok: true } : { ok: false, reason: 'signature' };
    }
    default:
      return { ok: false, reason: 'type' };
  }
}
