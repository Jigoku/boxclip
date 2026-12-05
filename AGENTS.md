# AGENTS.md

Boxclip is a GPLv3 2D platformer engine with an interactive map editor, written in Lua for LÖVE 11.1 (`src/conf.lua`). The app root is `src/`; the entry point is `src/main.lua`.

## Commands

```sh
./run.sh                                   # run (same as: cd src && love .); flags pass through
luajit -bl path/to/file.lua > /dev/null    # syntax check (LÖVE uses LuaJIT)
tests/run.sh all                           # run the in-game tests (or: tests/run.sh <name>...)
git submodule update --init --recursive    # fetch HC and STALKER-X
make                                       # build dist/boxclip-<version>.love
```

Run flags: `-c` console, `-f` fullscreen, `-m` mute. Stdout logging defaults to warnings and errors; `-q` errors only, `-v` info, `-vv` debug, `-vvv` trace, or `--log=<level>`; `/log <level>` in the console. Use the default or `-q` to check for errors, `-v`/`-vv` only when investigating. Log with `console:error/warn/info/debug/trace(tag, fmt, ...)`, not `print`.

`make win32 win64` (or `make all`) also builds Windows packages with LÖVE 11.5 (needs network, `wget`, `unzip`). The version comes from `src/conf.lua`. The Linux targets are empty placeholders. Only build packages when asked for a release.

## Architecture

Preserve this structure unless asked for a broader refactor.

- `src/main.lua` loads subsystems through side-effecting `require` calls that create global tables. Load order matters.
- The global `mode` is `title`, `game`, `editing` or `gameover`; `src/input.lua` routes input by mode.
- `src/game/world.lua` owns world, map, player, theme and camera state.
- `src/ui/` holds the shared UI look (`ui.theme`), stateless widgets (`ui.panel`, `ui.header`, `ui.heading`, `ui.chips`, `ui.keyvalue`, `ui.toast`, `ui.tooltip`, and form widgets: `ui.field`, `ui.stepper`, `ui.button`, `ui.tabs`, `ui.colourgrid`), `ui.list` (selection, scrolling, animated cursor) and `ui.grid`, its grid of tiles. Build any UI from these, with colours and fonts from `ui.theme`, so it matches the title screen. The look is the world's own (`src/ui/world.lua`): panels are platforms in `ui.theme.material`'s texture and surface, content goes in a `ui.well`, keys are crates and tabs are signposts. The editor draws with `ui.theme.materials.editor` (dark grey, no surface). The console sets `ui.flat` for the plain flat look, and debug overlays pass `flat = true` to `ui.panel`.
- `src/game/collision.lua` wraps HC. Overlap tests are deliberately plain AABB to avoid allocating in hot paths.
- Every `.lua` file in `src/entities/` and `src/entities/enemies/` is loaded automatically. Each entity file registers itself in `src/entities/init.lua`: `entities:register(list, module, def)` for its `world.entities` list (draw, update and save order, its save line, browser tab, minimap colour, editor hooks for the wheel, `[` / `]`, rotate, select and paste), and `entities:palette(name, list, opts)` for each type the editor places (`place(x, y)` on a click, or `drag(x, y, w, h)` when dragged out). The world, `mapio` and the editor read these, so a new entity type needs no change outside its own file. Enemy types register with `enemies:register`.
- Shadowed globals: `src/main.lua` sets `debug = false` (the Lua debug library is unavailable) and `src/tools.lua` replaces `table.concat` with a list merge.
- `src/game/HC/` and `src/game/STALKER-X/` are submodules. Do not edit, replace or bypass them without asking.

## Maps

- `src/mapio.lua` saves maps as Lua statements that call entity `add` methods.
- If you change entity properties, constructors or `add` signatures, update `src/mapio.lua` and the affected maps in `src/maps/`. Existing maps must still load.
- Maps are executable Lua. Treat only the built-in ones as trusted.
- A map started from *New Map* is named `mapio.newmap` and built from `mapio.blank`, not a file; F3 asks for a name (`src/editor/saveprompt.lua`).
- `E` opens the entity browser (`src/editor/browser.lua`): the palette (`editor.entities`) in tabs by entity list, with thumbnails drawn by each list's own draw function into empty entity lists, like `editor:placebox`. An entity list names its tab when it registers; `editor.browsertabs` only orders the tabs (a list with no tab shows under Other).
- F2 opens the map settings form (`src/editor/mapsettings.lua`). A map sets `world.mapdescription` (shown on the act splash), `world:setbackground(name)` after `world:settheme`, then `world:setcolour(slot, "#rrggbb")` for each theme colour it overrides (`world.colourslots`). `world.weather` (`"none"`, `"snow"`, `"rain"` or `"wisps"`) is saved only when set; left out, the theme picks it (`weather.themes`).
- The editor saves to the LÖVE save directory (`~/.local/share/love/boxclip/maps/` on Linux). A saved map there can shadow the built-in map of the same name.
- `copy_maps.sh` overwrites built-in maps with saved ones. Run it only when asked.

## Conventions

- Follow the existing style: lowercase module and directory names, existing indentation, colon methods, global tables.
- Keep the GPL header on new Lua files.
- Use LÖVE APIs and forward-slash relative paths such as `data/images/...`.
- Keep changes focused.

## Verification

