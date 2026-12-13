#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
"""Generate world props: supports and connections between platforms, and
small scenery.

    python3 tools/genprops.py [out dir] [traps dir]
        (default: src/data/images/props and src/data/images/traps)

Needs Pillow. Drawn at SS times the size and scaled down, so edges are
smooth; transparent pixels take the colour of their neighbours, so no dark
fringe shows when LOVE filters them. Seeded, so a run gives the same
images every time.

    strut      a wooden brace with iron plates, for under a platform's corner
    scaffold   a lashed wooden tower section, to hold a platform up
    column     a stone column with a capital and a mossy base
    ibeam      a rusty red girder with rivets, to span between platforms
    chain      a hanging iron chain
    vines      vines hanging from a platform's edge
    bush       a round bush with berries
    grass     blades tinted to the platform surface palette
    fern       a fern
    mushrooms  three red-capped mushrooms
    crystals   a cluster of crystals on a rock
    lantern    an iron lantern with a warm glow, to hang
    barrel     a wooden barrel with iron hoops
    roots      roots hanging from under a platform
    pipe       an iron pipe with flanges and a valve wheel
    cattails   reeds with brown heads, for wet ground

and the log trap seen end on, in variations (traps/log.png, log2.png ...),
some cracked. They stay 30x30, the size the trap's collision box takes
from log.png.
"""
import math
import os
import random
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4
IMAGES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "data", "images")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "props")
TRAPS = sys.argv[2] if len(sys.argv) > 2 else os.path.join(IMAGES, "traps")

# light, mid, dark, outline
WOOD = [(196, 140, 84), (156, 102, 56), (108, 66, 36), (62, 36, 20)]
ROPE = [(226, 204, 146), (184, 156, 98), (120, 96, 56), (82, 62, 34)]
IRON = [(150, 158, 170), (102, 108, 122), (62, 66, 78), (30, 32, 40)]
STONE = [(214, 208, 194), (172, 164, 150), (120, 112, 102), (68, 62, 58)]
RUST = [(214, 104, 66), (170, 70, 44), (112, 42, 28), (58, 22, 16)]
LEAF = [(142, 206, 82), (86, 162, 56), (46, 110, 44), (22, 58, 26)]
CAP = [(240, 86, 70), (196, 40, 38), (128, 20, 26), (66, 10, 14)]
STEM = [(250, 240, 214), (222, 206, 172), (170, 150, 116), (92, 78, 58)]
GEM = [(186, 244, 255), (90, 186, 240), (44, 104, 196), (20, 38, 96)]


def a(c, alpha):
    return (c[0], c[1], c[2], alpha)


def lerp(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(len(c1)))


class Pen:
    """ImageDraw in output pixels"""

    def __init__(self, d):
        self.d = d

    def poly(self, pts, v=255):
        self.d.polygon([(x * SS, y * SS) for x, y in pts], fill=v)

    def ellipse(self, x0, y0, x1, y1, v=255):
        self.d.ellipse([x0 * SS, y0 * SS, x1 * SS, y1 * SS], fill=v)

    def circle(self, x, y, r, v=255):
        self.ellipse(x - r, y - r, x + r, y + r, v)

    def rect(self, x0, y0, x1, y1, v=255, r=0):
        self.d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], radius=r * SS, fill=v)

    def line(self, pts, w, v=255):
        self.d.line([(x * SS, y * SS) for x, y in pts], fill=v, width=max(1, int(w * SS)), joint="curve")
        for x, y in (pts[0], pts[-1]):
            self.circle(x, y, w / 2, v)

    def taper(self, pts, w0, w1, v=255):
        """a line that narrows from w0 to w1 along pts"""
        n = len(pts) - 1
        for i in range(n):
            w = w0 + (w1 - w0) * i / max(1, n)
            self.line([pts[i], pts[i + 1]], w, v)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.size = (w * SS, h * SS)
        self.img = Image.new("RGBA", self.size, (0, 0, 0, 0))

    def mask(self, fn):
        m = Image.new("L", self.size, 0)
        fn(Pen(ImageDraw.Draw(m)))
        return m

    def paint(self, mask, fill):
        if isinstance(fill, tuple):
            fill = Image.new("RGBA", self.size, a(fill, fill[3] if len(fill) > 3 else 255))
        f = fill.copy()
        f.putalpha(ImageChops.multiply(f.getchannel("A"), mask))
        self.img.alpha_composite(f)

    def grow(self, mask, width):
        r = max(1, int(width * SS))
        return mask.filter(ImageFilter.MaxFilter(2 * r + 1))

    def shape(self, fn, fill, line=None, width=1.5):
        """fill a shape over an outline; the shape's mask is returned"""
        m = fn if isinstance(fn, Image.Image) else self.mask(fn)
        if line:
            self.paint(self.grow(m, width), line)
        self.paint(m, fill)
        return m

    def cut(self, mask):
        self.img.putalpha(ImageChops.subtract(self.img.getchannel("A"), mask))

    def ramp(self, stops, p0, p1, vertical=True):
        """a gradient over the canvas: stops are (t, colour) from p0 to p1"""
        n = self.size[1] if vertical else self.size[0]
        cols = []
        for i in range(n):
            t = ((i + 0.5) / SS - p0) / (p1 - p0)
            t = max(0.0, min(1.0, t))
            for j in range(len(stops) - 1):
                (t0, c0), (t1, c1) = stops[j], stops[j + 1]
                if t <= t1 or j == len(stops) - 2:
                    u = 0 if t1 == t0 else max(0.0, min(1.0, (t - t0) / (t1 - t0)))
                    cols.append(a(lerp(c0[:3], c1[:3], u), 255))
                    break
        strip = Image.new("RGBA", (1, n) if vertical else (n, 1))
        strip.putdata(cols)
        return strip.resize(self.size, Image.NEAREST)

    def place(self, other, x, y, angle=0):
        """draw another canvas centred on x, y, turned angle degrees
        anticlockwise"""
        img = other.img.rotate(angle, Image.BICUBIC, expand=True) if angle else other.img
        self.img.alpha_composite(img, (int(x * SS - img.width / 2), int(y * SS - img.height / 2)))

    def save(self, name, folder=None):
        img = self.img.convert("RGBa").resize((self.w, self.h), Image.LANCZOS)
        # transparent pixels take their neighbours' colour, so filtering
        # in game doesn't blend in black
        blurred = Image.merge("RGBa", [c.filter(ImageFilter.GaussianBlur(3)) for c in img.split()])
        bleed = blurred.convert("RGBA")
        out = img.convert("RGBA")
        alpha = out.getchannel("A")
        bleed.putalpha(alpha)
        clear = alpha.point(lambda v: 255 if v == 0 else 0)
        out = Image.composite(bleed, out, clear)
        out.save(os.path.join(folder or OUT, name + ".png"))


