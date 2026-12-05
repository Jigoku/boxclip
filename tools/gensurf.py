#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate platform surfaces 0005.png to 0011.png.

    python3 tools/gensurf.py [out dir]   (default: src/data/images/surfaces)

Needs Pillow. The game tints surfaces with the theme's top colour, so these
are greyscale with alpha. Each tiles left to right: everything that varies
along x is periodic in the image width. A surface is drawn centred on the
platform's top edge, so its middle row is the edge. Seeded, so a run gives
the same images every time.
"""
import math
import os
import random
import sys
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "src", "data", "images", "surfaces")


def periodic(width, seed, terms=4, base=1):
    """a smooth 1D curve over x in [0, width) that wraps: -1..1"""
    rnd = random.Random(seed)
    waves = [(base * (k + 1) + rnd.randint(0, 2), rnd.random() * math.tau, 1 / (k + 1)) for k in range(terms)]
    total = sum(a for _, _, a in waves)

    def f(x):
        return sum(a * math.sin(freq * math.tau * x / width + ph) for freq, ph, a in waves) / total
    return f


def noise2(width, height, seed, cell=6):
    """value noise, wrapping in x: 0..1"""
    rnd = random.Random(seed)
    cols = max(1, width // cell)
    rows = height // cell + 2
    grid = [[rnd.random() for _ in range(cols)] for _ in range(rows)]

    def smooth(t):
        return t * t * (3 - 2 * t)

    def f(x, y):
        gx, gy = x / width * cols, y / cell
        x0, y0 = int(gx) % cols, int(gy)
        x1 = (x0 + 1) % cols
        tx, ty = smooth(gx - int(gx)), smooth(gy - y0)
        y1 = min(y0 + 1, rows - 1)
        a = grid[y0][x0] * (1 - tx) + grid[y0][x1] * tx
        b = grid[y1][x0] * (1 - tx) + grid[y1][x1] * tx
        return a * (1 - ty) + b * ty
    return f


def save(img, n):
    img.save(f"{OUT}/{n:04d}.png")


def la(w, h):
    return Image.new("LA", (w, h), (0, 0))


def blend_shade(px, x, y, v, a):
    """write grey v (0..255) at alpha a (0..255), keeping the higher alpha"""
    if 0 <= y < px.height and 0 <= x < px.width:
        old = px.getpixel((x, y))
        if a >= old[1]:
            px.putpixel((x, y), (int(max(0, min(255, v))), int(max(0, min(255, a)))))


# 5: moss cap with hanging vines
def moss():
    w, h = 120, 48
    img = la(w, h)
    top = periodic(w, 51, 5, 2)
    tex = noise2(w, h, 52, 4)
    rnd = random.Random(53)
    # the cap: a soft lumpy band across the top half
    for x in range(w):
        edge = 29 + 3 * top(x)
        for y in range(h):
            if 15 <= y <= edge:
                v = 150 + 100 * tex(x, y) - (y - 15) * 2
                a = 255 if y < edge - 1 else 140
                blend_shade(img, x, y, v, a)
    # vines: wavy strands of uneven length, wrapping in x
    for i in range(7):
        vx = (i * w // 7 + rnd.randint(-4, 4)) % w
        length = rnd.randint(6, h - 30)
        sway = rnd.random() * math.tau
        for dy in range(length):
            y = 22 + dy
            x = vx + round(1.5 * math.sin(dy / 4 + sway))
            for t in (0, 1):
                blend_shade(img, (x + t) % w, y, 130 + 60 * tex(x, y), 230 - dy * 3)
            if dy % 6 == 3:  # leaves
                side = 1 if (dy // 6) % 2 else -1
                for k in range(1, 4):
                    blend_shade(img, (x + side * k) % w, y - (k > 1), 200, 220 - dy * 3)
    return img


# 6: snow drift with icy drips
def snow():
    w, h = 120, 40
    img = la(w, h)
    top = periodic(w, 61, 4, 2)
    tex = noise2(w, h, 62, 8)
    rnd = random.Random(63)
    for x in range(w):
        crest = 6 + 4 * top(x)
        bottom = 22 + 2 * top((x * 3) % w)
        for y in range(h):
            if crest <= y <= bottom:
                shade = 255 - max(0, y - crest - 6) * 4 - 25 * tex(x, y)
                a = 255 if y > crest + 1 else 170
                blend_shade(img, x, y, shade, a)
    # drips: tapering, slightly blue-grey (darker) icy points
    for i in range(9):
        x0 = (i * w // 9 + rnd.randint(-3, 3)) % w
        length = rnd.randint(4, 14)
        width = rnd.choice((2, 3))
        for dy in range(length):
            half = width * (1 - dy / length)
            for dx in range(-2, 3):
                if abs(dx) <= half:
                    blend_shade(img, (x0 + dx) % w, 21 + dy, 215 - dy * 4, 255 - dy * 8)
    return img


# 7: cobbled capstones
def cobble():
    w, h = 96, 28
    img = la(w, h)
    tex = noise2(w, h, 72, 3)
    stones = [(0, 22), (22, 26), (48, 20), (68, 28)]  # x, width: fills 96
    for sx, sw in stones:
        for x in range(sx + 1, sx + sw - 1):
            u = (x - sx) / sw  # 0..1 across the stone
            dome = math.sin(u * math.pi)
            topy = 7 - 4 * dome
            for y in range(int(topy), 21):
                light = 235 - (y - topy) * 4 + 30 * (0.5 - u) - 35 * tex(x % w, y)
                edge = y < topy + 1
                blend_shade(img, x % w, y, light, 170 if edge else 255)
        # mortar gap shadow at the stone's right
        for y in range(6, 21):
            blend_shade(img, (sx + sw - 1) % w, y, 70, 200)
    # a soft shadow line under the stones
    for x in range(w):
        blend_shade(img, x, 21, 60, 160)
        blend_shade(img, x, 22, 60, 70)
    return img


# 8: wooden plank edge with nails
def plank():
    w, h = 128, 24
    img = la(w, h)
    grain = periodic(w, 81, 6, 1)
    tex = noise2(w, h, 82, 5)
    for x in range(w):
        for y in range(4, 18):
            g = math.sin((y + 3 * grain(x)) * 1.7) * 0.5 + 0.5
            v = 150 + 70 * g + 25 * tex(x, y)
            if y == 4:
                v = 245  # lit top edge
            if y >= 16:
                v = 90   # dark lower edge
            blend_shade(img, x, y, v, 255)
    # board joints and nails, two boards per tile
    for jx in (0, 64):
        for y in range(4, 18):
            blend_shade(img, jx, y, 60, 255)
        for nx in (jx + 6, jx + 57):
            for dx, dy, v in ((0, 0, 70), (1, 0, 90), (0, 1, 90), (1, 1, 230)):
                blend_shade(img, nx + dx, 10 + dy, v, 255)
    return img


# 9: grass tufts with small flowers
def tufts():
    w, h = 120, 36
    img = la(w, h)
    rnd = random.Random(91)
    base = 21
    # a thin turf line
    for x in range(w):
        for y in range(base - 2, base + 4):
            blend_shade(img, x, y, 170 - (y - base) * 12, 255)
    # tufts of blades leaning a little
    for i in range(11):
        cx = (i * w // 11 + rnd.randint(-3, 3)) % w
        for b in range(rnd.randint(4, 7)):
            length = rnd.randint(6, 16)
            lean = rnd.uniform(-0.45, 0.45)
            for dy in range(length):
                x = cx + b - 3 + round(lean * dy)
                blend_shade(img, x % w, base - 1 - dy, 160 + dy * 5, 255)
    # flowers: small light crosses with a dark centre
    for i in range(5):
        fx = (i * w // 5 + 11 + rnd.randint(-4, 4)) % w
        fy = base - rnd.randint(10, 15)
        for dy in range(0, base - fy):  # stalk
            blend_shade(img, fx % w, fy + dy, 140, 255)
        for dx, dy in ((0, -2), (-2, 0), (2, 0), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1)):
            blend_shade(img, (fx + dx) % w, fy + dy, 255, 255)
        blend_shade(img, fx % w, fy, 90, 255)
    return img


# 10: goo with drips and bubbles
def goo():
    w, h = 120, 44
    img = la(w, h)
    top = periodic(w, 101, 3, 1)
    rnd = random.Random(102)
    level = [13 + 3 * top(x) for x in range(w)]
    bottom = [25 + 2 * top((x * 2) % w) for x in range(w)]
    # long drips with round ends
    drips = []
    for i in range(6):
        drips.append(((i * w // 6 + rnd.randint(-6, 6)) % w, rnd.randint(6, 20), rnd.choice((2, 3, 4))))
    for dx0, length, r in drips:
        for x in range(dx0 - r, dx0 + r + 1):
            xx = x % w
            reach = bottom[xx] + length * math.sqrt(max(0, 1 - ((x - dx0) / (r + 0.5)) ** 2))
            bottom[xx] = max(bottom[xx], reach)
    for x in range(w):
        for y in range(h):
            if level[x] <= y <= bottom[x]:
                depth = (y - level[x]) / max(1, bottom[x] - level[x])
                v = 235 - 90 * depth
                if y < level[x] + 2:
                    v = 255  # glossy top
                blend_shade(img, x, y, v, 255)
    # glossy highlights: short light dashes in the goo, and one on each
    # drip's round end
    for i in range(8):
        bx = (i * w // 8 + rnd.randint(0, 8)) % w
        by = 18 + rnd.randint(0, 4)
        for dx in range(rnd.choice((2, 3))):
            blend_shade(img, (bx + dx) % w, by, 255, 255)
    for dx0, length, r in drips:
        if r >= 3:
            blend_shade(img, (dx0 - 1) % w, int(bottom[dx0 % w]) - r, 250, 255)
    return img


# 11: riveted metal strip
def metal():
    w, h = 64, 22
    img = la(w, h)
    tex = noise2(w, h, 111, 2)
    for x in range(w):
        for y in range(4, 18):
            v = 190 + 20 * tex(x, y)
            if y == 4:
                v = 250  # bevel light
            elif y == 5:
                v = 225
            elif y == 16:
                v = 110
            elif y == 17:
                v = 80   # bevel shadow
            blend_shade(img, x, y, v, 255)
    # a faint brushed line and rivets every 32px
    for x in range(w):
        blend_shade(img, x, 11, 175, 255)
    for rx in (8, 40):
        for dx in range(-2, 3):
            for dy in range(-2, 3):
                d = dx * dx + dy * dy
                if d <= 5:
                    light = 245 if dx + dy < 0 else (120 if dx + dy > 1 else 190)
                    blend_shade(img, rx + dx, 10 + dy, light, 255)
    return img


for n, make in enumerate((moss, snow, cobble, plank, tufts, goo, metal), start=5):
    save(make(), n)
print("ok")
