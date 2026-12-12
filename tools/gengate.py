#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the gate: an iron portcullis that slides up into a stone
housing.

    python3 tools/gengate.py [out dir]
        (default: src/data/images/gates)

    housing.png  the stone lintel at its top, the bars slide up into it
                 (32x22)
    bars.png     the bars, a tile repeated down the gate's height (32x32;
                 its top and bottom meet)
    tips.png     the spiked ends under the bars (32x10)

Needs Pillow; uses the drawing helpers in genprops.py.
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import IRON, STONE, Canvas, IMAGES, a, bolt  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "gates")

# the bars' middles, across the gate
BARS = (6, 16, 26)


def across(cv, x0, x1, metal=IRON):
    """a bar's shading, lit on its left"""
    return cv.ramp([(0, metal[0]), (0.4, metal[1]), (1, metal[2])], x0, x1, False)


def housing():
    cv = Canvas(32, 22)
    cv.shape(lambda p: p.rect(0.5, 0.5, 31.5, 21.5, r=1.5),
             cv.ramp([(0, STONE[0]), (0.5, STONE[1]), (1, STONE[2])], 0, 22), STONE[3], 1)
    # its blocks' joints
    for pts in (([(1, 11), (31, 11)]), ([(11, 1), (11, 11)]), ([(22, 1), (22, 11)]), ([(16, 11), (16, 21)])):
        cv.paint(cv.mask(lambda p, pts=pts: p.line(pts, 0.7)), a(STONE[3], 170))
    # the slot the bars go up into
    cv.shape(lambda p: p.rect(3, 17, 29, 21.5, r=0.6), (22, 20, 18))
    cv.save("housing", OUT)


def bars():
    cv = Canvas(32, 32)
    # a crossbar, behind the uprights
    cv.shape(lambda p: p.rect(0, 13, 32, 19), cv.ramp([(0, IRON[0]), (0.5, IRON[1]), (1, IRON[2])], 13, 19), IRON[3], 0.8)
    # the uprights run off the top and bottom, so the tile repeats
    for x in BARS:
        cv.shape(lambda p, x=x: p.rect(x - 2.2, -2, x + 2.2, 34), across(cv, x - 2.2, x + 2.2), IRON[3], 0.9)
        bolt(cv, x, 16, 1.5)
    cv.save("bars", OUT)


def tips():
    cv = Canvas(32, 10)
    for x in BARS:
        cv.shape(lambda p, x=x: p.poly([(x - 2.2, -1), (x + 2.2, -1), (x + 2.2, 3), (x, 9.5), (x - 2.2, 3)]),
                 across(cv, x - 2.2, x + 2.2), IRON[3], 0.9)
    cv.save("tips", OUT)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    housing()
    bars()
    tips()
