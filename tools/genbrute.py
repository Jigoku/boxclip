#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the brute, a boss enemy: a rock golem built of rough stone
chunks, glowing from inside through its eyes and a crack in its chest,
facing right. It throws boulders.

    python3 tools/genbrute.py [out dir]
        (default: src/data/images/enemies/brute)

    idle.png     standing, fists hanging (96x112)
    windup.png   fists raised overhead to throw (96x112); the boulder is
                 drawn in game between them, above the image's top
    tired.png    slumped on its knees, its glow dimmed (96x112, the same
                 box, resting on the bottom)
    boulder.png  the boulder it throws (28x28), round so it turns any way

Needs Pillow; uses the drawing helpers in genprops.py.
"""
import math
import os
import random
import sys

from PIL import ImageChops

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, LEAF, a, lerp  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "enemies", "brute")

# light, mid, dark, outline: weathered grey-brown stone
ROCK = [(176, 166, 148), (128, 119, 106), (86, 79, 70), (34, 31, 28)]
# the far side, in shadow
FAR = [lerp(c, (0, 0, 0), 0.28) for c in ROCK]
# the glow inside it, bright to deep
GLOW = [(255, 236, 160), (255, 170, 56), (214, 92, 24)]
W, H = 96, 112


def outline(cx, cy, rx, ry, rnd, n=7):
    """an irregular stone's corners around cx, cy"""
    start = rnd.uniform(0, math.pi * 2)
    pts = []
    for k in range(n):
        ang = start + k / n * math.pi * 2 + rnd.uniform(-0.2, 0.2)
        r = rnd.uniform(0.82, 1.0)
        pts.append((cx + math.cos(ang) * rx * r, cy + math.sin(ang) * ry * r))
    return pts


def within(cv, mask, fn):
    """fn's mask, only where mask is"""
    return ImageChops.multiply(cv.mask(fn), mask)


def chunk(cv, cx, cy, rx, ry, rnd, rock=ROCK, cracks=1, moss=False):
    """a faceted stone: lit from the top left, a crack or two"""
    pts = outline(cx, cy, rx, ry, rnd)
    m = cv.shape(lambda p: p.poly(pts), cv.ramp([(0, rock[0]), (0.45, rock[1]), (1, rock[2])], cy - ry, cy + ry),
                 rock[3], 1.4)
    # a lit facet toward the top left, and a shadowed one bottom right
    lit = [(cx + (x - cx) * 0.55 - rx * 0.22, cy + (y - cy) * 0.55 - ry * 0.25) for x, y in pts]
    cv.paint(within(cv, m, lambda p: p.poly(lit)), a(rock[0], 90))
    dark = [(cx + (x - cx) * 0.5 + rx * 0.3, cy + (y - cy) * 0.5 + ry * 0.32) for x, y in pts]
    cv.paint(within(cv, m, lambda p: p.poly(dark)), a(rock[2], 110))
    for _ in range(cracks):
        x0, y0 = cx + rnd.uniform(-rx, rx) * 0.5, cy + rnd.uniform(-ry, ry) * 0.5
        line = [(x0, y0)]
        for _ in range(3):
            x0, y0 = x0 + rnd.uniform(-rx, rx) * 0.3, y0 + rnd.uniform(0.1, 0.4) * ry
            line.append((x0, y0))
        cv.paint(within(cv, m, lambda p: p.line(line, 0.7)), a(rock[3], 200))
    if moss:
        top = min(y for _, y in pts)
        for k in range(4):
            x = cx - rx * 0.5 + k * rx * 0.3 + rnd.uniform(-1, 1)
            y = top + 2.5 + abs(x - cx) * 0.25
            cv.shape(lambda p, x=x, y=y: p.ellipse(x - 3.5, y - 2.2, x + 3.5, y + 2), LEAF[1], LEAF[3], 0.8)
    return m


def glowline(cv, pts, w, bright=1.0):
    """a seam of glow: a soft halo, then a hot core"""
    cv.paint(cv.mask(lambda p: p.line(pts, w * 2.6)), a(GLOW[2], int(110 * bright)))
    cv.paint(cv.mask(lambda p: p.line(pts, w * 1.4)), a(lerp(GLOW[2], GLOW[1], bright), int(230 * bright + 25)))
    cv.paint(cv.mask(lambda p: p.line(pts, w * 0.6)), a(lerp(GLOW[1], GLOW[0], bright), int(255 * bright)))


