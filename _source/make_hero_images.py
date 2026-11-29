import sys
from PIL import Image
S="/mnt/user-data/uploads/01 - Hero Images/"
OUT=sys.argv[1]
RT=sys.argv[2] if len(sys.argv)>2 else None   # folder of retouched masters (hero-rd-N-retouched.jpg)
SET={1:("Photo 2025-10-09, 12 17 36 PM.jpg",0.40),2:("Photo 2025-12-01, 11 35 39 AM.jpg",0.34),3:("Photo 2025-12-15, 10 00 59 AM.jpg",0.27)}
def save(im,name):
    im.save(f"{OUT}/{name}.jpg",quality=80,optimize=True,progressive=True)   # no exif -> GPS stripped
    im.save(f"{OUT}/{name}.avif",quality=56)
for n,(f,cy) in SET.items():
    im=Image.open(f'{RT}/hero-rd-{n}-retouched.jpg' if RT else S+f).convert('RGB'); W,H=im.size
    bh=round(W*9/16); top=max(0,min(H-bh,round(cy*H-bh/2)))
    band=im.crop((0,top,W,top+bh))
    for w in (1080,1600,2160):
        save(band.resize((w,round(w*9/16)),Image.LANCZOS),f"hero-rd-{n}-w-{w}")
    for w in (720,1080,1440):
        if w<=W: save(im.resize((w,round(w*H/W)),Image.LANCZOS),f"hero-rd-{n}-p-{w}")
    print(n,W,H,'band top',top,bh)