There is no CI or lint config. `tests/` holds in-game tests: `tests/run.sh` appends `tests/common.lua` and a test to a temporary copy of `src/`, runs it in LÖVE with its own save identity (`boxclip_test`), and prints only `[test]` lines; it exits non-zero on failure. It needs a display (use `xvfb-run` when headless). `SRC=<dir>` runs against another source tree, eg; to confirm a new test fails on the old code.

- `regression`: every map in game and editor mode, palette enemies, map save and reload, broken maps.
- `editor`: editor input, selection and placement, the save prompt, map settings, entity browser and thumbnails, the help window, a spikeball's start angle (set, kept still, saved), zoom while play testing; a new entity type works from its own registration alone.
- `editor_bounds`: selection areas stay fixed while entities animate.
- `paste`: editor copy and paste of every entity type.
- `wall`: the player stays idle against walls at any frame rate.
- `fall`: long falls land on thin platforms, crates and logs at any frame rate, within `physics.maxfall`.
- `traps`: fallen logs and bridges come back once their spot is out of view; bricks stay broken; falling platforms (`platform_f`, `platform_fb`) sink, carry the player, get caught and float back; `debug_platform_f.lua` can be finished; placed and pasted logs pick a variation, kept on save and reload.
- `holes`: holes cut the platforms under them and move with them, are placed by dragging in the editor, survive save and reload, and leave collisions alone.
- `doorway`: doorways go to their target map and back, keep the map left, carry score and lives; the target is set in the editor and saved.
- `title`: title screen navigation by keyboard, mouse and wheel; choosing the gamepad in use (Options > Input) by key or its arrows, kept, and moved on when plugged in or out.
- `pause`: the pause key pauses and resumes the game, its music and ambient sound, on maps with and without them; the slide sound loops once for a slide, stopping when it ends or is paused.
- `springs`: each kind throws the player the way it faces; a fired spring's pad shoots out, wobbles back and settles at any frame rate; still in the editor; kinds in palette order.
- `debris`: a broken crate's pieces land on platforms and crates at any frame rate, settle and fade out; a new map has none; crates vary in colour and texture by where they are.
- `turret`: turrets stay put, sweep idle, track the player in range and shoot them close up at any frame rate; not through platforms, behind them or in the editor; a jump breaks one; their direction is kept on save and reload.
- `weather`: snow, rain and wisps keep their particles in view and spread out at any frame rate as the camera moves, rain splashes on platforms; none on other themes or in the editor; the weather is set in map settings and kept on save and reload; stars come out in a dark sky (`world:starlight`).
- `screens`: screenshots of UI scenes into `tests/out/screens/` (`SCENES=<text>` picks scenes). To prove a refactor changes nothing visible, run it with `SRC=<old src> OUT=<dir a>` and `OUT=<dir b>` and `cmp` the PNGs. Reading screenshots costs tokens: look at a few, cropped, only when the look is meant to change.

Write new tests with the `T.job` API described at the top of `tests/common.lua`. Report a known, unfixed bug with `T.knownfail` so the suite still passes. Load maps with `T.loadmap`: it skips the act splash and the fade in, so the map itself shows while a test runs.

1. Syntax-check every changed Lua file.
2. Run only the tests that exercise the changed code, judged by what it calls, and add or extend a test when fixing a bug that one could catch. Don't run tests for systems the change can't affect, eg; no `wall` (collisions) for an editor UI change. Run `tests/run.sh all` only for changes to shared code (`main.lua`, `tools.lua`, `tests/common.lua`) or when asked.
   - `src/editor/`: `editor`, plus `editor_bounds` for selection or bounds, `paste` for copy and paste.
   - `src/entities/`: `regression` (plus `holes` for platforms and holes), plus `editor_bounds` and `paste` if editor-facing properties change.
   - `src/game/physics.lua`, `collision.lua`, `player.lua`: `wall`, `fall`, `regression` (plus `traps` for traps and falling platforms).
   - `src/mapio.lua`, `src/maps/`: `regression`.
   - Doorways (`src/entities/portals.lua`, `world:enterdoor`/`leavedoor`): `doorway`.
   - `src/menus/title.lua`: `title`, and `screens` with `SCENES=title`.
   - `src/joystick.lua`: `title`.
   - `src/game/weather.lua`: `weather`.
   - `src/sound.lua`, pausing in `src/input.lua`, the slide sound: `pause`.
   - The turret (`src/entities/enemies/turret.lua`): `turret`, plus `regression`.
   - Springs (`src/entities/springs.lua`): `springs`, plus `regression`.
   - Crate breaking and debris (`src/entities/crates.lua`): `debris`.
   - `src/ui/`, `src/console.lua`, other drawing: `screens` with `SCENES=` set to the affected scenes.
3. Run the game and check for errors.
4. List what needs manual testing: game mode for gameplay; editor mode too for maps, entities, input or UI; map save and reload for map or entity changes.

Do not report gameplay or visual behaviour as working unless it was actually observed.

## Commits

- Each task gets its own branch: before its first commit, branch off `master` (`git switch -c <short-task-name>`) and commit the task's work there.
- Ask before each commit. Don't open diffs for review.
- When the task is done and tested, and the user has confirmed it works, ask to merge the branch into `master`. After merging, delete the branch.
- Push only when asked.
- Do not commit `dist/`, swap or backup files, or LÖVE save data.
