#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the gems: cut stones in several shapes and colours, and the
glint that sparkles on them.

    python3 tools/gengems.py [pickups dir]
        (default: src/data/images/pickups)

    gem.png     a round diamond: the gem pickup's palette entry; its size
                (30x30) is every gem's collision box
    gems/<cut>_<colour>.png
                each cut in each colour (30x30), one picked at random for
                each gem placed (entities/pickups.lua)
    gems/glint.png
                a four-point star with a soft glow (16x16), drawn growing
                and fading over a bright spot on a gem

Cuts: round, princess, emerald (a step cut), oval, pear, marquise, heart,
trillion, hexagon, and classic (seen from the side). Colours: ruby,
sapphire, emerald, amethyst, topaz, diamond, aquamarine, rose. Facets are
shaded by their tilt against a light from the top left.
Needs Pillow; uses the drawing helpers in genprops.py.
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genprops import Canvas, IMAGES, SS, a, lerp  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "pickups")
GEMS = os.path.join(OUT, "gems")

W = H = 30
CX = CY = 15

# deep, dark, mid, light, glint
COLOURS = {
    "ruby":       [(70, 6, 22), (150, 16, 44), (222, 40, 70), (255, 130, 150), (255, 226, 232)],
    "sapphire":   [(10, 20, 80), (26, 60, 170), (52, 116, 236), (140, 196, 255), (230, 244, 255)],
    "emerald":    [(4, 52, 30), (12, 118, 64), (36, 188, 104), (132, 240, 170), (226, 255, 236)],
    "amethyst":   [(44, 12, 74), (100, 36, 160), (160, 84, 226), (214, 166, 255), (246, 232, 255)],
    "topaz":      [(96, 44, 4), (196, 110, 10), (250, 176, 30), (255, 226, 128), (255, 250, 226)],
    "diamond":    [(70, 96, 120), (150, 184, 210), (206, 230, 246), (240, 250, 255), (255, 255, 255)],
    "aquamarine": [(8, 70, 84), (24, 148, 166), (70, 210, 220), (164, 246, 246), (236, 255, 255)],
    "rose":       [(92, 14, 56), (186, 46, 120), (240, 98, 170), (255, 176, 216), (255, 236, 246)],
}

# light from the top left, a little in front
LIGHT = (-0.5, -0.62, 0.6)
_n = math.sqrt(sum(v * v for v in LIGHT))
LIGHT = tuple(v / _n for v in LIGHT)


def shade(col, t):
    """t 0..1 along deep, dark, mid, light, glint"""
    t = max(0.0, min(1.0, t)) * (len(col) - 1)
    i = min(int(t), len(col) - 2)
    return lerp(col[i], col[i + 1], t - i)


def lit(cx, cy, px, py, tilt):
    """brightness of a facet at px, py, tilted tilt radians away from cx, cy"""
    dx, dy = px - cx, py - cy
    d = math.hypot(dx, dy) or 1
    nx, ny, nz = dx / d * math.sin(tilt), dy / d * math.sin(tilt), math.cos(tilt)
    return nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]


def centroid(pts):
    return (sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts))


def towards(p, q, t):
    return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)


def brilliant(cv, outline, col, centre=(CX, CY), table=0.52):
    """a top-down brilliant cut over any outline that's star-shaped from
    centre: a table, star facets round it, and the girdle facets"""
    cx, cy = centre
    n = len(outline)
    inner = [towards(centre, p, table) for p in outline]
    whole = cv.mask(lambda p: p.poly(outline))
    cv.paint(cv.grow(whole, 1.1), col[0])
    facets = []
    for i in range(n):
        p0, p1 = outline[i], outline[(i + 1) % n]
        q0, q1 = inner[i], inner[(i + 1) % n]
        m = towards(centre, towards(p0, p1, 0.5), 0.86)
        facets.append(([p0, m, q0], 0.95))
        facets.append(([m, p1, q1], 0.95))
        facets.append(([q0, m, q1], 0.55))
    for pts, tilt in facets:
        px, py = centroid(pts)
        b = lit(cx, cy, px, py, tilt)
        cv.paint(cv.mask(lambda p, pts=pts: p.poly(pts)), shade(col, 0.15 + b * 0.85))
    # the table: the pavilion seen through it, light and dark by turns,
    # darker away from the light
    for i in range(n):
        q0, q1 = inner[i], inner[(i + 1) % n]
        px, py = centroid([q0, q1])
        b = lit(cx, cy, px, py, 0.5)
        t = 0.62 - b * 0.35 + (0.12 if i % 2 else -0.06)
        cv.paint(cv.mask(lambda p, q0=q0, q1=q1: p.poly([centre, q0, q1])), shade(col, t))
    edges(cv, outline, inner, centre)
    return whole


