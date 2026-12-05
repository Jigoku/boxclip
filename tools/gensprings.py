#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the springs: a coloured pad on a steel coil on a base plate,
in three strengths.

    python3 tools/gensprings.py [out dir]
        (default: src/data/images/springs)

    spring_s.png, spring_m.png, spring_l.png
               each whole spring at rest, standing up (60x30); the size
               a placed spring takes, and its palette thumbnail
    parts/pad_s.png, pad_m.png, pad_l.png
               the pads (60x12), with chevrons for the way they push
    parts/coil.png
               the coil (30x14), stretched as the spring fires
    parts/base.png
               the base plate (44x5)

The parts sit at rest as the whole image has them: the pad at the top,
the coil from y 11 to 25 and the base from y 25 to 30, all centred.
Needs Pillow; uses the drawing helpers in genprops.py.
"""
import math
import os
import sys

from PIL import Image, ImageChops

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, a, lerp, bolt  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "springs")
PARTS = os.path.join(OUT, "parts")

W, H = 60, 30
PAD_H = 12
COIL_W, COIL_TOP, COIL_BOTTOM = 30, 11, 25
BASE_W, BASE_H = 44, 5

# light, mid, dark, outline
STEEL = [(218, 224, 232), (150, 158, 172), (88, 94, 108), (34, 36, 44)]
IRON = [(120, 124, 136), (78, 82, 94), (50, 52, 62), (22, 23, 28)]
KINDS = {
    "s": [(170, 255, 140), (64, 206, 72), (30, 132, 50), (12, 60, 24)],
    "m": [(255, 244, 150), (240, 194, 40), (176, 120, 16), (82, 52, 8)],
    "l": [(255, 170, 160), (232, 56, 56), (150, 24, 34), (70, 10, 16)],
}


def pad(kind):
    c = KINDS[kind]
    cv = Canvas(W, PAD_H)
    # the pad: a rounded slab lit from above, with a dark lip underneath
    body = cv.shape(lambda p: p.rect(0.8, 0.8, W - 0.8, PAD_H - 0.8, r=3.2),
                    cv.ramp([(0, c[0]), (0.35, c[1]), (0.8, c[2]), (1, c[3])], 1, PAD_H - 1), c[3], 0.9)
    shine = cv.mask(lambda p: p.rect(4, 1.8, W - 4, 3.6, r=1))
    cv.paint(ImageChops.multiply(body, shine), a(c[0], 150))
    # three chevrons pointing the way it pushes
    for cx in (W / 2 - 14, W / 2, W / 2 + 14):
        chev = cv.mask(lambda p, cx=cx: p.line([(cx - 4.5, 8.4), (cx, 4.2), (cx + 4.5, 8.4)], 1.8))
        cv.paint(chev, a(c[3], 150))
        hi = cv.mask(lambda p, cx=cx: p.line([(cx - 4.5, 7.6), (cx, 3.4), (cx + 4.5, 7.6)], 1.2))
        cv.paint(hi, a(c[0], 220))
    # bolts at the ends
    for bx in (5, W - 5):
        bolt(cv, bx, PAD_H / 2, 1.5, STEEL)
    cv.save("pad_" + kind, PARTS)
    return cv


def coil():
    h = COIL_BOTTOM - COIL_TOP
    cv = Canvas(COIL_W, h)
    # a post inside, then the coil's loops, back halves darker than the front
    cv.shape(lambda p: p.rect(COIL_W / 2 - 3, 0, COIL_W / 2 + 3, h), IRON[2], IRON[3], 0.6)
    loops = 4
    pitch = h / loops
    for i in range(loops):
        y = (i + 0.5) * pitch
        back = cv.mask(lambda p, y=y: p.line([(3, y + pitch * 0.25), (COIL_W - 3, y - pitch * 0.25)], 2.2))
        cv.paint(back, IRON[2])
    for i in range(loops):
        y = (i + 0.5) * pitch
        pts = []
        for k in range(13):
            t = k / 12
            pts.append((3 + (COIL_W - 6) * t, y + pitch * 0.25 - math.sin(t * math.pi) * pitch * 0.15 + pitch * 0.25 * (t - 0.5) * -1))
        cv.paint(cv.grow(cv.mask(lambda p, pts=pts: p.line(pts, 2.4)), 0.4), STEEL[3])
        cv.paint(cv.mask(lambda p, pts=pts: p.line(pts, 2.4)),
                 cv.ramp([(0, STEEL[2]), (0.45, STEEL[0]), (1, STEEL[2])], 3, COIL_W - 3, False))
    cv.save("coil", PARTS)
    return cv


def base():
    cv = Canvas(BASE_W, BASE_H)
    cv.shape(lambda p: p.rect(0.6, 0.6, BASE_W - 0.6, BASE_H - 0.3, r=1.2),
             cv.ramp([(0, IRON[0]), (0.5, IRON[1]), (1, IRON[3])], 0.6, BASE_H), IRON[3], 0.7)
    for bx in (4, BASE_W - 4):
        bolt(cv, bx, BASE_H / 2, 1.2, STEEL)
    cv.save("base", PARTS)
    return cv


def whole(kind, padcv, coilcv, basecv):
    """the spring at rest, from its saved parts"""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    part = lambda name: Image.open(os.path.join(PARTS, name + ".png"))
    img.alpha_composite(part("coil"), ((W - COIL_W) // 2, COIL_TOP))
    img.alpha_composite(part("base"), ((W - BASE_W) // 2, H - BASE_H))
    img.alpha_composite(part("pad_" + kind), (0, 0))
    img.save(os.path.join(OUT, "spring_" + kind + ".png"))


if __name__ == "__main__":
    os.makedirs(PARTS, exist_ok=True)
    c, b = coil(), base()
    for kind in KINDS:
        whole(kind, pad(kind), c, b)
