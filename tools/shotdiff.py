#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Compare two screenshots and say what changed, so a change can be
checked without looking at either; and, if it needs looking at, show only
the changed area, before beside after.

    python3 tools/shotdiff.py <before.png> <after.png> [-o out.png] [--pad px] [--max px]

    -o out.png  write the changed area of each, before on the left, after on
                the right, capped in size (nothing is written if identical)
    --pad px    room kept around the changed area (default 8)
    --max px    the longest side of out.png at most px (default 480); 0 for
                no cap

Prints "identical", or the changed area (x, y, w, h), how many pixels
changed (and what share of the image), and the largest change in any
channel (0-255). Exit status as cmp: 0 identical, 1 different (or a
different size), 2 trouble. Needs Pillow; uses view.py's helpers.
"""
import os
import sys

from PIL import Image, ImageChops

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from view import cap, tokens  # noqa: E402


def main(args):
    opts = {"-o": None, "--pad": "8", "--max": "480"}
    files = []
    while args:
        a = args.pop(0)
        if a in opts and args:
            opts[a] = args.pop(0)
        elif a.startswith("-"):
            print(__doc__)
            return 2
        else:
            files.append(a)
    if len(files) != 2:
        print(__doc__)
        return 2
    try:
        a, b = (Image.open(f).convert("RGBA") for f in files)
    except OSError as err:
        print(err)
        return 2
    if a.size != b.size:
        print(f"sizes differ: {a.width}x{a.height} and {b.width}x{b.height}")
        return 1

    # each pixel's largest change in any channel (an RGBA image's own
    # getbbox would look at its alpha only)
    r, g, bl, al = ImageChops.difference(a, b).split()
    most = ImageChops.lighter(ImageChops.lighter(r, g), ImageChops.lighter(bl, al))
    box = most.getbbox()
    if not box:
        print("identical")
        return 0
    hist = most.histogram()
    changed = sum(hist[1:])
    peak = max(i for i, n in enumerate(hist) if n)
    x0, y0, x1, y1 = box
    share = 100 * changed / (a.width * a.height)
    print(f"changed: {x0},{y0} {x1 - x0}x{y1 - y0}  {changed} px ({share:.2f}%)  largest change {peak}")

    if opts["-o"]:
        pad = int(opts["--pad"])
        area = (max(0, x0 - pad), max(0, y0 - pad), min(a.width, x1 + pad), min(a.height, y1 + pad))
        ca, cb = a.crop(area), b.crop(area)
        gap = 6
        side = Image.new("RGBA", (ca.width * 2 + gap, ca.height), (255, 0, 255, 255))
        side.paste(ca, (0, 0))
        side.paste(cb, (ca.width + gap, 0))
        side = cap(side, int(opts["--max"]))
        side.save(opts["-o"])
        print(f"{opts['-o']} {side.width}x{side.height} ~{tokens(side.width, side.height)} tokens (before | after)")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
