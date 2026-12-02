"""Minimal HEIC (iPhone) -> JPEG converter: parses HEIF boxes, decodes HEVC tiles with ffmpeg, stitches grid.
Usage: python3 heic2jpg.py in.heic out.jpg [max_side]
Only for reviewing/derivatives; originals are never modified. No metadata (GPS) is copied."""
import struct, sys, subprocess, tempfile, os, io
from PIL import Image

def boxes(buf, off, end):
    while off < end:
        size, typ = struct.unpack('>I4s', buf[off:off+8]); hdr = 8
        if size == 1: size = struct.unpack('>Q', buf[off+8:off+16])[0]; hdr = 16
        elif size == 0: size = end - off
        yield typ.decode('latin1'), off, off + hdr, off + size
        off += size

def full(buf, p):
    return buf[p], int.from_bytes(buf[p+1:p+4], 'big'), p + 4

def parse(path):
    b = open(path, 'rb').read()
    meta = next((s, e) for t, o, s, e in boxes(b, 0, len(b)) if t == 'meta')
    ms = meta[0] + 4
    items, locs, props, assoc, refs, primary = {}, {}, [], {}, {}, None
    global idat; idat = [0]
    for t, o, s, e in boxes(b, ms, meta[1]):
        if t == 'pitm':
            v, f, p = full(b, s); primary = struct.unpack('>H', b[p:p+2])[0] if v == 0 else struct.unpack('>I', b[p:p+4])[0]
        elif t == 'iinf':
            v, f, p = full(b, s); n = struct.unpack('>H' if v == 0 else '>I', b[p:p+(2 if v == 0 else 4)])[0]; p += 2 if v == 0 else 4
            for tt, oo, ss, ee in boxes(b, p, e):
                vv, ff, q = full(b, ss)
                iid = struct.unpack('>H', b[q:q+2])[0] if vv < 3 else struct.unpack('>I', b[q:q+4])[0]
                q += 2 if vv < 3 else 4; q += 2
                items[iid] = b[q:q+4].decode('latin1')
        elif t == 'iloc':
            v, f, p = full(b, s)
            a, c = b[p], b[p+1]; p += 2
            osz, lsz, bsz = a >> 4, a & 15, c >> 4; isz = c & 15 if v in (1, 2) else 0
            n = struct.unpack('>H', b[p:p+2])[0] if v < 2 else struct.unpack('>I', b[p:p+4])[0]; p += 2 if v < 2 else 4
            rd = lambda p, sz: (int.from_bytes(b[p:p+sz], 'big') if sz else 0, p + sz)
            for _ in range(n):
                iid, p = rd(p, 2 if v < 2 else 4)
                cm = 0
                if v in (1, 2): cm = b[p+1] & 15; p += 2
                p += 2
                base, p = rd(p, bsz)
                ec = struct.unpack('>H', b[p:p+2])[0]; p += 2
                ex = []
                for _ in range(ec):
                    if isz: _, p = rd(p, isz)
                    eo, p = rd(p, osz); el, p = rd(p, lsz); ex.append((base + eo, el, cm))
                locs[iid] = ex
        elif t == 'iprp':
            for tt, oo, ss, ee in boxes(b, s, e):
                if tt == 'ipco':
                    for t3, o3, s3, e3 in boxes(b, ss, ee): props.append((t3, s3, e3))
                elif tt == 'ipma':
                    v, f, p = full(b, ss); n = struct.unpack('>I', b[p:p+4])[0]; p += 4
                    for _ in range(n):
                        iid = struct.unpack('>H', b[p:p+2])[0] if v < 1 else struct.unpack('>I', b[p:p+4])[0]; p += 2 if v < 1 else 4
                        k = b[p]; p += 1; lst = []
                        for _ in range(k):
                            if f & 1: x = struct.unpack('>H', b[p:p+2])[0] & 0x7fff; p += 2
                            else: x = b[p] & 0x7f; p += 1
                            lst.append(x)
                        assoc[iid] = lst
        elif t == 'idat':
            idat[0] = s
        elif t == 'iref':
            v, f, p = full(b, s)
            for tt, oo, ss, ee in boxes(b, p, e):
                q = ss; fid = struct.unpack('>H', b[q:q+2])[0]; q += 2; n = struct.unpack('>H', b[q:q+2])[0]; q += 2
                refs.setdefault(tt, {})[fid] = [struct.unpack('>H', b[q+2*i:q+2*i+2])[0] for i in range(n)]
    return b, items, locs, props, assoc, refs, primary

def item_data(b, locs, iid): return b''.join(b[(idat[0] if c == 1 else 0) + o:(idat[0] if c == 1 else 0) + o + l] for o, l, c in locs[iid])

def hvcc_nals(b, s, e):
    p = s + 22; n = b[p]; p += 1; out = []
    for _ in range(n):
        p += 1; cnt = struct.unpack('>H', b[p:p+2])[0]; p += 2
        for _ in range(cnt):
            l = struct.unpack('>H', b[p:p+2])[0]; p += 2; out.append(b[p:p+l]); p += l
    return out

def annexb(data):
    out, p = [], 0
    while p + 4 <= len(data):
        l = struct.unpack('>I', data[p:p+4])[0]; p += 4; out.append(b'\0\0\0\1' + data[p:p+l]); p += l
    return b''.join(out)

def convert(src, dst, maxside=None):
    b, items, locs, props, assoc, refs, primary = parse(src)
    def prop(iid, typ):
        for x in assoc.get(iid, []):
            if x and props[x-1][0] == typ: return props[x-1]
    rot = prop(primary, 'irot'); imir = prop(primary, 'imir')
    if items[primary] == 'grid':
        g = item_data(b, locs, primary); flags = g[1]; rows, cols = g[2] + 1, g[3] + 1
        fmt = '>I' if flags & 1 else '>H'; sz = 4 if flags & 1 else 2
        W = struct.unpack(fmt, g[4:4+sz])[0]; H = struct.unpack(fmt, g[4+sz:4+2*sz])[0]
        tiles = refs['dimg'][primary]
    else:
        rows = cols = 1; tiles = [primary]; W = H = None
    hv = prop(tiles[0], 'hvcC'); hdr = b''.join(b'\0\0\0\1' + n for n in hvcc_nals(b, hv[1], hv[2]))
    stream = b''.join(hdr + annexb(item_data(b, locs, t)) for t in tiles)
    with tempfile.TemporaryDirectory() as d:
        open(d + '/s.hevc', 'wb').write(stream)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'hevc', '-i', d + '/s.hevc', '-vsync', '0', d + '/t%04d.png'], check=True)
        fr = sorted(f for f in os.listdir(d) if f.endswith('.png'))
        t0 = Image.open(os.path.join(d, fr[0])); tw, th = t0.size
        img = Image.new('RGB', (tw * cols, th * rows))
        for i, f in enumerate(fr[:rows * cols]):
            img.paste(Image.open(os.path.join(d, f)).convert('RGB'), ((i % cols) * tw, (i // cols) * th))
    if W: img = img.crop((0, 0, W, H))
    if rot:
        a = b[rot[1]] & 3
        if a: img = img.rotate(90 * a, expand=True)
    if imir:
        img = img.transpose(Image.FLIP_TOP_BOTTOM if (b[imir[1]] & 1) == 0 else Image.FLIP_LEFT_RIGHT)
    if maxside: img.thumbnail((maxside, maxside), Image.LANCZOS)
    img.save(dst, quality=92)
    return img.size

if __name__ == '__main__':
    print(convert(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else None))
