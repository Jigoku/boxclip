#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Generate the claude enemy: a blocky pixel critter in coral, like an
arcade space invader, with two dark eyes, stubby arms and four legs.

    python3 tools/genclaude.py [out dir]
        (default: src/data/images/enemies/claude)

    idle.png    standing (50x34), its feet on the bottom row
    step.png    mid step: two legs lifted, for walking
    squash.png  crouched before a hop
    jump.png    in the air: arms up, legs hanging

Drawn on a grid of 4 px cells, crisp (no smoothing), with a 1 px dark
outline so it reads on any background. Needs Pillow.
"""
import os
import sys

from PIL import Image, ImageFilter

IMAGES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "data", "images")
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "enemies", "claude")
CELL = 4
COLS, ROWS = 12, 8
W, H = COLS * CELL + 2, ROWS * CELL + 2  # a pixel's margin for the outline

# X body, L its lit top, E eye
CORAL = (217, 119, 87)
LIGHT = (238, 152, 120)
SHADE = (178, 88, 60)
EYE = (30, 20, 18)
LINE = (70, 30, 20)

POSES = {
    "idle": [
        "..LLLLLLLL..",
        "..XEXXXXEX..",
        "XXXEXXXXEXXX",
        "XXXXXXXXXXXX",
        "..XXXXXXXX..",
        "..SSSSSSSS..",
        "..X.X..X.X..",
        "..X.X..X.X..",
    ],
    "step": [
        "..LLLLLLLL..",
        "..XEXXXXEX..",
        "XXXEXXXXEXXX",
        "XXXXXXXXXXXX",
        "..XXXXXXXX..",
        "..SSSSSSSS..",
        "..X.X..X.X..",
        "....X....X..",
    ],
    "squash": [
        "............",
        "..LLLLLLLL..",
        ".XXEXXXXEXX.",
        "XXXEXXXXEXXX",
        "XXXXXXXXXXXX",
        "..XXXXXXXX..",
        "..SSSSSSSS..",
        "..X.X..X.X..",
    ],
    "jump": [
        "L.LLLLLLLL.L",
        "XXXEXXXXEXXX",
        "..XEXXXXEX..",
        "..XXXXXXXX..",
        "..XXXXXXXX..",
        "..SSSSSSSS..",
        ".X..X..X..X.",
        ".X..X..X..X.",
    ],
}
COLOURS = {"X": CORAL, "L": LIGHT, "S": SHADE, "E": EYE}


def frame(name, rows):
    assert len(rows) == ROWS and all(len(r) == COLS for r in rows), name
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    mask = Image.new("L", (W, H), 0)
    for r, row in enumerate(rows):
        for c, ch in enumerate(row):
            if ch in COLOURS:
                box = (1 + c * CELL, 1 + r * CELL, 1 + (c + 1) * CELL, 1 + (r + 1) * CELL)
                img.paste(COLOURS[ch] + (255,), box)
                mask.paste(255, box)
    # the outline: the shape grown a pixel, under it
    line = Image.new("RGBA", (W, H), LINE + (255,))
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(line, (0, 0), mask.filter(ImageFilter.MaxFilter(3)))
    out.alpha_composite(img)
    out.save(os.path.join(OUT, name + ".png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, rows in POSES.items():
        frame(name, rows)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