def head(cv, x, y, rnd, bright=1.0, droop=0):
    """a blocky head with a heavy brow, its middle at x, y, looking right"""
    chunk(cv, x, y, 13, 11, rnd, cracks=0)
    # the brow, jutting forward over the eyes
    cv.shape(lambda p: p.poly([(x - 4, y - 5 + droop), (x + 14, y - 3 + droop), (x + 13, y + 1 + droop),
                               (x - 3, y - 1 + droop)]), ROCK[2], ROCK[3], 0.9)
    # the eyes: slits of glow under it
    for ex in (x + 2, x + 9):
        glowline(cv, [(ex - 2.5, y + 3 + droop), (ex + 2.5, y + 2.4 + droop)], 2.0, bright)


def torso(cv, x, y, rnd, bright=1.0):
    chunk(cv, x, y, 31, 29, rnd, cracks=1)
    # the chest's crack, glowing from inside
    glowline(cv, [(x + 6, y - 16), (x + 1, y - 6), (x + 9, y + 2), (x + 4, y + 12)], 2.2, bright)
    glowline(cv, [(x + 9, y + 2), (x + 17, y + 5)], 1.4, bright)


def standing_legs(cv, rnd):
    for lx, rock in ((34, FAR), (60, ROCK)):
        chunk(cv, lx, 92, 11, 13, rnd, rock)
        chunk(cv, lx + 2, 105, 15, 7, rnd, rock, cracks=0)


def idle():
    rnd = random.Random(3)
    cv = Canvas(W, H)
    standing_legs(cv, rnd)
    # the far arm, in shadow behind
    chunk(cv, 26, 38, 13, 12, rnd, FAR)
    chunk(cv, 20, 60, 9, 12, rnd, FAR)
    chunk(cv, 22, 82, 12, 11, rnd, FAR)
    torso(cv, 47, 56, rnd)
    # the near arm, hanging forward
    chunk(cv, 72, 40, 15, 13, rnd, moss=True)
    chunk(cv, 77, 60, 10, 12, rnd)
    chunk(cv, 78, 84, 14, 12, rnd)
    head(cv, 56, 20, rnd)
    cv.save("idle", OUT)


def windup():
    rnd = random.Random(3)
    cv = Canvas(W, H)
    standing_legs(cv, rnd)
    chunk(cv, 26, 42, 13, 12, rnd, FAR)
    chunk(cv, 28, 24, 9, 11, rnd, FAR)
    chunk(cv, 36, 10, 12, 10, rnd, FAR)
    torso(cv, 47, 60, rnd)
    chunk(cv, 72, 44, 15, 13, rnd, moss=True)
    chunk(cv, 72, 24, 10, 11, rnd)
    chunk(cv, 62, 10, 13, 10, rnd)
    head(cv, 52, 34, rnd)
    cv.save("windup", OUT)


def tired():
    rnd = random.Random(3)
    cv = Canvas(W, H)
    # knees and shins folded under it
    chunk(cv, 28, 101, 17, 10, rnd, FAR)
    chunk(cv, 58, 102, 17, 9, rnd)
    chunk(cv, 22, 76, 11, 12, rnd, FAR)
    chunk(cv, 20, 100, 12, 9, rnd, FAR, cracks=0)
    torso(cv, 44, 78, rnd, bright=0.35)
    # the near arm propping it up on the floor
    chunk(cv, 70, 72, 13, 12, rnd, moss=True)
    chunk(cv, 82, 99, 13, 11, rnd)
    # the head hanging forward, the glow dimmed
    head(cv, 62, 58, rnd, bright=0.35, droop=2)
    # loose pebbles beside it
    for px, py, r in ((8, 108, 3), (92, 109, 2.4), (13, 106, 2)):
        chunk(cv, px, py, r, r * 0.8, rnd, cracks=0)
    cv.save("tired", OUT)


def boulder():
    rnd = random.Random(2)
    cv = Canvas(28, 28)
    chunk(cv, 14, 14, 12.5, 12.5, rnd, cracks=2)
    cv.save("boulder", OUT)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    idle()
    windup()
    tired()
    boulder()
