"""Bake static workshop material data in metres. Run with NumPy, SciPy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import zoom

rng = np.random.default_rng(81)
size = 1024
z,x = np.mgrid[:size,:size].astype(np.float32)
x = (x+.5) * (20/size) - 10
z = (z+.5) * (12/size) - 6

def field(n):
    grid = rng.standard_normal((n,n), dtype=np.float32)
    return zoom(grid, size/n, order=1)

def sat(value):
    return np.clip(value,0,1)

# Several scales of independent variation break up the photographic tiling.
fine = field(512)*.075 + field(1024)*.047
streaks = field(32)*.15 + field(128)*.084
dust = sat(.5 + field(8)*.17 + streaks + fine)
oil = np.zeros_like(x)
for cx,cz,w,h,strength in [
        (-1.90,1.64,.43,.22,.92),(-1.54,1.74,.16,.09,.78),
        (1.74,2.26,.32,.19,.73),(.60,2.54,.13,.08,.51),
        (-.38,-1.57,.53,.50,.79),(-2.28,-1.42,.25,.19,.62),
        (2.58,-2.45,.37,.20,.57),(-3.63,-2.88,.63,.36,.47)]:
    radius = np.hypot((x-cx)/w,(z-cz)/h) + streaks + fine
    patch = sat((1.32-radius)*2)*.4 + sat((.89-radius)*9)*.6
    oil = np.maximum(oil, patch*strength)
    # Local satellite drops, avoiding repeated stamp silhouettes.
    for _ in range(14):
        ix = int((cx+rng.normal()*w+10)*size/20)
        iz = int((cz+rng.normal()*h+6)*size/12)
        r = rng.uniform(.009,.05)
        local = np.s_[iz-6:iz+7,ix-6:ix+7]
        drop = np.hypot(x[local]-x[iz,ix],z[local]-z[iz,ix])
        oil[local] = np.maximum(oil[local],sat(2-drop/r)*strength*.77)

tracks = np.zeros_like(x)
for offset,bend,strength in [(.00,-.017,.8),(.32,.042,.47)]:
    dx = abs(abs(x-offset-bend*(z+1)**2)-.88)
    edge = sat((.145-dx)*31)
    grooves = .68+.32*sat(5*np.cos(dx*138))
    shoulder = sat((dx-.078)*55)*sat(np.sin(z*73+dx*43)*2)
    tracks = np.maximum(tracks,edge*(grooves-.37*shoulder)*strength)
tracks *= sat(.72+streaks*1.55+fine*2)*sat((z+4)*1.2)
# Static contact occlusion. The rotating car is handled in the shader instead.
visibility = .42+.58*sat((z+5.06)*1.1)
for cx,cz,w,h,reach in [(-4.73,-4.34,1.46,.45,.55),(4.83,-4.31,1.37,.43,.58),
        (3.15,-3.24,.35,.41,.22),(-3.15,-3.24,.35,.41,.22),
        (-4.04,-2.83,.17,.32,.17),(-7.16,-3.85,.48,.29,.38),
        (8.39,-4.45,.50,.21,.36),(7.15,-4.55,.23,.13,.29)]:
    d = np.hypot(np.maximum(abs(x-cx)-w,0),np.maximum(abs(z-cz)-h,0))
    visibility *= 1-.69*sat(1-d/reach)**2
visibility *= 1-.88*sat(1-abs(np.hypot(x-3.77,z+2.24)-.333)*5)
data = np.stack([oil,tracks,dust,visibility],axis=-1)
out = Path(__file__).resolve().parents[1]/'project/art/garage/floor_masks.png'
Image.fromarray(np.rint(sat(data)*255).astype(np.uint8)).save(out)