def edges(cv, outline, inner, centre):
    """thin light lines where facets meet, brightest towards the light"""
    n = len(outline)
    lines = Image.new("L", cv.size, 0)
    d = ImageDraw.Draw(lines)
    w = max(1, int(0.45 * SS))
    pts = [(x * SS, y * SS) for x, y in inner]
    d.line(pts + [pts[0]], fill=150, width=w)
    for i in range(n):
        d.line([(outline[i][0] * SS, outline[i][1] * SS), (inner[i][0] * SS, inner[i][1] * SS)], fill=90, width=w)
    # stronger on the top left
    grad = Image.linear_gradient("L").rotate(45, expand=False).resize(cv.size)
    grad = ImageChops.invert(grad)
    cv.paint(ImageChops.multiply(lines, grad), (255, 255, 255, 200))


def ring(n, rx, ry, rot=0.0, cx=CX, cy=CY):
    return [(cx + math.cos(rot + i * 2 * math.pi / n) * rx, cy + math.sin(rot + i * 2 * math.pi / n) * ry) for i in range(n)]


def round_cut(cv, col):
    return brilliant(cv, ring(10, 13, 13, -math.pi / 2), col)


def oval_cut(cv, col):
    return brilliant(cv, ring(10, 10, 13.5, -math.pi / 2), col)


def princess_cut(cv, col):
    s = 11.5
    return brilliant(cv, [(CX - s, CY - s), (CX, CY - s), (CX + s, CY - s), (CX + s, CY), (CX + s, CY + s), (CX, CY + s),
                          (CX - s, CY + s), (CX - s, CY)], col, table=0.5)


def trillion_cut(cv, col):
    c = (CX, CY + 2.2)
    pts = ring(3, 14.5, 14.5, -math.pi / 2, c[0], c[1])
    out = []
    for i in range(3):
        p0, p1 = pts[i], pts[(i + 1) % 3]
        # slightly curved sides
        mid = towards(c, towards(p0, p1, 0.5), 1.12)
        out += [towards(p0, p1, 0.1), mid, towards(p0, p1, 0.9)]
    return brilliant(cv, out, col, centre=c, table=0.48)


def profile(top, bottom, width, steps=6):
    """an outline symmetric about CX from top to bottom, width(t) its half
    width at t 0..1 down it"""
    right = [(CX + width(i / steps), top + (bottom - top) * i / steps) for i in range(steps + 1)]
    left = [(2 * CX - x, y) for x, y in right[1:-1]][::-1]
    pts = right + left
    # drop zero-width duplicates at the points
    out = []
    for q in pts:
        if not out or math.hypot(q[0] - out[-1][0], q[1] - out[-1][1]) > 0.3:
            out.append(q)
    return out


def marquise_cut(cv, col):
    # a lens: pointed at the top and bottom
    pts = profile(1, 29, lambda t: 9 * math.sin(t * math.pi) ** 1.4, steps=8)
    return brilliant(cv, pts, col, table=0.5)


def pear_cut(cv, col):
    # pointed at the top, round below
    def w(t):
        y = 2 + t * 26
        if y >= 17:
            return math.sqrt(max(0.0, 11 ** 2 - (y - 17) ** 2))
        return 11 * ((y - 2) / 15) ** 0.85
    pts = profile(2, 28, w, steps=8)
    return brilliant(cv, pts, col, centre=(CX, CY + 3), table=0.5)


def heart_cut(cv, col):
    pts = []
    c = (CX, CY + 1)
    for i in range(14):
        t = i / 14 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((c[0] + x * 0.8, c[1] + y * 0.8))
    return brilliant(cv, pts, col, centre=c, table=0.45)


def hexagon_cut(cv, col):
    return brilliant(cv, ring(6, 13.5, 13.5, 0), col, table=0.55)


def emerald_cut(cv, col):
    """a step cut: an octagon with cut corners, rings of steps to a long table"""
    def octagon(w, h, c):
        return [(CX - w + c, CY - h), (CX + w - c, CY - h), (CX + w, CY - h + c), (CX + w, CY + h - c),
                (CX + w - c, CY + h), (CX - w + c, CY + h), (CX - w, CY + h - c), (CX - w, CY - h + c)]
    rings = [octagon(9.5, 13.5, 3.6), octagon(7.4, 11.2, 2.8), octagon(5.2, 8.8, 2.0)]
    whole = cv.mask(lambda p: p.poly(rings[0]))
    cv.paint(cv.grow(whole, 1.1), col[0])
    for k in range(2):
        o, inn = rings[k], rings[k + 1]
        for i in range(8):
            pts = [o[i], o[(i + 1) % 8], inn[(i + 1) % 8], inn[i]]
            px, py = centroid(pts)
            b = lit(CX, CY, px, py, 0.9 - k * 0.3)
            cv.paint(cv.mask(lambda p, pts=pts: p.poly(pts)), shade(col, 0.15 + b * 0.85 - k * 0.04))
    # the table, with the steps beneath showing through as bands
    t = rings[2]
    cv.paint(cv.mask(lambda p: p.poly(t)), cv.ramp([(0, shade(col, 0.72)), (0.5, shade(col, 0.48)), (1, shade(col, 0.6))],
                                                 CY - 8.8, CY + 8.8))
    cv.paint(cv.mask(lambda p: p.rect(CX - 3.2, CY - 6.6, CX + 3.2, CY + 6.6)), a(shade(col, 0.4), 110))
    lines = Image.new("L", cv.size, 0)
    d = ImageDraw.Draw(lines)
    w = max(1, int(0.45 * SS))
    for r in rings[1:]:
        pts = [(x * SS, y * SS) for x, y in r]
        d.line(pts + [pts[0]], fill=130, width=w)
    for i in range(8):
        d.line([(rings[0][i][0] * SS, rings[0][i][1] * SS), (rings[2][i][0] * SS, rings[2][i][1] * SS)], fill=80, width=w)
    cv.paint(lines, (255, 255, 255, 190))
    return whole


