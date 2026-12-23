# AGENTS.md

Boxclip: a 2D platformer and map editor in Lua for LÖVE 11.5. The app root is `src/`, the entry point `src/main.lua`.

## Commands

```sh
./run.sh                                   # run (cd src && love .); -h lists the options
tests/run.sh <name>...                     # in-game tests, unseen; -l [file...]: what each covers, or which to run for those files
tools/check.sh                             # every check that doesn't run the game, in a second
luajit -bl path/to/file.lua > /dev/null    # syntax check one file (LÖVE uses LuaJIT)
git submodule update --init --recursive    # fetch HC and STALKER-X
git config core.hooksPath .githooks        # once per clone: tools/check.sh on each commit
make                                       # dist/boxclip-<version>.love; make win32 win64 only for a release
```

Logging: warnings and errors by default, which (or `-q`, errors only) is what to check for errors; `-v`/`-vv`/`-vvv` only when investigating (or `/log <level>` in the console). Log with `console:error/warn/info/debug/trace(tag, fmt, ...)`, not `print`.

## Architecture

Keep this structure unless asked for a broader refactor. `docs/codemap.md` says where things live, what's set in one place and felt everywhere, what else to change along with some things, and what the project's words mean.

- `src/main.lua` loads subsystems by plain `require`s; load order matters. All code loads at startup, never from the save folder: don't `require` or `love.filesystem.load` later. Each module is a global table (`platforms`, `world`, `editor`, …) that maps and other modules use by name, so don't make them local modules returned by `require`. Enemy types are the exception: a local table given to `enemies:register`. Shadowed global: `tools.lua` replaces `table.concat` with a list merge.
- The global `mode` is `title`, `game`, `editing` or `gameover`; `src/input.lua` routes input by it. In the editor, `editing` false is play testing.
- Build any UI from `src/ui/`, so it matches the title screen.
- Collision goes through `src/game/collision.lua` (plain AABB tests), to avoid allocating in hot paths. `src/game/HC/` and `src/game/STALKER-X/` are submodules: don't edit, replace or bypass them without asking.
- Entities register themselves; a new type needs no game code outside its own file: the `boxclip-entities` skill.
- Generated art, sounds and maps come from scripts in `tools/` (Pillow, or the standard library); change the script and rerun it rather than editing the output (the `boxclip-art` skill).
- Credits are kept by hand: an asset from someone else gets a line in its folder's LICENSE (who, licence, link), in `docs/all-licenses.txt`, and its maker's name in `src/data/credits.lua` (About's list).

## Maps

To build or change a map, use the `boxclip-maps` skill.

- Maps look like Lua but are read, never run (`src/mapdata.lua`, `mapio:check`): never pass map text to `loadstring` or `love.filesystem.load`.
- Existing maps must still load. If an `add` signature or entity property changes, update the maps in `src/maps/`, and add new arguments as optional, saved only when set.
- `showcase.lua`, `showcase_bonus.lua`, `claude_demo.lua` and `debug_holes.lua` are generated.
- The editor saves to the LÖVE save directory (`~/.local/share/love/boxclip/maps/`), which shadows a built-in map of the same name. Run `copy_maps.sh` only when asked (bare, or with `-n`, it only lists; it copies only maps named, or every changed built-in one with `-a`).

## Conventions

Existing style (lowercase names, colon methods, existing indentation), on new Lua, Python and shell files the two-line header (`-- SPDX-License-Identifier: Zlib`, then `-- Copyright (C) <year> <author/authors>`; `#` comments in Python and shell, after the shebang), and forward-slash paths (`data/images/...`).

## Scope

Do what was asked, not the improvements next to it: no unrelated refactoring, renaming, reorganising or modernising, and no new dependencies (Lua libraries, Python packages, tools) without asking. Keep existing behaviour unless the task is to change it. Report bugs found along the way to the user, offering to file an issue, rather than fixing them or filing one unasked.

## Uncertainty

Read how the code already does something before adding a new way, and establish behaviour from the code rather than guessing. Don't invent APIs, functions, config options or module behaviour (LÖVE 11.5, HC and STALKER-X included): check they exist. When a requirement can be read two ways that would be built differently, ask first. In reports, keep what was verified (tests run, code read) apart from what is assumed.

## Plans

For substantial multi-step work, architectural changes, or when asked for a plan, write it to `PLAN.md` (git-ignored; a done task comes out once pushed, and the file is replaced only when no task in it is open) and wait for review before changing project files. Small, well-defined fixes and straightforward features go ahead without one, as does investigating or explaining. Keep it current with what's done, what's next and decisions made, so a later session can resume from it.

## Verification

1. `tools/check.sh`. It's also what GitHub runs on every push to master and any pull request; the in-game tests run only locally.
2. Run only the tests needed to confirm the change: those `tests/run.sh -l <changed files>` lists that cover what changed, one for each area when a change spans several, or a new or extended one for a bug a test could catch. Of the editor tests (`editor_select`, `editor_adjust`, `editor_shape`, `editor_view`, `editor_forms`, `editor_undo`), run the one for the area changed, all six for a change across the editor. `MAPS=1` adds every built-in map to `regression` and `editor_bounds`: for changed maps. Don't run neighbouring tests as a precaution, `tests/run.sh all`, tests on old code, or screenshot probes unless asked.
3. Don't run the game: the user does.
4. List what needs testing by hand: game mode for gameplay; editor too for maps, entities, input or UI; save and reload for map or entity changes. Don't report gameplay or visuals as working unless observed.

Tests open no window and don't use the graphics card (`SHOW=1` opens one). Write them with the `boxclip-tests` skill.

Look at screenshots only when the look is meant to change; to prove a change looks the same, compare the PNGs (`cmp`, `tools/shotdiff.py`) without viewing them. For how, and the token budget for viewing any image, use the `boxclip-screens` skill.

A push to master also deploys GitHub Pages (`static.yml`); a pushed tag drafts its release (`docs/release.md`).

## Commits

- Before changing anything, check `git status` and the branch. Leave changes already in the tree alone: don't discard, overwrite, revert or commit them with yours, and don't run `git reset --hard`, `git clean`, `git checkout -f` or `git restore`/`checkout --` on them. If they touch what the task changes, stop and ask.
- Each task gets its own branch off `master` (`git switch -c <short-task-name>`), committed there.
- Before asking to commit, check your own changes (`git status`, `git diff`) for edits you didn't mean, debugging leftovers, unrelated changes and obvious mistakes. Ask before each commit, with a summary rather than the diff; don't open diffs for review unless asked. Push only when asked.
- Commit messages: a subject line under ~70 characters, `<area>: <what changed>`, the area lowercase and short: the module or part changed (`game`, `world`, `physics`, `player`, `editor`, `sound`, `title`, `ui`, `maps`, `tests`, `tools`, `build`, `ci`, `docs`, `agents`); a body only when the why isn't obvious from it, one to three lines (the cause of a bug, a choice made), and `Fixes #n` for an issue.
- Keep history linear: no merge commits. If `master` has moved on, rebase the branch onto it rather than merging it in.
- A finished branch lands on `master` locally by fast-forward (`git switch master && git merge --ff-only <branch>`, rebasing the branch first if needed), then `git push origin master` when the user asks. No pull requests unless asked. On GitHub, `master` refuses force pushes, deletion and merge commits.
- Don't commit `dist/`, swap or backup files, or LÖVE save data.
- If a change adds, moves or renames something `docs/codemap.md` or a skill in `.claude/skills/` describes, update it in the same commit (`tools/check.sh` fails on a Lua file in `src/` the map doesn't name, and on names in it that are gone).
