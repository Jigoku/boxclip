#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
"""Check docs/codemap.md names every Lua file in src/, so the map can't
quietly fall behind as files are added, moved or renamed.

    python3 tools/checkcodemap.py

Prints each file the map doesn't name and exits 1, or prints nothing and
exits 0. A file counts as named by its path from src/ (game/world.lua),
by a pattern for its folder (`entities/enemies/*.lua`), or in a table's
first cell after a path in the same folder (`menus/logo.lua`,
`gameover.lua`). A name alone elsewhere doesn't count, so files of the same
name in different folders (ui/world.lua, game/world.lua) are each named.
Maps, the submodules (game/HC, game/STALKER-X) and themes/ are left out.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SRC = os.path.join(ROOT, "src")
MAP = os.path.join(ROOT, "docs", "codemap.md")
SKIP = ("maps/", "game/HC/", "game/STALKER-X/", "themes/")


def named(text):
    """the paths from src/ the map names: whole paths anywhere, and in a
    table row's first cell, a bare name in the folder of the path before it"""
    paths = set(re.findall(r"(?<![\w/.-])((?:[\w-]+/)*[\w-]+\.lua)(?![\w/-])", text))
    for line in text.splitlines():
        cells = line.split("|")
        if not line.startswith("|") or len(cells) < 3:
            continue
        folder = ""
        for item in re.findall(r"`([^`]+\.lua)`", cells[1]):
            if "/" in item:
                folder = os.path.dirname(item)
            elif folder:
                paths.add(folder + "/" + item)
    return paths


def main():
    text = open(MAP, encoding="utf-8").read()
    paths = named(text)
    missing = []
    for folder, _, files in os.walk(SRC):
        for f in files:
            if not f.endswith(".lua"):
                continue
            rel = os.path.relpath(os.path.join(folder, f), SRC).replace(os.sep, "/")
            if rel.startswith(SKIP):
                continue
            sub = os.path.dirname(rel)
            pattern = sub and "`" + sub + "/*.lua`"
            if rel in paths or (pattern and pattern in text):
                continue
            missing.append(rel)
    for rel in sorted(missing):
        print("docs/codemap.md doesn't name src/" + rel)
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
