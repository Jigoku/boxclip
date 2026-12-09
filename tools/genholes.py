#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
"""debug_holes.lua: holes of many shapes, each exhibit a block over the
walkway with a tip saying what it shows. tests/holes.lua checks that every
hole cuts the solid platforms it overlaps and no others.

    python3 tools/genholes.py [maps dir]   (default: src/maps)
"""
import math, os, sys

out = []
def emit(s): out.append(s)

def pts(p): return "{" + ",".join(str(round(v)) for v in p) + "}"

def platform(x, y, w, h, clip=False, movex=False, movey=False, speed=0, dist=0,
             swing=False, angle=0, tex=1, surf=2, fall=False, points=None):
    """a platforms:add line as the editor saves one: only what isn't the default"""
    t = [f"x={x}", f"y={y}", f"w={w}", f"h={h}"]
    t += [f"{n}=true" for n, v in (("clip", clip), ("movex", movex), ("movey", movey),
                                   ("swing", swing), ("fall", fall)) if v]
    if movex or movey or swing:
        t += [f"movespeed={speed}", f"movedist={dist}"]
    if swing:
        t.append(f"angleorigin={angle}")
    if tex != 1:
        t.append(f"texture={tex}")
    if surf != 2:
        t.append(f"surface={surf}")
    if points:
        t.append("points={" + ",".join(str(round(v)) for v in points) + "}")
    return "platforms:add({" + ",".join(t) + "})"

def plat(x, y, w, h, clip=True, tex=4, surf=0, fall=False, movex=False, speed=0, dist=0, points=None):
    emit(platform(x, y, w, h, clip=clip, movex=movex, speed=speed, dist=dist, tex=tex,
                  surf=surf, fall=fall, points=points))

def hole(x, y, w, h, points=None):
    emit(f"holes:add({x},{y},{w},{h}" + ("," + pts(points) if points else "") + ")")

def shaped(x, y, points):
    """a hole from points local to x, y: its box fitted to them"""
    xs, ys = points[0::2], points[1::2]
    mx, my = min(xs), min(ys)
    local = []
    for i in range(0, len(points), 2):
        local += [round(points[i] - mx), round(points[i + 1] - my)]
    hole(x + round(mx), y + round(my), max(local[0::2]), max(local[1::2]), local)

def circle(cx, cy, r, n=24):
    p = []
    for k in range(n):
        a = 2 * math.pi * k / n
        p += [cx + r * math.cos(a), cy + r * math.sin(a)]
    return p

def star(cx, cy, ro, ri, n=5):
    p = []
    for k in range(n * 2):
        a = -math.pi / 2 + math.pi * k / n
        r = ro if k % 2 == 0 else ri
        p += [cx + r * math.cos(a), cy + r * math.sin(a)]
    return p

def tip(x, text): emit(f'tips:add({x},-120,"{text}")')

TOP, H, W = -400, 260, 360   # an exhibit: a block over the walkway

# the default output: src/maps, found from this script, wherever it's run
MAPSDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "maps")


