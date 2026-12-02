"""Sorauren cover: tighter reframe on the rafters and gable (no generative removal) + tonal grade."""
import cv2, numpy as np
im = cv2.imread('/home/claude/lib/full/P06_IMG_5893.jpg'); H, W = im.shape[:2]
cw = 1700; ch = int(cw * 1.25); x = int(.555 * W - cw / 2); t = int(.012 * H)
c = im[t:t + ch, x:x + cw].astype(np.float32) / 255
c = np.clip(c * 1.04, 0, 1); c = .5 + (c - .5) * 1.06
c = np.clip(c, 0, 1); g = c.mean(axis=2, keepdims=True); c = g + (c - g) * .94
yy, xx = np.mgrid[0:ch, 0:cw]; r = np.sqrt(((xx - cw / 2) / cw) ** 2 + ((yy - ch * .5) / ch) ** 2)
c *= (1 - .2 * np.clip(r - .3, 0, 1))[..., None]
cv2.imwrite('sorauren_cover.jpg', np.clip(c * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])
cv2.imwrite('/tmp/sc.jpg', cv2.resize(np.clip(c * 255, 0, 255).astype(np.uint8), (480, 600)))
