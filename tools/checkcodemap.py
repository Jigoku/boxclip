#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Check docs/codemap.md names every Lua file in src/, so the map can't
quietly fall behind as files are added, moved or renamed.

    python3 tools/checkcodemap.py

Prints each file the map doesn't name and exits 1, or prints nothing and
exits 0. A file counts as named by its path from src/ (game/world.lua),
by a pattern for its folder (entities/enemies/*.lua), or, outside init.lua,
by its name alone as a word (an "others" list: coins, crates). Maps, the
submodules (game/HC, game/STALKER-X) and themes/ are left out.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SRC = os.path.join(ROOT, "src")
MAP = os.path.join(ROOT, "docs", "codemap.md")
SKIP = ("maps/", "game/HC/", "game/STALKER-X/", "themes/")


def main():
    text = open(MAP, encoding="utf-8").read()
    words = set(re.findall(r"[A-Za-z_]+", text))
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
            name = f[:-4]
            if rel in text or (pattern and pattern in text) or (name != "init" and name in words):
                continue
            missing.append(rel)
    for rel in sorted(missing):
        print("docs/codemap.md doesn't name src/" + rel)
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
