"""Pack photographic corrosion from CC0 Poly Haven Rusty Metal 02.
RGBA: tangent normal X/Y, roughness, oxide coverage inferred from source chroma.
"""
from PIL import Image
import pathlib,sys,numpy as np
src=pathlib.Path(sys.argv[1])
out=pathlib.Path(__file__).resolve().parents[1]/'project/art/terrain/car_corrosion.png'
d=np.array(Image.open(src/'rust_diff.jpg').convert('RGB'),dtype=np.float32)/255
n=np.array(Image.open(src/'rust_nor_gl.jpg').convert('RGB'))
r=np.array(Image.open(src/'rust_arm.jpg').convert('RGB'))
mask=np.clip((d[:,:,0]-d[:,:,2]-0.06)*2.8,0,1)
packed=np.dstack([n[:,:,0],n[:,:,1],r[:,:,1],(mask*255).astype(np.uint8)])
Image.fromarray(packed,'RGBA').save(out,optimize=True)
