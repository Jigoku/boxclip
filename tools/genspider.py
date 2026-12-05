#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the spider enemy: a robotic claw on a cable, in the turret's
dark greys with a red lens.

    python3 tools/genspider.py [out dir]
        (default: src/data/images/enemies/spider)

    mount.png  the bracket it hangs from, on a ceiling (30x10); the cable
               leaves it at (15, 10)
    body.png   the body (36x26); the cable meets it at (18, 0), its lens
               at (18, 15) is lit in game, and the claws hinge at
               (5, 20) and (31, 20)
    claw.png   one claw (12x30), hanging from its hinge at (4, 3), the
               tip hooked inward (to the right); the left claws are it
               mirrored

Needs Pillow; uses the drawing helpers in genprops.py.
"""
import os
import sys

from PIL import ImageChops

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, a  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "enemies", "spider")

# light, mid, dark, outline: gunmetal, near black, as the turret's
STEEL = [(132, 138, 150), (84, 88, 98), (48, 50, 58), (16, 17, 21)]
DARK = [(78, 80, 90), (44, 45, 52), (28, 29, 34), (10, 10, 13)]
RED = [(255, 120, 110), (226, 34, 40), (140, 14, 22), (60, 6, 10)]


def screw(cv, x, y, r=1.1):
    cv.shape(lambda p: p.circle(x, y, r), STEEL[1], STEEL[3], 0.5)
    cv.shape(lambda p: p.circle(x - r * 0.3, y - r * 0.3, r * 0.4), STEEL[0])


def mount():
    cv = Canvas(30, 10)
    across = [(0, DARK[2]), (0.3, DARK[0]), (0.6, DARK[1]), (1, DARK[3])]
    cv.shape(lambda p: p.rect(0.5, 0, 29.5, 4, r=0.8), cv.ramp(across, 0, 30, False), DARK[3], 0.8)
    cv.shape(lambda p: p.poly([(8, 3.5), (22, 3.5), (18, 9.6), (12, 9.6)]),
             cv.ramp([(0, STEEL[1]), (1, DARK[2])], 3.5, 9.6), DARK[3], 0.8)
    for x in (4, 26):
        screw(cv, x, 2)
    # the winch's red stripe
    cv.shape(lambda p: p.rect(11.5, 5.4, 18.5, 6.6), RED[2])
    cv.save("mount", OUT)


def body():
    cv = Canvas(36, 26)
    # the chassis: a rounded, faceted shell, lit from the top left
    shell = cv.shape(lambda p: p.poly([(6, 4), (30, 4), (35, 12), (31, 22), (5, 22), (1, 12)]),
                     cv.ramp([(0, STEEL[1]), (0.35, DARK[0]), (1, DARK[3])], 4, 22), DARK[3], 1.1)
    shine = cv.mask(lambda p: p.poly([(7, 5), (22, 5), (18, 8), (5, 8)]))
    cv.paint(ImageChops.multiply(shell, shine), a(STEEL[0], 120))
    # the cable's collar on top
    cv.shape(lambda p: p.rect(14, 0, 22, 5, r=1), cv.ramp([(0, STEEL[0]), (1, DARK[2])], 14, 22, False), DARK[3], 0.8)
    # vents either side of the lens
    for x in (8, 11, 25, 28):
        cv.shape(lambda p, x=x: p.rect(x - 0.6, 10, x + 0.6, 17, r=0.5), DARK[3])
    # the lens's dark rim; lit in game
    cv.shape(lambda p: p.circle(18, 15, 4.6), DARK[3])
    cv.shape(lambda p: p.circle(18, 15, 3.4), RED[3])
    # hinges for the claws
    for x in (5, 31):
        cv.shape(lambda p, x=x: p.circle(x, 20, 2.6), cv.ramp([(0, STEEL[0]), (1, DARK[2])], 17, 23), DARK[3], 0.7)
        screw(cv, x, 20, 0.9)
    cv.save("body", OUT)


def claw():
    cv = Canvas(12, 30)
    down = [(0, DARK[2]), (0.35, STEEL[1]), (0.6, DARK[0]), (1, DARK[3])]
    # the upper segment, a joint, then the hooked lower one
    cv.shape(lambda p: p.line([(4, 3), (3.4, 15)], 3.6), cv.ramp(down, 1.5, 6, False), DARK[3], 0.8)
    cv.shape(lambda p: p.poly([(1.6, 15), (5.4, 15), (7.6, 24), (10.6, 27.5), (9.4, 29.4), (5.2, 26.6)]),
             cv.ramp(down, 1.5, 10, False), DARK[3], 0.8)
    cv.shape(lambda p: p.circle(3.5, 15, 2.2), cv.ramp([(0, STEEL[0]), (1, DARK[2])], 13, 17), DARK[3], 0.6)
    # a red edge along the grip, and the hinge pin
    grip = cv.mask(lambda p: p.line([(5.6, 19), (8.2, 25.6)], 0.9))
    cv.paint(grip, RED[2])
    screw(cv, 4, 3, 1.4)
    cv.save("claw", OUT)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    mount()
    body()
    claw()
