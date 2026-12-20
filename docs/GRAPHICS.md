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
| Lens colour separation | Off | Off | ≤ 0.75 px horizontally | ≤ 0.75 px horizontally |

Forward+ uses FSR for the two reduced scales. The default is temporal
anti-aliasing. Low and Medium also offer SMAA. High and Ultra use SDFGI
on supported hardware. Software Vulkan adapters skip SDFGI in town to
reduce memory use. Compatibility uses distance fog and bilinear scaling.
It cannot use the Forward+ volumetric and screen-space effects. A wire
thinner than a pixel widens as its opacity drops, so cables remain
continuous on a long sightline without temporal filtering.

## Room reflections

Both worlds use seven reflection probes. Godot reserves space for the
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
  shadows cool and the sodium lights warm. High and Ultra limit colour
  separation towards the corners to keep shop lettering legible.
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
