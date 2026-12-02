"""Kingsway Crescent feature photo: remove broom, floor cable and air mover (clone + inpaint); light grade.
Walls, joints and windows are not altered."""
import cv2, numpy as np, sys
sys.path.insert(0, '/home/claude/lib'); from pick import full
src = cv2.imread(full('P02_IMG_6720')); W, H = src.shape[1], src.shape[0]
h = int(W * 9 / 16); t = int(min(max(.55 * H - h / 2, 0), H - h)); im = src[t:t + h].copy()
im = cv2.resize(im, (2160, 1215), interpolation=cv2.INTER_AREA)
S = 2  # preview (1080 wide) -> 2160
hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV)
# 1 broom: yellow/orange pole at left
broom = ((hsv[..., 0] > 8) & (hsv[..., 0] < 35) & (hsv[..., 1] > 70)).astype(np.uint8)
broom[:, 150 * S:] = 0; broom[:330 * S] = 0
broom = cv2.dilate(broom, np.ones((15, 15), np.uint8))
cv2.circle(broom, (26 * S, 372 * S), 12 * S, 1, -1)  # dark cap
# 2 fan: clone wall/floor strip from the left, Poisson-blended
fx0, fy0, fx1, fy1 = 458 * S, 286 * S, 552 * S, 356 * S
patch = im[fy0:fy1, fx0 - 100 * S:fx1 - 100 * S].copy()
m = np.full(patch.shape[:2], 255, np.uint8)
im = cv2.seamlessClone(patch, im, m, ((fx0 + fx1) // 2, (fy0 + fy1) // 2), cv2.NORMAL_CLONE)
# 3 cable: thin bright line on the floor (top-hat), from the fan down to the bottom edge
L = cv2.cvtColor(im, cv2.COLOR_BGR2LAB)[..., 0]
th = cv2.morphologyEx(L, cv2.MORPH_TOPHAT, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17)))
cab = (th > 18).astype(np.uint8)
roi = np.zeros_like(cab); roi[340 * S:, 470 * S:600 * S] = 1; cab &= roi
cab = cv2.morphologyEx(cab, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
cab = cv2.dilate(cab, np.ones((9, 9), np.uint8))
mask = ((broom | cab) * 255).astype(np.uint8)
im = cv2.inpaint(im, mask, 7, cv2.INPAINT_TELEA)
cv2.imwrite('/tmp/fmask.png', mask)
f = im.astype(np.float32) / 255; f = np.clip(f * 1.05 + .01, 0, 1); f = .5 + (f - .5) * 1.05
f[..., 2] *= 1.015; f[..., 0] *= .99
out = np.clip(f * 255, 0, 255).astype(np.uint8)
cv2.imwrite('feature_kingsway.jpg', out, [cv2.IMWRITE_JPEG_QUALITY, 92])
cv2.imwrite('/tmp/fo.jpg', cv2.resize(out, (1080, 608)))
