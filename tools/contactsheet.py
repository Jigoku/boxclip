#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Put screenshots side by side, scaled down and labelled, to review many
at a glance (eg; the screens test's output) instead of one by one.

    python3 tools/contactsheet.py <out.png> <image>... [--cols 2] [--width 512]

Images after the first eight go on further sheets: out-2.png, out-3.png...

Needs Pillow.
"""
import os, sys
from PIL import Image, ImageDraw


def sheets(out, files, cols=2, width=512, rows=4):
    per = cols * rows
    base, ext = os.path.splitext(out)
    for k in range(0, len(files), per):
        part = files[k:k + per]
        first = Image.open(part[0])
        h = round(first.height * width / first.width)
        n = (len(part) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * width, n * (h + 16)), "white")
        draw = ImageDraw.Draw(sheet)
        for i, f in enumerate(part):
            im = Image.open(f).convert("RGB").resize((width, h))
            x, y = (i % cols) * width, (i // cols) * (h + 16)
            sheet.paste(im, (x, y + 16))
            draw.text((x + 4, y + 2), os.path.basename(f), fill="black")
        name = out if k == 0 else f"{base}-{k // per + 1}{ext}"
        sheet.save(name)
        print(name)


def main(args):
    opts = {"--cols": 2, "--width": 512}
    files = []
    while args:
        a = args.pop(0)
        if a in opts:
            opts[a] = int(args.pop(0))
        else:
            files.append(a)
    if len(files) < 2:
        print(__doc__)
        sys.exit(2)
    sheets(files[0], sorted(files[1:]), opts["--cols"], opts["--width"])


main(sys.argv[1:])
