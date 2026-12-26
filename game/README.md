# House Interior Test (Godot 4.7.2)

A third-person walkthrough of `projects/01-house-interior`.

![Hallway in Godot](screenshots/hallway_high.png)

## Run

Open `game/` in Godot 4.7.2, or run the Windows build in `build/`
(`HouseInterior.exe` needs `HouseInterior.pck` beside it).

| Key | Action |
| --- | --- |
| W A S D | Move |
| Shift / Space | Run / jump; Space at a ledge up to chest height climbs onto it. Steps and kerbs are walked up |
| Mouse | Look (Esc frees the pointer, click recaptures) |
| V | First person / over the shoulder |
| E or gamepad X | Use a door or switch, talk to somebody, get into the red car at number 14's gate, inspect a marked shelf object, or put it back |
| Drag or arrows, wheel or +/− | Turn and zoom an inspected object. Esc also puts it back. |
| Right stick, bumpers, B | Turn, zoom and return an object on a gamepad. |
| F | Flashlight |
| Right / left mouse | Aim / fire (only once the character is installed, see below) |
| In the car | W S gas and brake, A D steer, Space handbrake, H horn, L lamps, V view, E get out ([more](../docs/TOWNSFOLK.md#the-players-own-car)) |
| F1 | Cycle graphics quality through Low, Medium, High and Ultra (remembered) |
| F3 | FPS counter |
| F5 | The next weather |
| F11 / Alt+Enter | Fullscreen or a window (remembered; Esc > Settings > Display also offers exclusive fullscreen). The game starts fullscreen the first time |

## How it is put together

`scripts/main.gd` instantiates `assets/house/house.glb` and sets everything
up in code, so a fresh export from Blender needs no hand edits:

- **Collision**: trimesh collision for walls, floors and furniture. The stair
  steps get none; the player walks the convex ramp the importer builds from
  `stairs_ramp-convcolonly`. Decals, curtains, rugs, cables and loose clutter
  are left out.
- **Doors**: every door keeps its hinge pivot and swings by the
  `opens_degrees` the model carries.
- **Player** uses `scripts/player.gd` for a capsule on a spring-arm camera.
  [The millworker](../projects/03-character/README.md) uses
  `assets/character/millworker.glb` with the existing Mixamo clips.
  `scripts/character.gd` blends idle, walk and run by speed, layers aim
  and fire on the upper body, and handles takeoff, air and landing.
  The rifle moves between the right hand and a sling on the upper spine.
  Use `--stock-worker` to see the earlier FBX mesh. Without a rigged
  model and an idle clip the game falls back to the capsule.
  - Walk 1.6 m/s, run 4.2 m/s. The clips are played faster to match
    (`tools/anim_measure.gd` measured them at 1.17 and 3.28 m/s), so the
    feet do not skate.
  - The mouse orbits the camera, not the body, and movement is relative to
    the camera (W+A goes forward-left of the view), as in a third-person
    action game. Not aiming, the body turns to face the way it walks.
    Aiming, it faces the camera. Scripts that move the player call
    `player.face(yaw)`, which resets the body and the camera together.
  - **First person** (V): the camera rides with the rifle's sight, the
    head is hidden (`scripts/aim_pose.gd` collapses the head bone), the
    body turns with the camera at once, and a dot marks the middle of the
    screen. At the ready the rifle sits low on the right; aiming (right
    mouse) the eye goes 8.5 cm behind the reticle and the view closes from
    75 to 58 degrees. The sight's two lenses are opaque in the rifle's one
    material, so their triangles are taken out when the rifle loads and the
    reticle dot hangs in the open hood.
  - `scripts/aim_pose.gd` also points the rifle where the camera looks,
    aiming in either view and always in first person: it measures the
    muzzle every frame and turns the spine (a third per bone) onto the line
    of sight, so the walk's swinging hips and the aim clip's bladed stance
    do not throw it off.
  - `--world=town --town-selftest` checks this: W with the camera turned a
    quarter turn walks the camera's way, W+A goes 45 degrees left of the
    view, and aiming turns the body onto the camera. `--selftest` checks
    that the camera's spring arm pulls in against the hall walls.
  - The jump uses only the airborne part of its clip.
  - Aimed strafing is ready for three more clips: put Mixamo's Rifle Strafe
    Left, Rifle Strafe Right and Rifle Walk Backward (Without Skin, In
    Place) in `assets/character/` as `strafe_left.fbx`, `strafe_right.fbx`
    and `walk_back.fbx`. With all three, aiming blends the legs in a 2D
    blend space by the direction of travel (lower body only); without them
    the legs play the forward walk as before. Then run
    `tools/anim_measure.gd` and put the speeds it prints into
    `STRAFE_CLIP_SPEED` and `BACK_CLIP_SPEED` in `character.gd`.
  - The rifle's place in the hand comes from the aim pose
    (`tools/rifle_fit.gd`), measured in `rifle.glb`'s own space: rifle.py's
    gun space moved by (0, 0.058, 0.080). The grip points were in gun space
    before, which put the right fist 8 cm behind the pistol grip.
  - `scripts/left_hand_grip.gd`, a `SkeletonModifier3D` after the
    AnimationTree, puts the left palm on the fore grip (an analytic two-bone
    IK that keeps the clip's elbow), turns the hand onto it and closes the
    fingers round it. Full weight aiming, standing and walking; it lets go
    on the way to a run, where the clip carries the rifle one-handed.
    `character_check.gd` prints how far the palm is from its point.
  - `tools/character_check.gd` and `tools/town_player_shot.gd` take
    pictures of the character for checking.
- **Lighting**: a cool moon, warm lamps, a scripted failing-bulb flicker on
  `light_hall_flicker`, and a television glow added as a light.
- **Environment**: plain night fog for a sky, cool ambient light, AgX tone
  mapping. `scripts/world.gd` thickens and pales the Low preset's fog when
  the camera is outdoors (`HouseLights.apply_low_fog`).
- **Exterior**: the clapboard is modelled, one leaning board per course
  (`clapboard_*`). The boards cast no shadows and the roof casts
  double-sided ones; both are set in `scripts/house_lights.gd`.

## Graphics settings

| Tier | Target | House / Town render scale | Indirect light and fog | Shadows and filtering |
| --- | --- | --- | --- | --- |
| Low | Integrated graphics and software rendering | 77% / 58% | Distance fog, no SDFGI, SSR or SSIL | 2048 positional atlas, no town street shadows, 4x anisotropy |
| Medium | Integrated graphics with headroom or an entry-level discrete GPU | 86% / 72% | Distance fog and Low's lighting path | One nearby town street light casts shadows, 8x anisotropy |
| High | Discrete GPU | 100% / 100% | Volumetric fog, SDFGI, SSR, SSIL | 4096 positional and directional atlases, up to three nearby town street shadows, 16x anisotropy |
| Ultra | Discrete GPU with frame time and VRAM headroom | 100% / 100% | High effects with a 128 × 128 fog grid | High's street-light budget, 8192 directional atlas and 4x MSAA |

All tiers keep the authored normal maps, decals, mipmaps, reflection probes,
exposure and time-of-day choices. Forward+ uses FSR on Low and Medium, with
TAA by default and SMAA available through `-- --aa=smaa` or the saved
`[graphics] edges` value. High uses TAA with 2x MSAA, and Ultra uses TAA with
4x MSAA.

On Compatibility all four tiers use distance fog. Low and Medium use
bilinear upscaling. High and Ultra render at native resolution with 16x
filtering. Ultra adds 2x MSAA. The number of nearby street lamps casting
shadows rises from zero to one, two and three as the tier increases.
Compatibility keeps the fine overhead lines visible by widening their
coverage at a distance. Forward+ uses temporal filtering. The software
Vulkan Town path skips SDFGI on CPU adapters to limit shared RAM use.

Choose a tier in Settings, the F4 World menu or the F10 developer menu.
Use `-- --quality=low`, `medium`, `high` or `ultra` to override it for a
run. For a slower machine, start with Low, then try
`--rendering-method gl_compatibility` if needed.

TAA is what keeps things thinner than a pixel steady: twig cards, power
lines, picket tops, glints on the wet road. SMAA only softens edges.

**Smooth motion.** Physics runs at 60 Hz and the screen is drawn between
the steps (`physics/common/physics_interpolation` in `project.godot`), so
walking looks even at any frame rate; without it, at 37 FPS the camera
moved 2.7 cm on one frame and 5.3 cm on the next. The camera pivot (and,
in first person, the body) is not interpolated itself, so the mouse turns
the view at once. Doors swing in physics steps; the free camera and the
falling leaves follow the drawn camera every frame.
`tools/smooth_check.gd` measures it (`SMOOTH` lines).

## Baked lighting

`world.tscn` holds the house, a `LightmapGI` node, a reflection probe for
each room (hall, living room, kitchen, landing, bedroom, bathroom, utility
cupboard) and four
dim fill lights (`FillLiving`, `FillKitchen`, `FillBedroom`, `FillBathroom`).
The model imports with lightmap UVs (`light_baking` set to static
lightmaps), and `scripts/world.gd` is a tool script that configures the
lights in the editor exactly as the game does.

**The lightmaps are not baked yet.** Godot only bakes from the editor, on a
machine with a GPU: there is no script or command-line bake. Until it is
done, indirect light indoors comes from the probes and fill lights (both
presets) and SDFGI (High only).

### Baking, step by step

1. Open the `game/` folder in the Godot 4.7.2 editor and wait for the import
   bar at the bottom to finish.
2. In the FileSystem dock double-click `world.tscn`.
3. In the Scene dock click the `LightmapGI` node.
4. In the toolbar above the 3D view press **Bake Lightmaps**. If it asks
   where to save, keep the suggested `res://world.lmbake`.
5. Wait for the progress bar. Do not switch scenes while it runs.
6. Press Ctrl+S to save `world.tscn` (it now points at the bake).
7. Run the game with F5 and walk the house on both presets (F1).

What is already set for you, so nothing needs changing first:

| Setting | Value | Why |
| --- | --- | --- |
| Quality | Medium | a balance; see below if it is slow |
| Bounces | 3 | enough for moonlight to reach the back of a room |
| Max texture size | 4096 | keeps the result small |
| Interior | on | the house is closed, so the sky adds nothing indoors |
| Environment | custom colour, the night ambient | `main.gd` makes its sky at run time, where the baker cannot see it |
| Probes | subdivision 8 | lights the player and the doors, which move |
| Moon and lamps | bake mode Dynamic | their direct light and shadows stay live; only the bounce is baked |
| Flickering hall light, television | not baked | they change |
| Doors | dynamic, lit by the probes | they move |
| Decals, glass, lampshades | left out | they have no lightmap |

Once a bake exists, `world.gd` switches the two fill lights off by itself:
the lightmap does their job.

### What to commit afterwards

```bash
git add game/world.tscn game/world.lmbake game/world.lmbake.import game/world.exr game/world.exr.import
git commit -m "Bake the house lightmaps"
```

Godot writes either a single `world.lmbake` or that plus `world.exr`
textures, depending on the bake; add whichever of those files exist. Both
kinds are stored in Git LFS. Then rebuild the Windows export so the `.pck`
contains the bake.

### If the bake is too slow (Intel UHD 620)

The baker runs on the GPU, and on integrated graphics it can take a very
long time or run out of memory. In order of how much each helps:

1. Select `LightmapGI` and set **Quality** to **Low**.
2. Set **Texel Scale** to `0.5` (a quarter of the pixels to compute).
3. Set **Bounces** to `2` and **Max Texture Size** to `2048`.
4. Turn **Use Denoiser** off, then on again for the final bake only.
5. If it still fails, bake on any PC with a dedicated GPU: the bake is saved
   in the files above and works on every machine afterwards.

To undo a bake, select `LightmapGI`, clear its **Light Data** property in
the Inspector and save the scene.

The flashlight is a `SpotLight3D` on the player camera, off by default;
`F` toggles it.

## Checks

After copying a new `house.glb` into `assets/house/`, import it, apply the
texture rules (`tools/texture_policy.py`: VRAM compression, mipmaps and a
size cap per texture; `--clean` also deletes textures the model no longer
uses) and import again:

```bash
godot --headless --path game --import
python3 game/tools/texture_policy.py --clean
godot --headless --path game --import
```

```bash
godot --headless --path game -- --selftest            # floor, stairs, front door
godot --path game -- --shots --quality=high           # screenshots from the hero cameras
godot --headless --path game --export-release "Windows Desktop" build/HouseInterior.exe
```

## Chernobyl town and lighting presets (town-v1)

Added on the `town-v1` branch. Everything above still works as before.

### Time of day and weather

![All eight looks on Low: front door, junction, living room](screenshots/time_weather/sheet_all.jpg)

Six times (03:00, 06:00, 10:00, 13:00, 17:00, 20:00) by four weathers
(Sunny, Normal, Hazy, Foggy): twenty-four looks. Sunny and Foggy are `LightingPreset`
resources in `presets/` (`0300_clear.tres` ... `2000_foggy.tres`); Normal and
Hazy are made from the two at load: Normal has more cloud, some haze, a softer sun;
Hazy is a white overcast with a milky haze. The sun stands where it really
would in late October at 42° north, and follows its real path while the
clock runs. **`docs/TIME_WEATHER.md`**
describes each one, the sun and moon angles, which lights are on, and how
to tune them. `0300_foggy` is the old Night, exactly; the old Foggy
Overcast Day, Dusk and Clear Day are now `1000_foggy`, `1700_foggy` and
`1000_clear`.

`scripts/lighting_presets.gd` applies the look on top of what `main.gd`
sets up, cross-fades over 4 seconds when it changes, and can run a clock
(one game hour in two real minutes). `main.gd`'s three hooks are unchanged.

| Key | Action |
| --- | --- |
| F2 | Next time of day |
| F4 | World menu: time, weather, FREEZE TIME, brightness, graphics quality |
| F6 | Free camera (noclip) for screenshots and film framing; F6 again returns to the player |

Time, weather, frozen and brightness are saved under `[lighting]` in the
build's settings file; `[graphics] quality` is unchanged. Brightness
multiplies the look's exposure, so 100 % is the look as authored.

Command line: `--preset=1000_clear` (or `--time=10 --weather=clear`),
`--clock`, `--brightness=1.2`, `--preset-check` (applies 03:00 Foggy over
the original setup and lists any value that changed: 64 values, all
identical, on High and Low), `--look-selftest` (fades through all twenty-four, checks the sun and Normal,
runs the clock, toggles the camera and the menu), and `--preset-shots
[--quality=low] [--views=...] [--presets=...]`. `--env=prop:value,...`
overrides Environment properties for experiments.

**SDFGI sky light.** On High, SDFGI adds the background colour as light
wherever it sees the sky. Indoors that is right; outdoors it floods the
yard (the porch row of the Night column shows it: that is the original
game's look, kept on purpose). Every look but 03:00 Foggy turns
`sdfgi_read_sky_light` off; 03:00 Foggy keeps it on to stay identical. The town
world turns it off for every preset, because there the player is outdoors.

### Presets and baked lightmaps

`world.tscn` keeps its `LightmapGI` node; the lightmaps are still to be
baked in the editor. The presets are built to work with that bake:

- The moon/sun stays **dynamic** (`BAKE_DYNAMIC`): its direct light and
  shadows are computed live, and only its bounce goes into the lightmap.
  That is why a preset can change its colour, energy and angle at run time.
- The **trade-off**: the baked bounce light is fixed at whatever preset was
  active in the editor when you baked (Night, with the tool script in
  `world.gd`). Under Foggy Day or Dusk the direct light is right, but the
  bounce in the lightmap is still Night's cool, dim bounce. Ambient, probe
  ambient, fog and exposure come from the preset and cover most of the
  difference, and on High SDFGI adds live bounce on top. Baking one
  lightmap per preset would fix it fully, at the cost of three times the
  lightmap memory and a swap on every preset change; it is not done here.
- Lamps that flicker are `BAKE_DISABLED` and stay fully live, as before.

### The town world

![Junction on High, Night](screenshots/town/junction_night_high.png)

The [town](../docs/TOWN.md) includes Ashgrove Street, Mill Road, the
West End, the goods yard and the mill interior. Use the
[walking map](../docs/bigger-world/walk.svg) to plan a loop from the
starting hall back to the original junction.

```bash
godot --path game -- --world=town                     # play the town from the editor build
build_town/Chernobyl.exe                            # the town export (needs Chernobyl.pck beside it)
```

The front and screen doors at 14 stay open. Use **E** at the other
nine porches. Each has a furnished five-room ground floor. Look for a
switch beside the entrance to each room, or turn towards the marked
objects on the hall shelf. Manual light settings last for the session.

- `scripts/town.gd` replaces the duplicate street and yard meshes,
  sets up the lamps, builds collision and groups repeated objects
  into MultiMesh chunks. Ramps follow curbs and stairs. The woods,
  cut banks, walls, fences, tree trunks and buildings set the boundaries.
- `scripts/homes/town_homes.gd` reads the door and window positions
  exported by Blender. It prepares nearby rooms, frees distant floors
  and shares a library of furniture. Each address seeds the layout
  and finishes.
- `scripts/world/world_pass.gd` places street details, weathering,
  planting and mill yard lamps. The lighting presets control the timing
  of streetlights and lit windows. Quality controls shadow budgets,
  detail ranges, fog and the scale at which the town is drawn.

The export preset **Chernobyl Town** sets the feature tag `town`, which
makes the town the default world in that build only. `build_town/` holds a
`.gdignore`, so neither preset packs the other's build.

#### Presets outdoors

Every preset has an **Outdoors (town world only)** group: key light energy,
how much the key light and the street lights light the fog, fog density,
ambient and exposure. `world_town.tscn` is in the group `outdoor_world`, and
`LightingPresets` then reads those values instead of the indoor ones and
stops SDFGI from reading sky light. The house world never reads them, so
Night there is still exactly the original. Night's indoor fog values light
the whole street's fog at once (the moon alone turned it white), which is
why the town needs its own.

#### Baking lightmaps for the town

`world_town.tscn` has its own `LightmapGI` node, not baked yet (Godot bakes
only from the editor). `assets/town/town.gltf` imports with lightmap UVs
(`meshes/light_baking=2`, texel size 0.25 m). To bake:

1. Open `world_town.tscn`. `town.gd` is a tool script: in the editor it
   hides the replaced house pieces and gives the lights their game settings.
2. Select `LightmapGI` and press **Bake Lightmaps**. It is set to medium
   quality, 3 bounces, an 8192 atlas limit and a custom environment colour
   equal to the night fog colour, so the bake does not need a
   `WorldEnvironment` in the scene.
3. Commit the `.lmbake` file and the textures it writes.

The moon and the street lights are `BAKE_DYNAMIC`: direct light and shadows
stay live (so the presets can change them) and only their bounce is baked.
The flickering lamp is `BAKE_DISABLED`. The `MultiMesh` props are dynamic
and take their light from the lightmap's probes. `world.tscn`'s bake is
separate: bake both scenes if you use both.

#### Performance

For current matched measurements see the
[branch changelog](../docs/CHANGELOG_BIGGER_WORLD.md).
The figures below describe an earlier build, measured on the Low target itself, an Intel HD Graphics 620 (i5-7300U),
1600x900, with `-- --world=town --town-perf`:

| View | Low (58 % scale) | High | Draw calls (Low) | Triangles drawn (Low) |
| --- | --- | --- | --- | --- |
| Front door, looking out | 35 FPS | 2 FPS | 655 | 238 k |
| Junction | 44 FPS | 4 FPS | 483 | 210 k |
| Mill Road | 50 FPS | 5 FPS | 379 | 197 k |

These are after the second detail pass (car interiors, window interiors and
lit rooms, hero facades, single leaves, the gas station, the mill). Through
the passes the same views ran at 32 / 45 / 52, then 36 / 45 / 52, now
35 / 44 / 50 FPS, while draw calls doubled and triangles rose by a quarter:
this GPU is bound by pixels, and the added detail is small on screen, fades
with distance and is instanced where it repeats.

Draw calls and triangles include the shadow passes. The town model is about
209,000 triangles in 372 objects (84 unique meshes); with the house hidden
the main pass is 117 draw calls and 83,000 triangles.

That GPU is limited by pixels, not triangles: an empty scene runs at 70 FPS
and the house alone, from its own front door, at 23. So on Low the town:

- gives the street lights no shadows and a 16 m reach (the moon keeps its shadow),
- uses the cheapest soft-shadow filter,
- renders at 58 % scale with FSR instead of `main.gd`'s 77 % (`LOW_SCALE` in
  `town.gd`; `--scale=0.77` overrides it for a run),
- keeps the town's textures VRAM-compressed (texture memory 1.1 GB, down
  from 2.1 GB uncompressed; most of what is left is the house).

Dynamic resolution was tried first and dropped: changing the render scale
every half second hung the Intel driver after a few dozen changes.

High is not meant for that machine (2 to 6 FPS there); it needs a discrete GPU.

![Low: Night, Foggy Overcast Day, Dusk](screenshots/town/contact_sheet_low.jpg)
![High: Night, Foggy Overcast Day, Dusk](screenshots/town/contact_sheet_high.jpg)

#### Night fog on Low

Low has no volumetric fog. Outdoors at night it uses the distance fog from
Night's **Outdoors** group, a blue-grey that hides houses by about 30 m, and
`town.gd` draws a soft additive halo round each street light
(`outdoor_street_halo_low` sets its strength per preset). Colours in the
`.tres` files are sRGB, as everywhere in Godot: a fog colour of 0.1 is nearly
black on screen.

![Low after the detail pass: Night and Foggy Overcast Day](screenshots/town/detail_pass_low.jpg)

#### The mill on Low

The mill is 70 to 110 m away. High's volumetric fog leaves a faint shape of
it by itself; Low's distance fog would erase it, so in thick fog on Low
`town.gd` draws it unshaded and unfogged, a few percent darker than the fog
colour. In Clear Day it is drawn with its real materials.

#### Town checks

See the [walking map](../docs/bigger-world/walk.svg) and
[world audit](../docs/WORLD_AUDIT.md) for the new streets and doors.
The additional checks can also run individually with
`scripts/game-selftests.sh worker district homes`. They exercise the
playable skeleton, both routes to the mill, six rear gates, two ways up
the freight pallets and all nine new house interiors. The home test
also turns back partway through loading, then approaches again. Use the
[windowed light test](../docs/GRAPHICS.md#light-across-a-partition)
to measure whether a lamp changes the other side of a solid partition.

```bash
godot --headless --path game -- --world=town --town-selftest     # front door to the road, curbs, a porch, both ends
godot --headless --path game -- --world=town --stability-selftest  # every walkable spot (town, house, mill, wing), walks, props, wood trees on the ground, leaks, script errors (~6 min)
godot --headless --path game -- --world=town --door-selftest     # every door swung through a player in its way, then opened and shut fully
godot --headless --path game -- --world=town --prop-selftest     # the player runs into every loose prop: none sinks, tunnels, lifts them or rolls for ever
godot --headless --path game -- --world=town --camera-selftest   # the shoulder camera never in or past a wall: house, mill, wing (~10 min)
godot --headless --path game -- --world=town --jump-selftest     # running jumps everywhere (house, mill, wing, town) come back down
godot --headless --path game -- --world=town --switch-selftest   # 300 fast random flips of time, weather, quality, menus, free camera; comes back whole
godot --path game -- --world=town --town-perf --quality=low      # FPS, draw calls, triangles
godot --path game -- --world=town --preset-shots --views=front_door,junction,side_street --out=res://screenshots/town
godot --headless --path game --export-release "Chernobyl Town" build_town/Chernobyl.exe
```

To run them all one after another, with a PASS/FAIL table at the end and
each test's output kept in `.scratch/selftests/`:

```bash
scripts/game-selftests.sh               # the regular set, including worker, district and homes
scripts/game-selftests.sh mill feel     # only these (--list shows the names)
scripts/game-selftests.sh --all         # also camera and jump, 30+ minutes each
```

It exits non-zero if any test fails, and runs one Godot at a time (they take
several gigabytes each).

Every self-test (any `--...-selftest`) also counts the engine and script
errors raised from the first frame to quit (`ErrorCatcher` in
`scripts/error_catcher.gd`; warnings are not counted) and ends with
`TEST no engine or script errors from start to quit (N): PASS`. A test
that does what it should but logs an error still fails.

After importing new town textures headless, run
`python projects/03-town/godot_imports.py` and import again, so they are
VRAM-compressed.

## Chernobyl Day (free-roam build)

The export preset **Chernobyl Day** sets the feature tags `town` and
`dayroam`. `scripts/build_flavor.gd` reads them and gives that build its
defaults; the other two presets are unchanged.

| | Windows Desktop | Chernobyl Town | Chernobyl Day |
| --- | --- | --- | --- |
| World | the house alone | the town | the town |
| Player starts | inside the front door | inside the front door | inside the front door |
| Look on first start | 03:00 Foggy | 03:00 Foggy | 10:00 Clear |
| Quality on first start | High | High | Low |
| Settings file | `user://settings.cfg` | `user://settings.cfg` | `user://settings_day.cfg` |

They are first-start defaults only. F1 (quality), F2 (look) and F4 (settings
panel) work as in the other builds, and what the player picks is saved. The
day build keeps its own settings file so a Night or High saved by an older
build cannot override its first start.

```bash
godot --path game -- --flavor=day                                  # the day build's defaults, from source
godot --headless --path game -- --flavor=day --town-selftest
godot --headless --path game --export-release "Chernobyl Day" build/day/ChernobylDay.exe
godot --headless --main-pack game/build/day/ChernobylDay.pck -- --selftest         # tests on the export
godot --headless --main-pack game/build/day/ChernobylDay.pck -- --town-selftest
godot --headless --main-pack game/build/day/ChernobylDay.pck -- --world=house --preset-check
```

`--preset-check` compares Night with the house world's own values, so on
this build it needs `--world=house`; in the town world the presets use their
outdoor values and the check lists those differences.

### Builds are not committed

`game/build/` and `game/build_town/` are in `.gitignore`. A build is
published as a GitHub Release on this repository (tag such as
`v0.1-dayroam`) with the `.exe` and the `.pck` as release assets; the `.pck`
must sit beside the `.exe`. The two `HouseInterior` files already tracked in
`build/` are from before this rule and are out of date.

## Town clutter culling

`town.gd` instances the town's repeated meshes as MultiMeshes. The yard and
verge clutter (`CHUNKED_FADE`: grass, weeds, shrubs, leaf piles, drums) is
split into 16 m chunks, each culled past its distance (42 to 55 m on High,
0.6 of that on Low). They are culled, not faded: a fading MultiMesh is drawn
again in the transparent pass, which cost more than the culling saved.

## Wet ground and falling leaves

- `town.gd` `_wet_ground`: the roads, road patches, sidewalks and concrete
  are damp after rain (the art bible's "wet surfaces"): albedo times about
  0.8, roughness times 0.62 to 0.8, specular 0.42 to 0.45 (`WET`). At full
  specular the moon turned the whole of Mill Road into one white sheet;
  now it lays a wet strip down the middle and the street lights leave dim
  orange pools.
- `scripts/falling_leaves.gd`: dry leaves drifting down round the camera
  (GPU particles, the town's `leaf_sheet` atlas, 150 on High and 70 on Low).
  No wind, so they fall slowly and flutter and spin rather than blow along.
  The emitter follows the active camera; a fallen leaf stays where it fell.
