#!/usr/bin/env python3
"""Give the neon ships and enemies a dark body and purer colour, so they stand
out from the net behind them, and make the halo painted round every line fall
away the way light does. It was run once on the line art in art/neon; run it
again only on freshly drawn line art, not on its own result.

    python3 tools/deepen_sprites.py art/neon/enemy.png art/neon/wave.png
    python3 tools/deepen_sprites.py --halo art/neon/logo.png art/neon/icon_*.png
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BODY = 0.86       # how much of the net the body hides
TINT = 0.05       # how much of the line's own colour the body has
FALL = 1.55       # how much faster the halo falls away than it was drawn
PURER = 1.35      # saturation of the coloured edge of each line

def steepen(a):
    """Leave the line alone and bend the halo's fade down towards its edge."""
    return np.where(a > 0.55, a, 0.55 * (a / 0.55) ** FALL)

def halo(path: str) -> None:
    px = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255.0
    out = np.dstack([px[..., :3], steepen(px[..., 3])])
    Image.fromarray((out * 255 + 0.5).astype("uint8"), "RGBA").save(path)

def deepen(path: str) -> None:
    art = Image.open(path).convert("RGBA")
    px = np.asarray(art).astype(float) / 255.0
    rgb, a = px[..., :3], px[..., 3]
    a = steepen(a)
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

only_halo = sys.argv[1:2] == ["--halo"]
for p in sys.argv[2 if only_halo else 1:]:
    halo(p) if only_halo else deepen(p)
