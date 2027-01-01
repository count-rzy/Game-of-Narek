"""Pack licensed Poly Haven maps (1k JPGs) into two padded, mobile-friendly atlases.
Usage: python qa/pack_pbr.py /path/to/downloaded/polyhaven/maps
Each source follows <asset>_Diffuse.jpg, <asset>_nor_gl.jpg, <asset>_arm.jpg.
Godot imports the data texture as linear, not as a color or normal texture.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

sources = ["wood_planks_grey", "roof_tiles_14", "rough_plaster_03",
           "concrete_wall_008", "metal_plate", "forest_floor", "asphalt_02", "rock_face"]
root = Path(sys.argv[1])
out = Path(__file__).resolve().parents[1] / "project/art/terrain"
cell, pad, inner = 256, 8, 240
color = np.empty((512, 1024, 3), np.uint8)
data = np.empty((512, 1024, 4), np.uint8)
for i, name in enumerate(sources):
    def read(kind):
        return np.asarray(Image.open(root / f"{name}_{kind}.jpg").convert("RGB")
                          .resize((inner, inner), Image.Resampling.LANCZOS))
    diffuse, normal, arm = read("Diffuse"), read("nor_gl"), read("arm")
    # Normalize the photographic luminance around middle gray: the authored
    # vertex palette remains the base pigment, while texture variation survives.
    gray = diffuse @ np.array([0.2126, 0.7152, 0.0722])
    gray = np.clip(128 + (gray-gray.mean())*1.12, 30, 225).astype(np.uint8)
    tint = np.repeat(gray[..., None], 3, axis=2)
    pbr = np.dstack((normal[..., :2], arm[..., 1], arm[..., 0]))
    x, y = i % 4 * cell, i // 4 * cell
    for atlas, patch in ((color, tint), (data, pbr)):
        atlas[y:y+cell, x:x+cell] = np.pad(patch, ((pad,pad),(pad,pad),(0,0)), mode="wrap")
Image.fromarray(color).save(out / "surface_color.jpg", quality=93, subsampling=0)
Image.fromarray(data).save(out / "surface_pbr.png", optimize=True)
