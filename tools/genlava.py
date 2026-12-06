#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the lava material, lava.png.

    python3 tools/genlava.py [out dir]   (default: src/data/images/materials)

Needs Pillow. The image tiles both ways (the game scrolls it slowly to make
the lava flow): molten orange and yellow with darker cooling crust in
veins. Seeded, so a run gives the same image every time.
"""
import math
import os
import random
import sys
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "src", "data", "images", "materials")
SIZE = 128


def noise(size, cell, seed):
    """value noise wrapping both ways, smoothly interpolated: 0..1"""
    rnd = random.Random(seed)
    n = size // cell
    grid = [[rnd.random() for _ in range(n)] for _ in range(n)]

    def smooth(t):
        return t * t * (3 - 2 * t)

    def f(x, y):
        gx, gy = x / cell, y / cell
        x0, y0 = int(gx) % n, int(gy) % n
        x1, y1 = (x0 + 1) % n, (y0 + 1) % n
        tx, ty = smooth(gx - int(gx)), smooth(gy - int(gy))
        a = grid[y0][x0] + (grid[y0][x1] - grid[y0][x0]) * tx
        b = grid[y1][x0] + (grid[y1][x1] - grid[y1][x0]) * tx
        return a + (b - a) * ty
    return f


# dark crust, red, orange, yellow, near white
RAMP = [(0.0, (70, 12, 4)), (0.3, (150, 25, 5)), (0.55, (230, 80, 10)),
        (0.8, (255, 170, 30)), (1.0, (255, 235, 140))]


def ramp(t):
    t = max(0.0, min(1.0, t))
    for (a, ca), (b, cb) in zip(RAMP, RAMP[1:]):
        if t <= b:
            k = (t - a) / (b - a)
            return tuple(round(ca[i] + (cb[i] - ca[i]) * k) for i in range(3))
    return RAMP[-1][1]


def main():
    octaves = [(noise(SIZE, 32, 1), 0.45), (noise(SIZE, 16, 2), 0.35), (noise(SIZE, 8, 3), 0.2)]
    veins = noise(SIZE, 16, 4)
    warpx, warpy = noise(SIZE, 32, 5), noise(SIZE, 32, 6)
    img = Image.new("RGB", (SIZE, SIZE))
    px = img.load()
    for y in range(SIZE):
        for x in range(SIZE):
            heat = sum(f(x, y) * w for f, w in octaves)
            # crust where the (warped) vein noise crosses its middle: thin
            # dark lines, wandering rather than round
            wx, wy = (x + warpx(x, y) * 24) % SIZE, (y + warpy(x, y) * 24) % SIZE
            v = abs(veins(wx, wy) - 0.5) * 2
            crust = max(0.0, 1 - v * 5)
            heat = heat * (1 - 0.7 * crust)
            px[x, y] = ramp((heat - 0.25) * 1.6)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "lava.png")
    img.save(path)
    print(path)


if __name__ == "__main__":
    main()
