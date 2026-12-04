**Boxclip** is a 2D platformer engine, with an emphasis on interactive map editing. Built using the [LÖVE2D](https://love2d.org/) framework.

Maps can be created with the custom built-in map editor. Simply drop and place entities into the world to create a level.

[![1](screenshots/1.jpg)](screenshots/1.jpg)

### Get the development branch
Boxclip uses two libraries as git submodules, [HC](https://github.com/vrld/HC) (collisions) and [STALKER-X](https://github.com/SSYGEN/STALKER-X) (camera). Clone with `--recursive` so they are fetched too:

```
$ git clone --recursive https://github.com/Jigoku/boxclip.git
$ cd boxclip
```

If you already cloned without `--recursive`, or the game fails with `module 'game/STALKER-X/Camera' not found`, fetch the submodules:

```
$ git submodule update --init --recursive
```

To update later, pull the submodules along with everything else:

```
$ git pull --recurse-submodules
$ git submodule update --init --recursive
```

NOTE: the "Download ZIP" archive from GitHub does not include the submodules, so the game will not run from it. Clone the repository as above, or get a [release build](https://github.com/Jigoku/boxclip/releases).

#### Run the game/engine
Install [LÖVE](https://love2d.org/) 11 (11.1 or newer), then from the repository root:

```
$ ./run.sh          # Linux / macOS (same as: cd src && love .)
> run.bat           # Windows, with LÖVE installed in C:\Program Files\LOVE
```

Options: `-f` fullscreen, `-m` mute, `-c` open the console.

To build a `.love` file, which runs anywhere LÖVE is installed:

```
$ make                 # dist/boxclip-<version>.love
$ make win32 win64     # standalone Windows builds (downloads LÖVE, needs wget)
```

[![2](screenshots/2.jpg)](screenshots/2.jpg)

### Features
* game mode
* editor mode
* fully customizable world
* [STALKER-X](https://github.com/SSYGEN/STALKER-X) (camera module)
* simple AABB collisions
* gravity / velocity
* moving platforms
* player powerups
* destroyable crate pickups
* springs / bumpers
* traps / enemies
* unlimited map size restrictions
* map states

Visit the [Wiki](https://github.com/Jigoku/boxclip/wiki) for help with game controls and editor tips.


### Downloads
You can get the latest release builds from [here](https://github.com/Jigoku/boxclip/releases).

### Using the editor
(click the image to play) 
[![youtube](https://user-images.githubusercontent.com/1535179/37005890-ac2257a2-20cd-11e8-9cbe-47d57f738b1f.png)](https://www.youtube.com/watch?v=WS5fl4KJfOY)

### Note
Please note this is alpha software, there is no stable release yet. Currently the plans are to have a box collision based world with a map editor, and simple path-based enemies. This may change at any time! 

[![3](screenshots/3.jpg)](screenshots/3.jpg)


