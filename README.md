# Halden Ridge

**Halden Ridge** is a third-person game set in a 1990s mill town, made in
Godot 4.7 from scenes built in Blender. This repository holds the game, the
Blender projects it is built from, and the tooling that lets Claude drive
Blender from a cloud session. (It was called Blender-Fable-5.2 at first; old
links to that name still redirect here.)

![The town at night, from the player's front door](game/screenshots/town/front_door_night_high.png)

## Playing it

On Windows, double-click **`Update Game.cmd`** at the top of the repository.
It pulls the latest work, finds or downloads Godot 4.7.2, builds the game and
puts two shortcuts next to this README and on the Desktop:
**Halden Ridge (Night)** and **Halden Ridge (Day)**.

From source on any system, open `game/` in Godot 4.7.2 and press F5, or:

```bash
godot --path game -- --world=town
```

WASD moves, the mouse looks, Shift runs, V switches first and third person,
and F4 opens the World menu (time, weather, brightness, graphics). The full
list of keys and the self-tests are in [`game/README.md`](game/README.md).

## Where things are written up

| Document | What it covers |
| --- | --- |
| [`game/README.md`](game/README.md) | How the game is put together, keys, self-tests, builds |
| [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) | The look everything is checked against |
| [`docs/TOWN.md`](docs/TOWN.md) | Ashgrove Street and Mill Road: plan, coordinates, build |
| [`docs/MILL_INTERIOR.md`](docs/MILL_INTERIOR.md) | Inside the mill |
| [`docs/TIME_WEATHER.md`](docs/TIME_WEATHER.md) | The six times of day and four weathers |
| [`docs/GAME_FEEL.md`](docs/GAME_FEEL.md) | Title and pause menus, settings, sound, camera feel |
| [`docs/GRAPHICS.md`](docs/GRAPHICS.md) | Image quality and detail passes |
| [`docs/LIGHTING_AUDIT.md`](docs/LIGHTING_AUDIT.md) | Lighting checked view by view |
| [`docs/FIXES.md`](docs/FIXES.md) | Bugs found and fixed, with their checks |

## Blender tooling: what is set up

![Smoke-test render: a gold Suzanne inside a glowing ring](projects/00-hello/renders/hello.png)

- **Blender 5.2.3 LTS**, downloaded from blender.org and checksum-verified,
  running on a virtual display so it works on a machine with no screen.
- **[MCP for Blender](https://github.com/ahujasid/blender-mcp) 2.2.7**
  (`mcp-for-blender` on PyPI), registered for Claude Code in `.mcp.json` as
  the server `blender`. Its telemetry is switched off.
- **Poly Haven** asset search and import (free CC0 HDRIs, textures and
  models), on by default.
- **Cycles** rendering on the CPU.

A Claude Code cloud session on this repository loads the `blender` server from
`.mcp.json`; the server installs Blender on a fresh machine (about 30 seconds)
and starts it. If Claude Code asks whether to trust the project's `blender`
MCP server, approve it.

## Layout

```
game/             the Godot project: scenes, scripts, imported assets
docs/             design notes and write-ups (table above)
projects/         one folder per Blender project: build scripts, the .blend, renders
assets/           files shared between projects
scripts/          install, start and stop Blender; MCP entry point; CLI client
scripts/windows/  the Windows build behind Update Game.cmd
Update Game.cmd   pull, import and build the game on Windows
CLAUDE.md         how Claude works in this repository
```

`projects/00-hello` is the smoke test: one script that builds a scene, saves
it and renders the image above.

## Running Blender yourself

```bash
scripts/blender-up.sh                                # install if needed, start Blender
scripts/bmcp.py call get_addon_status                # is the bridge healthy?
scripts/bmcp.py code projects/00-hello/build.py      # build, save and render the smoke test
scripts/blender-down.sh --all                        # stop everything
```

Needs Linux x64 with `uv`, `Xvfb` and Mesa. To use Blender on your own
computer instead, run `uvx mcp-for-blender setup` there; that is the upstream
installer and it configures your local Blender and MCP clients.
