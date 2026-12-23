---
name: boxclip-art
description: >
  Write or change a Boxclip asset generator in tools/ (Pillow, or the standard library) and
  rerun it: sprites, props, surfaces, materials, icons and sounds. Use when asked to make,
  redraw, resize or recolour generated art, or to add a generator for a new entity's images.
---

# Boxclip generated art

Generated images and sounds come from `tools/gen*.py` (the map generators, `genshowcase`, `genclaudedemo` and `genholes`, are `boxclip-maps`). Change the script and rerun it; never edit the output by hand. The outputs are committed.

Each generator's docstring already gives its usage, default output path, sizes and layout: read it first. To preview, use `boxclip-screens` (token budget, `tools/view.py --scale 3` on a dark canvas, `contactsheet.py`, `shotdiff.py` when the output shouldn't change).

## A new generator

- **Sprites and props:** build on `genprops.py`'s base, as `genbrute`, `gencasket`, `gencheckpoint`, `genclaw`, `gengems`, `gensprings` and `genturret` do:
  ```python
  sys.dont_write_bytecode = True
  sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
  from genprops import Canvas, IMAGES, SS, a  # noqa: E402
  OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(IMAGES, "<folder>")
  ```
  `Canvas(w, h)` takes output pixels and draws at `SS`× (masks, `shape` with an outline, `ramp`, `place`); `save` scales down and bleeds edge colour into transparent pixels, so LÖVE's filtering shows no dark fringe. Draw anything shown scaled or rotated this way. `lerp`, `bolt` and the four-shade palettes (`WOOD`, `IRON`, … light, mid, dark, outline) are there too.
- **Other kinds** have their own pattern: crisp cell-grid pixel art with no supersampling (`genclaude.py`), images that tile (`gensurf.py`: greyscale with alpha, as the game tints surfaces with the theme; `genlava.py`), sound (`genslide.py`, the standard library's `wave`).
- **Randomness:** seeded (`random.Random(<n>)`), so a rerun writes the same file and `git diff` shows only real changes.
- **Colours** in Python are 0–255 tuples, as Pillow takes them.
- **Header:** the two-line SPDX header after the shebang with the year the file is made, alone. Several generators carry `2015 - 2026`: don't copy it.
- **Docstring:** usage with the default path, each output with its size and what it's for, "Needs Pillow" (and "uses the drawing helpers in genprops.py"), as the existing ones do.
- No Python packages beyond Pillow.

## Sizes are a contract

The Lua that loads an output often takes its size from the image (a collision box, an entity's `w`/`h`, a frame count) or assumes it. Before changing a size or a file name, grep `src/` for the folder or file name (`caskets.path = "data/images/caskets/"`) and change the Lua with it; then the entity's tests and a save and reload by hand. If generated maps seat it, change `SIZES` in `tools/genshowcase.py` too and rerun the map generators.

## After running

- Check only the files you meant changed: `git status src/data/`.
- Art based on someone else's work gets the credits rule (AGENTS.md): its folder's LICENSE, `docs/all-licenses.txt`, `src/data/credits.lua`.
- `docs/all-licenses.txt` names the generator beside project-own outputs (`(tools/gencasket.py)`); add the new one's outputs there.