def classic_cut(cv, col):
    """the side view: a crown over a pointed pavilion"""
    top, girdle, tip = 5.5, 12.5, 27.5
    tw, gw = 7.0, 14.0
    outline = [(CX - tw, top), (CX + tw, top), (CX + gw, girdle), (CX, tip), (CX - gw, girdle)]
    whole = cv.mask(lambda p: p.poly(outline))
    cv.paint(cv.grow(whole, 1.1), col[0])
    # crown facets, left to right
    crown = [[(CX - gw, girdle), (CX - tw, top), (CX - tw / 2, girdle)],
             [(CX - tw, top), (CX, top), (CX - tw / 2, girdle)],
             [(CX - tw / 2, girdle), (CX, top), (CX + tw / 2, girdle)],
             [(CX, top), (CX + tw, top), (CX + tw / 2, girdle)],
             [(CX + tw, top), (CX + gw, girdle), (CX + tw / 2, girdle)]]
    tones = [0.88, 0.97, 0.7, 0.55, 0.38]
    for pts, t in zip(crown, tones):
        cv.paint(cv.mask(lambda p, pts=pts: p.poly(pts)), shade(col, t))
    pav = [[(CX - gw, girdle), (CX - tw / 2, girdle), (CX, tip)],
           [(CX - tw / 2, girdle), (CX + tw / 2, girdle), (CX, tip)],
           [(CX + tw / 2, girdle), (CX + gw, girdle), (CX, tip)]]
    for pts, t in zip(pav, [0.6, 0.42, 0.22]):
        cv.paint(cv.mask(lambda p, pts=pts: p.poly(pts)), shade(col, t))
    lines = Image.new("L", cv.size, 0)
    d = ImageDraw.Draw(lines)
    w = max(1, int(0.45 * SS))
    S = lambda pts: [(x * SS, y * SS) for x, y in pts]  # noqa: E731
    d.line(S([(CX - gw, girdle), (CX + gw, girdle)]), fill=170, width=w)
    for pts in crown + pav:
        d.line(S(pts + [pts[0]]), fill=90, width=w)
    cv.paint(lines, (255, 255, 255, 200))
    return whole


CUTS = {
    "round": round_cut, "princess": princess_cut, "emerald": emerald_cut, "oval": oval_cut,
    "pear": pear_cut, "marquise": marquise_cut, "heart": heart_cut, "trillion": trillion_cut,
    "hexagon": hexagon_cut, "classic": classic_cut,
}


def gem(cut, colour, name, folder):
    cv = Canvas(W, H)
    CUTS[cut](cv, COLOURS[colour])
    # a soft sheen over the top left of the stone
    whole = cv.img.getchannel("A")
    sheen = Image.radial_gradient("L").resize((int(cv.size[0] * 0.9), int(cv.size[1] * 0.9)))
    sheen = ImageChops.invert(sheen).point(lambda v: max(0, v - 120) * 2)
    s = Image.new("L", cv.size, 0)
    s.paste(sheen, (-int(cv.size[0] * 0.2), -int(cv.size[1] * 0.2)))
    cv.paint(ImageChops.multiply(s, whole), (255, 255, 255, 70))
    cv.save(name, folder)


def glint():
    n = 16
    cv = Canvas(n, n)
    c, r, k = n / 2, n / 2, n * 0.06
    glow = cv.mask(lambda p: p.circle(c, c, n * 0.16)).filter(ImageFilter.GaussianBlur(n * 0.08 * SS))
    cv.paint(glow, (255, 255, 255, 200))
    cv.paint(cv.mask(lambda p: p.poly([(c - r, c), (c - k, c - k), (c, c - r), (c + k, c - k),
                                       (c + r, c), (c + k, c + k), (c, c + r), (c - k, c + k)])), (255, 255, 255))
    cv.save("glint", GEMS)


if __name__ == "__main__":
    os.makedirs(GEMS, exist_ok=True)
    for cut in CUTS:
        for colour in COLOURS:
            gem(cut, colour, cut + "_" + colour, GEMS)
    gem("round", "diamond", "gem", OUT)
    glint()
