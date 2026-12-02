"""Elderwood cover: reframe + floor clean-up (debris specks and the loose lump only) + tonal grade.
The drywall, arch, window and walls are not altered."""
import cv2, numpy as np
im = cv2.imread('/home/claude/lib/full/P01_IMG_6894.jpg'); H, W = im.shape[:2]
top = int(.17 * H); h = int(W * 1.25); im = im[top:top + h].copy(); H = im.shape[0]
# floor mask: below the wall/floor line (~ y 0.645 of the full frame), inside the frame
fy = int(.645 * 5712) - top + 25
lab = cv2.cvtColor(im, cv2.COLOR_BGR2LAB); L = lab[..., 0].astype(np.float32)
bg = cv2.medianBlur(lab[..., 0], 61).astype(np.float32)
spots = ((L - bg) > 14).astype(np.uint8)
spots[:fy] = 0
# keep the arch returns untouched (left/right white edges)
spots[:, :int(.075 * W)] = 0; spots[:, int(.93 * W):] = 0
# the loose lump on the floor (from the review frame: ~ x .51, y .675 of full)
cx, cy = int(.51 * W), int(.677 * 5712) - top
cv2.ellipse(spots, (cx, cy), (150, 95), 0, 0, 360, 1, -1)
spots = cv2.dilate(spots, np.ones((9, 9), np.uint8))
clean = cv2.inpaint(im, spots * 255, 9, cv2.INPAINT_TELEA)
# soften remaining floor blotches: gentle smoothing of the floor only, blended in
floor = cv2.bilateralFilter(clean, 15, 40, 25)
m = np.zeros((H, W), np.float32); m[fy + 40:] = 1; m = cv2.GaussianBlur(m, (0, 0), 30)[..., None]
clean = (clean * (1 - .55 * m) + floor * .55 * m).astype(np.uint8)
# tonal grade: lift exposure, neutral-warm whites, gentle contrast, light vignette
f = clean.astype(np.float32) / 255
f = np.clip(f * 1.08 + .015, 0, 1)
f[..., 2] *= 1.025; f[..., 0] *= .985          # BGR: slightly warmer
f = .5 + (f - .5) * 1.07                         # contrast
yy, xx = np.mgrid[0:H, 0:W]; r = np.sqrt(((xx - W / 2) / W) ** 2 + ((yy - H * .45) / H) ** 2)
f *= (1 - .18 * np.clip(r - .25, 0, 1))[..., None]
out = np.clip(f * 255, 0, 255).astype(np.uint8)
cv2.imwrite('elderwood_cover.jpg', out, [cv2.IMWRITE_JPEG_QUALITY, 92])
o = cv2.resize(np.hstack([cv2.resize(im, (500, 625)), cv2.resize(out, (500, 625))]), (1000, 625)); cv2.imwrite('/tmp/ecmp.jpg', o)
