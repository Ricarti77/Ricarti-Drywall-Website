"""Task 014-A.1 light retouch (global/local tonal only; no object removal, no geometry change)."""
import cv2, numpy as np, sys
S="/mnt/user-data/uploads/01 - Hero Images/"
FILES={1:"Photo 2025-10-09, 12 17 36 PM.jpg",2:"Photo 2025-12-01, 11 35 39 AM.jpg",3:"Photo 2025-12-15, 10 00 59 AM.jpg"}
TARGET_L=0.60          # common mid-tone target so the three match
WARM=np.array([0.975,1.0,1.02])   # BGR gains -> warm-neutral plaster white
def retouch(img):
    f=img.astype(np.float32)/255
    # 1. white balance on near-neutral bright surfaces (walls, ceilings)
    hsv=cv2.cvtColor(img,cv2.COLOR_BGR2HSV)
    m=(hsv[...,1]<60)&(hsv[...,2]>110)&(hsv[...,2]<245)
    mean=f[m].mean(0); g=mean.mean()/mean
    f=np.clip(f*g*WARM,0,1)
    # 2. exposure: match median luminance across the set (gamma, protects highlights)
    lab=cv2.cvtColor((f*255).astype(np.uint8),cv2.COLOR_BGR2LAB).astype(np.float32)
    L=lab[...,0]/255
    med=np.median(L); gamma=np.log(TARGET_L)/np.log(max(med,1e-3)); gamma=np.clip(gamma,0.7,1.3)
    L=L**gamma
    # 3. highlight protection (windows, snow) + gentle shadow lift
    L=np.where(L>0.82,0.82+(L-0.82)*0.6,L)
    L=L+0.06*(1-L)*np.exp(-((L-0.18)/0.18)**2)
    # 4. gentle S-curve contrast
    L=np.clip(L,0,1); L=L+0.10*np.sin(2*np.pi*(L-0.5))*-0.5*0+0.08*(L-0.5)*(1-np.abs(2*L-1))
    # 5. architectural clarity: mild local contrast (large radius) + fine detail
    L8=(np.clip(L,0,1)*255).astype(np.uint8)
    cl=cv2.createCLAHE(clipLimit=1.4,tileGridSize=(8,8)).apply(L8).astype(np.float32)/255
    L=0.75*L+0.25*cl
    L8=(np.clip(L,0,1)*255).astype(np.uint8); L=cv2.bilateralFilter(L8,5,6,5).astype(np.float32)/255  # light noise smoothing, edges kept
    blur=cv2.GaussianBlur(L,(0,0),L.shape[1]/120); L=L+0.22*(L-blur)
    fine=cv2.GaussianBlur(L,(0,0),2.0); d=L-fine; d=np.sign(d)*np.maximum(np.abs(d)-0.006,0); L=L+0.25*d  # thresholded so sensor noise is not amplified
    lab[...,0]=np.clip(L,0,1)*255
    # 6. restrained saturation (keep plaster neutral, reduce colour casts)
    lab[...,1]=128+(lab[...,1]-128)*0.85; lab[...,2]=128+(lab[...,2]-128)*0.9
    out=cv2.cvtColor(np.clip(lab,0,255).astype(np.uint8),cv2.COLOR_LAB2BGR)
    return out, dict(gains=g.round(3).tolist(),median=round(float(med),3),gamma=round(float(gamma),3))
for n,f in FILES.items():
    img=cv2.imread(S+f); out,info=retouch(img)
    cv2.imwrite(f"/home/claude/hero/retouch/hero-rd-{n}-retouched.jpg",out,[cv2.IMWRITE_JPEG_QUALITY,95])
    print(n,info)
