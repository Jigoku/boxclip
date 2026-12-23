# Boxclip

[![Checks](https://github.com/Jigoku/boxclip/actions/workflows/checks.yml/badge.svg)](https://github.com/Jigoku/boxclip/actions/workflows/checks.yml)
[![Code: zlib](https://img.shields.io/badge/code-zlib-blue)](LICENSE.md)
[![Content: CC BY-SA 4.0](https://img.shields.io/badge/content-CC%20BY--SA%204.0-lightgrey)](docs/all-licenses.txt)
[![LÖVE 11.x](https://img.shields.io/badge/L%C3%96VE-11.x-E74A99?logo=love&logoColor=white)](https://love2d.org)
[![Status: alpha](https://img.shields.io/badge/status-alpha-orange)](#)
[![Last commit](https://img.shields.io/github/last-commit/Jigoku/boxclip)](https://github.com/Jigoku/boxclip/commits/master)
[![Issues](https://img.shields.io/github/issues/Jigoku/boxclip)](https://github.com/Jigoku/boxclip/issues)
[![Stars](https://img.shields.io/github/stars/Jigoku/boxclip?style=social)](https://github.com/Jigoku/boxclip/stargazers)

A 2D platformer engine with a built-in map editor, made with [LÖVE](https://love2d.org/). Build a level by placing platforms, enemies and pickups straight into the world, then play it.

[![Join the Discord](https://img.shields.io/badge/Discord-Join%20the%20server-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/NsgTefxW8d)

> **Alpha software:** there is no stable release yet, and anything may change.

<p>
<a href="screenshots/1.jpg"><img src="screenshots/1.jpg" alt="Boxclip" width="32%"></a>
<a href="screenshots/2.jpg"><img src="screenshots/2.jpg" alt="Shaping a slope in the editor" width="32%"></a>
<a href="screenshots/3.jpg"><img src="screenshots/3.jpg" alt="The entity browser" width="32%"></a>
</p>

## Quick start

1. **Install [LÖVE](https://love2d.org/) 11.5.**

2. **Clone the repository with its submodules.** The engine uses [HC](https://github.com/vrld/HC) for collisions and [STALKER-X](https://github.com/SSYGEN/STALKER-X) for the camera. These are git submodules, so `--recursive` is needed:

   ```sh
   git clone --recursive https://github.com/Jigoku/boxclip.git
   cd boxclip
   ```

3. **Run it:**

   ```sh
   ./run.sh      # Linux / macOS
   run.bat       # Windows (finds LÖVE on PATH or in Program Files)
   ```

   Add `-f` for fullscreen, `-m` to mute, or `-c` to open the console; `./run.sh -h` lists every option.

Only want to play? Get a [release build](https://github.com/Jigoku/boxclip/releases) instead.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | `A` / `D` | D-pad |
| Look up / down (standing still) | `W` / `S` | D-pad |
| Jump | `Space` | `A` |
| Drop through a platform | `S` + `Space` | Down + `A` |
| Slide | `Left Shift` | `X` |
| Pause | `P` | Start |
| Back to title | `Esc` | |
| Console | `` ` `` | |
| Mute | `F8` | |
| Fullscreen | `F5` | |
| Screenshot | `F12` | |

**Editor:** choose *Edit Map* on the title screen, or *New Map* to start from an empty one. Press `E` to browse the entities to place, by kind, `H` for the full list of editor keys, `F1` to switch between editing and playing, `F2` for the map settings (title, description, theme, background, music and colours), and `F3` to save the map under a name you choose.

See the [Wiki](https://github.com/Jigoku/boxclip/wiki) for more help with the game and editor.

## Features

- Game and editor modes
- Fully customisable worlds, with no limit on map size
- Moving platforms, springs and bumpers
- Enemies and traps
- Power-ups and breakable crates
- Simple box (AABB) collisions, with gravity and velocity
- Smooth camera ([STALKER-X](https://github.com/SSYGEN/STALKER-X))

### The editor in action

Click the image to watch on YouTube:

[![Using the editor](https://user-images.githubusercontent.com/1535179/37005890-ac2257a2-20cd-11e8-9cbe-47d57f738b1f.png)](https://www.youtube.com/watch?v=WS5fl4KJfOY)

## Troubleshooting

**`module 'game/STALKER-X/Camera' not found`**: the submodules are missing, usually because the repository was cloned without `--recursive`. Fetch them with:

```sh
git submodule update --init --recursive
```

**GitHub's "Download ZIP" doesn't run:** the archive leaves out the submodules. Clone the repository as shown above, or get a [release build](https://github.com/Jigoku/boxclip/releases).

**Updating:** pull the submodules along with everything else:

```sh
git pull --recurse-submodules
git submodule update --init --recursive
```

## Building

```sh
make               # dist/boxclip-<version>.love: runs anywhere LÖVE is installed
make win32 win64   # standalone Windows builds (downloads LÖVE, needs wget)
make clean         # remove dist/
```

## License

- **Code** (Lua source, scripts and build files): [zlib license](LICENSE.md).
- **Content** (maps, graphics, sounds, music, fonts): each asset's own licence, listed in [docs/all-licenses.txt](docs/all-licenses.txt); content with no stated licence is under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
- **Name**: the Boxclip name and logo are not covered by either licence; see [LICENSE.md](LICENSE.md).

Boxclip was licensed under the GNU GPL v3 up to and including 0.3.1; code from those releases stays under GPLv3.
