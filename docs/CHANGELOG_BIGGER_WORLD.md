# Bigger World

**4.30× the connected outdoor area.** Every detached home has an
accessible interior. You can now reach the mill along the original
road or over the hill from the school. At the front door, the median
time to an unobstructed game view fell from 19.88 to 14.49 seconds on
repeat launches using software rendering.

[Follow-up changes](#what-to-review-in-the-follow-up) ·
[Test results](#checks-and-observations) ·
[Performance](#performance-on-the-same-machine) ·
[Run the checks](#how-to-repeat-the-checks) ·
[Hardware checks](#still-worth-checking-on-a-gaming-pc)

**Start at 14 Ashgrove.** Turn right outside the gate, pass the crashed
sedan and look for the clock on School Street. Cross the market, cut back
through the allotments and walk into a house on Garden Lane. From the
garage court climb the brick steps into the trees. The other side leads
down to the freight siding. Return through the mill gate and up Mill Road.

[Walking map](bigger-world/walk.svg) · [Floor plans](bigger-world/floors.svg) ·
[Outdoor survey](bigger-world/survey.svg) · [World audit](WORLD_AUDIT.md) ·
[Asset credits](ASSET_CREDITS.md)

![The old barrier and the walk west at 10:00, before and after](bigger-world/expansion.jpg)

This record compares the whole update with `481b68b`. The [art direction](ART_BIBLE.md) places the town in the northeastern
United States in the late 1990s. The grocer carries Cyrillic lettering,
and the domestic details include patterned rugs, enamelware and a tea service.

[PR #94](https://github.com/mitarthpathak/Chernobyl/pull/94)
brought the routes, homes, worker and object inspections into `main`.
[PR #95](https://github.com/mitarthpathak/Chernobyl/pull/95) brought in the
lighting, materials, foliage and floor finishes. The follow-up covers the
remaining changes and checks below.

## What changed

The codes point to observations in the [world audit](WORLD_AUDIT.md).
All photographs come from the game. The comparisons against the original game use the same cameras.
Where the original map had no rooms, the captions identify the time,
address or stage of the interior work.

| Area | In play | Main files | Photographs |
| --- | --- | --- | --- |
| W1–W3 | Continue west through the square, enter the workshop and greenhouse, use the six rear gates and take either route to the mill. Rock faces, fences, slopes and woods mark the limits. | [Blender streets and lots](../projects/03-town/tk/west/), [town loader](../game/scripts/town.gd), [district tests](../game/scripts/world/district_test.gd) | [Market and school](bigger-world/west-end.jpg), [Garden Lane](bigger-world/gardens.jpg), [rail and workshop](bigger-world/freight.jpg) |
| H1–H2 | **E** opens the other nine front doors. Enter a hall, kitchen, living room, bedroom and bathroom at each address. The existing house stays open. Room layouts and furnishings depend on the address and window positions. | [Hinges](../projects/03-town/tk/entry.py), [furniture and textile sources](../projects/03-town/domestic/), [rooms and lights](../game/scripts/homes/), [entry tests](../game/scripts/homes/homes_test.gd) | [Original house](bigger-world/house.jpg), [new interiors](bigger-world/interiors.jpg), [floor finishes](bigger-world/prints.jpg) |
| H3 | Use a light switch or pick up either object on the hall shelf. Drag to rotate, use the wheel to zoom and press **E** or **Esc** to put it back. The world pauses during inspection. | [Target selection](../game/scripts/homes/home_focus.gd), [inspection](../game/scripts/homes/home_inspection.gd), [rockers](../game/scripts/homes/home_rocker.gd) | [Controls and objects](bigger-world/interactions.jpg) |
| C1 | The playable civilian wears a lined work coat, flannel shirt, cap, gloves, worn jeans and boots. The fitted strap appears when the rifle goes on his back. The coat, face, hair and fingers follow the existing 65-bone skeleton. | [Blender build](../projects/03-character/README.md), [materials](../game/scripts/character_look.gd), [grip](../game/scripts/aim_pose.gd), [rig tests](../game/scripts/worker_test.gd) | [In play](bigger-world/player.jpg), [portraits](bigger-world/worker.jpg), [motion](bigger-world/pose.jpg) |
| G1–G2 | Local lamp shadows last through the fade. Cracked tarmac, wet edges, autumn leaves, overhead lines and mist follow the street. A closed fire door hides the far mill halls so the torch works in receiving. | [Lamp ranges](../game/scripts/house_lights.gd), [street detail](../game/scripts/world/), [mill](../game/scripts/mill/mill_interior.gd), [preset table](GRAPHICS.md) | [Ashgrove](bigger-world/street.jpg), [mill](bigger-world/mill.jpg) |
| P1 | Nearby floors stream room by room. Distance limits, occlusion, shared meshes, a local geometry cache and eight reflection slots keep the original seven probes available. | [Streaming](../game/scripts/homes/town_homes.gd), [geometry cache](../game/scripts/world/dressing_cache.gd), [forest floor](../game/scripts/world/wood_floor.gd), [renderer](../game/project.godot) | [Paired survey](bigger-world/survey.svg) |

## Scale and coverage

| Measure | Original | Bigger World |
| --- | ---: | ---: |
| Connected outdoor grid points at 0.5 m spacing | 13,401 | 57,566 |
| Estimated connected outdoor floor | 3,350.25 m² | 14,391.50 m² |
| Detached homes with accessible interiors | 1 of 7 | 10 of 10 |
| Loose objects | 96 | 116 |
| Town MultiMeshes | 952 | 1,454 |
| Town MultiMeshes grouped by distance | 940 | 1,442 |

Outdoor coverage increased **4.30×**. The [survey](../game/tools/town_survey.gd)
starts at the original junction, checks headroom and solid ground, and
follows connected neighbours. Interior floors and isolated scenery do
not count. With the same doors and grid, 13,390 of the original samples
still connect. The [audit](WORLD_AUDIT.md) identifies all 11 lost samples
and checks the affected approaches. At the [freight gate](bigger-world/yard.jpg)
the old wall gives way to a second approach to the mill. The connected
grid from the exported pack matches the one from the unpacked project.

The nine new homes add 45 furnished rooms and three connecting passages.
Six plans have a central hall and three have a side entrance. One
workshop bay and the greenhouse are open. The school, shopfronts, upper
floors of the new interiors and the flat over the bookshop remain scenery.

### What to review in the follow-up

* **At the door** the game starts reading the furniture and textures
  while the player is still on the pavement. The [timing samples](bigger-world/approach.csv)
  cover a slow approach. Separate checks turn back while files are being
  read, move straight to the steps and interrupt construction at room two.
* **In the hall** inspect the [wall finishes](bigger-world/finishes.jpg).
  Flaking paint stays above the panelling, kitchen tiles and skirting.
  The mint tiles use the original house normals and roughness. The paint
  and water marks use two new normals made from the existing decals.
* **At 12 Ashgrove** [switch from mouse to gamepad](bigger-world/controls.jpg).
  The door, light switch and enamel mug now show **X** when you move a
  stick. A little stick drift leaves the **E** prompt alone. The bumpers
  zoom while inspecting an object. Press **B** to put it back.
* **At 6 and 10 Garden Lane** compare the [two kitchens](bigger-world/pantry.jpg).
  A brass samovar, tea glasses, bread box and jars sit on fitted cabinets
  below the crockery. The table in the narrow aisle has moved. Both worktops
  are reachable with the player controller.
* **At the freight sign** try both a standing jump and a running catch on
  the stack of pallets. The [route check](../game/scripts/world/district_test.gd)
  requires both climbs to finish on top. The prop check measures the
  displacement of all twenty added loose objects.
* **At first launch** the [six animation imports](../game/assets/character/)
  skip six duplicate bodies. The editor shows a skeleton and an animation
  player for each motion. The [Town export](../game/export_presets.cfg)
  omits 36 copies of the body textures. The worker and the FBX fallback
  still use the originals.
* **In the renderer** seven probes share eight slots, down from 64 at the
  same face resolution. The [mill builder](../game/scripts/mill/mill_kit.gd)
  avoids 44,749 collapsed triangles and reuses typed vertex buffers.
  The discarded furniture at the woodland edge now respects the world seed.
* **In the captures** compare the [two sides of a wall](bigger-world/walls.jpg)
  with a doorway, and the [house and town interfaces](bigger-world/interface.jpg).
  Screenshot modes finish playback cleanup before exiting. The Settings
  credit remains `created by mitarthpathak`.

## Checks and observations

I started with the regular suite at `481b68b`. All 12 tests passed.
The full runs after the district, homes, worker and graphics stages
passed 15, 16, 17 and 17 tests respectively, including the longer
camera and jump sweeps. The Linux run before the controller update
passed all 17 tests and 178 checks at normal speed. With the new prompts
the first eight tests passed at normal speed, including the full walk
through the houses. The session stopped after the door test. I restarted
the full suite with the same fixed 60 steps per second as the Windows
release. **All 17 tests passed on both builds**, with 179 checks on
Linux and 180 on Windows. Loading, memory and rendering measurements
use real time. The
[test results by stage](bigger-world/selftests.csv) count each line
marked `PASS` in the last two columns. One such line can cover many
individual positions. The house test deliberately triggers fall
recovery, so its log includes a warning when the player returns to safety.

| Check | What it exercised |
| --- | --- |
| Movement | 1,684 standing positions, 176 short walks, 880 running jumps and 14 district landings. Six garden crossings in both directions. |
| Doors | All 18 hinged doors open and close when clear. The obstruction test swings them with a player in the way. The two leaves at the original front entrance stay open. |
| Camera | 11,648 house and mill views, 224 district bearings, 720 bearings in the new homes and shoulder clearance during both freight climbs. |
| Props and trees | 116 bodies settled. All 20 added loose objects moved by more than 1 cm. The run-up test reached 113 of 116, compared with 93 of 96 on the original. Three old positions still lack clear ground for the run. 3,860 trees and stumps passed the ground check. |
| Interiors | Nine entries from the street, 45 room visits, 48 circuits, 18 shelf objects and persistence after unloading. Blocked interactions, interrupted approaches, the two kitchen aisles and a return visit to every home. |
| Lighting | 120 comparisons across 15 partitions using 360 images. Four quality levels in the GL town and Vulkan house. Closing the mill fire door reduced the receiving camera from 10,750 draws to 1,394 in a separate test. |
| Worker | The rest pose and parent of each of the 65 bones matched. 977 poses covered movement and weapon handling. The palm gap rounded to 0.00 mm in the 398 engaged grip samples. |
| Input | Simulated keyboard, mouse and gamepad events covered all nine porches, the hall switches and both shelf objects at each address. Settings still shows the original credit. |

The [streaming test](../game/tools/home_load.gd) completed 51 circuits
from two starting addresses. All 459 cancelled floors and all 459 full
visits released their rooms. Both runs ended with 10,505 nodes, 2,442
resources and the original ten daylight windows.

The [audit](WORLD_AUDIT.md) explains the camera positions and individual
failures found during development. The sets under `.scratch/before` and
`.scratch/after` include 174 matched photographs per version. I also
checked all nine additional homes in six views at both times of day on
Low, and four of the homes in the same views on High. The comparison
sheets in this document are selections from the captures. The full
scratch directories and the Windows build stay outside Git.

### Import and static checks

The Godot project import completed without errors. All 25 added GDScript
files passed `gdlint`. I checked the edited capture and benchmark tools
separately. The full `gdlint game/scripts` command still exits with
1,771 findings. The original reported 1,801 style findings and a parse
failure on a variable named `set`. Renaming that variable in a temporary
copy let the linter read the rest of the original file, exposing another
37 findings. Comparing that parseable copy by file, rule and source line
identified 67 removals and no new findings. Older naming, size and line
length issues remain.

### Rebuilding the art offline

I copied 338 tracked inputs, including the base FBX and texture sources,
to an empty directory without any of the new scenes or exports.
On Linux with Blender 5.2.3,
Godot 4.7.2 and the same fonts, the worker, furniture and town generators
reproduced all 26 changed runtime and decal files byte for byte. This
includes both GLBs, the town glTF and binary, and 22 texture files.
The test caught [paths that could move between builds](WORLD_AUDIT.md#w1w3--a-street-grid-and-two-walks-home).
The lot plan now determines which way each path turns.

I opened both the shipped and regenerated Blender scenes. The worker
had 65 bones and 18 packed images. The town found all 227 image files
through relative paths. These checks compare the scene contents. Blender
can write different bytes when saving the same scene.

### Windows pack and executable

The export retains all six original body maps. I checked the packed
resources for references to the 36 duplicate copies and for meshes
embedded in the motion scenes. Both counts were zero. All **936 tracks
and 6,511 keys** survived the import change. The [rig test](../game/scripts/worker_test.gd)
checks the exported resources when run from the pack.

The packed data file went from **801.6 to 715.0 MiB** (840,570,096 to
749,744,740 bytes), a reduction of 86.6 MiB or 10.8%. The x86-64
executable is 109,268,480 bytes. I loaded the pack directly with Linux
Godot and ran the town test. I ran all 17 tests again using the Windows
executable under Wine 10 at 60 fixed steps per second. All 180 checks
passed, including the extra worker check for the packed textures.

[Eight images from the Windows build](bigger-world/windows.jpg) show the
starting street, the market, Garden Lane and the freight crane on Low.
I compared each with a capture of the unpacked project at the same
1280 × 720 camera under Linux. I repeated the export and all 17 tests
after changing the controls. The largest mean absolute difference
in RGB was 3.44 out of 255, at the starting street in fog. The range
across all eight pairs was 1.93 to 3.44. Wine could not read the monitor's SDR white
level under Xvfb. These are software-rendered captures. The display and
drivers on a Windows PC can give different results.

## Performance on the same machine

[Per-run results](bigger-world/performance.csv) · [Benchmark script](../scripts/benchmark-town.py)

I compared the original game with the new build in Godot 4.7.2 on the
same Linux x86-64 cloud host. It reported five logical CPUs, a quota of
four CPU cores, a 16 GiB memory limit and no dedicated GPU. The window
ran under Xvfb with Mesa 25.0.7 llvmpipe and GL Compatibility. These
frame rates measure software rendering. They do not predict GPU frame
rates on a gaming PC.

Each cell gives the median of six runs, followed by the minimum and
maximum where shown. I alternated the launch order between revisions.
Each **fresh** run started with an empty game data directory. For
**repeat** runs I primed each revision once and excluded that launch.
The OS file cache and driver cache remained available throughout.

| Run | Original ready (s) | New ready (s) | Original peak RSS (MiB) | New peak RSS (MiB) |
| --- | ---: | ---: | ---: | ---: |
| GL, fresh | 13.37 (12.61–13.99) | 9.96 (9.50–10.89) | 3,678 (3,663–3,695) | 3,246 (3,230–3,252) |
| GL, repeat | 7.62 (7.26–8.39) | 6.53 (6.37–7.65) | 3,550 (3,539–3,591) | 3,132 (3,103–3,150) |
| Headless, fresh | 11.76 (11.04–12.31) | 9.24 (8.59–9.66) | 1,247 (1,247–1,248) | 1,138 (1,138–1,139) |
| Headless, repeat | 6.73 (6.45–7.80) | 5.35 (5.07–6.61) | 1,145 (1,145–1,146) | 1,105 (1,105–1,106) |

Time runs from Godot startup to the `Ready` load marker, including the
world and player. GNU time recorded peak process memory across the whole
run. The headless probe stays for 120 process frames after setup.

In a window I kept the loading screen, skipped the title menu and waited
for Godot to draw the game at the original spawn. The first draw after
3D resumes can still be behind the fading progress bar. The clear draw
is the first frame with that overlay gone. Both include startup time and
use Godot's end-of-draw signal.

| Launch | Original first draw (s) | New first draw (s) | Original clear (s) | New clear (s) |
| --- | ---: | ---: | ---: | ---: |
| Fresh | 20.14 | 15.87 | 26.69 | 19.03 |
| Repeat | 14.26 | 11.85 | 19.88 | 14.49 |

After the loading screen disappears, the windowed test visits
five fixed cameras at 960 × 540 on Low, clear at 10:00. It waits 15
rendered frames after each move, then measures the next 30 with the
real clock. Aggregate FPS divides 150 frames by total measured time.
Video memory is the highest of the five Godot RenderingServer readings
per run. On llvmpipe this uses system RAM. It cannot measure dedicated VRAM.

| Run | Original FPS | New FPS | Original video (MiB) | New video (MiB) |
| --- | ---: | ---: | ---: | ---: |
| Fresh | 2.72 | 4.44 | 1,100.5 | 815.2 |
| Repeat | 2.75 | 4.56 | 1,100.5 | 815.2 |

### What happens along the route

![Software frame rates at five camera positions over six repeat launches per build](bigger-world/frame-rate.svg)

The largest gain came at the front door. Mill Road was also faster.
The junction, the view west along Ashgrove and the mill yard were a
little slower on this host. At the west camera the fence used to hide
everything beyond the sedan. The new view draws the school, square
and another length of road. All three slower views have overlapping
run ranges with the original.

The first five rows are medians on repeat launches. I rounded the
draw-call counts to the nearest whole number. The four new views come
from one separate circuit and do not affect the comparison.

| Camera | Original FPS | New FPS | Original draws | New draws |
| --- | ---: | ---: | ---: | ---: |
| 14 Ashgrove | 1.03 | 2.81 | 10,332 | 6,225 |
| Junction | 4.84 | 4.45 | 1,872 | 2,107 |
| West of Ashgrove | 6.24 | 5.48 | 698 | 1,234 |
| Mill Road | 2.94 | 4.98 | 1,536 | 1,634 |
| Mill yard | 7.55 | 7.29 | 1,288 | 1,265 |
| Market square | — | 6.65 | — | 1,443 |
| Wooded slope | — | 8.18 | — | 1,004 |
| Garden Lane | — | 4.92 | — | 2,125 |
| Freight crane | — | 16.65 | — | 370 |

### A launch with an old shader cache

A machine used to test many quality settings can accumulate more cached
shader variants than a new install. I copied the same 509 MiB `SceneShaderGLES3` folder
from the test machine into two otherwise empty game data directories.
Each revision got its own copy. I made **one additional run** of the
same five cameras per build, separate from the medians.

| Revision | Ready (s) | Clear view (s) | Peak RSS (MiB) | FPS | Godot video (MiB) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original | 15.87 | 49.05 | 7,654.5 | 2.63 | 1,100.5 |
| Bigger World | 11.59 | 34.39 | 7,535.8 | 4.10 | 815.2 |

Both processes used much more RAM in this test. The graphics memory
counter alone would have missed the difference. The repeat-launch
figures above describe one priming run at one preset. They are a poor
memory budget for a machine with a long history of shader variants.

### Recheck after the controller changes

After the cloud computer restarted I repeated the comparison with the
final game code at `f82f657` and the original at `481b68b`. I kept these
[16 new measurements](bigger-world/recheck.csv) separate from the 48
above. Both revisions ran on the same instance with the same CPU quota,
software renderer, preset and cameras. Each pair ran in both orders.
The table gives the median of the two windowed runs per revision.

| Launch | Clear view (s) | Peak RSS (MiB) | Five-view FPS |
| --- | ---: | ---: | ---: |
| Fresh, original | 27.47 | 3,669 | 2.57 |
| Fresh, Bigger World | 22.09 | 3,245 | 3.96 |
| Repeat, original | 21.74 | 3,573 | 2.59 |
| Repeat, Bigger World | 16.48 | 3,137 | 4.03 |

The same three views ran slower on repeat launches. The junction went
from 4.50 to 3.94 FPS, the view west from 5.87 to 4.91, and the mill
yard from 6.71 to 6.18. The front door and Mill Road remained faster.
Peak Godot video memory on the repeat runs fell from 1,100.6 to 815.2 MiB.

## How to repeat the checks

Start with Git LFS assets, the exact editor and matching export templates.
The [town](../projects/03-town/README.md) and [character](../projects/03-character/README.md)
guides give the Blender 5.2.3 build steps. The exported geometry and
textures are already included. To run the game, start in the repository
root and use the following commands.

```bash
git lfs pull
godot --headless --path game --import
godot --path game -- --world=town
```

For machines without a graphics card, use GL Compatibility in town and
at the mill. On the test host even a Vulkan software adapter can appear
as an available device. A software town run in Forward+ can exhaust RAM.

```bash
godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 \
  -- --world=town --quality=low --preset=1000_clear
scripts/game-selftests.sh --list
scripts/game-selftests.sh worker district homes
SELFTEST_TIMEOUT=5000 scripts/game-selftests.sh --all
gdlint game/scripts
git diff --name-only -z --diff-filter=A 481b68b -- 'game/**/*.gd' | xargs -0 gdlint
```

The regular suite runs the original twelve checks plus worker, district
and homes. `--all` adds the camera and jump sweeps. Allow time for both.
The [light check](GRAPHICS.md#checks) needs a real or virtual window.

### Matched photographs and timing

Use an imported second checkout of `481b68b` at `../old-town`. On Linux
these scripts use `flock`, GNU time, Python 3 and ImageMagick. The shell
script makes 174 side-by-side pairs in a new directory under `.scratch`.
The original game appears on the left. An optional second argument
limits the comparison to `worlds` (90 views of the house, mill and town)
or `studio` (54 views with the rifle, 18 with it slung and 12
[portraits](../game/tools/worker_portraits.gd)). The pose tools advance
each animation in 1/60-second steps and hold it while the camera moves.
I repeated the studio run on both builds. All 168 PNG files matched
their first run byte for byte on this host.

```bash
godot --headless --path ../old-town/game --import
scripts/compare-town.sh ../old-town
python3 scripts/benchmark-town.py --baseline ../old-town --runs 6 --extra
python3 scripts/benchmark-town.py --baseline ../old-town --runs 6 --fresh
godot --headless --path game --fixed-fps 60 --script res://tools/town_survey.gd \
  -- --world=town --no-title --quality=low --preset=1000_clear --out="$PWD/.scratch/survey"
```

For the cost of the first approach alone, use the following headless
probe. It reports microseconds on the main thread. Each `PREPARE` line
is one call. The first circuit starts with the selected address. The
second tests the return visit after all nine floors have been released.

```bash
godot --headless --path game --max-fps 60 --script res://tools/home_load.gd \
  -- --world=town --no-title --quality=low --preset=1000_clear --first=L2
```

To keep the player at 14 Ashgrove and move a camera between all nine
entrances for 25 circuits, use the same tool in cycle mode. Each visit
includes a cancellation, a return to the entrance, a view in each room
and a check that the floor and its lights have been released. The
`CYCLE` rows include node, object, resource and window counts.

```bash
godot --headless --path game --fixed-fps 60 --script res://tools/home_load.gd \
  -- --world=town --no-title --quality=low --preset=1000_clear --first=L2 --cycles=25
```

To photograph each entrance, hall, living room, kitchen, bedroom and
bathroom, use the same renderer for both times of day.

```bash
for preset in 1000_clear 0300_foggy; do
  godot --path game --resolution 1280x720 --fixed-fps 10 \
    --rendering-method gl_compatibility --rendering-driver opengl3 \
    --script res://tools/home_views.gd -- --world=town --no-title \
    --quality=low --preset="$preset" --frames=8 --out="$PWD/.scratch/rooms"
done
```

### Windows release

```bash
mkdir -p game/build_town
touch game/build_town/.gdignore
godot --headless --path game --export-release "Chernobyl Town" build_town/Chernobyl.exe
godot --headless --main-pack game/build_town/Chernobyl.pck -- --world=town --town-selftest
```

Keep `Chernobyl.exe` and `Chernobyl.pck` together. Both are local build
outputs and excluded from the change.

## Still worth checking on a gaming PC

* Try a native Windows launch and a long walk on a real GPU. Check dedicated
  VRAM, frame pacing, screen-space reflections and shadows on High and Ultra.
  The photographed town used Compatibility. The Vulkan preset run used the
  original house.
* Check the transition from daylight to ground fog on the hill, both
  staircases, the freight gate and the nine thresholds in Forward+. Compare
  the bedroom side of the kitchen partition while toggling a light.
* Try a physical controller at the porch, switch and shelf. In the cottage
  at 15, alternate aim, sprint and a close inspection. The automated checks
  use simulated input and sampled poses. Very close sleeve, glove and sling
  contacts can still vary between frames.
* Close a Vulkan window after the room probes have drawn. The existing
  [reflection-atlas warning](GRAPHICS.md#room-reflections) still occurs on
  the test host with Godot 4.7.2. The project keeps the probes enabled.
