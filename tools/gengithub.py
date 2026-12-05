#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the GitHub mark for the title screen's About menu, where it
links to the project's GitHub page.

    python3 tools/gengithub.py [out file]
        (default: src/data/images/ui/github.png)

    github.png  the mark, white on transparent (64x64), tinted in game

The outline is GitHub's "mark-github" Octicon (MIT licence, (c) GitHub,
Inc.), used as GitHub's logo guidelines allow, to link to GitHub. It is
drawn from its SVG path, supersampled, with Pillow.
"""
import math
import os
import re
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "src", "data", "images", "ui", "github.png")

SIZE = 64
SCALE = 8  # supersampling

# mark-github, on a 16x16 grid
PATH = ("M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 "
        "0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15"
        "-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51"
        "-1.06-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 "
        ".67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82"
        ".44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54"
        ".73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0 0 16 8c0"
        "-4.42-3.58-8-8-8z")


def tokens(path):
    for t in re.findall(r"[MCcAz]|-?(?:\d+\.?\d*|\.\d+)", path):
        yield t if t.isalpha() else float(t)


def cubic(p0, p1, p2, p3, steps=16):
    for i in range(1, steps + 1):
        t = i / steps
        u = 1 - t
        yield (u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
               u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1])


def arc(p0, r, sweep, p1, steps=48):
    """a circular arc of radius r from p0 to p1 (the small one; sweep 1 is
    clockwise on screen)"""
    mx, my = (p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    d = math.hypot(dx, dy)
    h = math.sqrt(max(0.0, r * r - (d / 2) ** 2))
    # the centre, on the side that makes the arc turn the right way
    sign = 1 if sweep else -1
    cx, cy = mx - sign * h * dy / d, my + sign * h * dx / d
    a0 = math.atan2(p0[1] - cy, p0[0] - cx)
    a1 = math.atan2(p1[1] - cy, p1[0] - cx)
    da = a1 - a0
    if sweep and da < 0:
        da += 2 * math.pi
    if not sweep and da > 0:
        da -= 2 * math.pi
    for i in range(1, steps + 1):
        a = a0 + da * i / steps
        yield (cx + r * math.cos(a), cy + r * math.sin(a))


def outline():
    t = list(tokens(PATH))
    pts, i, cmd = [], 0, None
    cur = (0.0, 0.0)
    while i < len(t):
        if isinstance(t[i], str):
            cmd = t[i]
            i += 1
            if cmd == "z":
                continue
        if cmd == "M":
            cur = (t[i], t[i + 1])
            pts.append(cur)
            i += 2
        elif cmd in "Cc":
            n = t[i:i + 6]
            if cmd == "c":
                n = [n[0] + cur[0], n[1] + cur[1], n[2] + cur[0], n[3] + cur[1], n[4] + cur[0], n[5] + cur[1]]
            p1, p2, p3 = (n[0], n[1]), (n[2], n[3]), (n[4], n[5])
            pts.extend(cubic(cur, p1, p2, p3))
            cur = p3
            i += 6
        elif cmd == "A":
            r, _, _, _, sweep, x, y = t[i:i + 7]
            pts.extend(arc(cur, r, int(sweep), (x, y)))
            cur = (x, y)
            i += 7
    return pts


def main():
    big = SIZE * SCALE
    im = Image.new("L", (big, big), 0)
    k = big / 16
    ImageDraw.Draw(im).polygon([(x * k, y * k) for x, y in outline()], fill=255)
    mask = im.resize((SIZE, SIZE), Image.LANCZOS)
    out = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    out.putalpha(mask)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    out.save(OUT)


if __name__ == "__main__":
    main()
