#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the checkpoint devices (entities/checkpoints.lua): four styles,
each dormant and switched on, and a soft glow for their light.

    python3 tools/gencheckpoint.py [out dir]
        (default: src/data/images/checkpoints)

For each style:
    <style>.png      dormant: the checkpoint's size, and its picture in the
                     editor's texture menu
    <style>_on.png   switched on, the same size; what moves (the beam,
                     the light column, sparks, the rings) is drawn in game

    beacon   50x124  a lamp post: a caged lamp on top, dim red, then green
                     (the beam turns round the lamp's middle, 25,22)
    pad      104x60  a teleporter pad with two prongs: its ring and the
                     prongs' tips light (the column rises from y 46,
                     between x 14 and 90)
    tesla    54x116  a coil on a stand with a ball on top, grey, then
                     charged (sparks come off the ball, 27,20)
    gyro     76x104  a cradle on a pedestal holding a core, dark, then lit
                     (the rings turn round the core, 38,36)

    glow.png 64x64   a soft white blob, tinted and scaled in game

The crystal (crystal.png) is the original checkpoint and isn't generated.
Needs Pillow; uses the drawing helpers in genprops.py.
"""
import os
import sys

from PIL import ImageChops, ImageFilter

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, SS, a, bolt  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "checkpoints")

# light, mid, dark, outline
STEEL = [(196, 206, 220), (132, 144, 162), (78, 86, 104), (28, 32, 42)]
BRASS = [(255, 236, 160), (222, 178, 70), (150, 108, 30), (70, 46, 10)]
COPPER = [(250, 186, 140), (208, 120, 70), (140, 70, 36), (64, 28, 12)]
# the light off and on
OFF = [(150, 70, 70), (96, 36, 40), (56, 20, 26)]
ON = [(230, 255, 230), (120, 255, 150), (30, 190, 90)]


def lightramp(cv, c, top, bottom, vertical=True):
    return cv.ramp([(0, c[0]), (0.3, c[1]), (1, c[2])], top, bottom, vertical)


def sideramp(cv, c, left, right):
    """a rounded metal look across a part: dark, light, mid, dark"""
    return cv.ramp([(0, c[2]), (0.3, c[0]), (0.6, c[1]), (1, c[2])], left, right, False)


def glowing(cv, mask, on, blur=3, alpha=200):
    """a soft halo around mask, in the light's colour"""
    halo = cv.grow(mask, blur / 2).filter(ImageFilter.GaussianBlur(blur * SS))
    cv.paint(halo, a(on[1], alpha))


def light(cv, x, y, r, on):
    """a round lens: dim when off, bright with a halo when on"""
    c = ON if on else OFF
    m = cv.mask(lambda p: p.circle(x, y, r))
    if on:
        glowing(cv, m, ON, r * 0.6, 170)
    cv.shape(m, cv.ramp([(0, c[0]), (0.45, c[1]), (1, c[2])], y - r, y + r), STEEL[3], 0.8)
    cv.paint(cv.mask(lambda p: p.circle(x - r * 0.35, y - r * 0.35, r * 0.3)), a(c[0], 220 if on else 120))
    return m


# --- beacon: a lamp post, the lamp caged at the top ---

def beacon(on):
    W, H = 50, 124
    cx, ly = 25, 22
    cv = Canvas(W, H)
    # the base plate and its foot
    cv.shape(lambda p: p.rect(6, H - 8, W - 6, H - 0.8, r=2), lightramp(cv, STEEL, H - 8, H), STEEL[3], 1.0)
    cv.shape(lambda p: p.poly([(cx - 9, H - 8), (cx + 9, H - 8), (cx + 5, H - 18), (cx - 5, H - 18)]),
             sideramp(cv, STEEL, cx - 9, cx + 9), STEEL[3], 1.0)
    for x in (10, W - 10):
        bolt(cv, x, H - 4.5, 1.3, STEEL)
    # the post, with a stripe band
    cv.shape(lambda p: p.rect(cx - 3.5, 36, cx + 3.5, H - 17), sideramp(cv, STEEL, cx - 3.5, cx + 3.5), STEEL[3], 1.0)
    for y in (58, 66, 74):
        cv.paint(cv.mask(lambda p, y=y: p.poly([(cx - 3.5, y), (cx + 3.5, y - 4), (cx + 3.5, y), (cx - 3.5, y + 4)])),
                 a(BRASS[1], 230))
    # the collar under the lamp
    cv.shape(lambda p: p.rect(cx - 9, 33, cx + 9, 38, r=1.2), sideramp(cv, STEEL, cx - 9, cx + 9), STEEL[3], 1.0)
    # the lamp
    glass = cv.mask(lambda p: p.rect(cx - 9, 10, cx + 9, 33, r=3))
    if on:
        glowing(cv, glass, ON, 5, 190)
    c = ON if on else OFF
    cv.shape(glass, cv.ramp([(0, c[2]), (0.35, c[1]), (0.5, c[0]), (0.65, c[1]), (1, c[2])], cx - 9, cx + 9, False),
             STEEL[3], 1.0)
    cv.paint(cv.mask(lambda p: p.circle(cx, ly, 4)), a(c[0], 255 if on else 110))
    # the cage over it
    for x in (cx - 5, cx, cx + 5):
        cv.paint(cv.mask(lambda p, x=x: p.line([(x, 10), (x, 33)], 1.1)), a(STEEL[3], 230))
    cv.paint(cv.mask(lambda p: p.line([(cx - 9, 21.5), (cx + 9, 21.5)], 1.1)), a(STEEL[3], 230))
    # the cap
    cv.shape(lambda p: p.poly([(cx - 11, 11), (cx + 11, 11), (cx + 6, 4), (cx - 6, 4)]),
             lightramp(cv, STEEL, 4, 11), STEEL[3], 1.0)
    cv.shape(lambda p: p.circle(cx, 3.2, 2), BRASS[1], BRASS[3], 0.7)
    return cv


