#!/usr/bin/env python3
"""Turn the neon line icons into bold, solid ones that read at a glance: no halo,
thicker lines, and shapes that close filled in. It was run once on the line art in
art/neon; run it again only on freshly drawn line art, not on its own result.

    python3 tools/crisp_icons.py art/neon/icon_*.png
"""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw

BIG = 4           # worked on this many times larger, for clean edges
WIDER = 2.6       # pixels added to every side of a line
# Their inside says something, so they stay outlines.
OPEN = {"fusion", "haste", "plating", "glass", "dice", "magnet", "home", "nova", "lock"}
BOLD = {"pause": 6.0, "back": 4.5, "next": 4.5, "up": 4.0}   # few lines, so heavier ones

def filled(line):
    """The line and everything a flood from the corner cannot reach."""
    wall = Image.fromarray(np.where(line, 255, 0).astype("uint8")).copy()
    ImageDraw.floodfill(wall, (0, 0), 128)
    return np.asarray(wall) != 128

def grown(line, by: float):
    out = line.copy()
    n = int(by)
    for y in range(-n, n + 1):
        for x in range(-n, n + 1):
            if x * x + y * y <= by * by:
                out |= np.roll(line, (y, x), (0, 1))
    return out

def crisp(path: str) -> None:
    art = Image.open(path).convert("RGBA")
    a = np.asarray(art.getchannel("A").resize((art.width * BIG, art.height * BIG), Image.BICUBIC)) / 255.0
    line = a > 0.55
    name = pathlib.Path(path).stem.removeprefix("icon_")
    if name not in OPEN:
        line = filled(line)
    small = np.asarray(Image.fromarray(grown(line, BOLD.get(name, WIDER) * BIG).astype("uint8") * 255).resize(art.size, Image.LANCZOS))
    out = np.full((art.height, art.width, 4), 255, "uint8")
    out[..., 3] = small
    Image.fromarray(out, "RGBA").save(path)

for p in sys.argv[1:]:
    crisp(p)
