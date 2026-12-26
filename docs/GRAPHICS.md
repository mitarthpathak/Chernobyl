# Graphics and details

[GraphicsExtras](../game/scripts/graphics/graphics_extras.gd) attaches the
post-processing and small effects to each world. The
[quality settings](../game/scripts/graphics/graphics_quality.gd) select a
render scale and edge filter. The [game guide](../game/README.md) lists
the menu, command-line overrides and recommended hardware.

![Mist on the street at night, High](../game/screenshots/graphics/street_mist_high.png)

## Presets

| Setting | Low | Medium | High | Ultra |
| --- | --- | --- | --- | --- |
| House resolution | 77% | 86% | Native | Native |
| Town resolution | 58% | 72% | Native | Native |
| Anisotropic filtering | 4× | 8× | 16× | 16× |
| Forward+ street shadow limit | 0 | 1 | 3 | 3 |
| Compatibility street shadow limit | 0 | 1 | 2 | 3 |
| Forward+ MSAA | Off | Off | 2× | 4× |
| Compatibility MSAA | Off | Off | Off | 2× |
| Forward+ fog | Distance | Distance | Volumetric, 96 | Volumetric, 128 |
| Forward+ depth of field, SSR and SSIL | Off | Off | On | On |
| Texture contrast recovery | Off | Off | On | On |
| Compatibility edge filtering | Off | Off | On | On |
| Compatibility contact shading | Off | Off | On | On |
| Compatibility wet asphalt reflections | Off | Off | Weather dependent | Weather dependent |
| Forward+ SSAO resolution | Half | Half | Half | Full |
| Forward+ SSIL resolution | Off | Off | Half | Full |

Forward+ uses FSR for the two reduced scales. The default is temporal
anti-aliasing. Low and Medium also offer SMAA. High and Ultra use SDFGI
on supported hardware. Software Vulkan adapters skip SDFGI in town to
reduce memory use. Compatibility uses distance fog and bilinear scaling.
It cannot use the Forward+ volumetric and screen-space effects. A wire
thinner than a pixel widens as its opacity drops, so cables remain
continuous on a long sightline without temporal filtering.

## Contact shading

The [Compatibility shader](../game/scripts/graphics/contact_shade.gdshader)
reconstructs nearby surfaces from opaque depth. Two rings of six samples
follow the field of view and screen scale. The effect fades out between
12 and 23 metres. It runs before the glass and HUD on High and Ultra.
Layer 19 keeps it out of room reflections. Use `--no-post` for an unfiltered
Compatibility comparison. Forward+ uses Godot’s SSAO and indirect light
instead. Ultra computes both at full resolution.

## Reflections on wet paving

On Compatibility High and Ultra the [road shader](../game/scripts/world/shaders/road_reflection.gdshader)
can pick up a fence, house or car already in view. It checks a maximum of
14 points along the reflected ray, refines the first depth crossing and
fades at the screen edge. It shares the [water mask](../game/scripts/world/shaders/road_water.gdshaderinc)
with the base surface. Reflections fade as the road dries. Dry asphalt
and vertical kerbs skip the reflection pass. Views beyond the frame have
no screen data, so the underlying surface lighting remains visible there.
Forward+ High and Ultra use Godot’s native screen reflections.

## Exterior light

[TownAtmosphere](../game/scripts/graphics/town_atmosphere.gd) keeps the
horizon and distance fog the same colour. Street lamps fall off a little
faster, leaving cooler space between pools of light. Fog settles near
the ground on Compatibility and the two lighter Forward+ presets. On
entering a house the height term fades with the street fog. Forward+
also fades the sunlight scattered by distance fog. Compatibility keeps
the glow in the sky pass to avoid compiling a second version of every
surface as the player steps out. Forward+ High and Ultra use the existing fog volumes with
less emission in thick fog. The distant shadow limit recedes in mist
and at night. A clear day keeps the full 110 m on Forward+ High and
Ultra and 60 m on Compatibility. High gets a 4096 directional shadow
atlas on both renderers.

## Room reflections

Both worlds use seven reflection probes. Each camera captures the house
and its furnishings. The player's clothing can pick up the reflections
without leaving a frozen figure in the glass. A street batch stretching
into a room's bounds cannot pick up a reflection of that room.

Godot reserves space for the
whole reflection atlas once the first probe draws. The project allocates
eight cubemaps at the original resolution. The graphics test counts the
probes against that limit in the active world. Recheck both worlds if
placing more probes.

