---
name: boxclip-entities
description: >
  Add or change a Boxclip entity type in src/entities/ (a new list, like bumpers or springs) or an
  enemy type in src/entities/enemies/: registration, palette, draw/update/save order, the save
  line, editor hooks, state on a death, and the tests to extend. Use when asked to make a new
  entity, enemy, trap or pickup, or to change how one is registered, saved or edited.
---

# Boxclip entities

Every file in `src/entities/` and `src/entities/enemies/` is loaded and registers itself (`src/entities/init.lua`); no game code outside its own file changes. The reference for `entities:register(list, module, def)` and `entities:palette(name, list, opts)` is the comment at the top of `src/entities/init.lua`: read it, it isn't repeated here.

## A new list

Start from `bumpers.lua` (register, palette, `add`, `update`, `draw` in about 90 lines):

- **Module:** a global table (`bumpers = {}`), not a local returned by `require`.
- **`add(...)`** inserts into `world.entities[list]`. Each entity carries `x`, `y`, `w`, `h` and `group`. `group` must equal `def.group` (the list name unless `def` sets one, as coins' `"coins"`): the editor finds an entity's def by it (`entities:owner`).
- **Orders:** pick values between the existing ones rather than renumbering (`grep -n 'draworder' src/entities/*.lua`). Drawn later is picked first in the editor. `beforeplayer` (only platforms) is for things the player stands on and must have moved before the player does.
- **`save(e)`** returns the `add` call that makes it again, or nil. Arguments added later are optional, saved only when set, so existing maps still load. Change `src/maps/` if a signature changes.
- **Draw** only what `world:inview(e)` says is on screen; count them into `world.<list>s` as the others do; debug outline when `editing or game.debug`.
- **Collision** in update paths with `collision:check` (plain AABB), not new HC shapes.
- **Solid things:** `physics:crates` is what moving things call to be stopped by crates, caskets and shut gates (`physics:wall`). Something new that should stop them goes there; a mover that should be stopped calls it.
- **Fields to leave alone:** `e.shape` is the HC shape `collision:rebuild` gives anything with `w` and `h`; `selected` is the editor's.

## A new enemy type

Start from `spike.lua` (57 lines). Register with `local t = enemies:register(name, {}, opts)`; `opts.hidden` keeps it off the palette, `opts.movedist` and `opts.movespeed` are a placed one's starting travel and speed (100 each).

| Field | | |
|---|---|---|
| `enemies.textures[name]` | required | a list of images, even one: `enemies:update` takes its length. More than one animates, and the entity needs `frame`, `framecycle`, `framedelay` |
| `t:worldInsert(x, y, movespeed, movedist, dir, name, angle)` | required | inserts the entity: `xorigin`, `yorigin`, `group = "enemy"`, `type = name`, `alive = true`, `movedist`, `movespeed`, `dir` |
| `t:checkCollision(e, dt)` | required | its update, while alive; act on the player only when `mode == "game" and player.alive` |
| `t:draw(e)` | required | while alive and in view; `enemies:image(e)` for its art |
| `t:attribute(e, dir, dt)` | optional | [ / ] in the editor; return true if handled |
| `t:selectbounds(e)` | optional | a fixed selection area if it animates |
| `t:kill(e)` | optional | let go of what it holds or fired |
| `t:drawdebug(e, i)`, `t:drawshots(e)` | optional | own debug boxes; shots drawn even when it's out of view |
| `t:drawhud(e)` | optional | drawn on screen over the game while it's alive (`enemies:drawhud`), eg; the brute's health bar |
| `t.killable` | optional | `true` (in the def given to `enemies:register`) when the player can kill one (`alive = false`): a gate can link to it (`gates.lua`) |
| `enemies:styles(name, file)` | optional | default, winter and hell art (`file.png`, `file_winter.png`, `file_hell.png`) for the texture wheel |

- **One save line for all types** (`enemies.lua`, `save`): x, y, movespeed, movedist, dir, type, then angle (`e.angleorigin`), style and link (`e.link`, a killable type's link id; set by `enemies:add`). A type can't add arguments of its own; fit its settings into those.
- **Slide kills** (the player sliding into it): see `blob.lua`; the `enemies` test covers walker, goblin and shadow. Point to that code rather than copying it into another type.

## State on a death

A checkpoint saves and a death restores a deep copy of `world.entities` only (`world.savestate`/`loadstate`), then `collision:rebuild()`. State kept on the module (a timer, a list of shots) survives the death unless it's on the entities; `def.reset` runs only when a new map clears the lists. Keep play state on the entity.

## Art and sound

Generated art: the `boxclip-art` skill. Outside art: the credits rule in AGENTS.md.

## Checklist

1. `docs/codemap.md` names the new file, and the `boxclip-maps` skill's table has a row for a new list's `add`.
2. `SIZES` in `tools/genshowcase.py` has its size, if generated maps will seat it.
3. `tools/check.sh` passes: it checks the first, and the syntax.
4. Tests (`boxclip-tests` for writing them):
   - `tests/paste.lua`: a new list needs an instance in its setup, or "no X to copy" fails.
   - `tests/editor_bounds.lua`: a physics-moved enemy goes in `physicsmovers`, an animated or hovering one in `hovertypes`.
   - Run `regression` (palette enemies are placed automatically), `paste`, `editor_bounds`, `editor_adjust` if it has editor hooks; one for its behaviour at any frame rate (see `springs`, `turret`); `traps`-style checkpoint restore if it changes in play.
   - A new test's header has its `covers:` and `run for:` lines, naming the entity's file; an entity covered by an existing test is added to that one's `run for:`.
5. By hand, for the user: placing it in the editor, play testing, a death and respawn, save and reload.