# --- pad: a teleporter pad, a prong at each side ---

def pad(on):
    W, H = 104, 60
    cv = Canvas(W, H)
    # the prongs, behind the pad
    for x, s in ((9, 1), (W - 9, -1)):
        cv.shape(lambda p, x=x, s=s: p.poly([(x - 4, H - 10), (x + 4, H - 10), (x + 2.5 + s * 2, 8), (x - 2.5 + s * 2, 8)]),
                 sideramp(cv, STEEL, x - 4, x + 4), STEEL[3], 1.0)
        for y in (20, 30, 40):
            cv.paint(cv.mask(lambda p, x=x, y=y, s=s: p.line([(x - 3 + s * 1.2, y), (x + 3 + s * 1.2, y)], 1.2)), a(STEEL[3], 200))
        light(cv, x + s * 2, 7, 4, on)
    # the pad: a raised disc seen from the side
    cv.shape(lambda p: p.rect(2, H - 12, W - 2, H - 0.8, r=4), lightramp(cv, STEEL, H - 12, H), STEEL[3], 1.0)
    cv.shape(lambda p: p.ellipse(6, H - 19, W - 6, H - 7), lightramp(cv, STEEL, H - 19, H - 7), STEEL[3], 1.0)
    # its ring of light
    ring = cv.mask(lambda p: p.ellipse(14, H - 17, W - 14, H - 9))
    hole = cv.mask(lambda p: p.ellipse(20, H - 15.5, W - 20, H - 10.5))
    band = ImageChops.subtract(ring, hole)
    if on:
        glowing(cv, band, ON, 2.5, 200)
        cv.paint(band, ON[1])
        cv.paint(cv.mask(lambda p: p.ellipse(16, H - 16.5, W - 16, H - 14)), a(ON[0], 170))
        cv.paint(hole, a(ON[2], 120))
    else:
        cv.paint(band, OFF[1])
        cv.paint(hole, a(STEEL[2], 200))
    # lights along the front
    for x in range(14, W - 10, 12):
        cv.shape(lambda p, x=x: p.rect(x, H - 6, x + 4, H - 3.6, r=1), (ON if on else OFF)[1], STEEL[3], 0.5)
    return cv


# --- tesla: a coil on a stand, a ball on top ---

