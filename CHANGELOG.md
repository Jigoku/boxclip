# Changelog

What changed for players and map makers, newest first. Add a line under Unreleased with each change people will notice; leave out refactors and tests. At a release, the Unreleased section becomes the release notes (see `docs/release.md`). Only Unreleased and the latest release are kept here; every release's notes are on the [GitHub releases](https://github.com/Jigoku/boxclip/releases) page.

## Unreleased

### Game
- Coins and gems that land on a spring bounce on it, instead of resting inside it out of reach.
- Nothing can kill the player once the goal is reached: running on past it while the scoreboard shows no longer costs a life.
- Steep slopes, angled walls and sloped ceilings of shaped platforms no longer let the player fall or jump into them and through.
- A crusher pushes a player standing partly under it out to the side, instead of coming down into them, and plays its crush once a landing.

### Title screen
- A new "made with LÖVE" intro at startup, in LÖVE's pink and blue, replacing the old logo. Any key, click or gamepad button skips it (before, only space, enter and escape did).

### Editor
- A map opens with the platform picked for placing, instead of whatever was picked last.
- A map whose theme no longer exists loads with the default theme, with an error in the console, instead of crashing.

## 0.3.1 (2026-12-07)

Mostly polish and fixes. Maps saved with 0.3.1 need 0.3.1 or later to load: platforms are saved in a new form (below), which 0.3.0 can't read.

### Game
- Sharper at any window size: the world is drawn 1:1, so a bigger window or fullscreen shows more of the level instead of enlarging it, and the camera sits on whole pixels.
- The camera follows the player the same way at any frame rate.
- A gamepad's Start button pauses and resumes the game.
- A broken crate's pieces land on a shaped platform's outline, not its invisible box.
- Rain splashes on a shaped platform's outline, not along its invisible box's top.
- What a broken crate held appears centred where the crate was (a star or a life used to appear off to one side).
- Graphics options: the FPS limit applies only with VSync off (with VSync on it shows "Vsync"), and the display's own refresh rate is one of its choices.

### Title screen
- Each menu row has its own icon standing on its platform (the player stands on Play Map): a barrier with a pencil or a plus for editing, a cog for options, an info sign, an exit door, and arrows on Back rows.
- Menu names are bigger and bolder, with the menu's icon beside them.
- About's panel no longer has a header.
- A row's slider or choice shows faintly until the row is selected.
- About shows the credits, scrolling: everyone whose code, graphics, music, sounds and fonts Boxclip uses. The mouse wheel or up and down scroll them by hand. The same list is in `CREDITS.md`.

### Editor
- Swinging platforms and spikeballs show a yellow square on their pivot, where a click picks them up.
- Platforms are solid or one-way by B (on the one under the pointer), instead of separate palette entries.
- While editing, a fixed checkerboard lined up with the grid stands in for the map's background; L shows the background instead. Grid lines are crisp at any zoom.
- Things snap to the grid by their top left corner as they're dragged or nudged, on the grid size in use; N turns snapping off and on.
- [ / ] change a moving platform's travel a grid step at a time, or freely with snapping off.
- The camera answers W A S D at once, at any frame rate.
- Timed spikes rotate with R, retracting the way they face, and their selection box covers only what can be clicked.
- The status box shows the selection's full name on its own line, in place of the theme.
- Shape mode (Q) starts with a handle on each corner only, so a rectangle is easy to grab and slope. ] adds handles along the edges, the same distance apart on every edge, halving the spacing each time, and [ goes back towards just the corners; points you've moved stay. Everything but what's being shaped is dimmed.
- Maps save each platform with named fields, only those not left at their default (`platforms:add({x=0,y=0,w=200,h=40,clip=true})`); maps that list all fifteen in order still load.
