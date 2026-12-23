---
name: boxclip-tests
description: >
  Write or fix Boxclip's in-game tests (tests/*.lua, run by tests/run.sh): T.job fields, the
  harness in tests/common.lua, simulated input, test helpers, stubbing LÖVE calls, frame-rate
  checks and known gotchas. Use when adding or extending a test, or when one fails and the
  cause may be the test itself.
---

# Writing Boxclip tests

`tests/run.sh <name>` appends `tests/common.lua` and `tests/<name>.lua` to a temporary copy of `src/main.lua` and runs it in LÖVE, with no window (SDL's offscreen driver: no display to reach), drawn in software, and no sound; `SHOW=1` opens the window. A run that fails keeps its whole output in `tests/out/<name>/game.log`; one that hangs is killed after `TIMEOUT` seconds and fails. `tests/run.sh -l` says what each test covers and is run for, and AGENTS.md when to run one; this skill covers writing them. A second run waits for the first, unless each has its own `OUT=<dir>`: give each one to run several at once. For screenshots, see the `boxclip-screens` skill (`SHOTS=` with the `screens` test).

## The header

A test's opening comment says what it checks, and ends with two lines, each on one line, that `tests/run.sh -l` lists and `tools/check.sh` requires:

```
	covers: what it covers, in short
	run for: src/entities/gates.lua src/entities/enemies/ | `physics:wall`, anything else in words
```

`run for:` is paths from the repo root (one ending in `/` is everything under it; no patterns), then optionally ` | ` and words, which are shown but not matched. Add the files a new job covers.

## Jobs

```lua
T.job("what it checks", {
	setup  = function(job) ... end,      -- once, before the first frame
	frames = 90,                         -- or seconds = 3 (simulated time)
	dt     = function() return 1/165 end, -- frame time; default 1/60
	each   = function(job) ... end,      -- after every frame (job.frame, job.t)
	finish = function(job) ... end,      -- after the last frame
})
```

- Jobs run one after another inside the real game loop, so the game updates and draws between frames.
- A job with no `frames` or `seconds` ends after one frame. Put state on `job` (`job.x = ...`) to carry it between `each` calls.
- An error in any part of a job is a failure, and the run moves on to the next job.
- **Frame-rate checks:** run the same job at 30, 60, 144 or 165 fps through `dt`. A rate-dependent bug shows as a difference between them. See `fall`, `slopes` and `editor_view` ("the camera trails...").

## The harness (`common.lua`)

| | |
|---|---|
| `T.check(cond, fmt, ...)` | a failure if `cond` is false; returns `cond` |
| `T.fail` / `T.log` | report; `T.log` is the only output shown (`print` is dropped) |
| `T.knownfail(fmt, ...)` | a known, unfixed bug: reported, not counted |
| `T.try(label, f, ...)` | call `f`, an error becoming a failure |
| `T.expectdialog(text, answer)` | the job raises a dialog (`love.window.showMessageBox`) whose text contains `text`, answered `answer` (a button's number; `true` if left out). None is ever shown: any other dialog, or an expected one that doesn't come by the job's end, is a failure |
| `T.pixels()` | the next frame is drawn whole, for a screenshot (call it in `each`); on others all the drawing runs but only one pixel of the screen is filled, for speed. A canvas is always drawn whole |
| `T.loadmap(name, mode)` | load a map in `"game"` or `"editing"`, no splash or fade; `mapio.newmap` is a blank map |
| `T.maps()` | the built-in maps |
| `T.hold(key)` / `T.releaseall()` | simulated held keys, the only ones `love.keyboard.isDown` sees; released between jobs |
| `T.join(list, sep)` | the real `table.concat`: `tools.lua` replaces `table.concat` with a list merge |
| `T.enemysummary()` | `"type=count ..."` of enemies, to compare worlds |
| `T.mouse` | the game's mouse handlers (the real mouse is disconnected) |
| `T.focus` | the game's `love.focus` (focus changes are ignored) |
| `T_PREFAILS` (env) | failures `run.sh` found before the game started, one a line (`regression`: the code map check), counted with the rest |

## Input

- **The real input is disconnected.** The real keyboard, mouse and gamepads don't reach the game. Call the handlers yourself:
  - `editor:keypressed(key)`, `title:keypressed(key)`, `love.keypressed(key)`;
  - `editor:mousepressed(sx, sy, 1)` and `editor:mousemoved(...)`, with screen coordinates (`camera:toCameraCoords`).
- **Held keys:** `T.hold` takes key names. Use the binds tables rather than letters: `binds.*` in game, `editor.binds.*` in the editor.
- **The mouse button:** `love.mouse.isDown` is always false. Replace it for a drag and put it back:
  `local d = love.mouse.isDown; love.mouse.isDown = function() return true end ... love.mouse.isDown = d`

## Editor helpers (`T.editor`, in `common.lua`)

The editor tests (`editor_select`, `_adjust`, `_shape`, `_view`, `_forms`, `_undo`) start each job from New Map and put what they test there, so they don't depend on a real map. Each file takes the ones it uses as locals (`local E = T.editor`).

- `editmap()`: New Map (one platform, x -300 to 300, y 0 to 80, the spawn on it), editing, grid 1.
- `put(name, x, y[, w, h])`: place palette entry `name` as the editor does (dragged types `w` x `h`, default 100 x 40); returns the entity and its list. Keeps the chosen entry. Put things in the air above the ground (eg; y -200) unless the test wants them on it.
- `point(x, y)`: the pointer, in world units, as a mouse move would (the cursor snapped, the pointer not).
- `pick(e)`: select `e`, even a made-up one.
- `hover(e)`: select by pointing at its middle.
- `dragthen(e, fn)`, `clickon(e, list)`, `choose(name)`, `dragplace(list, x1, y1, x2, y2)`, `count()` (every entity).

## Helpers inside test files

- **`title.lua`:**
  - `start()`: title, no splash or fade.
  - `press(key)`.
  - `selected()`: the selected row's label.
  - `rowpos(i)`.
- **Made-up entities:** put a table in `world.entities.probe = { e }` and `pick(e)` it to drive editor code without a real entity. Set it to `nil` afterwards.

## Stubbing

- **Window, timer and system calls** (`love.window.setVSync`, `getMode`, `setFullscreen`, `love.timer.sleep`, `getTime`, `love.system.openURL`: a failure unless replaced): replace them for the check, keep the originals, and put them back in the same job. Otherwise the test window changes, or later jobs see the stubs. See `title` ("graphics options").
- **Config:** settings written with `config:set` land in the test's own save folder, a temporary one.

## Gotchas

- **Animations and eased values take frames:** the title cursor grows into a row, fades run, and the camera eases. Check them a few dozen frames in, not on frame 1 or 2.
- **The editor reselects under the pointer every frame** (`editor:selection()`), unless dragging, placing or shaping.
- **Editor state carries over between jobs**, including `gridscale`, `snapping`, `paused`, `camera.scale`, `editor.attrtime` and `attrsteps`. Restore what a job changes. Calling `setattribute` directly bypasses the key-press reset of `attrtime`/`attrsteps`.
- **Start from New Map** (`T.loadmap(mapio.newmap, mode)`; `T.editor.editmap()` in the editor) and add what the job needs, rather than loading a real map for room or ground: a job then shows what it relies on, and editing a level can't break it. `src/maps/newmap.lua` is not New Map but a full level (the canyon). Real maps only where they're the subject: `regression`, `screens`, `title`, and the `debug_*` fixtures (`slopes`, `holes`, `goal`, `traps`). A doorway needs a map *file* at each end: save one (`mapio:savemap`) and remove it after, as `doorway` does.
- **`mapio.newmap` has ground** (a platform at y 0, x -300 to 300). A job that adds its own platforms there and needs only them should clear it first (`world.entities.platform = {}`, then `collision:rebuild()` after adding): otherwise the player stands on it too, and the test can pass on the bug it's meant to catch.
- **Randomness:** the random seed is fixed (1), so runs repeat. Moving enemies and particles still differ slightly between source trees.
- **Old code:** a test of new behaviour can't run on old code (`SRC=`). To show a bug existed, check it by hand or explain it; don't run tests on old trees as routine.
