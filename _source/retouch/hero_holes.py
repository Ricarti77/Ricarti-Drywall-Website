"""Hero (P04_IMG_3804, Mississauga Heights) — remove ceiling electrical/pot-light openings only.
Method: for each opening, a mask is built from the opening's own pixels (local darkness), then filled with real
texture from a clean spot on the same surface (offset along that surface) using Poisson (seamless) blending so
light, shading and grain match. No generative fill; all other pixels untouched."""
import cv2, numpy as np
SRC = 'P04_IMG_3804_ORIGINAL.jpg'
im = cv2.imread(SRC); out = im.copy()
g = cv2.cvtColor(im, cv2.COLOR_BGR2GRAY).astype(np.int16)
bg = cv2.medianBlur(g.astype(np.uint8), 101).astype(np.int16)
H, W = g.shape
# name, roi(x0,y0,x1,y1), darkness threshold, dilate px, donor offset (dx,dy)
HOLES = [
 ('A_round',   (990, 1060, 1300, 1355), 22, 26, (320, 0)),
 ('C_potL',    (410, 2312, 570, 2410), 24, 15, (150, -95)),
 ('D_potR',    (2620, 2290, 2830, 2422), 20, 19, (210, 40)),
 ('E_farL',    (245, 2665, 355, 2727), 24, 11, (95, -40)),
 ('F_centre',  (1575, 2805, 1673, 2857), 30, 11, (95, 0)),
 ('G1',        (170, 2835, 247, 2872), 22, 10, (80, 18)),
 ('G2',        (795, 2986, 852, 3017), 22, 10, (80, 18)),
 ('G3',        (1272, 3102, 1322, 3128), 22, 10, (80, 12)),
 ('G4',        (2025, 3176, 2098, 3206), 16, 15, (80, -3)),
 ('W_box',     (936, 3976, 1018, 4034), 22, 16, (110, 0)),   # electrical box, lower left wall (owner request 9 Dec)
 ('G5',        (2622, 3146, 2702, 3174), 22, 10, (80, -3)),
]
def roi_mask(x0, y0, x1, y1, thr, dil):
    m = np.zeros((H, W), np.uint8)
    d = (bg[y0:y1, x0:x1] - g[y0:y1, x0:x1]) > thr
    d = d.astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(d)
    if n > 1:
        k = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
        d = (lab == k).astype(np.uint8)
    cnts, _ = cv2.findContours(d, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    d = np.zeros_like(d); cv2.drawContours(d, cnts, -1, 1, -1)
    d = cv2.dilate(d, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * dil + 1, 2 * dil + 1)))
    m[y0:y1, x0:x1] = d
    return m

def best_offset(m, off, search=40, step=2):
    # choose the donor offset whose surroundings best match the ring around the opening (aligns lines and shading)
    ring = cv2.dilate(m, np.ones((41, 41), np.uint8)) - cv2.dilate(m, np.ones((5, 5), np.uint8))
    ys, xs = np.nonzero(ring)
    base = g.astype(np.float32)
    best = None
    for ddy in range(-search, search + 1, step):
        for ddx in range(-search, search + 1, step):
            dx, dy = off[0] + ddx, off[1] + ddy
            yy, xx = ys + dy, xs + dx
            ok = (yy >= 0) & (yy < H) & (xx >= 0) & (xx < W)
            if ok.mean() < 0.99: continue
            a = base[ys[ok], xs[ok]]; b = base[yy[ok], xx[ok]]
            a = a - a.mean(); b = b - b.mean()          # Poisson fixes the mean; compare structure only
            e = float(((a - b) ** 2).mean())
            if best is None or e < best[0]: best = (e, dx, dy)
    return best[1], best[2]

def fill(m, off):
    global out
    dx, dy = best_offset(m, off)
    shifted = cv2.warpAffine(out, np.float32([[1, 0, -dx], [0, 1, -dy]]), (W, H), borderMode=cv2.BORDER_REFLECT)
    ys, xs = np.nonzero(m)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    pad = 6
    x0, y0, x1, y1 = max(x0 - pad, 1), max(y0 - pad, 1), min(x1 + pad, W - 2), min(y1 + pad, H - 2)
    sub_src = shifted[y0:y1 + 1, x0:x1 + 1]
    sub_m = (m[y0:y1 + 1, x0:x1 + 1] * 255).astype(np.uint8)
    sub_m[0, :] = sub_m[-1, :] = 0; sub_m[:, 0] = sub_m[:, -1] = 0
    centre = ((x0 + x1 + 1) // 2, (y0 + y1 + 1) // 2)
    out = cv2.seamlessClone(sub_src, out, sub_m, centre, cv2.NORMAL_CLONE)

masks = {}
for name, roi, thr, dil, off in HOLES:
    m = roi_mask(*roi, thr, dil); masks[name] = m; fill(m, off)

# Top-right: torn opening with paper fuzz and a cable mark below it (hand-drawn polygon, crop origin 2250,0)
poly = np.array([(2230,110),(2260,100),(2330,190),(2400,80),(2440,80),(2520,220),(2590,290),(2600,360),(2510,420),(2490,515),(2420,518),(2330,475),(2288,440),(2282,380),(2298,330),(2262,252),(2228,172)], np.int32)
mt = np.zeros((H, W), np.uint8); cv2.fillPoly(mt, [poly], 1); masks['B_top'] = mt
dark = roi_mask(2280, 50, 2620, 530, 22, 0)          # the opening's own dark pixels (incl. its shadowed edge)
mt = np.maximum(mt, dark)
mt = cv2.dilate(mt, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 41)))
fill(mt, (326, 525))

cv2.imwrite('P04_IMG_3804_RETOUCHED.jpg', out, [cv2.IMWRITE_JPEG_QUALITY, 97])
allm = sum(masks.values()).clip(0, 1)
print('pixels changed: %.3f%% of image' % (100 * allm.mean()))
np.save('masks.npy', allm)
