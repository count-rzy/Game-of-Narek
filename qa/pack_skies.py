"""Convert official CC0 Radiance HDR panoramas into small color-managed sky maps.
No synthetic sky generation. Keep detail with a gentle filmic shoulder.
"""
import sys,pathlib,math
import numpy as np
from PIL import Image
src=pathlib.Path(sys.argv[1]);dst=pathlib.Path(__file__).resolve().parents[1]/'project/art/terrain'
def decode(path):
 with open(path,'rb') as f:
  while f.readline().strip(): pass
  dims=f.readline().decode().strip().split();assert dims[0]=='-Y' and dims[2]=='+X',dims
  h,w=int(dims[1]),int(dims[3]);raw=np.zeros((h,w,4),dtype=np.uint8)
  for y in range(h):
   head=f.read(4);assert head[:2]==b'\x02\x02' and int.from_bytes(head[2:],'big')==w
   for k in range(4):
    x=0
    while x<w:
     n=f.read(1)[0]
     if n>128:
      n-=128;raw[y,x:x+n,k]=f.read(1)[0]
     else:
      raw[y,x:x+n,k]=np.frombuffer(f.read(n),dtype=np.uint8)
     x+=n
  exp=np.ldexp(np.ones((h,w),dtype=np.float32),raw[:,:,3].astype(np.int32)-136)
  return raw[:,:,:3].astype(np.float32)*exp[:,:,None]
for key,asset in [('alpine','wasteland_clouds_puresky'),('winter','snow_field_2_puresky'),('japan','evening_road_01_puresky')]:
 rgb=decode(src/(asset+'.hdr'))
 h,w=rgb.shape[:2]
 lum=rgb@np.array([0.2126,0.7152,0.0722])
 # Brightest real sky region: horizontal alignment is set per-route in Godot.
 y,x=np.unravel_index(np.argmax(lum[:h//2]),(h//2,w))
 print(key,"solar_uv",round(x/w,6),round(y/h,6),"median",np.median(lum[h//9:h//2]),"max",lum[y,x])
 median=np.percentile(lum[h//10:h//2],65)
 exposure=0.48/max(0.001,median)
 q=rgb*exposure
 # Compress highlights without shifting hue or flattening clouds.
 l=q@np.array([0.2126,0.7152,0.0722])
 q=q/(1.0+l[:,:,None]*0.42)
 srgb=np.where(q<=0.0031308,q*12.92,1.055*np.power(np.maximum(q,0),1/2.4)-0.055)
 Image.fromarray(np.uint8(np.clip(srgb*255,0,255)),'RGB').save(dst/f'sky_{key}.jpg',quality=90,optimize=True)
