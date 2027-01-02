"""Build the KX-81 moulds. Run from the repository root before Blender."""
from pathlib import Path
from math import pi, sin
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps
import numpy as np

OUT = Path("build/wheels")
OUT.mkdir(exist_ok=True, parents=True)
W, H = 1024, 512
FONT = "DejaVuSansCondensed-BoldOblique.ttf"


def mould(name, model, spec, grooves, count):
    # Half of the circumference, laid flat. Negative relief is cut into the tread.
    stamp = Image.new("L", (W, H), 130)
    d = ImageDraw.Draw(stamp)
    for y in (498, 494, 454, 451, 448, 435):
        d.line((0, y, W, y), fill=171, width=2)
    for i in range(0, W, 5):
        d.line((i, 445, i+4, 438), fill=153)
    for a, b in ((10, 56), (354, 462), (735, 816), (974, 1024)):
        for i in range(a, b, 6):
            d.line((i, 488, i+8, 460), fill=171, width=3)
    for x, text, size in ((68, "KX / 81", 32), (215, model, 25), (482, spec, 20),
                          (826, "RADIAL XL", 21)):
        d.text((x, 473), text, font=ImageFont.truetype(FONT, size),
               anchor="lm", fill=178)
    stamp.paste(ImageOps.mirror(ImageOps.flip(stamp.crop((0, 430, W, H)))), (0, 0))
    # Short pitch variation breaks up the periodic tread without a UV seam.
    for i in range(-2, count+2):
        x = round((i + .09*sin(6*pi*i/count))*W/count)
        for sign in (-1, 1):
            def cut(path, width, depth=26):
                pts = [(x+dx, 256+sign*y) for dx, y in path]
                d.line(pts, fill=depth, width=width, joint="curve")
            if name == "factory":
                cut([(0, 80), (6, 111), (13, 133), (13, 158)], 6)
                cut([(-4, 70), (-13, 51), (-15, 39), (-14, 28)], 4)
                cut([(9, 32), (5, 17), (-2, 9)], 3)
                cut([(-16, 146), (-15, 123), (-18, 109)], 2, 76)
                cut([(3, 61), (6, 69), (9, 69)], 2, 60)
            elif name == "grip":
                cut([(-28, 11), (-5, 38), (13, 70), (21, 94),
                     (24, 120), (32, 155)], 7)
                cut([(-29, 60), (-16, 84), (-12, 99)], 4)
                cut([(0, 107), (8, 135)], 3, 44)
            else:
                cut([(0, 157), (-1, 130), (-12, 109), (-29, 91)], 5)
                cut([(-25, 93), (-48, 79)], 3, 51)
    for pos, width in grooves:
        for y in (pos, H-pos):
            d.line((0, y, W, y), fill=15, width=width)
    h = np.asarray(stamp.filter(ImageFilter.GaussianBlur(.95)), dtype=float)
    dy, dx = np.gradient(h)
    dx[:, 0] = dx[:, -1] = .5*(h[:, 1] - h[:, -2])
    n = np.stack((-dx, dy, np.full_like(h, 22.0)), axis=2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(np.rint((n+1)*127.5).astype("uint8")).save(
        OUT / (name + "_normal.png"), optimize=True)
    # Greyscale shadowing in the cuts remains legible with mipmapping.
    a = np.clip(44.0 + .215*(h-130), 17, 60)
    Image.fromarray(np.rint(a).astype("uint8")).save(OUT / (name+"_rubber.png"), optimize=True)


mould("factory", "TOURING", "255/30 R21   95Y", [(228, 9), (171, 10)], 32)
mould("grip", "SPORT S", "255/30 R21   95Y", [(207, 10), (160, 6)], 23)
mould("slick", "TRACK R", "255/30 R21   95Y", [(201, 8)], 16)
