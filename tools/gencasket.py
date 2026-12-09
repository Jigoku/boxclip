#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the caskets: small chests that open when landed on and throw
out gems (entities/caskets.lua), in three styles.

    python3 tools/gencasket.py [out dir]
        (default: src/data/images/caskets)

For each style (chest, jewel, strongbox):
    <style>.png         closed, whole (50x42): the casket's size, and its
                        picture in the editor's texture menu
    <style>_base.png    the box (50x26), the bottom of the whole
    <style>_lid.png     the lid (50x16), the top of the whole, drawn
                        flattening towards its hinge as it opens
    <style>_inside.png  the lid's inside (50x16), drawn flipped above the
                        hinge once it's past upright
    <style>_mouth.png   the open box's dark inside with a warm glow (50x5),
                        drawn over the box's top edge when open

    chest       wooden planks, gold bands and corners, a domed lid
    jewel       red lacquer, a gold plinth and feet, a gem on the lid
    strongbox   blue-grey steel with rivets, a handle, a gold hasp

Needs Pillow; uses the drawing helpers in genprops.py.
"""
import os
import sys

from PIL import ImageChops

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, SS, a  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "caskets")

W = 50
BH = 26      # the box's height
LH = 16      # the lid's height

WOOD = [(200, 136, 78), (160, 98, 50), (112, 64, 32), (58, 32, 16)]
GOLD = [(255, 240, 150), (240, 196, 60), (184, 128, 24), (90, 56, 10)]
RED = [(240, 96, 110), (196, 40, 66), (128, 18, 44), (60, 6, 22)]
IRON = [(176, 190, 206), (118, 132, 152), (72, 82, 100), (30, 34, 44)]


def lightramp(cv, c, top, bottom):
    return cv.ramp([(0, c[0]), (0.3, c[1]), (1, c[2])], top, bottom)


def bolt(cv, x, y, r, m):
    cv.shape(lambda p: p.circle(x, y, r), m[1], m[3], 0.7)
    cv.paint(cv.mask(lambda p: p.circle(x - r * 0.3, y - r * 0.3, r * 0.45)), m[0])


def planks(cv, mask, c, x0, x1, y0, y1, n=4):
    """horizontal plank lines and grain over mask"""
    lines = cv.mask(lambda p: [p.line([(x0, y0 + (y1 - y0) * i / n), (x1, y0 + (y1 - y0) * i / n)], 0.8)
                               for i in range(1, n)])
    cv.paint(ImageChops.multiply(lines, mask), a(c[3], 150))
    hi = cv.mask(lambda p: [p.line([(x0, y0 + (y1 - y0) * i / n + 0.9), (x1, y0 + (y1 - y0) * i / n + 0.9)], 0.5)
                            for i in range(0, n)])
    cv.paint(ImageChops.multiply(hi, mask), a(c[0], 110))


def keyhole(cv, x, y, plate, size=1.0):
    s = size
    cv.shape(lambda p: p.rect(x - 4.5 * s, y - 5 * s, x + 4.5 * s, y + 5.5 * s, r=1.6 * s), lightramp(cv, plate, y - 5, y + 5), plate[3], 0.8)
    cv.paint(cv.mask(lambda p: (p.circle(x, y - 0.8 * s, 1.5 * s), p.poly([(x - 1 * s, y), (x + 1 * s, y), (x + 1.4 * s, y + 3.4 * s), (x - 1.4 * s, y + 3.4 * s)]))),
             (24, 14, 8))


# --- chest: wooden planks, gold bands, a domed lid ---

def chest_base():
    cv = Canvas(W, BH)
    body = cv.shape(lambda p: p.rect(1, 0.6, W - 1, BH - 0.8, r=1.5), lightramp(cv, WOOD, 0, BH), WOOD[3], 1.0)
    planks(cv, body, WOOD, 1, W - 1, 0.6, BH - 0.8, 3)
    for x in (6.5, W - 6.5):
        cv.shape(lambda p, x=x: p.rect(x - 3, 0.6, x + 3, BH - 0.8), lightramp(cv, GOLD, 0, BH), GOLD[3], 0.7)
        bolt(cv, x, 5, 1.1, GOLD)
        bolt(cv, x, BH - 5, 1.1, GOLD)
    keyhole(cv, W / 2, 6.5, GOLD)
    return cv


def chest_lid(inside=False):
    cv = Canvas(W, LH)
    dome = lambda p: (p.ellipse(1, 1, W - 1, LH * 2 - 1), )  # noqa: E731
    m = cv.mask(lambda p: p.rect(1, 1, W - 1, LH - 0.6, r=0))
    m = ImageChops.multiply(m, cv.mask(dome))
    if inside:
        cv.shape(m, cv.ramp([(0, (70, 30, 40)), (1, (120, 50, 60))], 0, LH), WOOD[3], 1.0)
        cv.paint(cv.mask(lambda p: p.rect(4, LH - 4, W - 4, LH - 1.2)), a(WOOD[2], 255))
        return cv
    cv.shape(m, lightramp(cv, WOOD, 0, LH), WOOD[3], 1.0)
    planks(cv, m, WOOD, 1, W - 1, 1, LH, 3)
    for x in (6.5, W - 6.5):
        band = ImageChops.multiply(cv.mask(lambda p, x=x: p.rect(x - 3, 0, x + 3, LH)), m)
        cv.paint(cv.grow(band, 0.6), GOLD[3])
        cv.paint(band, lightramp(cv, GOLD, 0, LH))
    rim = cv.mask(lambda p: p.rect(1, LH - 3.2, W - 1, LH - 0.6))
    cv.paint(rim, lightramp(cv, GOLD, LH - 3, LH))
    cv.paint(cv.mask(lambda p: p.line([(1.5, LH - 3.4), (W - 1.5, LH - 3.4)], 0.7)), GOLD[3])
    return cv


# --- jewel box: red lacquer, gold filigree trim, a gem on the lid ---

def jewel_base():
    cv = Canvas(W, BH)
    body = cv.shape(lambda p: p.rect(2.5, 0.6, W - 2.5, BH - 3.5, r=2.5), lightramp(cv, RED, 0, BH - 3), RED[3], 1.0)
    # a gold plinth and feet
    cv.shape(lambda p: (p.rect(1, BH - 6, W - 1, BH - 3, r=1), p.rect(3, BH - 4, 9, BH - 0.6, r=1), p.rect(W - 9, BH - 4, W - 3, BH - 0.6, r=1)),
             lightramp(cv, GOLD, BH - 6, BH), GOLD[3], 0.8)
    # a framed panel
    panel = cv.mask(lambda p: p.rect(7, 4, W - 7, BH - 9, r=2))
    ring = ImageChops.subtract(cv.grow(panel, 0.8), panel)
    cv.paint(ring, GOLD[1])
    cv.paint(panel, a(RED[2], 120))
    # filigree: little curls either side of the keyhole
    for sx in (-1, 1):
        cv.paint(cv.mask(lambda p, sx=sx: p.line([(W / 2 + sx * 6, 11), (W / 2 + sx * 10, 9), (W / 2 + sx * 14, 11), (W / 2 + sx * 12.5, 13.5), (W / 2 + sx * 11, 12)], 0.8)), GOLD[0])
    keyhole(cv, W / 2, 10.5, GOLD, 0.8)
    cv.paint(cv.mask(lambda p: p.line([(5, 2.2), (W - 5, 2.2)], 0.8)), a(RED[0], 160))
    return cv


def jewel_lid(inside=False):
    cv = Canvas(W, LH)
    shape = lambda p: (p.rect(1.5, LH - 5, W - 1.5, LH - 0.6, r=1.2), p.rect(5, 3, W - 5, LH - 3, r=3))  # noqa: E731
    if inside:
        m = cv.mask(shape)
        cv.shape(m, cv.ramp([(0, (90, 20, 50)), (1, (170, 40, 80))], 0, LH), RED[3], 1.0)
        return cv
    m = cv.shape(shape, lightramp(cv, RED, 2, LH), RED[3], 1.0)
    cv.shape(lambda p: p.rect(1.5, LH - 5, W - 1.5, LH - 0.6, r=1.2), lightramp(cv, GOLD, LH - 5, LH), GOLD[3], 0.8)
    # the gem on top
    gx, gy = W / 2, 4.8
    cv.shape(lambda p: p.poly([(gx - 5, gy), (gx - 2.6, gy - 3.6), (gx + 2.6, gy - 3.6), (gx + 5, gy), (gx, gy + 4.6)]),
             (90, 186, 240), (20, 38, 96), 0.8)
    cv.paint(cv.mask(lambda p: p.poly([(gx - 2.6, gy - 3.6), (gx + 0.5, gy - 3.6), (gx - 1.2, gy), (gx - 5, gy)])), (200, 244, 255))
    cv.paint(cv.mask(lambda p: p.poly([(gx - 5, gy), (gx + 5, gy), (gx, gy + 4.6)])), a((44, 104, 196), 200))
    cv.paint(cv.mask(lambda p: p.line([(9, 4.6), (gx - 7, 4.6)], 0.7)), a(RED[0], 170))
    return cv


# --- strongbox: blue steel, rivets, a gold lock ---

def strong_base():
    cv = Canvas(W, BH)
    body = cv.shape(lambda p: p.rect(1, 0.6, W - 1, BH - 0.8, r=1.2), lightramp(cv, IRON, 0, BH), IRON[3], 1.0)
    # a raised panel with a bevel
    cv.paint(cv.mask(lambda p: p.rect(5, 4, W - 5, BH - 4, r=1)), a(IRON[3], 120))
    cv.paint(cv.mask(lambda p: p.rect(5.6, 4.6, W - 5.6, BH - 4.6, r=1)), lightramp(cv, IRON, 4, BH))
    cv.paint(cv.mask(lambda p: p.line([(6, 5.2), (W - 6, 5.2)], 0.6)), a(IRON[0], 200))
    for x in (2.8, W - 2.8):
        for y in (3, BH / 2, BH - 3):
            bolt(cv, x, y, 1.0, IRON)
    # a gold hasp hanging from the lid
    cv.shape(lambda p: p.rect(W / 2 - 3.5, 0, W / 2 + 3.5, 9, r=1.2), lightramp(cv, GOLD, 0, 9), GOLD[3], 0.8)
    keyhole(cv, W / 2, 14.5, GOLD, 0.75)
    return cv


def strong_lid(inside=False):
    cv = Canvas(W, LH)
    shape = lambda p: p.rect(0.8, 4, W - 0.8, LH - 0.6, r=2)  # noqa: E731
    if inside:
        cv.shape(shape, cv.ramp([(0, (40, 44, 56)), (1, (70, 76, 92))], 4, LH), IRON[3], 1.0)
        return cv
    cv.shape(shape, lightramp(cv, IRON, 4, LH), IRON[3], 1.0)
    # a handle on top
    cv.paint(cv.mask(lambda p: p.line([(W / 2 - 6, 4.5), (W / 2 - 5, 1.4), (W / 2 + 5, 1.4), (W / 2 + 6, 4.5)], 1.6)), IRON[3])
    cv.paint(cv.mask(lambda p: p.line([(W / 2 - 5.5, 3.8), (W / 2 - 4.6, 1.6), (W / 2 + 4.6, 1.6)], 0.6)), IRON[0])
    for x in (4, W / 2 - 9, W / 2 + 9, W - 4):
        bolt(cv, x, LH - 4.6, 0.9, IRON)
    cv.paint(cv.mask(lambda p: p.line([(3, 5.2), (W - 3, 5.2)], 0.6)), a(IRON[0], 200))
    return cv


def mouth(inset):
    cv = Canvas(W, 5)
    cv.paint(cv.mask(lambda p: p.rect(inset, 0.4, W - inset, 5, r=1)), (34, 18, 12))
    cv.paint(cv.mask(lambda p: p.rect(inset + 3, 0.6, W - inset - 3, 2.2, r=0.8)), (255, 214, 120, 210))
    return cv


# name, box, lid, the mouth's inset from the sides
STYLES = [
    ("chest", chest_base, chest_lid, 3),
    ("jewel", jewel_base, jewel_lid, 4.5),
    ("strongbox", strong_base, strong_lid, 3),
]


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, base, lid, inset in STYLES:
        b, top = base(), lid()
        whole = Canvas(W, LH + BH)
        whole.img.alpha_composite(top.img, (0, 0))
        whole.img.alpha_composite(b.img, (0, LH * SS))
        whole.save(name, OUT)
        b.save(name + "_base", OUT)
        top.save(name + "_lid", OUT)
        lid(True).save(name + "_inside", OUT)
        mouth(inset).save(name + "_mouth", OUT)
