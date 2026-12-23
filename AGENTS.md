# AGENTS.md

Boxclip: a 2D platformer and map editor in Lua for LÖVE 11.5. The app root is `src/`, the entry point `src/main.lua`.

## Commands

```sh
./run.sh                                   # run (cd src && love .); -c console, -f fullscreen, -m mute, -q / -v / --log=LEVEL; -h lists them
luajit -bl path/to/file.lua > /dev/null    # syntax check (LÖVE uses LuaJIT)
tests/run.sh all                           # in-game tests (or: tests/run.sh <name>...)
git submodule update --init --recursive    # fetch HC and STALKER-X
git config core.hooksPath .githooks        # once per clone: tools/check.sh on each commit
make                                       # dist/boxclip-<version>.love; make win32 win64 only for a release
```

Logging: warnings and errors by default, which (or `-q`, errors only) is what to check for errors; `-v`/`-vv`/`-vvv` only when investigating (or `/log <level>` in the console). Log with `console:error/warn/info/debug/trace(tag, fmt, ...)`, not `print`.

## Architecture

Keep this structure unless asked for a broader refactor. Where things live, and behaviour set in one place that's felt everywhere (image mipmaps, camera snapping and easing, editor snapping): `docs/codemap.md`.

- `src/main.lua` loads subsystems by plain `require`s; load order matters. All code loads at startup, never from the save folder: don't `require` or `love.filesystem.load` later. Each module is a global table (`platforms`, `world`, `editor`, …) that maps and other modules use by name, so don't make them local modules returned by `require`. Enemy types are the exception: a local table given to `enemies:register`. Shadowed global: `tools.lua` replaces `table.concat` with a list merge; `main.lua`'s `love.errorhandler` puts the standard one back for LÖVE's error screen.
- The global `mode` is `title`, `game`, `editing` or `gameover`; `src/input.lua` routes input by it. In the editor, `editing` false is play testing.
- `src/game/world.lua` owns world, map, player, theme and camera state; `game/backdrop.lua` (sky, parallax, colours), `game/hud.lua` (splash, HUD, pause, scoreboard, debug overlay) and `game/doors.lua` (doorways) add methods to the same `world` table.
- `src/ui/` is the shared UI (widgets, `ui.list`, `ui.grid`, colours and fonts in `ui.theme`); build any UI from it so it matches the title screen. Panels look like platforms (`src/ui/world.lua`); the editor uses `ui.theme.materials.editor`, the console the flat look.
- `src/game/collision.lua` wraps HC with plain AABB overlap tests, to avoid allocating in hot paths.
- Entities: every file in `src/entities/` and `src/entities/enemies/` is loaded and registers itself (`src/entities/init.lua`): `entities:register(list, module, def)` for its list (draw, update and save order, save line, browser tab, minimap colour, editor hooks), `entities:palette(name, list, opts)` for each placeable type, `enemies:register` for enemy types. A new entity type needs no game code outside its own file (some tests need one added): the `boxclip-entities` skill (`.claude/skills/boxclip-entities/SKILL.md`).
- `src/game/HC/` and `src/game/STALKER-X/` are submodules: don't edit, replace or bypass them without asking.
- Generated art, sounds and maps come from scripts in `tools/` (Pillow, or the standard library); change the script and rerun it rather than editing the output (the `boxclip-art` skill, `.claude/skills/boxclip-art/SKILL.md`).
- Credits are kept by hand: an asset from someone else gets a line in its folder's LICENSE (who, licence, link), in `docs/all-licenses.txt`, and its maker's name in `src/data/credits.lua` (About's list).

## Maps

- Maps look like Lua, calls to entity `add` methods with plain values, but are read, never run (`src/mapdata.lua`; what a map may call and set is `mapio:check` in `src/mapio.lua`: a new map setting goes in its `settings`). Never pass map text to `loadstring` or `love.filesystem.load`. If an `add` signature or entity property changes, update the maps in `src/maps/`; existing maps must still load, so add new arguments as optional, saved only when set.
- *New Map* is `mapio.newmap`, built from `mapio.blank`; F3 names it. F2 is map settings (description, theme, background, colours, weather, music, ambience), E the entity browser.
- `showcase.lua`, `showcase_bonus.lua` (`tools/genshowcase.py`), `claude_demo.lua` (`tools/genclaudedemo.py`) and `debug_holes.lua` (`tools/genholes.py`) are generated. To build or change a map, use the `boxclip-maps` skill (`.claude/skills/boxclip-maps/SKILL.md`).
- The editor saves to the LÖVE save directory (`~/.local/share/love/boxclip/maps/`), which shadows a built-in map of the same name. Run `copy_maps.sh` only when asked (bare, or with `-n`, it only lists; it copies only maps named, or every changed built-in one with `-a`).

## Conventions

Existing style (lowercase names, colon methods, existing indentation), on new Lua, Python and shell files the two-line header (`-- SPDX-License-Identifier: Zlib`, then `-- Copyright (C) <year> <author/authors>`; `#` comments in Python and shell, after the shebang), and forward-slash paths (`data/images/...`).

## Scope

Do what was asked, not the improvements next to it: no unrelated refactoring, renaming, reorganising or modernising, and no new dependencies (Lua libraries, Python packages, tools) without asking. Keep existing behaviour unless the task is to change it. Report bugs found along the way to the issue tracker rather than fixing them unasked.

## Uncertainty

Read how the code already does something before adding a new way, and establish behaviour from the code rather than guessing. Don't invent APIs, functions, config options or module behaviour (LÖVE 11.5, HC and STALKER-X included): check they exist. When a requirement can be read two ways that would be built differently, ask first. In reports, keep what was verified (tests run, code read) apart from what is assumed.

## Plans

For substantial multi-step work, architectural changes, or when asked for a plan, write it to `PLAN.md` (git-ignored; a done task comes out once pushed, and the file is replaced only when no task in it is open) and wait for review before changing project files. Small, well-defined fixes and straightforward features go ahead without one, as does investigating or explaining. Keep it current with what's done, what's next and decisions made, so a later session can resume from it.

## Verification

`tests/run.sh` runs each test in LÖVE on a temporary copy of `src/` with a temporary save folder, printing `[test]` lines; no window opens (`SHOW=1` shows it), and the graphics card isn't used. A dialog the test didn't expect fails it, as does running past `TIMEOUT` (300s). `SRC=<dir>` tests another tree. On GitHub, every push to master (and any pull request) is checked only by `tools/check.sh` (`.github/workflows/checks.yml`); the in-game tests run locally. A push to master also deploys GitHub Pages (`static.yml`). A pushed tag drafts its release (`release.yml`, see `docs/release.md`). Of the editor tests (`editor_select`, `editor_adjust`, `editor_shape`, `editor_view`, `editor_forms`, `editor_undo`), run the one for the area changed, all six for a change across the editor. Write tests with `T.job`: the `boxclip-tests` skill (`.claude/skills/boxclip-tests/SKILL.md`) has the harness, helpers, stubbing and gotchas.

1. Syntax-check every changed Lua file (maps with `luajit tools/checkmaps.lua`).
2. Run only the tests needed to confirm the change: the one for what it changes (below), one for each area when a change spans several, or a new or extended one for a bug a test could catch. Don't run neighbouring tests as a precaution, `tests/run.sh all`, tests on old code, or screenshot probes unless asked.
3. Don't run the game: the user does.
4. List what needs testing by hand: game mode for gameplay; editor too for maps, entities, input or UI; save and reload for map or entity changes. Don't report gameplay or visuals as working unless observed.

| Test | Covers | Run for |
|---|---|---|
| `regression` | every map in game and editor (only with `MAPS=1`: off by default), palette enemies, save and reload, broken and hostile maps, code in the save folder not running; `docs/codemap.md` names every Lua file in `src/` (but `maps/` and the submodules) | `src/entities/`, `mapio.lua`, `mapdata.lua`, `src/maps/`, `conf.lua`, module loading in `main.lua`, physics |
| `editor_select` | selection, placing (click, drag, outline), toolbar and key strip clicks, the minimap's panel, nudges, snapping (N), link mode (K) | `src/editor/` init, selection, snap, draw, `link.lua` |
| `editor_adjust` | rotate, travel and speed ([ / ]), swings, spikeball angle, platform surface, falling and one-way (B) platforms, a new entity type from registration alone | `src/editor/` attribute keys, editor-facing entity properties |
| `editor_shape` | shape mode (Q): handles, levels, dragging points, the cursor on handles, ending it | `src/editor/shape.lua`, shaped platforms in the editor |
| `editor_view` | grid fade, zoom, zoom while play testing, the player idle back in the editor, the camera at any frame rate | the editor's camera, zoom, grid |
| `editor_forms` | New Map, save prompt, map settings, entity browser and thumbnails, help and its scrolling, close buttons, F2 and F3 while play testing | `editor/mapsettings.lua`, `browser.lua`, `help.lua`, `saveprompt.lua`, `toolbar.lua` |
| `editor_undo` | undo and redo | `editor/undo.lua`, undo hooks in `input.lua`, `mapio:maptext` |
| `editor_bounds` | selection areas stay fixed while entities animate (every map's entities only with `MAPS=1`) | editor selection, bounds, editor-facing entity properties |
| `paste` | copy and paste of every entity type | copy/paste, editor-facing entity properties |
| `wall`, `fall` | idle and sliding backwards against walls; top speed; thrown fast at thin walls, crates and shaped walls (10fps); long falls land on thin things within `physics.maxfall`; any frame rate | `physics.lua`, `collision.lua`, `player.lua` |
| `slopes` | shaped platforms in play (walking, landing, walls, ceilings, one-way, slides), at any frame rate; outlines saved and loaded | `physics:shaped`, shaped platforms, `collision.lua` polygon tests, `debug_slopes*.lua` |
| `traps` | logs, bridges, bricks, falling platforms, log variations, riding platforms moving up and down at any frame rate; a death puts the world back as at the checkpoint | traps, falling and moving platforms, `physics:carry`, `world:savestate`/`loadstate` |
| `holes` | holes cut and follow platforms, placed by dragging, saved | platforms, holes |
| `goal` | after the goal the player can still walk, and nothing kills them; the last death is game over at once, left by a gamepad button | `player:die`, `world.complete`, the goal, `menus/gameover.lua` |
| `doorway` | doorways to a map and back, carrying score and lives; target set and saved | `portals.lua`, `world:enterdoor`/`leavedoor` |
| `title` | title navigation (keys, mouse, wheel, gamepad), graphics options, `game.cfg` settings, icons | `menus/title.lua`, `about.lua`, `titlestands.lua`, `joystick.lua`, `config.lua`, saving the volume |
| `pause` | pause and resume, music and ambient sound, maps with and without; the slide sound loops for a slide | `sound.lua`, pausing in `input.lua`, the slide sound |
| `checkpoint` | switching on once, the spawn, respawning at one still on and its effect, each style saved and changed with the wheel, at any frame rate | `checkpoints.lua`, `player:respawn` |
| `casket` | opening by landing, passing and standing on one, falling and tilting to slopes, its gems, saving its style, at any frame rate | `caskets.lua`, `physics:crates`/`solidbox`, thrown pickups |
| `brute` | the boss: throws, then tires; a jump on it while tired, a touch while it fights, beaten at no health; a boulder's arc at any frame rate | `enemies/brute.lua`, `enemies:drawhud` |
| `gate` | shut, a wall to the player (walking, thrown at 10fps), a walker and boulders; opening for its brutes (linked or not), not another's; shut again by a death after the checkpoint; saved with its link | `gates.lua`, `physics:wall` |
| `enemies` | a slide kill down a slope carries on, with no bounce (walker, goblin, shadow) | enemy kill checks (`entities/enemies/*.lua`) |
| `springs`, `turret`, `claw`, `crusher`, `debris`, `weather` | their entity or system, at any frame rate (`debris`: crate debris and slide dust) | `springs.lua`, `enemies/turret.lua`, `enemies/claw.lua`, `enemies/crusher.lua`, `player.grabbed`, crates, `particles.lua`, `weather.lua` |
| `screens` | screenshots of UI scenes (`SCENES=<text>`; `SHOTS=<file>` for one-off scenes) | `src/ui/`, `console.lua`, title, other drawing |

Look at screenshots only when the look is meant to change; to prove a change looks the same, compare the PNGs (`cmp`, `tools/shotdiff.py`) without viewing them. For how, and the token budget for viewing any image, use the `boxclip-screens` skill (`.claude/skills/boxclip-screens/SKILL.md`).

## Commits

- Before changing anything, check `git status` and the branch. Leave changes already in the tree alone: don't discard, overwrite, revert or commit them with yours, and don't run `git reset --hard`, `git clean`, `git checkout -f` or `git restore`/`checkout --` on them. If they touch what the task changes, stop and ask.
- Each task gets its own branch off `master` (`git switch -c <short-task-name>`), committed there.
- Before asking to commit, check your own changes (`git status`, `git diff`) for edits you didn't mean, debugging leftovers, unrelated changes and obvious mistakes. Ask before each commit, with a summary rather than the diff; don't open diffs for review unless asked. Push only when asked.
- Commit messages: a subject line under ~70 characters, `<area>: <what changed>`, the area lowercase and short: the module or part changed (`game`, `world`, `physics`, `player`, `editor`, `sound`, `title`, `ui`, `maps`, `tests`, `tools`, `build`, `ci`, `docs`, `agents`); a body only when the why isn't obvious from it, one to three lines (the cause of a bug, a choice made), and `Fixes #n` for an issue.
- Keep history linear: no merge commits. If `master` has moved on, rebase the branch onto it rather than merging it in.
- A finished branch lands on `master` locally by fast-forward (`git switch master && git merge --ff-only <branch>`, rebasing the branch first if needed), then `git push origin master` when the user asks. No pull requests unless asked. On GitHub, `master` refuses force pushes, deletion and merge commits.
- Don't commit `dist/`, swap or backup files, or LÖVE save data.
- If a change adds, moves or renames something `docs/codemap.md` or a skill in `.claude/skills/` describes, update it in the same commit (`regression` fails on a Lua file in `src/` the map doesn't name).