With Godot 4.7.2 on software Vulkan, closing the house prints
`7 RIDs of type "Texture" were leaked`. This also happens on the original
build. To reproduce, start `godot --path game -- --world=house --no-title`,
wait for the room to draw and quit. A minimal project containing a camera
and two reflection probes produced the same warning. No probes or GL
Compatibility gave a clean teardown. The count matches the colour buffer
and six views missing from the [4.7.2 atlas cleanup](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/rendering/renderer_rd/storage_rd/light_storage.cpp#L1558-L1578).
See [Godot issue 122461](https://github.com/godotengine/godot/issues/122461).
The project still uses reflection probes. No warnings are filtered.

## What to look for

* **The street** has fresh grain each frame, most visible in shadow,
  a soft vignette and a gentle contrast curve. The split tone keeps the
  shadows cool and the sodium lights warm. The [film pass](../game/scripts/graphics/post_fx.gdshader)
  keeps RGB aligned so lettering and wire do not show coloured fringes.
  On High and Ultra a diagonal neighbourhood restores local contrast in
  cloth and grain. On Compatibility the same samples steer the filter
  along hard edges. Forward+ keeps the temporal resolve. The HUD and
  menus are drawn after this pass. Use `--no-grain` for direct comparisons.
* **Ground mist** drifts through three volumes when volumetric fog is on.
  The [ground shader](../game/scripts/graphics/ground_mist.gdshader)
  follows the road down 4.5 cm per metre, climbs the two stair profiles
  and covers the high path. It thickens at night and in fog. Subtraction
  volumes clear 14 Ashgrove and each furnished ground floor. With distance
  fog, the camera eases into the interior setting. The open garage keeps
  some courtyard haze.
* **Indoor light** uses a separate render layer for each new home. At the
  original house, a porch shadow remains active until the lamp has faded.
  Dust catches the light in six rooms. Ten webs sit in ceiling corners.
  The television shows snow, scan lines and a rolling bar. Its level
  follows the flickering light. The breath emitter stays disabled.
* **The flashlight** has a bright centre, reflector ring, smudges and
  dim spill. In receiving the closed fire door hides the lamps beyond
  it. Start opening it to see the light from the spinning hall again.
* **Depth of field** softens the far street past about 35 m. Aiming in
  first person blurs the part of the rifle nearest the eye.

See the [world audit](WORLD_AUDIT.md) for the observed lighting faults,
[matched photographs](bigger-world/street.jpg) and the
[receiving bay](bigger-world/mill.jpg).

## Checks

```bash
godot --headless --path game -- --gfx-selftest
godot --headless --path game -- --world=town --gfx-selftest
godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 \
  -- --world=town --gfx-selftest
godot --path game -- --world=town --gfx-shots --preset=0300_foggy --quality=high \
  --out="$PWD/.scratch/gfx"
```

The self-test checks the projector, house detail, post-processing and
renderer-specific fog setup. It switches through all four tiers and
verifies the viewport settings. A headless run can check configuration.
Use a window to check the resulting image and shader compilation.

### Light across a partition

[The wall test](../game/tools/home_light_check.gd) needs GL Compatibility
and a window. It looks both ways across 15 solid partitions in the nine
new homes. Each view has three exposures. First all the room lamps are
off. Then only the lamp in the room behind the wall is on. Finally only
the lamp on the camera side is on. The script also verifies which lamps
are actually emitting light.

Run the following from the repository root. The first pass puts the
camera at 1.55 m. The second looks above cupboards, 22 cm below the
ceiling. Leave out `--out` for a numerical check without saving pictures.

```bash
for height in eye upper; do
  args=()
  if [ "$height" = upper ]; then args+=(--upper); fi
  for preset in 0300_foggy 1000_clear; do
    quality=low
    if [ "$preset" = 1000_clear ]; then quality=high; fi
    godot --path game --rendering-method gl_compatibility --rendering-driver opengl3 \
      --resolution 576x324 --audio-driver Dummy --fixed-fps 20 \
      --script res://tools/home_light_check.gd -- --world=town --no-title --no-post \
      --quality="$quality" --preset="$preset" --brightness=1.0 "${args[@]}" \
      --out="$PWD/.scratch/walls/$preset-$height" || exit 1
  done
done
```

The measurement uses the central 50% of the width and 40% of the height.
It averages the absolute change from the first image across the red,
green and blue channels. Each channel runs from 0 to 255. A light in the
next room may change the mean by at most one level. The lamp in the room
being photographed has to change it by more than five. This last check
catches an empty view or a lamp that never came on. A desk or shelf can
fill part of a low view, which is why the upper pass matters.

The test covers direct light across the sampled partitions. Light can
travel through a doorway. Window light, screen-space effects and bounced
light on other renderers need separate checks.

## Matched street cameras

The [road camera tool](../game/tools/road_views.gd) keeps the original
two weather passes when called without view options. Add `--remaster`
for the 16 survey angles at four times, five frames per angle. This
command runs the same camera code in either imported checkout. Set
`project` to the directory containing its `game/` folder.

```sh
project="$PWD"
godot --path "$project/game" --resolution 1280x720 --fixed-fps 12 \
  --rendering-method gl_compatibility --rendering-driver opengl3 \
  --script "$PWD/game/tools/road_views.gd" -- --world=town --no-title \
  --preset=1000_clear --quality=high --remaster --out="$PWD/.scratch/survey"
```

For the three low angles across the wet carriageway, append
`--views=dip,frontshop,cross --presets=0300_foggy,1000_foggy`.

For the actual over-the-shoulder and first-person cameras, the
[player tool](../game/tools/town_player_shot.gd) accepts a separate
output directory. Without it the tool writes to the project’s original
`game/screenshots` folder. Use a different folder for each build and time.

```sh
godot --path "$project/game" --resolution 1280x720 --fixed-fps 12 \
  --rendering-method gl_compatibility --rendering-driver opengl3 \
  --script "$PWD/game/tools/town_player_shot.gd" -- --world=town --no-title \
  --preset=0300_foggy --quality=high --out="$PWD/.scratch/shoulder" \
  --only=porch,street_walk,run,aim_strafe,junction,fp_aim
```