def main(outdir):

    emit('world.gravity = 2000')
    emit('world.mapmusic = "sounds/music/happy.ogg"')
    emit('world.mapambient = 0')
    emit('world.maptitle = "debug: holes"')
    emit('world.mapdescription = "Debug: holes of many shapes, and what they cut. Walk along under the exhibits."')
    emit('world.nextmap = "title"')
    emit('world.deadzone = 2000')
    emit('world:settheme("sunny")')
    emit('world:setbackground("mountains")')

    # the walkway: walls at the ends, a pit under the falling platform
    plat(-600, -1200, 200, 1600)
    plat(-400, 0, 5800, 400, tex=1, surf=2)
    plat(5640, 0, 2560, 400, tex=1, surf=2)
    plat(5400, 300, 240, 100, tex=1)
    plat(8200, -1200, 200, 1600)
    emit('portals:add(-300,-80,"spawn")')

    # 1: a box, as dragged out
    x = 0
    plat(x, TOP, W, H, surf=2)
    hole(x + 120, TOP + 60, 120, 120)
    tip(x + 40, "A hole: dragged out like a platform")

    # 2: an arch, shaped with Q
    x = 600
    plat(x, TOP, W, H, surf=2)
    shaped(x + 120, TOP + 45, [0, 50, 20, 15, 60, 0, 100, 15, 120, 50, 120, 170, 0, 170])
    tip(x + 40, "Shaped with Q: an arch")

    # 3: a diamond and a triangle
    x = 1200
    plat(x, TOP, W, H, surf=2)
    shaped(x + 40, TOP + 50, [60, 0, 120, 80, 60, 160, 0, 80])
    shaped(x + 190, TOP + 70, [0, 120, 70, 0, 140, 120])
    tip(x + 40, "A diamond and a triangle")

    # 4: a porthole: a circle of points
    x = 1800
    plat(x, TOP, W, H, surf=2)
    shaped(x, TOP, circle(180, 130, 85))
    tip(x + 40, "A porthole: a circle of points")

    # 5: concave: a cross
    x = 2400
    plat(x, TOP, W, H, surf=2)
    shaped(x + 100, TOP + 50, [55, 0, 105, 0, 105, 55, 160, 55, 160, 105, 105, 105, 105, 160,
                              55, 160, 55, 105, 0, 105, 0, 55, 55, 55])
    tip(x + 40, "Concave: a cross")

    # 6: a star
    x = 3000
    plat(x, TOP, W, H, surf=2)
    shaped(x, TOP, star(180, 135, 100, 42))
    tip(x + 40, "Points in and out: a star")

    # 7: off the edge: cut only where it overlaps
    x = 3600
    plat(x, TOP, W, H, surf=2)
    hole(x + 240, TOP + 60, 180, 130)
    tip(x + 40, "Off the edge: cut only where it overlaps")

    # 8: across a solid platform and one behind: only the solid one is cut
    x = 4200
    plat(x, TOP, 210, H, surf=2)
    plat(x + 210, TOP, 210, H, clip=False)
    shaped(x + 70, TOP + 60, circle(110, 70, 70, 20) + [])
    tip(x + 40, "Solid platforms are cut, platforms behind are not")

    # 9: a shaped platform, a hill: a window, a porthole, and a hole across
    # its slope (cut only where it overlaps)
    x = 4800
    plat(x, TOP - 40, W, H + 40, surf=2, points=[0, 140, 180, 0, 360, 140, 360, 300, 0, 300])
    shaped(x + 40, TOP + 120, [0, 40, 40, 0, 80, 40, 80, 130, 0, 130])
    shaped(x, TOP - 40, circle(250, 200, 50, 16))
    hole(x + 150, TOP - 70, 80, 90)
    tip(x + 40, "Shaped platforms are cut too")

    # 10: a falling platform over a pit, with a hole: it falls with it.
    # (a spring in the pit throws you back up)
    x = 5400
    plat(x, 0, 240, 50, tex=2, fall=True)
    shaped(x + 40, 8, [0, 34, 20, 0, 140, 0, 160, 34])
    emit(f'springs:add({x + 90},270,0,"spring_l")')
    tip(x - 280, "Holes go with falling platforms: stand on it")

    # 11: a moving platform is not solid (clip): not cut
    x = 6000
    plat(x, TOP + 120, 200, 60, clip=False, movex=True, speed=100, dist=200, tex=2)
    hole(x + 60, TOP + 135, 80, 30)
    tip(x + 40, "Moving platforms aren't solid: not cut")

    # 12: a castle wall: windows in rows, arches and portholes
    x = 6600
    plat(x, TOP - 100, 640, H + 100, tex=4, surf=2)
    for k in range(4):
        shaped(x + 50 + k * 150, TOP - 60, [0, 30, 20, 5, 40, 0, 60, 5, 80, 30, 80, 120, 0, 120])
        shaped(x + 50 + k * 150, TOP + 90, circle(40, 40, 32, 14))
    tip(x + 40, "A castle wall: windows in rows")

    # 13: a hole in the floor: collisions are unchanged, walk over it
    x = 7500
    hole(x, 20, 240, 120)
    tip(x - 40, "Holes don't change collisions: walk over this one")

    emit('portals:add(7980,-60,"goal")')
    with open(os.path.join(outdir, "debug_holes.lua"), "w") as f:
        f.write("\n".join(out) + "\n")


if __name__ == "__main__":
    outdir = sys.argv[1] if len(sys.argv) > 1 else MAPSDIR
    os.makedirs(outdir, exist_ok=True)
    main(outdir)
