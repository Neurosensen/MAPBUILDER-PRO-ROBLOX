#!/usr/bin/env python3
"""Draws tileable square-stud maps for a custom Roblox material.

  python3 make_stud_textures.py [out folder] [--studs 4] [--size 512] [--soft 0.09]

Writes stud_color.png (nearly white, so each block's own Color tints it),
stud_normal.png (OpenGL style, green up) and stud_rough.png.
Set StudsPerTile to the --studs number, so one bump is one stud wide.
"""
import argparse, os
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
ap.add_argument("out", nargs="?", default="assets")
ap.add_argument("--studs", type=int, default=4)
ap.add_argument("--size", type=int, default=512)
ap.add_argument("--soft", type=float, default=0.09, help="bevel width, as a share of one stud")
a = ap.parse_args()

n = a.size
u = (np.arange(n) + .5) / n * a.studs
x, y = np.meshgrid((u % 1) - .5, (u % 1) - .5)
# distance to a rounded square 0.58 of a stud wide
half, r = .29, .05
qx, qy = np.abs(x) - half + r, np.abs(y) - half + r
d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
t = np.clip(.5 - d / a.soft, 0, 1)
height = t * t * (3 - 2 * t) * .11                      # studs

step = a.studs / n
gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * step)
gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * step)
nx, ny, nz = -gx, gy, np.ones_like(gx)                  # image rows run down, so flip y
l = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
normal = np.stack([nx / l, ny / l, nz / l], -1) * 127.5 + 127.5

groove = np.exp(-(np.maximum(d, 0) / .07) ** 2) * (d > 0)  # a little shade where bump meets block
color = 246 - 26 * groove + 6 * (d < -.02)
rough = 178 - 34 * (d < 0)                              # bump tops catch a bit more sheen

os.makedirs(a.out, exist_ok=True)
Image.fromarray(np.repeat(np.clip(color, 0, 255)[..., None], 3, 2).astype("uint8")).save(os.path.join(a.out, "stud_color.png"))
Image.fromarray(np.clip(normal, 0, 255).round().astype("uint8")).save(os.path.join(a.out, "stud_normal.png"))
Image.fromarray(np.clip(rough, 0, 255).astype("uint8")).save(os.path.join(a.out, "stud_rough.png"))
print("wrote stud_color.png, stud_normal.png, stud_rough.png to", a.out)