def bolt(cv, x, y, r=2.2, metal=IRON):
    cv.shape(lambda p: p.circle(x, y, r), metal[1], metal[3], 0.8)
    cv.shape(lambda p: p.circle(x - r * 0.3, y - r * 0.3, r * 0.45), metal[0])


def plank(cv, x0, y0, x1, y1, rnd, along="x", wood=WOOD, knots=True):
    """a wooden plank, shaded across its width, with grain along it"""
    m = cv.mask(lambda p: p.rect(x0, y0, x1, y1, r=2))
    if along == "x":
        fill = cv.ramp([(0, wood[0]), (0.35, wood[1]), (1, wood[2])], y0, y1, True)
    else:
        fill = cv.ramp([(0, wood[2]), (0.3, wood[0]), (0.6, wood[1]), (1, wood[2])], x0, x1, False)
    cv.shape(m, fill, wood[3], 1.2)

    length = (x1 - x0) if along == "x" else (y1 - y0)
    thick = (y1 - y0) if along == "x" else (x1 - x0)

    def grain(p):
        for _ in range(max(2, int(thick / 4))):
            off = rnd.uniform(0.15, 0.85) * thick
            ph, amp, freq = rnd.uniform(0, 6.3), rnd.uniform(0.3, 1.0), rnd.uniform(0.03, 0.08)
            start, end = rnd.uniform(0, 0.3) * length, rnd.uniform(0.7, 1) * length
            pts = []
            s = start
            while s <= end:
                o = off + math.sin(s * freq + ph) * amp
                pts.append((x0 + s, y0 + o) if along == "x" else (x0 + o, y0 + s))
                s += 2
            if len(pts) > 1:
                p.line(pts, 0.7)

    cv.paint(ImageChops.multiply(cv.mask(grain), m), a(wood[3], 110))
    if knots and length > 60:
        s = rnd.uniform(0.25, 0.75) * length
        o = rnd.uniform(0.35, 0.65) * thick
        kx, ky = (x0 + s, y0 + o) if along == "x" else (x0 + o, y0 + s)
        kw, kh = (4, 2.2) if along == "x" else (2.2, 4)
        cv.shape(lambda p: p.ellipse(kx - kw, ky - kh, kx + kw, ky + kh), wood[2], a(wood[3], 200), 0.6)


def strut():
    rnd = random.Random(1)
    beam = Canvas(168, 26)
    plank(beam, 2, 3, 166, 23, rnd)
    for x in (4, 146):
        beam.shape(lambda p, x=x: p.rect(x, 1, x + 18, 25, r=2),
                   beam.ramp([(0, IRON[0]), (1, IRON[2])], 1, 25), IRON[3], 1.2)
        bolt(beam, x + 6, 8)
        bolt(beam, x + 12, 18)
    cv = Canvas(132, 132)
    cv.place(beam, 66, 66, 45)
    cv.save("strut")


def scaffold():
    rnd = random.Random(2)
    cv = Canvas(112, 224)
    # cross braces, behind
    for top, bot in ((30, 112), (124, 200)):
        for (xa, ya), (xb, yb) in (((22, top), (90, bot)), ((90, top), (22, bot))):
            cv.shape(lambda p: p.line([(xa, ya), (xb, yb)], 7), WOOD[2], WOOD[3], 1.2)
            cv.shape(lambda p: p.line([(xa, ya - 1.5), (xb, yb - 1.5)], 2), a(WOOD[1], 200))
    # poles
    for x in (8, 90):
        plank(cv, x, 0, x + 14, 224, rnd, along="y")
        cv.shape(lambda p, x=x: p.ellipse(x, 0, x + 14, 6), WOOD[1], WOOD[3], 1)
        cv.shape(lambda p, x=x: p.ellipse(x + 3, 1.5, x + 11, 4.5), WOOD[2])
    # cross beams
    for y in (18, 112, 200):
        plank(cv, 2, y, 110, y + 13, rnd)
    # rope lashings where they meet
    for x in (8, 90):
        for y in (18, 112, 200):
            for k in range(3):
                yy = y - 2 + k * 6
                cv.shape(lambda p, yy=yy: p.line([(x - 1, yy + 3), (x + 15, yy)], 3.2),
                         ROPE[0], ROPE[3], 0.8)
    cv.save("scaffold")


