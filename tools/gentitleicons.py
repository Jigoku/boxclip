#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the things that stand on the title's main menu rows, in place
of the player (who stands on Play Map):

    python3 tools/gentitleicons.py [out dir]
        (default: src/data/images/ui/title/)

    construction.png  a striped road barrier with a lamp (Edit Map, New Map)
    pencil.png        a pencil, over the barrier's right (Edit Map)
    plus.png          a plus, over the barrier's right (New Map)
    cog.png           a cog, turned in game about its middle (Game Options)
    spanner.png       a spanner, laid over the cog (Game Options)
    about.png         a round info sign on a post (About)
    quit.png          an open door with an arrow leading out (Quit)
    back.png          an arrow pointing left, as quit's but red (Back rows)
    keyboard.png      a keyboard (Keyboard/Input)
    sound.png         a speaker sounding (Sound)
    graphics.png      a monitor on its stand (Graphics)
    joystick.png      an arcade joystick (Joystick)
    volume.png        a volume knob (Volume)
    output.png        headphones (Output)
    vsync.png         two arrows chasing round (VSync)
    fpslimit.png      a speedometer (FPS Limit)
    fullscreen.png    corners pointing out (Fullscreen)
    home.png          a house (beside the main menu's name)
    play.png          a play button (beside the Play map list's name)

Each stands on the bottom edge of its image (the row's platform), outlined
dark as the game's art is, drawn supersampled with Pillow. The overlays
(pencil, plus) are the barrier's size, to draw over it.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "src", "data", "images", "ui", "title")

S = 8  # supersampling
LINE = (43, 29, 20, 255)  # outline, as the game's art
W = 3  # outline width, in final pixels


def canvas(w, h):
    return Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))


def save(im, name):
    w, h = im.size
    im.resize((w // S, h // S), Image.LANCZOS).save(os.path.join(OUT, name))


def box(d, x0, y0, x1, y1, fill, r=0):
    d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=r * S, fill=fill, outline=LINE, width=W * S)


def poly(d, pts, fill):
    p = [(x * S, y * S) for x, y in pts]
    d.polygon(p, fill=fill)
    d.line(p + [p[0]], fill=LINE, width=W * S, joint="curve")


def disc(d, cx, cy, r, fill, outline=True):
    d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=fill,
              outline=LINE if outline else None, width=W * S if outline else 0)


def construction():
    w, h = 76, 72
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    grey, dark = (150, 150, 158, 255), (110, 110, 118, 255)
    # legs, splayed, and their feet
    for x in (14, 58):
        poly(d, [(x - 2, 30), (x + 4, 30), (x + 7, 69), (x - 5, 69)], grey)
        box(d, x - 9, 64, x + 11, 70, dark, 2)
    # the board: yellow, black stripes, clipped to it
    bx0, by0, bx1, by1 = 4, 28, 72, 48
    stripes = canvas(w, h)
    sd = ImageDraw.Draw(stripes)
    sd.rectangle([bx0 * S, by0 * S, bx1 * S, by1 * S], fill=(246, 196, 32, 255))
    for x in range(-20, 80, 14):
        sd.polygon([((x) * S, by1 * S), ((x + 7) * S, by1 * S), ((x + 7 + 20) * S, by0 * S), ((x + 20) * S, by0 * S)],
                   fill=(34, 30, 28, 255))
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([bx0 * S, by0 * S, bx1 * S, by1 * S], radius=3 * S, fill=255)
    im.paste(stripes, (0, 0), mask)
    d.rounded_rectangle([bx0 * S, by0 * S, bx1 * S, by1 * S], radius=3 * S, outline=LINE, width=W * S)
    # a warning lamp on top
    box(d, 33, 20, 43, 29, dark, 2)
    d.pieslice([30 * S, 10 * S, 46 * S, 30 * S], 180, 360, fill=(255, 140, 30, 255), outline=LINE, width=W * S)
    d.line([34 * S, 18 * S, 36 * S, 14 * S], fill=(255, 226, 170, 255), width=2 * S)
    save(im, "construction.png")


# the arrow quit's door has, pointing right from x0 at height cy; flip
# for one pointing left
def arrow(x0, cy, length=40, flip=False, w=0):
    shaft, head = 7, 16
    pts = [(0, -shaft), (length - 18, -shaft), (length - 18, -head), (length, 0),
           (length - 18, head), (length - 18, shaft), (0, shaft)]
    if flip:
        return [(w - (x0 + x), cy + y) for x, y in pts]
    return [(x0 + x, cy + y) for x, y in pts]


def pencil():
    w, h = 76, 72
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    # drawn lying along x, then turned to lean over the barrier's right
    body = [(0, -6), (34, -6), (44, 0), (34, 6), (0, 6)]
    def at(pts, ox, oy, a):
        c, s_ = math.cos(a), math.sin(a)
        return [(ox + x * c - y * s_, oy + x * s_ + y * c) for x, y in pts]
    a = math.radians(125)
    ox, oy = 60, 22   # the eraser end, kept inside the image
    poly(d, at([(-8, -6), (0, -6), (0, 6), (-8, 6)], ox, oy, a), (236, 120, 140, 255))   # eraser
    poly(d, at([(0, -6), (5, -6), (5, 6), (0, 6)], ox, oy, a), (190, 194, 204, 255))     # ferrule
    poly(d, at([(5, -6), (34, -6), (34, 6), (5, 6)], ox, oy, a), (60, 130, 220, 255))    # body
    poly(d, at([(34, -6), (46, 0), (34, 6)], ox, oy, a), (238, 206, 160, 255))           # wood
    poly(d, at([(42, -2), (46, 0), (42, 2)], ox, oy, a), (43, 29, 20, 255))              # lead
    save(im, "pencil.png")


def plus():
    w, h = 76, 72
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    cx, cy, a, b = 58, 20, 15, 5
    poly(d, [(cx - b, cy - a), (cx + b, cy - a), (cx + b, cy - b), (cx + a, cy - b), (cx + a, cy + b),
             (cx + b, cy + b), (cx + b, cy + a), (cx - b, cy + a), (cx - b, cy + b), (cx - a, cy + b),
             (cx - a, cy - b), (cx - b, cy - b)], (60, 196, 90, 255))
    save(im, "plus.png")


def back():
    w, h = 64, 44
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    poly(d, arrow(5, 25, length=54, flip=True, w=w), (232, 92, 44, 255))
    save(im, "back.png")


def keyboard():
    w, h = 76, 40
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    box(d, 2, 6, 74, 39, (70, 72, 82, 255), 4)
    key = (214, 218, 226, 255)
    for row, (x0, n) in enumerate(((8, 9), (11, 8), (8, 9))):
        for i in range(n):
            x = x0 + i * 7
            d.rounded_rectangle([x * S, (11 + row * 7) * S, (x + 5) * S, (16 + row * 7) * S], radius=S, fill=key)
    d.rounded_rectangle([22 * S, 32 * S, 54 * S, 36 * S], radius=S, fill=key)   # space
    save(im, "keyboard.png")


def sound():
    w, h = 64, 56
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    poly(d, [(4, 20), (16, 20), (32, 6), (32, 50), (16, 36), (4, 36)], (70, 72, 82, 255))
    d.rectangle([7 * S, 23 * S, 15 * S, 33 * S], fill=(140, 144, 156, 255))
    # the sound: arcs spreading right
    for r in (10, 18, 26):
        box_ = [(32 - r) * S, (28 - r) * S, (32 + r) * S, (28 + r) * S]
        d.arc(box_, -50, 50, fill=LINE, width=(W + 4) * S)
        d.arc(box_, -48, 48, fill=(60, 196, 90, 255), width=4 * S)
    save(im, "sound.png")


def graphics():
    w, h = 76, 68
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    box(d, 30, 50, 46, 62, (70, 72, 82, 255), 1)    # neck
    box(d, 16, 60, 60, 67, (90, 92, 104, 255), 3)   # foot
    box(d, 2, 2, 74, 52, (50, 52, 60, 255), 4)      # frame
    # the screen: sky over hills, as a scene from the game
    sx0, sy0, sx1, sy1 = 8, 8, 68, 46
    scene = canvas(w, h)
    sd = ImageDraw.Draw(scene)
    sd.rectangle([sx0 * S, sy0 * S, sx1 * S, sy1 * S], fill=(80, 170, 240, 255))
    sd.ellipse([(sx0 - 10) * S, 32 * S, 40 * S, 64 * S], fill=(60, 160, 70, 255))
    sd.ellipse([30 * S, 36 * S, (sx1 + 14) * S, 68 * S], fill=(40, 130, 60, 255))
    sd.ellipse([51 * S, 12 * S, 61 * S, 22 * S], fill=(255, 220, 90, 255))
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rectangle([sx0 * S, sy0 * S, sx1 * S, sy1 * S], fill=255)
    im.paste(scene, (0, 0), mask)
    d.rectangle([sx0 * S, sy0 * S, sx1 * S, sy1 * S], outline=LINE, width=2 * S)
    save(im, "graphics.png")


def joystick():
    w, h = 64, 76
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    box(d, 2, 52, 62, 75, (70, 72, 82, 255), 5)        # base
    box(d, 26, 22, 38, 60, (190, 194, 204, 255), 3)    # stick
    d.ellipse([18 * S, 54 * S, 46 * S, 62 * S], fill=(40, 40, 46, 255))  # its collar
    box(d, 26, 30, 38, 58, (190, 194, 204, 255), 3)
    disc(d, 32, 18, 14, (220, 56, 48, 255))            # ball
    d.arc([22 * S, 8 * S, 40 * S, 26 * S], 200, 260, fill=(255, 170, 160, 255), width=3 * S)
    disc(d, 52, 61, 4, (246, 196, 32, 255))            # a button
    save(im, "joystick.png")


def volume():
    w, h = 64, 64
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    # the scale round it, quiet to loud, then the knob
    for i in range(9):
        a = math.radians(135 + i * 270 / 8)
        r0, r1 = 26, 30 + i * 0.4
        c = (60, 196, 90, 255) if i < 6 else (90, 92, 104, 255)
        d.line([((32 + r0 * math.cos(a)) * S, (34 + r0 * math.sin(a)) * S),
                ((32 + r1 * math.cos(a)) * S, (34 + r1 * math.sin(a)) * S)], fill=c, width=3 * S)
    disc(d, 32, 34, 20, (70, 72, 82, 255))
    disc(d, 32, 34, 14, (110, 112, 124, 255))
    a = math.radians(135 + 5 * 270 / 8)
    d.line([((32 + 4 * math.cos(a)) * S, (34 + 4 * math.sin(a)) * S),
            ((32 + 12 * math.cos(a)) * S, (34 + 12 * math.sin(a)) * S)], fill=(255, 255, 255, 255), width=3 * S)
    save(im, "volume.png")


def output():
    w, h = 64, 60
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    band = [8 * S, 6 * S, 56 * S, 56 * S]
    d.arc(band, 180, 360, fill=LINE, width=(6 + 2 * W) * S)
    d.arc([(8 + W) * S, (6 + W) * S, (56 - W) * S, (56 - W) * S], 180, 360, fill=(70, 72, 82, 255), width=6 * S)
    box(d, 2, 30, 18, 56, (220, 56, 48, 255), 5)     # cups
    box(d, 46, 30, 62, 56, (220, 56, 48, 255), 5)
    d.line([6 * S, 36 * S, 6 * S, 50 * S], fill=(250, 130, 120, 255), width=2 * S)
    d.line([50 * S, 36 * S, 50 * S, 50 * S], fill=(250, 130, 120, 255), width=2 * S)
    save(im, "output.png")


def vsync():
    w, h = 64, 64
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    cx, cy, r = 32, 32, 18
    green = (60, 196, 90, 255)
    # Pillow draws a wide arc inward from its box: boxes out from r by half
    # the width, so the stroke is centred on r
    def bb(half):
        return [(cx - r - half) * S, (cy - r - half) * S, (cx + r + half) * S, (cy + r + half) * S]
    for start in (200, 20):
        d.arc(bb(4 + W), start, start + 110, fill=LINE, width=(8 + 2 * W) * S)
        d.arc(bb(4), start + 1, start + 110, fill=green, width=8 * S)
        # the head, at the arc's end, pointing on round
        a = math.radians(start + 110)
        px, py = cx + r * math.cos(a), cy + r * math.sin(a)
        tx, ty = -math.sin(a), math.cos(a)      # along the way round
        nx, ny = math.cos(a), math.sin(a)       # outwards
        bx, by = px - tx * 3, py - ty * 3       # the head's base, over the arc's end
        poly(d, [(bx + nx * 9, by + ny * 9), (px + tx * 17, py + ty * 17), (bx - nx * 9, by - ny * 9)], green)
    save(im, "vsync.png")


def fpslimit():
    w, h = 68, 48
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    cx, cy, r = 34, 42, 31
    d.pieslice([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], 180, 360,
               fill=(70, 72, 82, 255), outline=LINE, width=W * S)
    d.line([(cx - r) * S, cy * S, (cx + r) * S, cy * S], fill=LINE, width=W * S)
    # the dial: green, yellow, red
    ri = r - 7
    for a0, a1, c in ((182, 250, (60, 196, 90, 255)), (250, 310, (246, 196, 32, 255)), (310, 358, (220, 56, 48, 255))):
        d.arc([(cx - ri) * S, (cy - ri) * S, (cx + ri) * S, (cy + ri) * S], a0, a1, fill=c, width=5 * S)
    a = math.radians(300)
    d.line([cx * S, cy * S, (cx + 22 * math.cos(a)) * S, (cy + 22 * math.sin(a)) * S], fill=(255, 255, 255, 255), width=3 * S)
    disc(d, cx, cy - 1, 4, (190, 194, 204, 255))
    save(im, "fpslimit.png")


def fullscreen():
    w, h = 60, 60
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    box(d, 16, 16, 44, 44, (80, 170, 240, 255), 2)   # the screen, middle
    blue = (52, 132, 220, 255)
    # an L in each corner, pointing out
    for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
        x = 3 if sx == 1 else 57
        y = 3 if sy == 1 else 57
        poly(d, [(x, y), (x + sx * 18, y), (x + sx * 18, y + sy * 7), (x + sx * 7, y + sy * 7),
                 (x + sx * 7, y + sy * 18), (x, y + sy * 18)], blue)
    save(im, "fullscreen.png")


def home():
    w, h = 64, 60
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    box(d, 42, 6, 50, 24, (150, 104, 64, 255), 1)                       # chimney
    box(d, 10, 28, 54, 59, (236, 226, 200, 255), 2)                     # walls
    poly(d, [(2, 32), (32, 4), (62, 32)], (205, 60, 44, 255))           # roof
    box(d, 26, 40, 38, 59, (150, 104, 64, 255), 2)                      # door
    disc(d, 35, 50, 1.5, (246, 196, 32, 255), outline=False)
    box(d, 14, 36, 23, 45, (80, 170, 240, 255), 1)                      # windows
    box(d, 41, 36, 50, 45, (80, 170, 240, 255), 1)
    save(im, "home.png")


def play():
    w, h = 60, 60
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    disc(d, 30, 30, 27, (60, 196, 90, 255))
    d.arc([7 * S, 7 * S, 53 * S, 53 * S], 200, 260, fill=(170, 240, 180, 255), width=3 * S)
    poly(d, [(23, 16), (44, 30), (23, 44)], (255, 255, 255, 255))
    save(im, "play.png")


def cog():
    w = h = 64
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    cx, cy = w / 2, h / 2
    teeth, ro, ri = 8, 30, 23
    pts = []
    for i in range(teeth * 4):
        a = 2 * math.pi * i / (teeth * 4) - math.pi / 2
        r = ro if i % 4 in (1, 2) else ri
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    poly(d, pts, (168, 172, 182, 255))
    disc(d, cx, cy, 15, (196, 200, 208, 255))
    disc(d, cx, cy, 7, (60, 48, 40, 255))
    save(im, "cog.png")


def spanner():
    w = h = 64
    im = canvas(w, h)
    # drawn upright, then turned to lie across the cog
    d = ImageDraw.Draw(im)
    steel, red = (214, 218, 226, 255), (205, 60, 44, 255)
    box(d, 25, 26, 39, 63, red, 5)          # handle
    box(d, 28, 20, 36, 30, steel, 1)        # neck
    disc(d, 32, 16, 15, steel)              # head
    # the jaw: a notch cut out of the head's top
    d.rectangle([27 * S, 0, 37 * S, 14 * S], fill=(0, 0, 0, 0))
    d.line([(27 * S, 3 * S), (27 * S, 14 * S), (37 * S, 14 * S), (37 * S, 3 * S)], fill=LINE, width=W * S)
    d.line([(29 * S, 36 * S), (29 * S, 58 * S)], fill=(240, 120, 100, 255), width=2 * S)
    im = im.rotate(-45, resample=Image.BICUBIC)
    save(im, "spanner.png")


def about():
    w, h = 60, 80
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    box(d, 26, 44, 34, 79, (150, 104, 64, 255), 2)   # post
    disc(d, 30, 26, 24, (52, 132, 220, 255))          # sign
    d.arc([10 * S, 6 * S, 50 * S, 46 * S], 200, 260, fill=(150, 200, 250, 255), width=3 * S)
    disc(d, 30, 14, 4, (255, 255, 255, 255), outline=False)
    d.rounded_rectangle([26 * S, 21 * S, 34 * S, 39 * S], radius=2 * S, fill=(255, 255, 255, 255))
    d.rectangle([23 * S, 21 * S, 30 * S, 24 * S], fill=(255, 255, 255, 255))
    d.rectangle([23 * S, 36 * S, 37 * S, 39 * S], fill=(255, 255, 255, 255))
    save(im, "about.png")


def quit():
    w, h = 72, 84
    im = canvas(w, h)
    d = ImageDraw.Draw(im)
    # the frame, the dark way out, and the door swung open towards us
    box(d, 6, 4, 50, 83, (120, 78, 46, 255), 2)
    d.rectangle([13 * S, 11 * S, 43 * S, 83 * S], fill=(24, 20, 26, 255), outline=LINE, width=W * S)
    poly(d, [(43, 11), (60, 2), (60, 83), (43, 83)], (176, 116, 64, 255))
    disc(d, 55, 46, 2.5, (246, 196, 32, 255))
    # the arrow, leading out
    green = (60, 196, 90, 255)
    poly(d, arrow(18, 47), green)
    save(im, "quit.png")


def main():
    os.makedirs(OUT, exist_ok=True)
    construction()
    cog()
    spanner()
    about()
    quit()
    pencil()
    plus()
    back()
    keyboard()
    sound()
    graphics()
    joystick()
    volume()
    output()
    vsync()
    fpslimit()
    fullscreen()
    home()
    play()


if __name__ == "__main__":
    main()
