#!/usr/bin/env python3
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
"""Check docs/codemap.md names every Lua file in src/, and nothing that's
gone from them, so the map can't quietly fall behind as files and
functions are added, moved or renamed.

    python3 tools/checkcodemap.py

Prints each file the map doesn't name, and each name in a table row that
isn't found in that row's files, and exits 1; or prints nothing and exits
0. A file counts as named by its path from src/ (game/world.lua),
by a pattern for its folder (`entities/enemies/*.lua`), or in a table's
first cell after a path in the same folder (`menus/logo.lua`,
`gameover.lua`). A name alone elsewhere doesn't count, so files of the same
name in different folders (ui/world.lua, game/world.lua) are each named.
Maps and the submodules (game/HC, game/STALKER-X) are left out.

A row's names are its backticked ones that read as Lua (`world:init(mode)`,
`editor.binds.*`, `savestate`), and its files those it gives anywhere in the
row. The last part of a name is searched for in their code: this catches one
renamed or removed, not a function moved but still called from its old file.
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SRC = os.path.join(ROOT, "src")
MAP = os.path.join(ROOT, "docs", "codemap.md")
SKIP = ("maps/", "game/HC/", "game/STALKER-X/")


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


def gone(text):
    """(files, name) for each name in a table row its files don't have"""
    missing = []
    for line in text.splitlines():
        cells = line.split("|")
        if not line.startswith("|") or len(cells) < 3:
            continue
        first, rest = cells[1], "|".join(cells[2:])
        folder, files = "", []
        for item in re.findall(r"`([^`]+(?:\.lua|/))`", first + rest):
            if "/" in item:
                folder = os.path.dirname(item)
            elif folder:
                item = folder + "/" + item
            path = os.path.join(SRC, item)
            files += glob.glob(path + "**/*.lua", recursive=True) if item.endswith("/") else glob.glob(path)
        if not files:
            continue
        code = "\n".join(open(f, encoding="utf-8").read() for f in files)
        code = re.sub(r"--\[\[.*?\]\]|--[^\n]*", "", code, flags=re.S)
        for name in re.findall(r"`([^`]+)`", rest):
            m = re.fullmatch(r"(\w+(?:[.:]\w+)*)(?:\(.*\)|\.?\*)?", name)
            if not m or re.search(r"\.(lua|py|cfg|md)$", name):
                continue
            last = re.split(r"[.:]", m[1])[-1]
            end = "" if name.endswith("*") and not name.endswith(".*") else r"\b"
            word = re.escape(last) + end
            # a method or field, one set, a function, or a string naming one
            if not re.search(r"[.:]%s|\b%s\s*=|\bfunction %s|[\"']%s[\"']" % ((word,) * 4), code):
                missing.append((first.strip(), name))
    return missing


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
    lost = gone(text)
    for files, name in lost:
        print("docs/codemap.md: `%s` isn't in %s" % (name, files))
    return 1 if missing or lost else 0


if __name__ == "__main__":
    sys.exit(main())
