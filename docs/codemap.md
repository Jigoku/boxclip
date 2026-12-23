# Code map

Where things live in `src/`, and behaviour that's easy to miss because it's set in one place and felt everywhere. AGENTS.md has the architecture rules; this says where to look. Grep for the functions named here; line numbers go stale.

## Start-up and globals

| File | What it holds |
|---|---|
| `conf.lua` | window defaults, `name`, `version`, `build` |
| `main.lua` | `love.load` requires the subsystems, never from the save folder (its module loader, and the order set in `conf.lua`), whose files come first only once all code is loaded; `love.update` and `love.draw` route by `mode`; `love.resize` resets the camera; `love.errorhandler` |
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
| `game/world.lua` | world, map, player, theme and camera state. `world:init(mode)`, `world:settheme`, `world:update`, `world:draw` / `drawscene`, `world:endoflevel`, `world:inview`, entity counts (`world:entitylists`), `world:resetcamera`, `world:followrate`, `world:snapcamera`, `savestate` / `loadstate` |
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
| `entities/enemies.lua` + `entities/enemies/*.lua` | the enemies list, and one file per type. A type's `drawdebug` is optional: `enemies:debugbox` is drawn without one; `enemies:debugpath` draws a path. `enemies:kill(e)` calls its type's optional `kill`. Spikes and icicles have styles (`enemies:styles`, `e.style`, `enemies:image`) on the texture wheel. A type's optional `drawhud` draws over the game, on screen (`enemies:drawhud`, from `world:drawhud`): the brute's health bar (`enemies/brute.lua`, a boss that throws boulders; its throws in `movedist`, an old map's link id read from `movespeed`; art from `tools/genbrute.py`). Types the player can kill set `killable`; their link id (`e.link`, last on the save line) is what gates wait for |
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
| `editor/draw/status.lua` | the overlays: the key strip at the top left (`editor.keystripkeys`, `keystrip`, `drawkeystrip`, `keystripbottom`), the status box (`drawstatus`), entity coordinates (`drawinfo`), the minimap (`drawmmap`, `mmapbox`, `drawmmappanel`; each list's colour is its `mmap`, by kind: platforms grey (whatever the theme), treasure yellow, green, amber; danger red; bouncy magenta, pink; wooden brown, tan; iron pale steel; progress cyan, blue, the goal white; scenery none), the texture and music menus, `editor:toast` |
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
| `ui/` | shared UI, loaded by `ui/init.lua` (which sets `ui.flat`: the console's plain look): `ui/theme.lua` (`ui.theme`: colours, fonts, materials), `ui/widgets.lua` (`ui.panel`, keys, sliders, `ui.keyvalue`, `ui.toast`), `ui/list.lua` (menus' lists, `drawitem`, widget fade), `ui/grid.lua`, `ui/world.lua` (the platform-textured look: `ui.well`, `ui.shadowprint`), `ui/colour.lua` |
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
