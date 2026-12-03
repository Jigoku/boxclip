# AGENTS.md

## Project

Boxclip is a GPLv3 Lua/LÖVE2D 2D platformer engine with an interactive map editor. See [`README.md`](README.md) for the project outline, features, editor context, cloning instructions, and release information. The app runs from `src/`, targets LÖVE 11.1 (`src/conf.lua`), and starts at `src/main.lua`.

## Layout

- `src/game/` — world lifecycle, player, physics, collision, particles, weather, and camera.
- `src/editor/` — map-editor input, selection, placement, and UI.
- `src/entities/` — entities and initialization; enemies are in `src/entities/enemies/`.
- `src/menus/` — title, transitions, and game-over screens.
- `src/maps/` — built-in Lua maps; `src/themes/` — palettes/configuration.
- `src/data/` — fonts, images, sounds, and other assets.
- `src/game/HC/` — bundled collision/geometry library; `src/game/STALKER-X/` — camera dependency.
- `Makefile` — packaging targets; `run.sh` and `run.bat` — launchers.

## Architecture and change boundaries

Preserve the existing architecture unless a broader refactor is requested:

- `src/main.lua` defines LÖVE callbacks and initializes subsystems through side-effecting `require` calls, commonly creating global subsystem tables.
- Global `mode` selects `title`, `game`, `editing`, or `gameover`. `src/input.lua` routes input to the active menu, game, or editor.
- `src/game/world.lua` owns world, map, player, theme, and camera state.
- `src/entities/init.lua` dynamically loads entity modules.
- `src/mapio.lua` saves and loads maps as Lua statements invoking entity `add` methods.

When changing entity properties, constructors, or `add` signatures, update `src/mapio.lua` and affected maps as needed. Treat built-in maps as trusted executable Lua project content.

## Run and build

Install LÖVE 11.1 or a compatible version:

```sh
./run.sh
# or:
cd src && love .
```

Packaging commands from [`Makefile`](Makefile):

```sh
make          # create dist/ directories
make all      # portable and Windows packages
make portable # .love archive
make clean    # remove dist/
```

Windows packaging needs network access, `wget`, and `unzip`. `linux32` and `linux64` are currently placeholders, so `make all` does not produce Linux packages. After cloning, initialize dependencies with `git submodule update --init --recursive`.

## Conventions

- Use lowercase Lua module and directory names, existing indentation/style, and colon-method/global-table patterns.
- Preserve the GPL copyright header in new Lua source files.
- Use LÖVE APIs and forward-slash resource paths such as `data/images/...`; do not add OS-specific paths.
- Keep changes focused. Do not bypass or replace bundled `HC` or `STALKER-X` without explicit justification.

## Commit messages

- Commit changes with git after completing a task.
- Include an `Assisted-by:` trailer when AI assistance contributes to a commit.
- Identify the assistant model and provider or routing service in the trailer, using the format `Assisted-by: <model> via <provider-or-router>`; determine these values from the active session rather than guessing.
- Preserve existing commit-message trailers and place the assistance trailer after the commit body.

## Verification and hygiene

No automated tests, CI, or Lua lint configuration currently exists. For changed Lua files, run `luac -p path/to/changed_file.lua` when available, then launch LÖVE and manually exercise the affected behavior. Test gameplay in game mode; changes involving maps, entities, input, or editor UI also require editor-mode testing. Map/entity changes must include map load/save checks where applicable.

Do not commit generated `dist/`, editor swap files, temporary backups, or local LÖVE save data. Keep user-created maps in the LÖVE save location separate from built-in maps under `src/maps/`; update generated packaging artifacts only when a release build is explicitly required.
