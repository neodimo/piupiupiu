#!/usr/bin/env python3
"""Give the neon ships and enemies a dark body and purer colour, so they stand
out from the net behind them. It was run once on the line art in art/neon; run it
again only on freshly drawn line art, not on its own result.

    python3 tools/deepen_sprites.py art/neon/enemy.png art/neon/wave.png
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BODY = 0.86       # how much of the net the body hides
TINT = 0.05       # how much of the line's own colour the body has
PURER = 1.35      # saturation of the coloured edge of each line

def deepen(path: str) -> None:
    art = Image.open(path).convert("RGBA")
    px = np.asarray(art).astype(float) / 255.0
    rgb, a = px[..., :3], px[..., 3]
    # Let the halo end in a circle, or it shows as a square on a black field.
    y, x = np.mgrid[-1:1:a.shape[0] * 1j, -1:1:a.shape[1] * 1j]
    fade = np.clip((1.0 - np.hypot(x, y)) / 0.28, 0, 1)
    a = np.where(a > 0.55, a, a * fade * fade * (3 - 2 * fade))
    # Everything a flood from the corner cannot reach is inside the outline.
    wall = Image.fromarray(np.where(a > 0.55, 255, 0).astype("uint8")).copy()
    ImageDraw.floodfill(wall, (0, 0), 128)
    inside = Image.fromarray(np.where(np.asarray(wall) == 128, 0, 255).astype("uint8"))
    body = np.asarray(inside.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0 * BODY
    grey = (rgb @ [0.2126, 0.7152, 0.0722])[..., None]
    white = rgb.min(-1, keepdims=True)   # the hot core of a line stays white
    rgb = np.clip(grey + (rgb - grey) * (PURER + (1.0 - PURER) * white ** 2), 0, 1)
    lines = a > 0.55
    tone = (rgb[lines] * (1 - white[lines])).mean(0)
    under = tone / max(tone.max(), 1e-3) * TINT * 4
    out_a = a + body * (1 - a)
    out = (rgb * a[..., None] + under * (body * (1 - a))[..., None]) / np.maximum(out_a, 1e-4)[..., None]
    Image.fromarray((np.dstack([np.clip(out, 0, 1), out_a]) * 255 + 0.5).astype("uint8"), "RGBA").save(path)

for p in sys.argv[1:]:
    deepen(p)
