"""Original deterministic spruce spray atlas for the near-field 3D branches.
No external imagery: paired needle strokes on bent twig stems. Original project asset.
"""
from PIL import Image, ImageDraw
import math, random
from pathlib import Path
random.seed(750)
s=512
im=Image.new('RGBA',(s,s),(0,0,0,0)); d=ImageDraw.Draw(im)
def line(a,b,width,color): d.line((a,b),fill=(*color,255),width=width)
root=(s*.5,s*.97); tip=(s*.49,s*.035)
line(root,tip,5,(99,91,58))
for j in range(21):
    t=j/21; y=s*(.93-.83*t); center=(s*(.5-.01*t),y)
    for side in [-1,1]:
        length=s*(.16+.24*math.sin(math.pi*(.10+.78*t)))*(1-.50*t)
        end=(center[0]+side*length, y-s*(.045+.12*(1-t)))
        line(center,end,7,(67,77,45))
        for k in range(21):
            u=k/21; px=center[0]+(end[0]-center[0])*u; py=center[1]+(end[1]-center[1])*u
            for v in [-1,1]:
                n=(.017+.015*(1-u))*s*random.uniform(.7,1.25)
                a=(px,py); b=(px+side*n*(.20+v*.45),py-n*(.7-v*.40))
                c=random.choice([(57,87,49),(77,106,64),(95,117,73),(43,73,47),(110,131,83)])
                line(a,b,random.choice([3,4,4,5]),c)
# Needle-rich growing tip.
for j in range(38):
    y=s*(.22-j*.0048)
    for side in [-1,1]:
        line((s*.49,y),(s*.49+side*s*.023,y-s*.03),2,(80,110,68))
im=im.resize((512,512),Image.Resampling.LANCZOS)
p=Path(__file__).resolve().parents[1]/'project/art/terrain/spruce_bough.png';im.save(p)