def column():
    rnd = random.Random(3)
    cv = Canvas(84, 244)
    across = [(0, STONE[2]), (0.3, STONE[0]), (0.55, STONE[1]), (1, STONE[2])]
    # shaft
    shaft = cv.mask(lambda p: p.poly([(18, 32), (66, 32), (64, 210), (20, 210)]))
    cv.shape(shaft, cv.ramp(across, 18, 66, False), STONE[3], 1.4)

    def flutes(p):
        for x in range(25, 62, 7):
            p.line([(x, 36), (x - 0.1 * (x - 42) / 20, 206)], 1.4)
    cv.paint(ImageChops.multiply(cv.mask(flutes), shaft), a(STONE[3], 120))

    def lit(p):
        for x in range(25, 62, 7):
            p.line([(x + 1.6, 36), (x + 1.6, 206)], 0.8)
    cv.paint(ImageChops.multiply(cv.mask(lit), shaft), a(STONE[0], 150))
    # a crack down the shaft
    pts, x, y = [], 50.0, 70.0
    while y < 150:
        pts.append((x, y))
        x += rnd.uniform(-3, 3)
        y += rnd.uniform(5, 10)
    cv.paint(ImageChops.multiply(cv.mask(lambda p: p.line(pts, 1)), shaft), a(STONE[3], 200))
    # capital
    cv.shape(lambda p: p.poly([(8, 16), (76, 16), (66, 34), (18, 34)]),
             cv.ramp([(0, STONE[0]), (1, STONE[2])], 16, 34), STONE[3], 1.4)
    cv.shape(lambda p: p.rect(2, 2, 82, 18, r=2), cv.ramp(across, 2, 82, False), STONE[3], 1.4)
    cv.shape(lambda p: p.rect(4, 3, 80, 6), a(STONE[0], 180))
    # base
    cv.shape(lambda p: p.rect(10, 206, 74, 222, r=7), cv.ramp(across, 10, 74, False), STONE[3], 1.4)
    cv.shape(lambda p: p.rect(3, 220, 81, 242, r=2), cv.ramp(across, 3, 81, False), STONE[3], 1.4)
    # moss on the base and the capital
    for x0, x1, y in ((4, 46, 221), (50, 80, 221), (20, 40, 207), (6, 30, 3)):
        def moss(p, x0=x0, x1=x1, y=y):
            x = x0
            while x < x1:
                r = rnd.uniform(2, 4)
                p.circle(x, y + rnd.uniform(-0.5, 1.5), r)
                x += r * 1.2
        cv.shape(moss, LEAF[1], LEAF[3], 0.8)
    cv.save("column")


def ibeam():
    rnd = random.Random(4)
    cv = Canvas(264, 42)
    # web, with round holes to make it lighter
    cv.shape(lambda p: p.rect(2, 8, 262, 34), cv.ramp([(0, RUST[2]), (1, RUST[1])], 8, 34), RUST[3], 1.2)
    holes = cv.mask(lambda p: [p.circle(x, 21, 7) for x in range(32, 240, 40)])
    rims = cv.grow(holes, 1.4)
    cv.paint(rims, RUST[3])
    cv.cut(holes)
    # flanges
    for y0, y1 in ((1, 10), (32, 41)):
        cv.shape(lambda p, y0=y0, y1=y1: p.rect(1, y0, 263, y1, r=1.5),
                 cv.ramp([(0, RUST[0]), (1, RUST[2])], y0, y1), RUST[3], 1.2)
        cv.shape(lambda p, y0=y0: p.rect(3, y0 + 1.2, 261, y0 + 2.6), a(RUST[0], 160))
    # rivets, and rust running down from them
    for x in range(12, 258, 16):
        for y in (5.5, 36.5):
            if y < 20 and rnd.random() < 0.4:
                ln = rnd.uniform(6, 14)
                cv.paint(cv.mask(lambda p, x=x, y=y, ln=ln: p.line([(x, y + 3), (x + rnd.uniform(-1, 1), y + 3 + ln)], 2)),
                         (120, 60, 20, 90))
            bolt(cv, x, y, 1.8, RUST)
    cv.save("ibeam")


def chain():
    cv = Canvas(30, 224)
    # the plate it hangs from
    cv.shape(lambda p: p.rect(3, 0, 27, 10, r=2), cv.ramp([(0, IRON[0]), (1, IRON[2])], 0, 10), IRON[3], 1.2)
    bolt(cv, 8, 5, 1.8)
    bolt(cv, 22, 5, 1.8)
    across = [(0, IRON[2]), (0.3, IRON[0]), (1, IRON[2])]
    links = [(8 + i * 17, i % 2) for i in range(12)]
    # edge-on links behind, rings in front
    for y, kind in links:
        if kind:
            cv.shape(lambda p, y=y: p.rect(12, y, 18, y + 26, r=3), cv.ramp(across, 12, 18, False), IRON[3], 1)
    for y, kind in links:
        if not kind:
            ring = cv.mask(lambda p, y=y: p.ellipse(5, y, 25, y + 26))
            hole = cv.mask(lambda p, y=y: p.ellipse(10.5, y + 5.5, 19.5, y + 20.5))
            cv.shape(ImageChops.subtract(ring, hole), cv.ramp(across, 5, 25, False), IRON[3], 1)
            # the hole's own edge, and a glint
            cv.paint(ImageChops.subtract(cv.grow(hole, 1), hole), IRON[3])
            cv.cut(hole)
            cv.shape(lambda p, y=y: p.line([(8, y + 9), (9.5, y + 5)], 1.4), a(IRON[0], 220))
    cv.save("chain")


def leaf(p, x, y, angle, length, width):
    """a pointed leaf from x, y towards angle (radians)"""
    dx, dy = math.cos(angle), math.sin(angle)
    nx, ny = -dy, dx
    left, right = [], []
    for i in range(13):
        t = i / 12
        w = math.sin(math.pi * t) ** 0.8 * width / 2
        cx, cy = x + dx * length * t, y + dy * length * t
        left.append((cx + nx * w, cy + ny * w))
        right.append((cx - nx * w, cy - ny * w))
    p.poly(left + right[::-1])


