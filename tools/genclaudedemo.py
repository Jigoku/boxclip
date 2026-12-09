#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""claude_demo.lua ("Claude Demo"): a short run left to right past the
claude enemy (src/entities/enemies/claude.lua), which hops as it patrols:
one alone to learn on, two out of step, one on a ledge reached by a
spring, one at the foot of a hill and two by the goal; between them a
gap, spikes, a moving platform over a spike pit and a few crates.

    python3 tools/genclaudedemo.py [maps dir]   (default: src/maps)

Uses the Map class from genshowcase.py.
"""
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from genshowcase import Map, SIZES, gap, MAPSDIR  # noqa: E402

SIZES["claude"] = (50, 34)


def main(outdir):
    m = Map()
    m.emit('world.gravity = 2000')
    m.emit('world.mapmusic = "sounds/music/exploration.ogg"')
    m.emit('world.mapambient = 0')
    m.emit('world.maptitle = "Claude Demo"')
    m.emit('world.mapdescription = "Claudes hop as they patrol: land on one to stop it, and don\'t touch one any other way."')
    m.emit('world.nextmap = "title"')
    m.emit('world.deadzone = 2000')
    m.emit('world:settheme("autumn")')
    m.emit('world:setbackground("mountains")')

    # ---- the start: one Claude on flat ground (-400 .. 1200) -------------
    m.rect(-400, -1400, 200, 2000)                  # the wall at the start
    m.rect(-200, 0, 1400, 600)
    m.emit('portals:add(-100,-80,"spawn")')
    m.prop("bush", -180, 0)
    m.prop("flower", 330, 0)
    m.tip(40, -300, "Claudes hop as they go: jump on one to stop it")
    m.coins(80, 260, 4, 0)
    m.walker("claude", 500, 0, 300, speed=80)
    m.coins(980, 1100, 3, 0)

    # ---- a gap, spikes, two Claudes out of step (1440 .. 2740) -----------
    m.rect(1440, 0, 1300, 600)
    gap("the first gap", 1200, 1440)
    m.spikes("spike", 1600, 0)
    m.spikes("spike", 1680, 0)
    m.coins(1480, 1540, 2, 0)                       # (coins fall: none over the spikes)
    m.coins(1780, 1840, 2, 0)
    m.walker("claude", 1900, 0, 300, speed=90)
    m.walker("claude", 2150, 0, 300, speed=-90)
    m.crates_on(2600, 0, ["gem", "gem"])
    m.prop("rock", 2660, 0)

    # ---- a moving platform over a spike pit (2740 .. 3340) ---------------
    m.rect(2740, 420, 600, 180, tex=3, surf=0)      # the pit's floor
    for x in range(2750, 3300, 80):
        m.spikes("spike", x, 420)
    m.movingx(2760, 0, 160, 420, speed=120)
    gap("onto the far side", 3320, 3340)

    # ---- a spring to a ledge with a Claude on it (3340 .. 4740) ----------
    m.rect(3340, 0, 1400, 600)
    m.checkpoint(3400, 0)
    m.coins(3520, 3600, 3, 0)
    m.spring(3700, 0, "spring_s")
    m.rect(3900, -300, 600, 60, tex=1)
    m.walker("claude", 3960, -300, 340, speed=70)
    m.coins(3950, 4420, 6, -300)
    m.crates_on(4430, -300, ["shield"])
    m.prop("fern", 4560, 0)

    # ---- over a hill, a Claude at its foot (4740 .. 6200) ----------------
    m.land("the hill", [(4740, 0), (5040, -120), (5340, -120), (5640, 0)], 600)
    m.coins(5060, 5300, 4, -120)
    m.rect(5640, 0, 1200, 600)
    m.walker("claude", 5660, 0, 220, speed=80)
    m.crates_on(5960, 0, ["life"])

    # ---- two Claudes by the goal (6060 .. 6840) ---------------------------
    m.walker("claude", 6060, 0, 180, speed=100)
    m.walker("claude", 6300, 0, 150, speed=-100)
    m.emit(f'portals:add(6560,{m.seat("goal", 6560, 0)},"goal")')
    m.prop("lantern", 6680, 0)
    m.rect(6840, -1400, 200, 2000)                  # the wall at the end

    m.save(os.path.join(outdir, "claude_demo.lua"))


if __name__ == "__main__":
    outdir = sys.argv[1] if len(sys.argv) > 1 else MAPSDIR
    os.makedirs(outdir, exist_ok=True)
    main(outdir)
