#!/usr/bin/env python3
# Copyright (C) 2015 - 2026 Ricky K. Thomson
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
"""Generate the player's slide sound: a steady scrape that loops with no
gap or click, played for as long as a slide lasts.

    python3 tools/genslide.py [out file]
        (default: src/data/sounds/effect/slide_loop.wav)

Filtered noise with a slow, uneven grit, at an even level throughout;
its end is crossfaded into its start, so it loops seamlessly. Seeded, so
a run gives the same sound every time. Standard library only.
"""
import math
import os
import random
import struct
import sys
import wave

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "src", "data", "sounds", "effect", "slide_loop.wav")

RATE = 44100
SECONDS = 0.8      # the loop's length
FADE = 0.15        # the crossfade from its end into its start
LEVEL = 0.32       # peak, as the other effects


def raw(n, rnd):
    """filtered noise: a scrape, darker than hiss, with a gritty flutter"""
    out = []
    low = band = 0.0
    grit = 1.0
    for i in range(n):
        white = rnd.uniform(-1, 1)
        # two one-pole low passes: the body of the scrape, and its edge
        low += (white - low) * 0.08
        band += (white - band) * 0.35
        s = low * 1.6 + (band - low) * 0.5
        # the grit: the level wanders a little, now and then catching
        if i % 220 == 0:
            grit = 0.75 + 0.25 * rnd.random() + (0.35 if rnd.random() < 0.12 else 0)
        flutter = 0.85 + 0.15 * math.sin(i / RATE * 2 * math.pi * 23)
        out.append(s * grit * flutter)
    return out


def main():
    rnd = random.Random(7)
    n, f = int(RATE * SECONDS), int(RATE * FADE)
    r = raw(n + f, rnd)
    # the end crossfades into the start: sample n follows sample n - 1.
    # Equal power, as the two are unrelated noise, so the level holds
    loop = r[:n]
    for i in range(f):
        t = i / f
        loop[i] = r[i] * math.sqrt(t) + r[n + i] * math.sqrt(1 - t)
    peak = max(abs(s) for s in loop)
    scale = LEVEL / peak
    with wave.open(OUT, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767)) for s in loop))


if __name__ == "__main__":
    main()
