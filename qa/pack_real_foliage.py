"""Pack real CC0 photographic twig textures (Poly Haven pine_tree_01).
Input: verified 1k twig_diff.jpg, twig_alpha.jpg, bark_diff.jpg.
"""
from PIL import Image, ImageDraw, ImageChops
import math, random, pathlib, sys
src=pathlib.Path(sys.argv[1])
dst=pathlib.Path(__file__).resolve().parents[1]/'project/art/terrain'
diff=Image.open(src/'twig_diff.jpg').convert('RGBA')
alpha=Image.open(src/'twig_alpha.jpg').convert('L')
diff.putalpha(alpha)
# Crop only the needle spray from the original atlas. The other UV islands
# belong to cone/trunk geometry, not a freestanding foliage card.
mask=Image.new("L",diff.size)
ImageDraw.Draw(mask).polygon([(35,44),(123,31),(195,39),(214,94),(191,176),(198,250),(170,322),(153,391),(148,451),(121,451),(119,354),(87,287),(67,225),(38,153)],fill=255)
diff.putalpha(ImageChops.multiply(alpha,mask))
needle=diff.crop((0,0,238,460))
# Remove alpha dust and trim transparent borders.
needle.putalpha(needle.getchannel('A').point(lambda v: 0 if v<35 else v))
needle=needle.crop(needle.getbbox())
# Interleave overlapping sprays into a full bough, oriented root-bottom.
# Each twig is photographic, not the previous synthetic sawtooth needles.
rng=random.Random(42)
atlas=Image.new('RGBA',(512,512))
for side in [-1,1]:
 for i in range(9):
  t=i/9; y=460-i*41
  h=int(185*(1-.56*t)*rng.uniform(.83,1.13))
  w=int(h*needle.width/needle.height)
  twig=needle.resize((w,h),Image.Resampling.LANCZOS)
  twig=twig.rotate(side*rng.uniform(46,74),Image.Resampling.BICUBIC,expand=True)
  x=int(256+side*(14+twig.width*.23)*(1-.5*t)+rng.uniform(-12,12))
  atlas.alpha_composite(twig,(x-twig.width//2,y-twig.height+int(twig.height*.30)))
central=needle.resize((110,430),Image.Resampling.LANCZOS)
atlas.alpha_composite(central,(201,25))
atlas.save(dst/'pine_bough_real.png',optimize=True)
Image.open(src/'bark_diff.jpg').resize((512,512),Image.Resampling.LANCZOS).save(dst/'pine_bark_real.jpg',quality=88)
if len(sys.argv)>2:
    source=pathlib.Path(sys.argv[2])
    card=Image.new('RGBA',(1024,1024))
    for i in range(2):
        im=Image.open(source/f'pine_{i}.png').convert('RGBA')
        im=im.crop(im.getchannel('A').point(lambda x:255 if x>15 else 0).getbbox())
        im.thumbnail((486,1000),Image.Resampling.LANCZOS)
        im=im.resize((min(486,int(im.width*1000/im.height)),1000),Image.Resampling.LANCZOS)
        card.alpha_composite(im,(i*512+(512-im.width)//2,13))
    card.save(dst/'pine_impostors.png',optimize=True)
