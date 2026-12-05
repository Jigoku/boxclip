#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the turret enemy: a security device in dark greys with a red
lens.

    python3 tools/genturret.py [out dir]
        (default: src/data/images/enemies/turret)

    base.png   the mount, standing on a surface (44x32); the head turns on
               its socket at (22, 14)
    head.png   the head, a dome with a barrel pointing right (40x24),
               turning about (12, 12); its lens, at (12, 12), is lit in game

Needs Pillow; uses the drawing helpers in genprops.py.
"""
import os
import sys

from PIL import ImageChops

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, a  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "enemies", "turret")

# light, mid, dark, outline: gunmetal, near black
STEEL = [(132, 138, 150), (84, 88, 98), (48, 50, 58), (16, 17, 21)]
DARK = [(78, 80, 90), (44, 45, 52), (28, 29, 34), (10, 10, 13)]
RED = [(255, 120, 110), (226, 34, 40), (140, 14, 22), (60, 6, 10)]


def screw(cv, x, y, r=1.3):
    cv.shape(lambda p: p.circle(x, y, r), STEEL[1], STEEL[3], 0.6)
    cv.shape(lambda p: p.circle(x - r * 0.3, y - r * 0.3, r * 0.4), STEEL[0])


def base():
    cv = Canvas(44, 32)
    across = [(0, DARK[2]), (0.25, DARK[0]), (0.55, DARK[1]), (1, DARK[3])]
    # the foot: a wide plate on the surface, screwed down
    cv.shape(lambda p: p.rect(1, 27, 43, 32, r=1.2), cv.ramp(across, 1, 43, False), DARK[3], 1)
    for x in (5, 39):
        screw(cv, x, 29.5)
    # the housing: a sloped armoured block
    house = cv.shape(lambda p: p.poly([(6, 28), (9, 15), (35, 15), (38, 28)]),
                     cv.ramp([(0, STEEL[1]), (0.4, DARK[0]), (1, DARK[2])], 15, 28), DARK[3], 1.2)
    # a bevel along its top edge, catching the light
    cv.paint(ImageChops.multiply(house, cv.mask(lambda p: p.rect(8, 15, 36, 16.6))), a(STEEL[0], 200))
    # vent slits
    for x in (13, 16, 19):
        cv.shape(lambda p, x=x: p.rect(x, 19, x + 1.6, 25, r=0.6), DARK[3])
    # a red warning stripe and a status pip on the right
    cv.shape(lambda p: p.poly([(24, 25.5), (36.2, 25.5), (36.7, 23.5), (24, 23.5)]), RED[2], DARK[3], 0.5)
    cv.shape(lambda p: p.circle(31, 19.5, 1.6), RED[1], DARK[3], 0.7)
    cv.shape(lambda p: p.circle(30.6, 19.1, 0.6), RED[0])
    # the socket the head sits in
    cv.shape(lambda p: p.ellipse(10, 11, 34, 18), cv.ramp(across, 10, 34, False), DARK[3], 1)
    cv.shape(lambda p: p.ellipse(13, 12.4, 31, 16), DARK[3])
    cv.save("base", OUT)


def head():
    cv = Canvas(40, 24)
    cx, cy = 12, 12
    # the barrel: a shroud, then the bore with cooling rings and a muzzle
    down = [(0, STEEL[0]), (0.35, STEEL[1]), (1, DARK[3])]
    cv.shape(lambda p: p.rect(cx, cy - 4, 31, cy + 4, r=1), cv.ramp(down, cy - 4, cy + 4), DARK[3], 1)
    cv.shape(lambda p: p.rect(29, cy - 2.4, 38, cy + 2.4, r=0.6), cv.ramp(down, cy - 2.4, cy + 2.4), DARK[3], 0.9)
    for x in (19, 22.5, 26):
        cv.shape(lambda p, x=x: p.rect(x, cy - 4.6, x + 1.4, cy + 4.6, r=0.4), DARK[2])
    cv.shape(lambda p: p.rect(36, cy - 3, 39, cy + 3, r=0.6), cv.ramp(down, cy - 3, cy + 3), DARK[3], 0.8)
    cv.shape(lambda p: p.rect(38, cy - 1.1, 39.4, cy + 1.1), DARK[3])
    # the dome, lit from the top left
    dome = cv.shape(lambda p: p.circle(cx, cy, 10), cv.ramp([(0, STEEL[1]), (0.45, DARK[0]), (1, DARK[3])],
                                                             cy - 10, cy + 10), DARK[3], 1.2)
    shine = cv.mask(lambda p: p.ellipse(cx - 7.5, cy - 8.5, cx + 2, cy - 3))
    cv.paint(ImageChops.multiply(dome, shine), a(STEEL[0], 110))
    # a red band across the dome, and the lens's dark rim; the lens itself
    # is lit in game
    band = cv.mask(lambda p: p.rect(cx - 10, cy + 4.2, cx + 10, cy + 5.8))
    cv.paint(ImageChops.multiply(dome, band), RED[2])
    cv.shape(lambda p: p.circle(cx, cy, 4.2), DARK[3])
    cv.shape(lambda p: p.circle(cx, cy, 3.1), RED[3])
    cv.shape(lambda p: p.circle(cx - 1, cy - 1, 0.9), a(RED[0], 120))
    cv.save("head", OUT)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    base()
    head()
