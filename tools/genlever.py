#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the gate lever (entities/levers.lua), at rest and pulled.

    python3 tools/genlever.py [out dir]
        (default: src/data/images/levers)

    lever.png      36x56: metal base, shaft and a round red handle
    lever_on.png   36x56: the same lever pulled to the other side

Needs Pillow; uses the drawing helpers in genprops.py.
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, a, bolt  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "levers")

W, H = 36, 56
IRON = [(194, 204, 218), (132, 144, 162), (76, 84, 100), (28, 32, 42)]
RED = [(255, 104, 92), (220, 42, 42), (154, 20, 28), (72, 10, 18)]


def lever(pulled):
    cv = Canvas(W, H)
    cx = 18
    hx = 12 if pulled else 24
    hy = 15

    # A bolted foot and socket.
    cv.shape(lambda p: p.rect(3, H - 9, W - 3, H - 1, r=2),
             cv.ramp([(0, IRON[0]), (0.45, IRON[1]), (1, IRON[2])], H - 9, H),
             IRON[3], 1)
    for x in (8, W - 8):
        bolt(cv, x, H - 5, 1.5, IRON)
    cv.shape(lambda p: p.rect(11, H - 17, 25, H - 8, r=2),
             cv.ramp([(0, IRON[0]), (1, IRON[2])], 11, 25, False), IRON[3], 1)
    cv.shape(lambda p: p.circle(cx, H - 18, 5), IRON[1], IRON[3], 1)
    cv.paint(cv.mask(lambda p: p.circle(cx - 1, H - 19, 2)), IRON[0])

    # A bright-edged metal shaft leads up to the joystick-like ball.
    shaft = [(cx, H - 19), (hx, hy + 5)]
    cv.paint(cv.mask(lambda p: p.line(shaft, 4)), IRON[3])
    cv.paint(cv.mask(lambda p: p.line(shaft, 2)), IRON[0])
    cv.shape(lambda p: p.circle(hx, hy, 7), cv.ramp(
        [(0, RED[0]), (0.35, RED[1]), (1, RED[2])], hy - 7, hy + 7), RED[3], 1)
    cv.paint(cv.mask(lambda p: p.ellipse(hx - 3.5, hy - 4.5, hx - 0.5, hy - 1.5)), a(RED[0], 220))
    return cv


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    lever(False).save("lever", OUT)
    lever(True).save("lever_on", OUT)
