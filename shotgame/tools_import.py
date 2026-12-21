# art/ → game/assets : 마젠타 배경 제거, 리사이즈
import sys, os, numpy as np
from PIL import Image
A='art'; G='game/assets'
for f in os.listdir(A):
    if not f.endswith('.png'): continue
    im=Image.open(os.path.join(A,f)).convert('RGB')
    if f.startswith('card_'):
        im.resize((360,640),Image.LANCZOS).save(f'{G}/cards/{f[5:]}'); continue
    if f=='bottle.png':
        a=np.asarray(im).astype(int); r,g,b=a[...,0],a[...,1],a[...,2]
        al=np.where((g>150)&(r<120)&(b<120),0,255).astype(np.uint8)
        o=Image.fromarray(np.dstack([a.astype(np.uint8),al]),'RGBA'); o=o.crop(o.getbbox()); o.thumbnail((400,600)); o.save(f'{G}/props/bottle.png'); continue
    if f.startswith('bg_'):
        im.resize((1600,900),Image.LANCZOS).save(f'{G}/bg/{f[3:]}'); continue
    a=np.asarray(im).astype(int); r,g,b=a[...,0],a[...,1],a[...,2]
    mag=(r>150)&(b>150)&(g<120)&(abs(r-b)<90)
    near=(r>120)&(b>120)&(g<r*0.6)&(g<b*0.6)
    alpha=np.where(mag,0,np.where(near,110,255)).astype(np.uint8)
    rgba=np.dstack([a.astype(np.uint8),alpha])
    o=Image.fromarray(rgba,'RGBA'); o=o.crop(o.getbbox()); h=720; o=o.resize((int(o.width*h/o.height),h),Image.LANCZOS)
    o.save(f'{G}/chars/{f}')
    print(f,o.size)
