---
name: boxclip-screens
description: >
  Take Boxclip screenshots to look at or show a visual change: one-off scenes from a file
  (SHOTS=), crops, window sizes, before/after against older code, and contact sheets. Use
  when asked to see, check, compare or show how something looks (menus, editor, gameplay,
  icons), or when a change is meant to look different and should be checked. Also before
  viewing any image (screenshots, previews of generated art): it sets the token budget for
  viewing them, and the tools for small copies and diffs.
---

# Boxclip screenshots

Screenshots come from the `screens` test: it runs the real game on a temporary copy of `src/` and saves PNGs. Look at shots only when the look is meant to change (AGENTS.md). To prove something looks the same, `cmp` the PNGs rather than viewing them.

## Token budget

Taking shots is cheap; viewing them isn't. An image costs about w×h/750 tokens (a 1024×768 shot about 1,050, a 480×360 copy about 230, a 300×200 crop about 80), and every image viewed stays in the conversation from then on. The full PNGs stay as written, for `cmp` and for the user: view small copies of them.

- **Numbers first:** `cmp`, `tools/shotdiff.py`, or a Pillow pixel or colour check answer "did it change, and where" with no image. View one only when the look itself needs judging.
- **Never view a full-window PNG.** Crop in the scene (`crop =`) to what the change touches, or view through `tools/view.py` (capped at 480 px on the long side). Above 480 only for fine detail, and then a 1:1 crop of that detail.
- **Before and after:** `shotdiff.py a.png b.png -o d.png` writes only the changed area, before beside after.
- **Many shots:** one contact sheet (`--width 320` or less, at most 8 cells), not one view each. Generated art: one sheet of every variant at 2–3×.
- **Don't reopen** an image that hasn't changed: refer back to what you saw.
- **About 5 views a task.** Past 10, stop and tell the user why more are needed.

The tools print each output's size and estimated tokens:

```sh
python3 tools/view.py shot.png [--crop x,y,w,h] [--scale 3] [--max 480] [-o out.png]
python3 tools/shotdiff.py before.png after.png [-o diff.png] [--pad 8] [--max 480]
#   prints "identical" (exit 0), or the changed area, pixel count and largest change (exit 1)
python3 tools/contactsheet.py sheet.png shots/*.png [--cols 2] [--width 320]
```

## One-off shots: SHOTS=

Write scenes into a file in the scratchpad, never into `tests/screens.lua`:

```lua
-- shots.lua
scene("options", {
	setup = function() titlescreen() title:open(title.optionsmenu) end,
	crop = { 150, 230, 724, 300 },   -- x, y, w, h of the 1024x768 window
})
scene("act1", {
	size = { 1920, 1080 },           -- window size for this scene, put back after
	frames = 30,
	setup = function() titlescreen() T.loadmap("1_act1.lua", "game") end,
	each = function() camera.x, camera.y = player.x, player.y end,  -- every frame
})
```

```sh
SHOTS=$SCRATCH/shots.lua OUT=$SCRATCH/out tests/run.sh screens
# -> $SCRATCH/out/screens/<name>.png
```

- In the file you have `scene(name, opts)`, `titlescreen()`, `T` (the harness: `T.loadmap`, `T.hold`, `T.log`) and every game global.
- **opts:**
  - `setup`, `each` (after every frame) and `finish`.
  - `frames`: the default is 120; the shot is taken on the last frame.
  - `crop`.
  - `size`.
- Always start with `titlescreen()`: it clears the splash, console, help and pause left by the scene before.
- **Setting a game global needs `_G.`** (`_G.debug = true`): the file runs in its own environment, so a plain `debug = true` sets a local copy and the game never sees it. Reading globals works as usual.
- `T.loadmap(name, "game" | "editing")` skips the act splash and fade. `mapio.newmap` gives a blank map.

## Pitfalls

- **Animations need frames:** the title cursor grows into a row, fades take time, and the camera eases. Use 30–60 frames, or set state in `each`.
- **The editor redoes some state every frame:**
  - It reselects under the pointer, so `editor.selname` and the hovered entity reset each frame.
  - It recomputes the minimap.
  - To show a value it resets, set it from inside its draw function, by wrapping that in `setup`:
    `local d = editor.drawstatus; editor.drawstatus = function(s) s.selname = "platform [one-way]" return d(s) end`
- **The pointer:** the real mouse is ignored. Set `title.pointer` or `editor.mouse.x/y` (and `rawx/rawy`) yourself. In the editor, the hover selection follows `editor.mouse`.
- **Window size:** a `size` larger than the desktop is trimmed by the window manager (1920×1080 came out 1005 high on a 1080p screen). Check the PNG's size before comparing.
- **No xvfb on this machine:** tests open a window on the display. `xvfb-run` is only needed headless.
- **Logging:** `print` output is dropped. Report with `T.log("...")`, which run.sh shows as `[test]` lines.
- **Run-to-run noise:** enemies and particles move, and the fps box changes. To compare pixel for pixel, pause the editor (`editor.paused = true`) and leave `fps` off.

## Before / after

Make the old tree a clean git worktree, rather than stashing (a stash can carry your test changes with it):

```sh
git worktree add $SCRATCH/old HEAD          # or master, or a commit
SRC=$SCRATCH/old/src SHOTS=$SCRATCH/shots.lua OUT=$SCRATCH/a tests/run.sh screens
SHOTS=$SCRATCH/shots.lua OUT=$SCRATCH/b tests/run.sh screens
git worktree remove $SCRATCH/old
```

A worktree has no submodules, so the game won't start from it: copy `src/game/HC` and `src/game/STALKER-X` in, without their `.git` files (those point at the main checkout's modules and break git commands in the worktree):

```sh
cp -r src/game/HC/. $SCRATCH/old/src/game/HC/
cp -r src/game/STALKER-X/. $SCRATCH/old/src/game/STALKER-X/
rm -f $SCRATCH/old/src/game/HC/.git $SCRATCH/old/src/game/STALKER-X/.git
```

The tests come from the working tree either way, so a test that needs new code can't run on the old tree.

## Looking at them

Within the budget above:

- **Many shots:** one sheet, scaled down and labelled:
  `python3 tools/contactsheet.py $SCRATCH/sheet.png $SCRATCH/out/screens/*.png --cols 2`
- **Before / after:** `shotdiff.py` first; view its `-o` output only if the change needs judging.
- **Detail:** crop the area in the scene, or `view.py --crop` afterwards. For sharpness, compare 1:1 crops side by side (`view.py --crop ... --max 0`).
- **Generated art** (icons and textures from `tools/*.py`): paste the images onto a dark canvas, one sheet, and scale it up 3× with `NEAREST` (`view.py --scale 3`), to judge outlines and edges before putting them in the game.
- **To show the user** a result, give the full PNG's path (or open it with `code`): they see it at full size, and it costs no tokens.
