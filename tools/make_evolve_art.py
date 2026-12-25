"""Draws the Evolve mode's icons and enemies as neon lines, from signed distance
fields, to match the rest of art/neon.   python3 tools/make_evolve_art.py art/neon
Needs numpy and Pillow."""
import sys
import numpy as np
from PIL import Image

OUT = sys.argv[1]
S = 2            # drawn at twice the size, then reduced
N = 256 * S
Y, X = (np.mgrid[0:N, 0:N].astype(np.float32) + .5) / N

def P(*a): return np.array(a, float)
def arc(c, r, a0, a1, n=40):
    a = np.radians(np.linspace(a0, a1, n)); return np.c_[c[0] + r * np.cos(a), c[1] + r * np.sin(a)]
def at(r, a, c=(.5, .5)): return (c[0] + r * np.cos(np.radians(a)), c[1] + r * np.sin(np.radians(a)))
def poly(c, r, n, rot=0): return P(*[at(r, rot + 360 * i / n, c) for i in range(n + 1)])

def field(strokes):
    D = np.full((N, N), 9., np.float32)
    for s in strokes:
        for a, b in zip(s[:-1], s[1:]):
            v = b - a; px, py = X - a[0], Y - a[1]; l = float(v @ v)
            u = np.clip((px * v[0] + py * v[1]) / l, 0, 1) if l > 1e-12 else 0.
            D = np.minimum(D, np.hypot(px - u * v[0], py - u * v[1]))
    return D
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def save(rgb, a, name):
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    i = Image.fromarray((im * 255 + .5).astype(np.uint8), 'RGBA')
    i.resize((N // S, N // S), Image.LANCZOS).save(f'{OUT}/{name}.png')
EDGE = np.minimum.reduce([X, Y, 1 - X, 1 - Y])

SHIP = lambda x, y, k=1.: P((x, y - .17 * k), (x - .14 * k, y + .15 * k), (x, y + .07 * k), (x + .14 * k, y + .15 * k), (x, y - .17 * k))
def spark(c, r):
    out = []
    for i in range(8): out.append(at(r if i % 2 == 0 else r * .34, -90 + 45 * i, c))
    return P(*out, out[0])

ICONS = {
    'fan': [SHIP(.5, .76, .8), P((.5, .50), (.5, .14)), P((.36, .52), (.24, .20)), P((.64, .52), (.76, .20)), P((.25, .60), (.07, .38)), P((.75, .60), (.93, .38))],
    'lance': [P((.5, .90), (.5, .10)), P((.40, .24), (.5, .10), (.60, .24)), P((.26, .44), (.74, .44)), P((.26, .62), (.74, .62))],
    'arc': [P((.12, .30), (.34, .24), (.30, .44), (.54, .40), (.48, .62), (.74, .56), (.70, .78), (.90, .76)), arc((.80, .24), .07, 0, 360), arc((.22, .74), .07, 0, 360)],
    'seekers': [np.vstack([arc((.40, .62), .26, 180, 300), P((.70, .22))]), P((.56, .20), (.72, .19), (.70, .35)), np.vstack([arc((.62, .80), .22, 190, 290), P((.88, .50))]), P((.75, .50), (.89, .49), (.88, .63))],
    'halo': [arc((.5, .5), .11, 0, 360)] + [np.vstack([arc((.5, .5), .36, a - 34, a + 20), P(at(.24, a + 8))]) for a in (-90, 30, 150)],
    'wake': [P((.66, .10), (.52, .34), (.80, .34), (.66, .10)), np.vstack([P((.60, .44)), arc((.46, .60), .16, -40, 90), arc((.46, .88), .12, 270, 180)]), np.vstack([P((.74, .44)), arc((.52, .60), .28, -20, 80), arc((.58, 1.0), .12, 270, 215)]), P((.24, .30), (.30, .42)), P((.16, .56), (.26, .60))],
    'comet': [arc((.66, .34), .15, 0, 360), P((.50, .40), (.12, .62)), P((.55, .47), (.24, .78)), P((.62, .52), (.42, .88))],
    'frost': [P(at(.36, a), at(.36, a + 180)) for a in (30, 90, 150)] + [P(at(.36, a - 16), at(.24, a), at(.36, a + 16)) for a in range(30, 390, 60)],
    'well': [np.vstack([P(*[at(.05 + .33 * t, 560 * t + o) for t in np.linspace(0, 1, 50)])]) for o in (0, 180)],
    'nova': [arc((.5, .5), .09, 0, 360), arc((.5, .5), .22, 0, 360)] + [P(at(.30, a), at(.41, a)) for a in range(0, 360, 45)],
    'reach': [arc((.5, .5), .13, 0, 360), P((.5, .28), (.5, .08)), P((.42, .16), (.5, .08), (.58, .16)), P((.5, .72), (.5, .92)), P((.42, .84), (.5, .92), (.58, .84)), P((.28, .5), (.08, .5)), P((.16, .42), (.08, .5), (.16, .58)), P((.72, .5), (.92, .5)), P((.84, .42), (.92, .5), (.84, .58))],
    'haste': [arc((.5, .54), .33, -60, 270), P((.5, .54), (.5, .34)), P((.5, .54), (.64, .62)), P((.40, .10), (.60, .10))],
    'magnet': [np.vstack([P((.24, .18)), arc((.5, .54), .26, 180, 0), P((.76, .18))]), np.vstack([P((.42, .18)), arc((.5, .54), .08, 180, 0), P((.58, .18))]), P((.24, .18), (.42, .18)), P((.58, .18), (.76, .18)), P((.24, .32), (.42, .32)), P((.58, .32), (.76, .32))],
    'plating': [P((.5, .10), (.82, .22), (.80, .54), (.66, .76), (.5, .90), (.34, .76), (.20, .54), (.18, .22), (.5, .10)), P((.5, .34), (.5, .66)), P((.34, .50), (.66, .50))],
    'glass': [np.vstack([P((.5, .86), (.18, .52)), arc((.33, .36), .17, 170, 330), arc((.67, .36), .17, 210, 370), P((.82, .52), (.5, .86))]), P((.5, .28), (.42, .44), (.56, .54), (.48, .70))],
    'beacon': [P((.40, .90), (.46, .46), (.54, .46), (.60, .90), (.40, .90)), arc((.5, .32), .055, 0, 360), arc((.5, .32), .20, -50, 50), arc((.5, .32), .20, 130, 230), arc((.5, .32), .36, -40, 40), arc((.5, .32), .36, 140, 220)],
    'spark': [spark((.5, .5), .38)],
    'fusion': [arc((.36, .5), .23, 0, 360), arc((.64, .5), .23, 0, 360)],
    'back': [P((.60, .22), (.32, .5), (.60, .78))],
    'next': [P((.40, .22), (.68, .5), (.40, .78))],
    'up': [P((.5, .82), (.5, .20)), P((.26, .44), (.5, .20), (.74, .44))],
    'lock': [P((.26, .46), (.74, .46), (.74, .84), (.26, .84), (.26, .46)), np.vstack([P((.36, .46)), arc((.5, .32), .14, 180, 360), P((.64, .46))])],
    'heart': [np.vstack([P((.5, .86), (.18, .52)), arc((.33, .36), .17, 170, 330), arc((.67, .36), .17, 210, 370), P((.82, .52), (.5, .86))])],
    'dice': [P((.5, .12), (.84, .30), (.84, .70), (.5, .88), (.16, .70), (.16, .30), (.5, .12)), P((.16, .30), (.5, .48), (.84, .30)), P((.5, .48), (.5, .88))],
}
def icons():
    for k, s in ICONS.items():
        D = field([np.asarray(q, float) for q in s])
        halo = np.exp(-np.maximum(D - .02, 0) / .05) * .55 * np.clip(EDGE / .10, 0, 1)
        save(np.ones((N, N, 3)), np.maximum(1 - smooth(.020, .027, D), halo), 'icon_' + k)

def hexc(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def over(c1, a1, c0, a0):
    a = a1 + a0 * (1 - a1); return (c1 * a1[..., None] + c0 * (a0 * (1 - a1))[..., None]) / np.maximum(a, 1e-5)[..., None], a
def neon(D, w, col, core=.8, halo=.06, strength=.5):
    e = np.clip(EDGE / .12, 0, 1); tube = 1 - smooth(w, w + .012, D); c = 1 - smooth(w * .15, w * .95, D)
    C = col * (1 - core * c[..., None]) + core * c[..., None]
    return over(C, tube, np.broadcast_to(col, C.shape), np.exp(-np.maximum(D - w, 0) / halo) * strength * e)
def enemies():
    # Geode: a heavy crystal with three seams, along which it will break.
    a = neon(field([poly((.5, .5), .34, 6, 30)]), .020, hexc('ff9a4d'), .75)
    b = neon(field([P((.5, .5), at(.34, d)) for d in (30, 150, 270)] + [poly((.5, .5), .16, 6, 30)]), .011, hexc('ffd98a'), .4, .04, .4)
    save(*over(*a, *b), 'geode')
    # Chip: what is left of one.
    a = neon(field([poly((.5, .5), .25, 3, -90)]), .024, hexc('ff9a4d'), .8); b = neon(field([P((.5, .5), (.5, .501))]), .03, hexc('ffe2b0'), .9, .05, .4)
    save(*over(*a, *b), 'chip')
    # Sower: an open eye with four seeds round it.
    a = neon(field([arc((.5, .5), .20, 0, 360)] + [arc((.5, .5), .33, d - 26, d + 26) for d in (0, 90, 180, 270)]), .018, hexc('ff5a6e'), .75)
    b = neon(field([P((.5, .5), (.5, .501))]), .06, hexc('ffd0c8'), .9, .05, .5)
    c = neon(field([P(at(.33, d), at(.331, d)) for d in (45, 135, 225, 315)]), .028, hexc('ffb0a0'), .9, .04, .5)
    save(*over(*over(*a, *b), *c), 'sower')
icons(); enemies()
