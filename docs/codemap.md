# Code map

Where things live in `src/`, and behaviour that's easy to miss because it's set in one place and felt everywhere. AGENTS.md has the architecture rules; this says where to look. Grep for the functions named here; line numbers go stale.

## Start-up and globals

| File | What it holds |
|---|---|
| `conf.lua` | window defaults, `name`, `version`, `build` |
| `main.lua` | `love.load` requires the subsystems, never from the save folder (its module loader, and the order set in `conf.lua`), whose files come first only once all code is loaded; `love.update` and `love.draw` route by `mode`; `love.resize` resets the camera; `love.errorhandler` puts the standard `table.concat` back for LÖVE's error screen |
| `tools.lua` | Lua helpers (`math.round`, `ripairs`, `table.copy`, `table.deepcopy`, …); the `table.concat` list merge; the `love.graphics.newImage` wrapper (below) |
| `config.lua` | `game.cfg` in the save folder: `config:get` / `config:set` |
| `input.lua` | keys and gamepad routed by `mode`; pause (`input:togglepause`: P, or a gamepad's Start); wraps editor input in undo steps (`editor:beginchange` / `endchange`) |
| `binds.lua` | game controls (`binds.*`) |
| `joystick.lua` | which gamepad is used, kept in `game.cfg` |
| `sound.lua` | music, ambient sound and effects; volume |
| `fonts.lua`, `textures.lua`, `shader.lua` | fonts (`fonts.heading`, `fonts.large`, …), texture loading (`textures:files`: a folder's images in name order, for props' and pickups' names too), shaders |
| `console.lua` | the `` ` `` console and logging |
| `mapdata.lua` | reads a map's text into calls and settings without running it (`mapdata.parse`) |
| `mapio.lua` | loading and saving maps; what a map may call and set (`mapio:check`), and doing it (`mapio:run`; undo uses both); `mapio.newmap`, `mapio:maptext` (while play testing in the editor, the entities as it began: `editor.playtest`, and `editor:startplaytest` in `editor/undo.lua`), `mapio:entitytext`, `mapio:getmaps` |

## Game (`game/`)

| File | What it holds |
|---|---|
| `game/init.lua` | `game` display settings: `game:setvsync`, `setfullscreen`, `setfpslimit`, `limitframe`, `fpschoices`, `loaddisplay`; the fps box; the console toggles `game.debug` (`/showdebug`) and `game.fps` (`/showfps`) |
| `game/world.lua` | world, map, player, theme and camera state (`backdrop.lua`, `hud.lua` and `doors.lua` add methods to the same `world` table). `world:init(mode)`, `world:settheme`, `world:update`, `world:draw` / `drawscene`, `world:endoflevel`, `world:inview`, entity counts (`world:entitylists`), `world:resetcamera`, `world:followrate`, `world:snapcamera`, `savestate` / `loadstate` |
| `game/backdrop.lua` | the sky and background: parallax scenes (`world.backgrounds`, `world:setbackground`, `scrollparallax`, `drawparallax`, `resize`), `world:daylight`, stars, the map's colours (`world.colours`, `world:getcolour` / `setcolour` / `applycolours`, `world:themename`) |
| `game/hud.lua` | drawing over the game: act splash (`world:initsplash`, `drawsplash`), `world:drawhud` (and `enemies:drawhud`), `drawpause`, `drawscoreboard`, the debug overlay (`world:drawdebug`) |
| `game/doors.lua` | doorways (`world:enterdoor` / `leavedoor`, through `world.stack`) and `world.mapsettings`, the settings a map file sets |
| `game/player.lua` | the player: movement, states and sprites (`player.sprite.idle`, …), and the camera following it |
| `game/physics.lua` | movement against platforms, slopes (`physics:shaped`), falls (`physics.maxfall`); crates as solid boxes (`physics:crates`, `physics:solidbox`), caskets solid only from above, shut gates as walls (`physics:wall`, also from `physics:crates`) |
| `game/collision.lua` | AABB and polygon tests, wrapping HC |
| `game/particles.lua`, `weather.lua`, `popups.lua` | dust and debris; snow, rain and wisps; score popups |

## Entities (`entities/`)

| File | What it holds |
|---|---|
| `entities/init.lua` | the registry: `entities:register(list, module, def)` (editor hooks: texture, surface, rotate, select, attribute, paste, label, behind, link, links); `entities:palette`; `entities:owner(e)`; `entities:debugbox` for each type's `drawdebug` (eg; `entities/crates.lua`) |
| `entities/platforms.lua` | platforms: solid or one-way (`clip`, `platforms.placeclip`, B), moving and swinging, surfaces and textures, shaped outlines; `platforms:add` takes a table of fields (`platforms.fields`), `platforms:savetext` writes one |
| `entities/holes.lua` | holes cut out of platforms |
| `entities/enemies.lua` + `entities/enemies/*.lua` | the enemies list, and one file per type; what a type can define (`kill`, `drawdebug`, `drawhud`, `killable`, styles) is in the `boxclip-entities` skill. `enemies:debugbox` and `enemies:debugpath` draw debug boxes and paths; `enemies:drawhud` is called from `world:drawhud`. The brute (`enemies/brute.lua`) is a boss that throws boulders: its throws are in `movedist`, and an old map's link id is read from its `movespeed` |
| `entities/caskets.lua` | caskets: tilt to a slope they rest on (`e.angle`, from `physics:shaped`'s `object.slope`); solid only from above, through `physics:crates` (`caskets:solid`; `caskets:top`, its tilted top, `object.oncasket` in `game/physics.lua`); landing on one opens it (`caskets:open`) and throws gems (`caskets:throw`), which `pickups.lua` keeps uncollectable (`wait`) and flying sideways (`thrown`) for a moment; styles on the texture wheel |
| `entities/gates.lua` | gates: a portcullis, shut until every linked enemy is killed and every linked lever touched; with no link, or nothing linked, it stays shut; its shut part's box (`e.box`, `gates:solid`) is a wall to everything `physics:crates` (`game/physics.lua`) moves; art from `tools/gengate.py` |
| `entities/levers.lua` | a touch-activated lever that opens linked gates; its link group, active state, editor palette and drawing |
| `entities/pickups.lua`, `coins.lua`, `crates.lua`, `props.lua`, `decals.lua`, `springs.lua`, `bumpers.lua`, `traps.lua`, `portals.lua`, `checkpoints.lua`, `materials.lua`, `tips.lua`, `chainlink.lua` | one file per entity list (portals: doorways too, `portals:targets`; materials: lava, death; springs: `springs:touched` tests the player's whole step, from `player.fromx`/`fromy`) |

## Editor (`editor/`)

| File | What it holds |
|---|---|
| `editor/init.lua` | the editor: state, `editor:update`, `keypressed`, mouse handlers, placing, dragging (`mouse_move_entity`, `draganchor`), nudges, `setattribute` ([ / ]), `editor:draw` (calls the drawing in `editor/draw/`), `runbind` (F1, F2, F3, by key or the key strip) |
| `editor/snap.lua` | snapping: `snapsize`, `gridfade`, `snapstep`, `snap`, `anchor`, `stepfrom`, `togglesnap` (N); `nearestonline` |
| `editor/selection.lua` | selecting: what's under the pointer (`editor:selection`, `entityat`, `onentity`), an entity's selectable area (`bounds`, or its `selectbounds`), `entname`, `behind`, `clearsel`, `selected`, `isdraggable` |
| `editor/draw/grid.lua` | drawing the grid (`drawgrid`) and the checkerboard while editing (`drawchecker`, `editor.checker*`) |
| `editor/draw/selection.lua` | drawing selection: the selection box or a shaped platform's outline (`drawselbox`), what a click would place, the pointer (`drawcursor`), swing pivots (`drawpivots`) |
| `editor/draw/status.lua` | the overlays: the key strip at the top left (`editor.keystripkeys`, `keystrip`, `drawkeystrip`, `keystripbottom`), the status box (`drawstatus`), entity coordinates (`drawinfo`), the minimap (`drawmmap`, `mmapbox`, `drawmmappanel`; each list's colour is its `mmap`, by kind), the texture and music menus, `editor:toast` |
| `editor/editbinds.lua` | editor keys (`editor.binds.*`) |
| `editor/help.lua` | the help window (H), built from the binds (`helplayout`, `helpscroll`) |
| `editor/browser.lua` | the entity browser (E) and the palette panel; `editor.thumbnailing` while it draws thumbnails |
| `editor/mapsettings.lua`, `saveprompt.lua` | map settings (F2), the save prompt (F3) |
| `editor/shape.lua` | shape mode (Q): outlines of platforms and holes, their handles (`cursorat`, `shapesel`), the fog over the rest |
| `editor/link.lua` | link mode (K): linking an entity whose list has a `link` hook (a gate) to another (a killable enemy or lever), its hint, and the dashed lines to what each is linked to (`links` hook, `drawlinks`) |
| `editor/toolbar.lua` | the bar along the bottom |
| `editor/undo.lua` | undo and redo (below) |

## Menus and UI

| File | What it holds |
|---|---|
| `menus/title.lua` | title screen and menus. Each menu is a table of rows; a row may have `stand` (the icon on its platform, `title.stands`), `back`, `choice`, `slider`, `disabled`; a menu may have `label`, `subtitle`, `icon`, `content` (About) |
| `menus/titlestands.lua` | what stands on the selected row: the player or the row's icon (`title.stands`, `drawstand`, `drawicon`), and the door for entering a map (`title:enter`) |
| `menus/about.lua` | About's content (`title:drawabout`): the game, the GitHub link, and the scrolling credits (`title:drawreel`, from `data/credits.lua`) |
| `menus/logo.lua`, `gameover.lua`, `transitions.lua` | the BOXCLIP logo, game over, fades between modes (`menus/init.lua` loads them) |
| `menus/splash/init.lua` | the "made with LÖVE" intro at startup (`title.intro` in `menus/title.lua`, shown while `title.splash`) |
| `ui/` | shared UI, loaded by `ui/init.lua` (which sets `ui.flat`: the console's plain look): `ui/theme.lua` (`ui.theme`: colours, fonts, materials), `ui/widgets.lua` (`ui.panel`, keys, sliders, `ui.keyvalue`, `ui.toast`), `ui/list.lua` (menus' lists, `drawitem`, widget fade), `ui/grid.lua`, `ui/world.lua` (the platform-textured look; the editor's is `ui.theme.materials.editor`: `ui.well`, `ui.shadowprint`), `ui/colour.lua` |
| `data/themes.lua` | the themes: starting sets of colours picked in the editor (`world.themes`, loaded by `game/backdrop.lua`); a map keeps the colours, not the name |

## Easy to miss

- **Images get mipmaps:** `love.graphics.newImage` is wrapped in `tools.lua`. Pass settings to opt out: `newImage(data, { mipmaps = false })`.
- **The camera:**
  - Zoom is 1 at any window size, so a bigger window shows more of the world (`world:resetcamera`).
  - `world:draw` draws from a whole-pixel camera position, then puts it back.
  - `world:followrate` sets the follow lerp from `dt` each frame (STALKER-X's lerp is per frame).
- **The fps limit** applies only with vsync off (`game:limitframe`); with vsync on, the menu shows "Vsync".
- **The editor's background:** while editing (not play testing), a checkerboard replaces the parallax background; L shows the map's background instead (`editor.checker`).
- **Snapping in the editor** (`editor/snap.lua`):
  - `snapsize` is the grid's step; `snapstep` is the same, or 0 with snapping off (N).
  - Entities snap by `editor:anchor(e)`: top left, a mover's start, or a swing's pivot.
  - The cursor is drawn at the pointer, and hit tests (selection, shape handles) are there; the snapped point (`mouse.x, mouse.y`) is shown by the grid's crosshair and the placement outline. `editor:pointat` sets both, again when the camera moves under a still mouse.
- **Undo** needs nothing per feature: every editor key press and mouse event is an undo step if the map's text changed.
- **Title icons:** they come from `tools/gentitleicons.py` into `data/images/ui/title/`, registered in `title.stands` (`menus/titlestands.lua`).

## Changes that reach further

What else to change along with these:

- **A game key** (`binds.lua`): the README's Controls table.
- **A map setting:** `settings` and `mapio:maptext` in `mapio.lua`, the F2 form (`editor/mapsettings.lua`), and the header in the `boxclip-maps` skill.
- **An image's size:** `SIZES` in `tools/genshowcase.py`, if the map generators seat it, then rerun them.
- **A theme's colours** (`data/themes.lua`): rerun the map generators, as the colours are written into the maps (`tools/check.sh` fails until then).
- **A new file in `editor/` or `game/`:** a `require` in that folder's `init.lua`, after what it uses.

## Words

- **play testing:** playing in the editor (F1): `mode` is still `editing`, and the global `editing` is false.
- **New Map:** the blank map the title's *New Map* starts (`mapio.newmap`, `mapio.blank`), with no name until it's saved; not `src/maps/newmap.lua`, a full level.
- **`clip`, one-way, behind:** one setting of a platform. `clip` true is solid; false is one-way (jumped through from below) and drawn behind. B switches it.
- **shape, `points`, `e.shape`:** a shaped platform or hole has an outline, saved as `points`; shape mode (Q) edits it. `e.shape` is something else: the HC shape anything with `w` and `h` gets.
- **style, texture, surface:** `texture` is a platform's fill and `surface` what grows on its top, both numbers of images; `style` is which art another entity uses (a casket, a checkpoint, spikes). The wheel changes texture or style.
- **list, group, type:** the list is where an entity is kept (`world.entities.<list>`); `e.group` is the name the editor finds its registration by, usually the list's; `e.type` is the kind within the list (an enemy's name, what a crate holds).
- **link:** the id shared by a gate and the enemies and levers that open it.
- **portal, doorway:** the `portal` list holds the spawn, the goal and doorways; a doorway is the type that leads to another map.
- **theme, colours:** a theme is a starting set of colours picked in the editor; a map keeps the colours, not the theme.
- **`movespeed`, `movedist`:** speed and travel, but some types keep other things there: a claw's reach, a brute's throws.
