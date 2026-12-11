# Code map

Where things live in `src/`, and behaviour that's easy to miss because it's set in one place and felt everywhere. AGENTS.md has the architecture rules; this says where to look. Grep for the functions named here; line numbers go stale.

## Start-up and globals

| File | What it holds |
|---|---|
| `conf.lua` | window defaults (1024×768, vsync -1), `name`, `version`, `build` |
| `main.lua` | `love.load` requires the subsystems in order (order matters); `love.update` and `love.draw` route by `mode`; `love.resize` resets the camera; `love.errorhandler` restores the standard `table.concat` for LÖVE's own handler |
| `tools.lua` | Lua helpers (`math.round`, `ripairs`, `table.copy`, `table.deepcopy`, …); replaces `table.concat` with a list merge; **wraps `love.graphics.newImage`** to give every image mipmaps, unless it's given its own settings |
| `config.lua` | `game.cfg` in the save folder: `config:get` / `config:set` |
| `input.lua` | keys and gamepad routed by `mode`; pause (`input:togglepause`: P, or a gamepad's Start); wraps editor input in undo steps (`editor:beginchange` / `endchange`) |
| `binds.lua` | game controls (`binds.*`) |
| `joystick.lua` | which gamepad is used, kept in `game.cfg` |
| `sound.lua` | music, ambient sound and effects; volume |
| `fonts.lua`, `textures.lua`, `shader.lua` | fonts (`fonts.heading`, `fonts.large`, …), texture loading (`textures:files`: a folder's images in name order, for props' and pickups' names too), shaders |
| `console.lua` | the `` ` `` console and logging: `console:error/warn/info/debug/trace(tag, fmt, ...)` |
| `mapio.lua` | loading and saving maps (Lua calls to entities' `add`); `mapio.newmap`, `mapio:maptext` (while play testing in the editor, the entities as it began: `editor.playtest`, `editor:startplaytest`), `mapio:entitytext`, `mapio:getmaps` |

## Game (`game/`)

| File | What it holds |
|---|---|
| `game/init.lua` | `game` display settings: `game:setvsync`, `setfullscreen`, `setfpslimit`, `limitframe`, `fpschoices`, `loaddisplay`; the fps box; the console toggles `game.debug` (`/showdebug`) and `game.fps` (`/showfps`) |
| `game/world.lua` | world, map, player, theme and camera state. `world:init(mode)`, `world:settheme`, `world:update`, `world:draw` / `drawscene`, `world:endoflevel`, `world:inview`, entity counts (`world:entitylists`), `world:resetcamera`, `world:followrate`, `world:snapcamera`, `savestate` / `loadstate`. The files below add more methods to `world` |
| `game/backdrop.lua` | the sky and background: parallax scenes (`world.backgrounds`, `world:setbackground`, `scrollparallax`, `drawparallax`, `resize`), `world:daylight`, stars, the map's colours (`world:getcolour` / `setcolour`) |
| `game/hud.lua` | drawing over the game: act splash (`world:initsplash`, `drawsplash`), `world:drawhud`, `drawpause`, `drawscoreboard`, the debug overlay (`world:drawdebug`) |
| `game/doors.lua` | doorways (`world:enterdoor` / `leavedoor`, through `world.stack`) and `world.mapsettings`, the settings a map file sets |
| `game/player.lua` | the player: movement, states and sprites (`player.sprite.idle`, …), and the camera following it |
| `game/physics.lua` | movement against platforms, slopes (`physics:shaped`), falls (`physics.maxfall`); crates as solid boxes (`physics:crates`, `physics:solidbox`), caskets solid only from above |
| `game/collision.lua` | AABB and polygon tests, wrapping HC |
| `game/particles.lua`, `weather.lua`, `popups.lua` | dust and debris; snow, rain and wisps; score popups |
| `game/HC/`, `game/STALKER-X/` | submodules (collision, camera; see AGENTS.md) |

## Entities (`entities/`)

| File | What it holds |
|---|---|
| `entities/init.lua` | the registry: `entities:register(list, module, def)` with its hooks (draw, update and save order, save line, browser tab, minimap colour; editor hooks: texture, surface, rotate, select, attribute, paste, label, behind); `entities:palette` for placeable types; `entities:owner(e)`; `entities:debugbox` for each type's `drawdebug` |
| `entities/platforms.lua` | platforms: solid or one-way (`clip`, `platforms.placeclip`, B), moving and swinging, surfaces and textures, shaped outlines; `platforms:add` takes a table of fields (`platforms.fields`), `platforms:savetext` writes one |
| `entities/holes.lua` | holes cut out of platforms |
| `entities/enemies.lua` + `entities/enemies/*.lua` | the enemies list, and one file per type: a local table given to `enemies:register`. A type's `drawdebug` is optional: `enemies:debugbox` (bounds and hitbox) is drawn without one; `enemies:debugpath` draws a path. `enemies:kill(e)` kills one, calling its type's optional `kill` (turret: its shots go; claw: lets go). Spikes and icicles have styles (default, winter, hell: `enemies:styles`, `e.style`, drawn with `enemies:image`) on the texture wheel; new ones take the last chosen |
| `entities/caskets.lua` | caskets: fall and land as pickups do, tilting to a slope they rest on (`e.angle`, from `physics:shaped`'s `object.slope`); solid only from above, so they can be walked past, through `physics:crates` (`caskets:solid`, the box only once open; `caskets:top`, its top along the tilt, which what stands on it follows, `object.oncasket` keeping it on walking down); landing on one opens it (`caskets:open`), and it throws gems a cone either side of its up (`caskets:throw`), which `pickups.lua` keeps uncollectable (`wait`) and flying sideways (`thrown`) for a moment; three styles on the texture wheel |
| `entities/pickups.lua`, `coins.lua`, `crates.lua`, `props.lua`, `decals.lua`, `springs.lua`, `bumpers.lua`, `traps.lua`, `portals.lua`, `checkpoints.lua`, `materials.lua`, `tips.lua`, `chainlink.lua` | one file per entity list (portals: doorways too, `portals:targets`; materials: lava, death; springs: `springs:touched` tests the player's whole step, from `player.fromx`/`fromy`, so a fast one can't pass across) |

## Editor (`editor/`)

| File | What it holds |
|---|---|
| `editor/init.lua` | the editor: state, `editor:update`, `keypressed`, mouse handlers, placing, dragging (`mouse_move_entity`, `draganchor`), nudges, `setattribute` ([ / ]), `editor:draw` (calls the drawing in `editor/draw/`), `runbind` (F1, F2, F3, by key or the key strip) |
| `editor/snap.lua` | snapping: `snapsize`, `gridfade`, `snapstep`, `snap`, `anchor`, `stepfrom`, `togglesnap` (N); `nearestonline` |
| `editor/selection.lua` | selecting: what's under the pointer (`editor:selection`, `entityat`, `onentity`), an entity's selectable area (`bounds`, or its `selectbounds`), `entname`, `behind`, `clearsel`, `selected`, `isdraggable` |
| `editor/draw/grid.lua` | drawing the grid (`drawgrid`) and the checkerboard while editing (`drawchecker`, `editor.checker*`) |
| `editor/draw/selection.lua` | drawing selection: the selection box or a shaped platform's outline (`drawselbox`), what a click would place, the pointer (`drawcursor`), the yellow squares on swing pivots (`drawpivots`) |
| `editor/draw/status.lua` | the overlays: the key strip at the top left (`editor.keystripkeys`, `keystrip`, `drawkeystrip`; a click runs `editor:runbind`, as its key does; toasts and the texture menu go below it, `keystripbottom`), the status box (`drawstatus`), entity coordinates (`drawinfo`), the minimap (`drawmmap`, `mmapbox`, `drawmmappanel`: framed as the status box, its key (M) in the heading; hidden, the heading alone; each list's colour is its `mmap`, by kind: platforms grey (whatever the theme), treasure yellow, green, amber; danger red; bouncy magenta, pink; wooden brown, tan; progress cyan, blue, the goal white; scenery none), the texture and music menus, `editor:toast` |
| `editor/editbinds.lua` | editor keys (`editor.binds.*`) |
| `editor/help.lua` | the help window (H), built from the binds: one column, scrolled by the wheel, keys and its scroll bar (`helplayout`, `helpscroll`) |
| `editor/browser.lua` | the entity browser (E) and the palette panel; `editor.thumbnailing` while it draws thumbnails |
| `editor/mapsettings.lua`, `saveprompt.lua` | map settings (F2), the save prompt (F3) |
| `editor/shape.lua` | shape mode (Q): outlines of platforms and holes, their handles (`[` / `]` levels; one near the pointer pulls the cursor onto it, `cursorat`; several selected by Ctrl+click or a box, `shapesel`, and moved together), the fog over the rest |
| `editor/toolbar.lua` | the bar along the bottom |
| `editor/undo.lua` | undo and redo, by comparing the map's text before and after each input |

## Menus and UI

| File | What it holds |
|---|---|
| `menus/title.lua` | title screen and menus. Each menu is a table of rows; a row may have `stand` (the icon on its platform, `title.stands`), `back`, `choice`, `slider`, `disabled`; a menu may have `label`, `subtitle`, `icon`, `content` (About) |
| `menus/titlestands.lua` | what stands on the selected row: the player or the row's icon (`title.stands`, `drawstand`, `drawicon`), and the door for entering a map (`title:enter`) |
| `menus/about.lua` | About's content (`title:drawabout`): the game, the GitHub link, and the scrolling credits (`title:drawreel`, from `data/credits.lua`) |
| `menus/logo.lua`, `gameover.lua`, `transitions.lua` | the BOXCLIP logo, game over, fades between modes (`menus/init.lua` loads them) |
| `menus/splash/init.lua` | the "made with LÖVE" intro at startup (`title.intro`, shown while `title.splash`): zomebody's splash from love2d-community/splashes, zlib (its LICENSE.md), altered as its header says |
| `ui/` | shared UI, loaded by `ui/init.lua` (which sets `ui.flat`: the console's plain look): `ui/theme.lua` (`ui.theme`: colours, fonts, materials), `ui/widgets.lua` (`ui.panel`, keys, sliders, `ui.keyvalue`, `ui.toast`), `ui/list.lua` (menus' lists, `drawitem`, widget fade), `ui/grid.lua`, `ui/world.lua` (the platform-textured look: `ui.well`, `ui.shadowprint`), `ui/colour.lua` |
| `themes/*.lua` | themes: colours, background layers, sky |

## Easy to miss

- **Images get mipmaps:** `love.graphics.newImage` is wrapped in `tools.lua`. Pass settings to opt out: `newImage(data, { mipmaps = false })`, as the editor's checkerboard does.
- **The camera:**
  - Zoom is 1 at any window size, so a bigger window shows more of the world (`world:resetcamera`).
  - `world:draw` draws from a whole-pixel camera position, then puts it back.
  - `world:followrate` sets the follow lerp from `dt` each frame (STALKER-X's lerp is per frame): 0.065 per 1/60 s in game, 0.3 while editing.
- **The fps limit** applies only with vsync off (`game:limitframe`); with vsync on, the menu shows "Vsync".
- **The editor's background:** while editing (not play testing), a checkerboard (`editor:drawchecker`, `editor/draw/grid.lua`) replaces the parallax background; L shows the map's background instead (`editor.checker`).
- **Snapping in the editor** (`editor/snap.lua`):
  - `snapsize` is the grid's step; `snapstep` is the same, or 0 with snapping off (N).
  - Entities snap by `editor:anchor(e)`: top left, a mover's start, or a swing's pivot.
  - The cursor is drawn at the pointer, and hit tests (selection, shape handles) are there; the snapped point (`mouse.x, mouse.y`) is shown by the grid's crosshair and the placement outline. `editor:pointat` sets both, again when the camera moves under a still mouse.
- **Undo** needs nothing per feature: every editor key press and mouse event is an undo step if the map's text changed.
- **Title icons:** they come from `tools/gentitleicons.py` into `data/images/ui/title/`, registered in `title.stands` (`menus/titlestands.lua`).
- **Credits:** kept by hand in `data/credits.lua` (names by section, for About) and `docs/all-licenses.txt` (who made what, file by file, with licences and links), from the LICENSE and CREDIT files in `data/`.
