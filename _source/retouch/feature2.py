"""Kingsway Crescent feature photo (IMG_6716): crop + light grade only; no objects needed removing."""
import cv2, numpy as np, sys
sys.path.insert(0, '/home/claude/lib'); from pick import full
im = cv2.imread(full('P02_IMG_6716')); H, W = im.shape[:2]
h = int(W * 9 / 16); t = int(.5 * H - h / 2); im = cv2.resize(im[t:t + h], (2160, 1215), interpolation=cv2.INTER_AREA)
f = im.astype(np.float32) / 255; f = np.clip(f * 1.1 + .02, 0, 1); f = .5 + (f - .5) * 1.06
f[..., 2] *= 1.02; f[..., 0] *= .985
cv2.imwrite('/home/claude/ricarti-drywall-website/images/feat2-kingsway.jpg', np.clip(f * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 82, cv2.IMWRITE_JPEG_PROGRESSIVE, 1])
