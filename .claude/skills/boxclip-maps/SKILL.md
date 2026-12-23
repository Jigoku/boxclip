---
name: boxclip-maps
description: >
  Build, generate or change Boxclip maps in src/maps/ (levels, debug maps, bonus rooms): the
  map file format, each entity's add() call, seating things on slopes and ground, and the map
  generators in tools/. Use when asked to make, lay out, extend or fix a map, or to change
  where things sit in one.
---

# Boxclip maps

A map is a file of calls that looks like Lua but is read, not run (`src/mapdata.lua`): only
`name:add(...)`, the header's settings and calls below, and `--` comments, with plain values
(numbers, quoted strings, `true`, `false`, tables), no sums or variables. The editor writes the same format
(`mapio:maptext`), so a hand-made or generated map stays editable.

## Start from the generator

Make a map by script, not by hand: `tools/genshowcase.py` holds a `Map` class that places
platforms, slopes and entities and seats them on the surface below. Copy its `main()` as the
start of a new `tools/gen<name>.py`, write to `src/maps/`, and change the script and rerun it
for every fix (AGENTS.md: don't edit generated output). `tools/genholes.py` is the smaller
pattern for a debug map that a test checks (`debug_holes.lua`); `genshowcase.py` makes
`showcase.lua` and `showcase_bonus.lua`, and `tools/genclaudedemo.py` `claude_demo.lua`.

    python3 tools/gen<name>.py            # writes src/maps/<name>.lua

The useful parts of `Map`:

- `rect`, `back` (one-way, drawn behind), `movingx`/`movingy`, `swing`
- `land(name, ctrl, bot)`: a shaped platform from control points, eased between them; it
  reports the steepest slope (keep it under 50 degrees, `MAXSLOPE`)
- `seat(kind, x, above)` / `rest(...)`: the y where a thing of that size stands on the
  highest surface under x. `SIZES` lists the sizes; add new kinds there
- `coins`, `pickup`, `crate`, `crates_on`, `spring`, `walker`, `spikes`, `enemy`, `prop`,
  `checkpoint`, `tip`
- `gap(name, a, b, drop)`, beside `Map`, checks a jump is possible (player 60x80; a jump rises
  about 150)

## The file

The header, in this order (`mapio:maptext`):

```lua
world.gravity = 2000
world.mapmusic = "sounds/music/exploration.ogg"   -- optional; a file in data/sounds/music/
world.mapambient = 0
world.maptitle = "Crossroads Canyon"
world.mapdescription = "Shown on the act splash."
world.nextmap = "title"          -- or a map name, without .lua
world.deadzone = 2000            -- falling this far below the lowest platform kills
world:setbackground("mountains") -- mountains, desert or none
world.weather = "rain"           -- optional: none, snow, rain, wisps
world.nostars = true             -- optional: no stars, however dark the sky
world:setcolour("sky", "#4db3ff") -- every colour: sky, accent (the background), platform,
                                 -- platform_top, platform_behind, platform_move, crate
```

The colours usually start as a theme's (`src/data/themes.lua`): `theme(name)` in
`tools/genshowcase.py` gives its lines. Older maps have `world:settheme("autumn")` instead,
which still loads; the editor saves the colours.

Then one call per entity. x, y is the top left, in pixels, y growing downwards; ground is
usually around y 0.

| Call | Notes |
|---|---|
| `platforms:add({x=,y=,w=,h=,clip=,movex=,movey=,movespeed=,movedist=,swing=,angleorigin=,texture=,surface=,fall=,points=})` | One table; leave out a field at its default (false, `texture` 1, `surface` 2, `movespeed` 100, `movedist` 200, `angleorigin` 0), as the editor saves it. The old form, the same fields one by one in this order, still loads. `clip` false: one-way and drawn behind (`B` in the editor). `texture` 1-20 (`data/images/platforms/`), `surface` 0-11 (0 none). `fall` true: sinks under the player. `points`: optional outline, a flat list `{x1,y1,x2,y2,...}` relative to x, y, inside w, h; the top edges are the walkable surface |
| `holes:add(x,y,w,h,points)` | cuts solid (`clip`) platforms only; `points` as above |
| `portals:add(x,y,type,target)` | `"spawn"` (one per map), `"goal"`, `"doorway"` with a map name, or `"back"` to return |
| `checkpoints:add(x,y,style)` | `style` 1-3 (pad 104x60, beacon 50x124, gyro 76x104), always saved; y is its top, so stand it on the ground at y = ground - h. Left out (older maps), x, y is a 90x100 box's top left, and a pad stands at its bottom middle |
| `coins:add(x,y)`, `bumpers:add(x,y)` | |
| `pickups:add(x,y,type)` | `gem`, `life`, `magnet`, `shield`, `star` |
| `crates:add(x,y,type)` | what it holds: `gem`, `life`, `shield`, ... |
| `caskets:add(x,y,style)` | a chest (50x42) that opens when landed on and throws out five gems; `style` 1-3 (chest, jewel box, strongbox), left out at 1. Falls to what's under it, and tilts to a slope. Throws within 45° of its up, so leave room above |
| `enemies:add(x,y,movespeed,movedist,dir,name,angle,style,link)` | walkers patrol `movedist` from x; `angle` only for a spikeball's start; `style` 1 to 3 (default, winter, hell) for spikes and icicles, with `angle` 0 before it; `link` a killable enemy's link id (see `gates:add`), with `angle` 0 and `style` 1 before it |
| `gates:add(x,y,h,link)` | a portcullis 32 wide, `h` tall from y down, so y = ground - h; it opens once every enemy and lever with its `link` id is killed or pulled, and with no `link`, or nothing with it, stays shut |
| `levers:add(x,y,link)` | pulled once by the player touching it; `link` the id of the gate it opens (with the gate's other links); y = ground - 56 to stand it on the ground. A death after the checkpoint puts it back, so it can be pulled again |
| `springs:add(x,y,dir,type)` | `spring_s`/`_m`/`_l`; dir 0-3: up, right, down, left |
| `traps:add(x,y,type,variant)` | `log` (variant 1-4), `bridge`, `brick` |
| `props:add(x,y,dir,flip,type,angle)` | scenery; `data/images/props/` |
| `decals:add(x,y,w,h,scrollspeed,texture)` | animated scenery such as waterfalls (`data/images/decals/`) |
| `materials:add(x,y,w,h,t)` | `"death"` (an invisible kill area) or `"lava"` |
| `tips:add(x,y,text)` | a speech bubble; `{version}` in the text shows the game's version (conf.lua) |

Argument lists change over time: check the `add` in `src/entities/<list>.lua` before relying
on this table.

## Placing things so nothing moves on load

- Things that fall (coins, pickups, crates) and things drawn standing (props, checkpoints,
  springs, enemies) must sit exactly on the surface under them, or they drop, or float, when
  the map loads. `editor_bounds` fails if anything moves in the editor.
- A coin on a slope rests on its middle, not its corners: seat it with `rest`, which moves x
  to where the rest height is a whole pixel.
- A walker starts anywhere along its patrol: seat it at the highest ground across the whole
  of `x .. x + movedist`, or it can start inside a hill.
- Bridges collapse and logs fall when stood on; don't put the only route over a pit on them
  without a way back up.
- Keep enemies off the landing spot of a jump, and give a spring's throw somewhere to land.

## Check it

1. `luajit tools/checkmaps.lua src/maps/<name>.lua`
2. `MAPS=1 tests/run.sh regression` (loads and plays every map in game and editor, saves and
   reloads; without `MAPS=1` it skips the maps), and `MAPS=1 tests/run.sh editor_bounds` if
   things were seated. For a slope map, `slopes`; for holes, `holes`.
3. To look at it: a scene in `tests/screens.lua` with the player dropped in at x, the camera
   set on the player each frame, then `tools/contactsheet.py` over the shots. Don't pause the
   editor in a scene before its first update (the background isn't drawn).
4. List for the user what to play by hand: each route, each jump and spring, the doorway
   there and back.