def tesla(on):
    W, H = 54, 116
    cx, by = 27, 20
    cv = Canvas(W, H)
    # the base and stand
    cv.shape(lambda p: p.rect(4, H - 10, W - 4, H - 0.8, r=2), lightramp(cv, STEEL, H - 10, H), STEEL[3], 1.0)
    for x in (9, W - 9):
        bolt(cv, x, H - 5.5, 1.4, STEEL)
    cv.shape(lambda p: p.poly([(cx - 13, H - 10), (cx + 13, H - 10), (cx + 9, H - 26), (cx - 9, H - 26)]),
             sideramp(cv, STEEL, cx - 13, cx + 13), STEEL[3], 1.0)
    # the coil's core, then its turns of copper
    top, bottom = 34, H - 26
    cv.shape(lambda p: p.rect(cx - 7, top, cx + 7, bottom), sideramp(cv, STEEL, cx - 7, cx + 7), STEEL[3], 1.0)
    turns = cv.mask(lambda p: [p.rect(cx - 10, y, cx + 10, y + 3.2, r=1.5) for y in range(top + 2, bottom - 3, 5)])
    if on:
        glowing(cv, turns, [None, (140, 200, 255)], 3, 150)
    cv.shape(turns, sideramp(cv, COPPER, cx - 10, cx + 10), COPPER[3], 0.6)
    if on:
        cv.paint(ImageChops.multiply(turns, cv.mask(lambda p: p.rect(cx - 6, 0, cx + 3, H))), (230, 245, 255, 150))
    # the collar and the rod up to the ball
    cv.shape(lambda p: p.rect(cx - 11, top - 4, cx + 11, top + 1, r=1.2), sideramp(cv, BRASS, cx - 11, cx + 11), BRASS[3], 0.9)
    cv.shape(lambda p: p.rect(cx - 2, by + 8, cx + 2, top - 3), sideramp(cv, BRASS, cx - 2, cx + 2), BRASS[3], 0.8)
    # the ball
    ball = cv.mask(lambda p: p.circle(cx, by, 13))
    if on:
        glowing(cv, ball, [None, (150, 210, 255)], 5, 190)
        fill = cv.ramp([(0, (250, 252, 255)), (0.45, (170, 220, 255)), (1, (70, 120, 200))], by - 13, by + 13)
    else:
        fill = cv.ramp([(0, STEEL[0]), (0.45, STEEL[1]), (1, STEEL[2])], by - 13, by + 13)
    cv.shape(ball, fill, STEEL[3], 1.0)
    cv.paint(cv.mask(lambda p: p.ellipse(cx - 8, by - 10, cx - 1, by - 5)), (255, 255, 255, 200 if on else 130))
    # a band round its middle
    cv.paint(ImageChops.multiply(ball, cv.mask(lambda p: p.ellipse(cx - 13, by - 2, cx + 13, by + 3))), a(STEEL[2], 140))
    return cv


# --- gyro: a cradle on a pedestal holding a core; the rings are drawn in game ---

def gyro(on):
    W, H = 76, 104
    cx, cy = 38, 36
    cv = Canvas(W, H)
    # the pedestal
    cv.shape(lambda p: p.rect(10, H - 9, W - 10, H - 0.8, r=2), lightramp(cv, STEEL, H - 9, H), STEEL[3], 1.0)
    cv.shape(lambda p: p.poly([(cx - 16, H - 9), (cx + 16, H - 9), (cx + 10, H - 24), (cx - 10, H - 24)]),
             sideramp(cv, STEEL, cx - 16, cx + 16), STEEL[3], 1.0)
    cv.shape(lambda p: p.rect(cx - 12, H - 28, cx + 12, H - 23, r=1.2), sideramp(cv, BRASS, cx - 12, cx + 12), BRASS[3], 0.9)
    for x in (cx - 9, cx + 9):
        light(cv, x, H - 15, 2.3, on)
    # the cradle: a fork from the pedestal up both sides of the rings
    fork = cv.mask(lambda p: (p.line([(cx, H - 28), (cx, 74)], 5),
                              p.line([(cx - 34, 36), (cx - 34, 66), (cx - 24, 74), (cx + 24, 74), (cx + 34, 66), (cx + 34, 36)], 4)))
    cv.shape(fork, sideramp(cv, STEEL, 0, W), STEEL[3], 1.0)
    for x in (cx - 34, cx + 34):
        bolt(cv, x, cy, 2.6, BRASS)
    # the axle and the core
    cv.paint(cv.mask(lambda p: p.line([(cx - 32, cy), (cx + 32, cy)], 1.4)), a(STEEL[2], 255))
    core = cv.mask(lambda p: p.circle(cx, cy, 8))
    c = ON if on else OFF
    if on:
        glowing(cv, core, ON, 6, 200)
    cv.shape(core, cv.ramp([(0, c[0]), (0.5, c[1]), (1, c[2])], cy - 8, cy + 8), STEEL[3], 1.0)
    cv.paint(cv.mask(lambda p: p.circle(cx - 2.5, cy - 2.5, 2.4)), a(c[0], 230 if on else 120))
    return cv


def glow():
    cv = Canvas(64, 64)
    m = cv.mask(lambda p: p.circle(32, 32, 14))
    cv.paint(m.filter(ImageFilter.GaussianBlur(9 * SS)), (255, 255, 255, 255))
    return cv


STYLES = [("beacon", beacon), ("pad", pad), ("tesla", tesla), ("gyro", gyro)]


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, draw in STYLES:
        draw(False).save(name, OUT)
        draw(True).save(name + "_on", OUT)
    glow().save("glow", OUT)