def vines():
    rnd = random.Random(6)
    cv = Canvas(72, 204)
    for sx, length, ph, shade in ((18, 196, 0.0, 0), (50, 150, 2.0, 1), (34, 108, 4.0, 2)):
        pts = []
        for i in range(int(length / 3) + 1):
            y = i * 3
            pts.append((sx + math.sin(y * 0.045 + ph) * 7 * min(1, y / 30), y))
        cv.shape(lambda p, pts=pts: p.taper(pts, 3.6, 1.4), LEAF[2], LEAF[3], 1)
        # leaves, alternating sides, smaller towards the tip
        for i in range(4, len(pts) - 2, 4):
            x, y = pts[i]
            side = 1 if (i // 4) % 2 else -1
            size = 1 - 0.5 * i / len(pts)
            ang = math.pi / 2 - side * rnd.uniform(0.7, 1.2)
            colour = LEAF[shade % 2] if rnd.random() < 0.7 else LEAF[0]
            cv.shape(lambda p, x=x, y=y, ang=ang, size=size: leaf(p, x, y, ang, 15 * size, 8 * size),
                     colour, LEAF[3], 0.9)
            ex, ey = x + math.cos(ang) * 10 * size, y + math.sin(ang) * 10 * size
            cv.paint(cv.mask(lambda p, x=x, y=y, ex=ex, ey=ey: p.line([(x, y), (ex, ey)], 0.7)), a(LEAF[2], 200))
        # a curl at the tip
        tx, ty = pts[-1]
        cv.shape(lambda p, tx=tx, ty=ty: p.line([(tx + 3 * math.cos(t / 3), ty + 3 * math.sin(t / 3) - 3)
                                                  for t in range(0, 19)], 1.2), LEAF[2], LEAF[3], 0.6)
    cv.save("vines")


def grass():
    cv = Canvas(40, 40)
    blades = ((4, 25, -1.8, 1.2, 3.8), (12, 35, 1.2, -1.5, 4.0),
              (20, 30, -0.7, 1.6, 4.1), (28, 39, 1.8, -1.2, 4.2),
              (36, 23, -1.4, 1.8, 3.7))
    for x, height, lean, arc, width in blades:
        base = 40

        def centre(t):
            return x + lean * t + arc * 4 * t * (1 - t), base - height * t

        def outline(p):
            left, right = [], []
            for i in range(25):
                t = i / 24
                cx, cy = centre(t)
                dx = lean + arc * 4 * (1 - 2 * t)
                length = math.hypot(dx, height)
                nx, ny = height / length, dx / length
                half = width * (0.15 + 0.85 * math.sin(math.pi * t) ** 0.7) * (1 - t) ** 0.35 / 2
                left.append((cx + nx * half, cy + ny * half))
                right.append((cx - nx * half, cy - ny * half))
            p.poly(left + right[::-1])

        mask = cv.mask(outline)
        fill = cv.ramp([(0, (220, 220, 220)), (1, (110, 110, 110))], x - width, x + width, False)
        cv.shape(mask, fill, (48, 48, 48), 0.65)
        vein = cv.mask(lambda p: p.line([centre(i / 20) for i in range(2, 18)], 0.65))
        cv.paint(ImageChops.multiply(vein, mask), (245, 245, 245, 150))
    cv.save("grass")


def bush():
    rnd = random.Random(7)
    cv = Canvas(152, 92)
    clumps = [(26, 66, 22), (126, 66, 22), (50, 46, 28), (102, 46, 28), (76, 34, 30),
              (40, 70, 20), (112, 70, 20), (76, 64, 26)]
    union = cv.mask(lambda p: [p.circle(x, y, r) for x, y, r in clumps])
    floor = cv.mask(lambda p: p.rect(0, 0, 152, 90))
    union = ImageChops.multiply(union, floor)
    cv.paint(cv.grow(union, 1.6), LEAF[3])
    body = cv.ramp([(0, LEAF[0]), (0.5, LEAF[1]), (1, LEAF[2])], 4, 90)
    for x, y, r in clumps:
        m = ImageChops.multiply(cv.mask(lambda p, x=x, y=y, r=r: p.circle(x, y, r)), floor)
        cv.paint(ImageChops.subtract(cv.grow(m, 1.0), m), a(LEAF[3], 170))
        cv.paint(m, body)
        # light on the clump's top left
        cv.paint(ImageChops.multiply(cv.mask(lambda p, x=x, y=y, r=r: p.circle(x - r * 0.3, y - r * 0.35, r * 0.5)), m),
                 a(LEAF[0], 120))
    # leaf marks
    for _ in range(40):
        x, y = rnd.uniform(14, 138), rnd.uniform(14, 84)
        if union.getpixel((int(x * SS), int(y * SS))) > 200:
            cv.paint(cv.mask(lambda p, x=x, y=y: p.line([(x, y), (x + rnd.uniform(-3, 3), y + 3)], 1)),
                     a(LEAF[2], 150))
    # berries
    for x, y in ((44, 40), (96, 30), (108, 60), (64, 70), (30, 62), (82, 50), (122, 74)):
        cv.shape(lambda p, x=x, y=y: p.circle(x, y, 3.2), CAP[1], CAP[3], 0.8)
        cv.shape(lambda p, x=x, y=y: p.circle(x - 1, y - 1, 1.1), (255, 220, 210))
    cv.save("bush")


def fern():
    rnd = random.Random(8)
    cv = Canvas(124, 104)
    bx, by = 62, 103
    fronds = [(-150, 52, 2), (-30, 52, 2), (-122, 70, 1), (-58, 70, 1), (-98, 84, 0), (-80, 76, 0), (-168, 38, 1), (-12, 38, 1)]
    for deg, length, shade in fronds:
        ang = math.radians(deg)
        pts = []
        for i in range(25):
            t = i / 24
            # arches up, then bends down at the tip
            x = bx + math.cos(ang) * length * t
            y = by + math.sin(ang) * length * t + (t ** 2.5) * length * 0.3
            pts.append((x, y))
        colour = (LEAF[2], LEAF[1], LEAF[0])[2 - shade]
        for i in range(2, len(pts) - 1):
            x, y = pts[i]
            px, py = pts[i - 1]
            d = math.atan2(y - py, x - px)
            size = (1 - i / len(pts)) * 9 + 2
            for side in (-1, 1):
                la = d + side * 1.15
                cv.shape(lambda p, x=x, y=y, la=la, size=size: leaf(p, x, y, la, size, size * 0.45),
                         colour, LEAF[3], 0.7)
        cv.shape(lambda p, pts=pts: p.taper(pts, 2.2, 0.8), LEAF[2], LEAF[3], 0.6)
    cv.save("fern")


def mushroom(cv, x, base, cw, ch, sw, sh, rnd):
    top = base - sh
    # stem, a little wider at the bottom
    cv.shape(lambda p: p.poly([(x - sw * 0.4, top), (x + sw * 0.4, top), (x + sw * 0.55, base), (x - sw * 0.55, base)]),
             cv.ramp([(0, STEM[2]), (0.35, STEM[0]), (1, STEM[2])], x - sw / 2, x + sw / 2, False), STEM[3], 1)
    # gills under the cap
    cv.shape(lambda p: p.ellipse(x - cw / 2 + 2, top - ch * 0.25, x + cw / 2 - 2, top + ch * 0.25), STEM[2], STEM[3], 1)
    # the cap: a dome over a flat rim
    dome = cv.mask(lambda p: p.ellipse(x - cw / 2, top - ch, x + cw / 2, top + ch * 0.9))
    flat = cv.mask(lambda p: p.rect(0, 0, cv.w, top + 0.5))
    cap = ImageChops.multiply(dome, flat)
    cv.shape(cap, cv.ramp([(0, CAP[0]), (1, CAP[2])], top - ch, top), CAP[3], 1.2)
    cv.paint(ImageChops.multiply(cv.mask(lambda p: p.ellipse(x - cw * 0.32, top - ch * 0.85, x, top - ch * 0.45)), cap),
             (255, 150, 130, 110))
    # spots
    for _ in range(int(cw / 6)):
        sx = x + rnd.uniform(-0.38, 0.38) * cw
        sy = top - rnd.uniform(0.25, 0.8) * ch
        r = rnd.uniform(1.5, 3.2) * cw / 40
        spot = ImageChops.multiply(cv.mask(lambda p, sx=sx, sy=sy, r=r: p.ellipse(sx - r, sy - r * 0.8, sx + r, sy + r * 0.8)), cap)
        cv.paint(spot, (255, 246, 232))


def mushrooms():
    rnd = random.Random(9)
    cv = Canvas(92, 72)
    mushroom(cv, 22, 70, 30, 16, 9, 22, rnd)
    mushroom(cv, 76, 70, 22, 11, 7, 14, rnd)
    mushroom(cv, 50, 71, 46, 24, 13, 34, rnd)
    # grass at the foot
    for x in range(6, 88, 5):
        h = rnd.uniform(5, 11)
        cv.shape(lambda p, x=x, h=h: leaf(p, x, 72, -math.pi / 2 + rnd.uniform(-0.4, 0.4), h, 2.6),
                 LEAF[rnd.randint(0, 1)], LEAF[3], 0.6)
    cv.save("mushrooms")


def crystal(cv, bx, by, deg, length, width):
    ang = math.radians(deg)
    dx, dy = math.cos(ang), math.sin(ang)
    nx, ny = -dy, dx

    def at(s, o):
        return (bx + dx * s + nx * o, by + dy * s + ny * o)
    w = width / 2
    body = length - width * 0.9
    tip = at(length, 0)
    left = [at(0, -w), at(body, -w), tip, at(body, 0), at(0, 0)]
    right = [at(0, 0), at(body, 0), tip, at(body, w), at(0, w)]
    whole = cv.mask(lambda p: p.poly([at(0, -w), at(body, -w), tip, at(body, w), at(0, w)]))
    cv.paint(cv.grow(whole, 1.3), GEM[3])
    cv.paint(cv.mask(lambda p: p.poly(left)), GEM[0])
    cv.paint(cv.mask(lambda p: p.poly(right)), GEM[2])
    # the tip's faces, a shade off their sides
    cv.paint(cv.mask(lambda p: p.poly([at(body, -w), tip, at(body, 0)])), (226, 252, 255))
    cv.paint(cv.mask(lambda p: p.poly([at(body, 0), tip, at(body, w)])), GEM[1])
    cv.paint(cv.mask(lambda p: p.line([at(2, -w * 0.5), at(body - 2, -w * 0.5)], 1.2)), (255, 255, 255, 170))


def sparkle(cv, x, y, r):
    cv.paint(cv.mask(lambda p: p.poly([(x - r, y), (x - r * 0.18, y - r * 0.18), (x, y - r), (x + r * 0.18, y - r * 0.18),
                                       (x + r, y), (x + r * 0.18, y + r * 0.18), (x, y + r), (x - r * 0.18, y + r * 0.18)])),
             (255, 255, 255, 235))


def crystals():
    cv = Canvas(92, 92)
    # back to front
    for bx, by, deg, length, width in ((30, 76, -120, 44, 14), (62, 76, -60, 48, 15), (46, 78, -92, 66, 18),
                                       (20, 82, -150, 26, 10), (72, 82, -28, 26, 10), (40, 82, -105, 30, 11),
                                       (56, 82, -78, 34, 12)):
        crystal(cv, bx, by, deg, length, width)
    # the rock they grow from
    rock = cv.mask(lambda p: p.poly([(8, 90), (14, 80), (30, 74), (50, 72), (70, 75), (84, 82), (88, 90)]))
    cv.shape(rock, cv.ramp([(0, STONE[1]), (1, STONE[2])], 72, 90), STONE[3], 1.3)
    cv.paint(cv.mask(lambda p: p.line([(18, 80), (32, 76), (50, 75)], 1.4)), a(STONE[0], 200))
    sparkle(cv, 41, 26, 5)
    sparkle(cv, 70, 46, 3.5)
    cv.save("crystals")


GLASS = [(255, 236, 160), (255, 196, 92), (226, 130, 46), (120, 60, 20)]
ROOT = [(170, 120, 78), (122, 82, 50), (82, 52, 30), (44, 26, 14)]
VALVE = [(236, 96, 80), (196, 52, 44), (128, 28, 26), (62, 12, 12)]


def lantern():
    cv = Canvas(100, 112)
    cx = 50
    # the warm glow around it, faint and soft, inside the image
    halo = cv.mask(lambda p: p.circle(cx, 62, 22))
    cv.paint(halo.filter(ImageFilter.GaussianBlur(9 * SS)), (255, 190, 90, 150))
    # the ring it hangs from
    ring = cv.mask(lambda p: p.ellipse(cx - 6, 2, cx + 6, 16))
    hole = cv.mask(lambda p: p.ellipse(cx - 3.2, 4.8, cx + 3.2, 13.2))
    cv.shape(ImageChops.subtract(ring, hole), IRON[1], IRON[3], 1)
    cv.cut(hole)
    # the cap
    cv.shape(lambda p: p.poly([(cx - 4, 14), (cx + 4, 14), (cx + 18, 32), (cx - 18, 32)]),
             cv.ramp([(0, IRON[0]), (1, IRON[2])], 14, 32), IRON[3], 1.2)
    cv.shape(lambda p: p.rect(cx - 20, 30, cx + 20, 36, r=1.5), IRON[1], IRON[3], 1.2)
    # the glass, lit from inside
    glass = cv.mask(lambda p: p.poly([(cx - 15, 36), (cx + 15, 36), (cx + 13, 82), (cx - 13, 82)]))
    cv.shape(glass, cv.ramp([(0, GLASS[2]), (0.35, GLASS[1]), (0.5, GLASS[0]), (0.65, GLASS[1]), (1, GLASS[2])],
                            cx - 15, cx + 15, False), IRON[3], 1.2)
    # the flame
    flame = cv.mask(lambda p: leaf(p, cx, 76, -math.pi / 2, 26, 12))
    cv.paint(cv.grow(flame, 3).filter(ImageFilter.GaussianBlur(2 * SS)), (255, 240, 190, 200))
    cv.paint(flame, (255, 250, 228))
    cv.paint(cv.mask(lambda p: leaf(p, cx, 76, -math.pi / 2, 12, 6)), (255, 200, 100))
    # the frame's bars, over the glass
    for x0, x1 in ((cx - 15, cx - 13), (cx + 15, cx + 13)):
        cv.shape(lambda p, x0=x0, x1=x1: p.line([(x0, 36), (x1, 82)], 2.2), IRON[2], IRON[3], 0.6)
    # the base
    cv.shape(lambda p: p.rect(cx - 18, 82, cx + 18, 88, r=1.5), IRON[1], IRON[3], 1.2)
    cv.shape(lambda p: p.poly([(cx - 12, 88), (cx + 12, 88), (cx + 6, 96), (cx - 6, 96)]),
             cv.ramp([(0, IRON[1]), (1, IRON[2])], 88, 96), IRON[3], 1.2)
    cv.save("lantern")


def barrel():
    rnd = random.Random(16)
    cv = Canvas(66, 82)
    cx, top, bot = 33, 6, 80

    # the side bulges out in the middle
    def side(t):
        return 25 + 6 * math.sin(math.pi * t)
    left = [(cx - side(i / 20), top + (bot - top) * i / 20) for i in range(21)]
    right = [(cx + side(i / 20), top + (bot - top) * i / 20) for i in range(21)]
    body = cv.mask(lambda p: p.poly(left + right[::-1]))
    across = [(0, WOOD[2]), (0.28, WOOD[0]), (0.5, WOOD[1]), (1, WOOD[3])]
    cv.shape(body, cv.ramp(across, cx - 31, cx + 31, False), WOOD[3], 1.3)

    # staves: lines that follow the bulge
    def staves(p):
        for k in range(-3, 4):
            f = k / 3.6
            p.line([(cx + f * side(i / 20), top + (bot - top) * i / 20) for i in range(21)], 0.9)
    cv.paint(ImageChops.multiply(cv.mask(staves), body), a(WOOD[3], 150))

    # grain, faint, along each stave
    def grain(p):
        for _ in range(14):
            f = rnd.uniform(-0.9, 0.9)
            t0 = rnd.uniform(0.05, 0.5)
            p.line([(cx + f * side(t0 + i * 0.03), top + (bot - top) * (t0 + i * 0.03)) for i in range(10)], 0.6)
    cv.paint(ImageChops.multiply(cv.mask(grain), body), a(WOOD[2], 120))

    # iron hoops
    for t in (0.14, 0.86):
        y = top + (bot - top) * t
        w = side(t)
        hoop = cv.mask(lambda p, y=y, w=w: p.rect(cx - w - 1, y - 3, cx + w + 1, y + 3, r=1))
        cv.shape(ImageChops.multiply(hoop, cv.grow(body, 1)), cv.ramp(across, cx - 31, cx + 31, False), IRON[3], 0.8)
        cv.paint(ImageChops.multiply(hoop, cv.grow(body, 1)), a(IRON[1], 220))
        for bx in (cx - w * 0.6, cx + w * 0.6):
            bolt(cv, bx, y, 1.3)
    # the lid
    cv.shape(lambda p: p.ellipse(cx - 25, top - 4, cx + 25, top + 6), WOOD[2], WOOD[3], 1.2)
    cv.shape(lambda p: p.ellipse(cx - 21, top - 2.5, cx + 21, top + 4.5), WOOD[1])
    cv.paint(cv.mask(lambda p: p.line([(cx - 10, top + 1), (cx + 10, top + 1)], 0.8)), a(WOOD[3], 160))
    cv.save("barrel")


def roots():
    rnd = random.Random(17)
    cv = Canvas(150, 120)
    paths = []

    def root(x, y, ang, length, width, depth):
        pts = [(x, y)]
        for i in range(int(length / 2.5)):
            ang += rnd.uniform(-0.1, 0.1)
            # roots hang: turn back towards straight down
            ang += (math.pi / 2 - ang) * 0.06
            x, y = x + math.cos(ang) * 2.5, y + math.sin(ang) * 2.5
            pts.append((x, y))
        paths.append((pts, width))
        # side roots: thinner, leaving at a shallow angle
        if depth > 0:
            for _ in range(rnd.randint(1, 2)):
                k = rnd.randint(len(pts) // 4, len(pts) * 2 // 3)
                bx, by = pts[k]
                px, py = pts[k - 1]
                along = math.atan2(by - py, bx - px)
                frac = k / len(pts)
                root(bx, by, along + rnd.choice((-1, 1)) * rnd.uniform(0.35, 0.65),
                     length * rnd.uniform(0.3, 0.45), width * (1 - frac) * 0.7, depth - 1)

    for x, length, width in ((24, 96, 7), (60, 84, 8), (94, 108, 7.5), (126, 66, 6), (44, 52, 5), (112, 44, 5)):
        root(x, 4, math.pi / 2 + rnd.uniform(-0.3, 0.3), length, width, 1)

    # one shape for them all, so the joins don't show
    def tapered(p):
        for pts, width in paths:
            p.taper(pts, width, 0.8)
    body = cv.mask(tapered)
    cv.shape(body, cv.ramp([(0, ROOT[1]), (1, ROOT[2])], 0, 120), ROOT[3], 0.9)
    # a lit edge on the left of each
    def lit(p):
        for pts, width in paths:
            p.taper([(x - width * 0.18, y) for x, y in pts[:len(pts) * 3 // 4]], width * 0.3, 0.3)
    cv.paint(ImageChops.multiply(cv.mask(lit), body), a(ROOT[0], 190))

    # a band of earth along the top, where they come out
    earth = cv.mask(lambda p: p.poly([(0, 0), (150, 0), (150, 6)] +
                                     [(150 - i * 10, 6 + rnd.uniform(0, 4)) for i in range(16)] + [(0, 6)]))
    cv.shape(earth, cv.ramp([(0, ROOT[2]), (1, ROOT[3])], 0, 10), ROOT[3], 0.8)
    cv.save("roots")


def pipe():
    cv = Canvas(52, 210)
    cx = 26
    across = [(0, IRON[2]), (0.3, IRON[0]), (0.5, IRON[1]), (1, IRON[3])]
    # the pipe
    cv.shape(lambda p: p.rect(cx - 12, 6, cx + 12, 204), cv.ramp(across, cx - 12, cx + 12, False), IRON[3], 1.3)
    # rust stains running down
    rnd = random.Random(18)
    for _ in range(5):
        x, y = rnd.uniform(cx - 9, cx + 9), rnd.uniform(20, 160)
        stain = cv.mask(lambda p, x=x, y=y: p.line([(x, y), (x + rnd.uniform(-1, 1), y + rnd.uniform(14, 30))],
                                                   rnd.uniform(2, 4)))
        cv.paint(stain.filter(ImageFilter.GaussianBlur(1.2 * SS)), (150, 80, 40, 90))
    # flanges, bolted, at the ends and in the middle
    for y in (1, 98, 199):
        cv.shape(lambda p, y=y: p.rect(cx - 18, y, cx + 18, y + 10, r=1.5),
                 cv.ramp(across, cx - 18, cx + 18, False), IRON[3], 1.2)
        for bx in (cx - 13, cx - 4.5, cx + 4.5, cx + 13):
            bolt(cv, bx, y + 5, 1.5)
    # a valve on its stem, part way down
    vy = 150
    cv.shape(lambda p: p.rect(cx - 3, vy - 3, cx + 3, vy + 12), IRON[2], IRON[3], 1)
    wheel = cv.mask(lambda p: p.ellipse(cx - 19, vy - 9, cx + 19, vy + 3))
    inner = cv.mask(lambda p: p.ellipse(cx - 14, vy - 6.5, cx + 14, vy + 0.5))
    spokes = cv.mask(lambda p: [p.line([(cx - 16, vy - 3), (cx + 16, vy - 3)], 2.6),
                                p.line([(cx, vy - 8), (cx, vy + 2)], 2.6)])
    rim = ImageChops.add(ImageChops.subtract(wheel, inner), spokes)
    cv.shape(rim, cv.ramp([(0, VALVE[0]), (1, VALVE[2])], vy - 9, vy + 3), VALVE[3], 1)
    cv.shape(lambda p: p.circle(cx, vy - 3, 3), VALVE[1], VALVE[3], 0.8)
    cv.save("pipe")


def cattails():
    rnd = random.Random(19)
    cv = Canvas(76, 118)
    base = 117
    # leaves: long blades, some bending over
    for _ in range(9):
        x = rnd.uniform(16, 60)
        h = rnd.uniform(50, 92)
        lean = rnd.uniform(-0.5, 0.5)
        pts = []
        for i in range(13):
            t = i / 12
            pts.append((x + lean * h * t * t, base - h * t + (abs(lean) * h * 0.4) * t ** 3))
        col = LEAF[rnd.randint(1, 2)]
        cv.shape(lambda p, pts=pts: p.taper(pts, 4.2, 0.8), col, LEAF[3], 0.8)
    # stems with their brown heads, and a spike on top
    for x, h in ((26, 108), (40, 100), (52, 88), (34, 76)):
        lean = rnd.uniform(-0.06, 0.06)
        tx = x + lean * h
        cv.shape(lambda p, x=x, tx=tx, h=h: p.line([(x, base), (tx, base - h)], 1.8), LEAF[2], LEAF[3], 0.7)
        hy = base - h + 6
        cv.shape(lambda p, tx=tx, hy=hy: p.rect(tx - 3.6, hy, tx + 3.6, hy + 22, r=3.6),
                 cv.ramp([(0, (150, 96, 56)), (0.4, (118, 70, 38)), (1, (70, 40, 22))], tx - 3.6, tx + 3.6, False),
                 (40, 22, 10), 0.8)
        cv.shape(lambda p, tx=tx, hy=hy: p.line([(tx, hy), (tx, hy - 7)], 1), (150, 120, 80), (60, 40, 20), 0.4)
    cv.save("cattails")


BARK = [(132, 88, 52), (92, 58, 34), (60, 36, 22), (36, 20, 12)]
HEART = [(238, 196, 128), (214, 160, 92), (176, 120, 64), (120, 76, 38)]


def crack(cv, rnd, cx, cy, angle, r0, r1, w):
    """a jagged crack in from radius r0 to r1 along angle, w wide at
    the edge"""
    left, right = [], []
    steps = 14
    wobble = 0.0
    for i in range(steps + 1):
        t = i / steps
        r = r0 + (r1 - r0) * t
        wobble += rnd.uniform(-0.6, 0.6)
        wobble *= 0.8
        x, y = cx + math.cos(angle) * r, cy + math.sin(angle) * r
        x, y = x - math.sin(angle) * wobble, y + math.cos(angle) * wobble
        ang = angle
        nx, ny = -math.sin(ang), math.cos(ang)
        half = w / 2 * (1 - t) ** 1.2 + 0.15
        left.append((x + nx * half, y + ny * half))
        right.append((x - nx * half, y - ny * half))
    cv.shape(lambda p: p.poly(left + right[::-1]), BARK[3])


def log(name, seed, cracks):
    """the log trap, end on. cracks: how many cracks the face has"""
    rnd = random.Random(seed)
    cv = Canvas(30, 30)
    cx, cy = 15, 15
    # where the pith sits, and how the rings are spaced
    px, py = cx + rnd.uniform(-2, 2), cy + rnd.uniform(-2, 2)
    warm = rnd.uniform(0.94, 1.04)
    heart = [tuple(min(255, int(v * warm)) for v in c) for c in HEART]

    def rough(r, bump, steps=36):
        return [(cx + math.cos(i / steps * 2 * math.pi) * (r + rnd.uniform(-bump, bump)),
                 cy + math.sin(i / steps * 2 * math.pi) * (r + rnd.uniform(-bump, bump))) for i in range(steps)]
    # bark, rough at the edge and lit from the top left
    bark = cv.mask(lambda p: p.poly(rough(14.0, 0.55)))
    cv.shape(bark, cv.ramp([(0, BARK[0]), (0.5, BARK[1]), (1, BARK[2])], 2, 28), BARK[3], 0.6)
    # the sapwood just inside it
    cv.shape(lambda p: p.circle(cx, cy, 11.6), heart[2], BARK[3], 0.5)
    face = cv.mask(lambda p: p.circle(cx, cy, 10.9))
    # the cut face, lighter towards the pith
    for i in range(12):
        t = i / 11
        r = 10.9 * (1 - t) + 0.5
        disc = cv.mask(lambda p, r=r, t=t: p.circle(cx + (px - cx) * t, cy + (py - cy) * t, r))
        cv.paint(ImageChops.multiply(disc, face), lerp(heart[1], heart[0], t))
    # growth rings around the pith, a little off round
    r, rings = rnd.uniform(1.6, 2.6), []
    while r < 11:
        rings.append(r)
        r += rnd.uniform(1.4, 2.4)
    for r in rings:
        ph = rnd.uniform(0, 6.3)
        t = r / 11
        ox, oy = px + (cx - px) * t, py + (cy - py) * t
        pts = [(ox + math.cos(i / 40 * 2 * math.pi) * (r + math.sin(i * 0.9 + ph) * 0.25),
                oy + math.sin(i / 40 * 2 * math.pi) * (r + math.cos(i * 0.7 + ph) * 0.25))
               for i in range(41)]
        cv.paint(ImageChops.multiply(cv.mask(lambda p, pts=pts: p.line(pts, 0.55)), face), a(heart[3], 150))
    cv.shape(lambda p: p.circle(px, py, 0.9), heart[3])
    # cracks from the edge in towards the pith
    angle = rnd.uniform(0, 2 * math.pi)
    for _ in range(cracks):
        tx, ty = cx + math.cos(angle) * 11.8, cy + math.sin(angle) * 11.8
        toward = math.atan2(py - ty, px - tx)
        crack(cv, rnd, tx, ty, toward, -0.6, rnd.uniform(6.5, 9.5), rnd.uniform(1.6, 2.2))
        angle += rnd.uniform(1.8, 3.4)
    # a lit rim along the top left of the face
    rim = ImageChops.subtract(cv.mask(lambda p: p.circle(cx, cy, 11.6)), cv.mask(lambda p: p.circle(cx + 0.7, cy + 0.7, 11.4)))
    cv.paint(rim, a(heart[0], 200))
    cv.save(name, TRAPS)


# the log trap's variations: name, seed, cracks
LOGS = (("log", 11, 0), ("log2", 12, 1), ("log3", 13, 0), ("log4", 14, 2))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TRAPS, exist_ok=True)
    for make in (strut, scaffold, column, ibeam, chain, vines, grass, bush, fern, mushrooms, crystals,
                 lantern, barrel, roots, pipe, cattails):
        make()
    for name, seed, cracks in LOGS:
        log(name, seed, cracks)
