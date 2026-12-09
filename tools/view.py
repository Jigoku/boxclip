#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
"""Make a small copy of a screenshot to look at, so viewing it costs few
tokens: cropped to what matters and capped in size. The original is left
as it is, for cmp and for showing the user.

    python3 tools/view.py <image> [--crop x,y,w,h] [--scale n] [--max px] [-o out.png]

    --crop x,y,w,h  keep only that area (in the image's pixels)
    --scale n       blow it up n times (NEAREST), to judge small art's edges
    --max px        the longest side at most px (default 480); 0 for no cap
    -o out.png      where to write it (default: <image>.view.png beside it)

Prints the copy's path, size and roughly what viewing it costs in tokens
(about w x h / 750). Needs Pillow.
"""
import os
import sys

from PIL import Image


def tokens(w, h):
    """roughly what viewing a w x h image costs: images are scaled to at
    most 1568 px on the long side first"""
    s = min(1.0, 1568 / max(w, h))
    return int(w * s * h * s / 750)


def cap(im, most):
    """im scaled down (LANCZOS) so its longest side is at most most px"""
    if most and max(im.size) > most:
        s = most / max(im.size)
        im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    return im


def main(args):
    opts = {"--crop": None, "--scale": "1", "--max": "480", "-o": None}
    files = []
    while args:
        a = args.pop(0)
        if a in opts and args:
            opts[a] = args.pop(0)
        elif a.startswith("-"):
            print(__doc__)
            sys.exit(2)
        else:
            files.append(a)
    if len(files) != 1:
        print(__doc__)
        sys.exit(2)
    src = files[0]
    im = Image.open(src)
    if opts["--crop"]:
        x, y, w, h = (int(v) for v in opts["--crop"].split(","))
        im = im.crop((x, y, x + w, y + h))
    n = int(opts["--scale"])
    if n > 1:
        im = im.resize((im.width * n, im.height * n), Image.NEAREST)
    im = cap(im, int(opts["--max"]))
    out = opts["-o"] or os.path.splitext(src)[0] + ".view.png"
    im.save(out)
    print(f"{out} {im.width}x{im.height} ~{tokens(im.width, im.height)} tokens")


if __name__ == "__main__":
    main(sys.argv[1:])
