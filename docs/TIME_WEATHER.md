# Time of day and weather

Free roam has six times and four weathers (Sunny, Normal, Hazy, Foggy):
twenty-four looks. Sunny and Foggy are one `LightingPreset` file each per time in
`game/presets/` (Sunny is the `_clear` file), which can be opened in the
Godot inspector and tuned by hand. Normal and Hazy are made from those two when the
game starts (see [Weather](#weather-sunny-normal-hazy-foggy)); `game/scripts/lighting_preset.gd` documents
every field. `game/scripts/lighting_presets.gd` applies them.

![Eight original looks on Low at the front door, junction and living room](../game/screenshots/time_weather/sheet_all.jpg)

(In each pair of rows: 03:00 Clear, 03:00 Foggy, 06:00 Clear, 06:00 Foggy,
then 10:00 Clear, 10:00 Foggy, 17:00 Clear, 17:00 Foggy. The sheet was made
before 13:00 and 20:00 were added.)

## Where and when

Chernobyl is in the north-eastern United States, about 42° north. The
date is late October (sun declination about -12°), still on daylight time,
and the town lies east in its time zone: the sun is due south at about 12:15
by the clock, rises about 07:00 and sets about 17:35.
`LightingPresets.sun_angles(hours)` works the sun out from these with the
standard solar formula, and the presets' angles are its values:

| Time | Sun | What lights the scene |
| --- | --- | --- |
| 03:00 | far below the horizon | the moon, high in the south |
| 06:00 | 11° below the horizon, in the east (azimuth 97°): an hour before sunrise | the first grey-blue glow of the eastern sky |
| 10:00 | 27.5° up, in the south-east (azimuth 142°) | the sun |
| 13:00 | 35° up, just west of south (azimuth 193.5°): the highest it gets | the sun, at its whitest |
| 17:00 | 5.5° up, in the west-south-west (azimuth 248.5°): half an hour before sunset | a low orange sun |
| 20:00 | 27° below the horizon: full night, two hours after sunset | the moon, just risen in the east |

The moon is the same moon at both night times: high in the south-south-west
at 03:00, so it rose in the east in the evening and stands 14° up there
(azimuth 95°) at 20:00.

**With the clock running**, between two daylight times (10:00, 13:00 and
17:00) the sun is not a straight blend of the two presets: it is put where
`sun_angles()` says it is at that minute, so it climbs, crosses the south
and sinks along its real path. The rest of the look (sky, fog, colours,
lamps) still blends between the two nearest presets.

Azimuth is the compass direction the light comes from (0 north, 90 east,
180 south: the street side of the house). The presets store it as
`key_elevation_deg` and `key_azimuth_deg`.

One directional light does all of this. It is the moon at night and the
sun by day, always dynamic, with live shadows. At 06:00 the sun is still
below the horizon, so the key light stands in for the glow of the sky: low
in the east (10° up), weak, very soft, no shadows.

The house keeps its 26 m shadow range and 03:00 moon angle from the model.
Out on the street the shadow map covers 110 m on a clear day on Forward+
High or Ultra, with blended cascades. The other settings cover 60 m.
[Weather and night](GRAPHICS.md#exterior-light) shorten the distance
toward 32 m to leave more resolution for the foreground.

## The twelve looks in the files (Sunny and Foggy)

| File | Sky | Fog | Key light | Street lights | Porch lights | Lamps in the house | Neighbours' lit windows |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `0300_clear` | deep blue-black gradient, a visible moon | thin: you see the whole street | moon, cold blue, sharp shadows | on | on | on | on |
| `0300_foggy` | the fog's own colour | thick: 20 to 30 m | moon, cold blue, soft in the fog | on, each in a halo | on | on | on |
| `0600_clear` | dark blue above, a pale band on the horizon | thin | pre-dawn sky glow, no shadows | on | on | on | on |
| `0600_foggy` | grey-blue, flat | thick, lifting to grey | pre-dawn sky glow, no shadows | on, in halos | on | on | on |
| `1000_clear` | blue, paler at the horizon | a little haze | sun, warm white, clear shadows | off | off | off | off (a trace) |
| `1000_foggy` | pale grey, flat | heavy: the classic foggy-town day | sun through fog: soft, shadowless | off | off | off | off (a trace) |
| `1300_clear` | deep blue, pale at the horizon | a little haze | the midday sun, white, the shortest shadows | off | off | off | off (a trace) |
| `1300_foggy` | pale grey, flat | heavy | sun through fog, a little brighter than 10:00 | off | off | off | off (a trace) |
| `1700_clear` | blue above, orange on the horizon | a little warm haze | low orange sun, long shadows | on | on | on | on |
| `1700_foggy` | violet-brown, flat | medium, violet | low sun, weaker, warm | on | on | on | on |
| `2000_clear` | deep blue-black, stars, the moon low in the east | thin | moon, cold blue, low and long | on | on | on, brighter (people still up) | on, brighter |
| `2000_foggy` | the fog's own colour | thick | moon, cold, soft in the fog | on, in halos | on | on, brighter | on, brighter |

**03:00 Foggy is the old Night.** It holds exactly the values `main.gd` and
`house_lights.gd` use by themselves. `-- --preset-check` applies it over the
untouched scene and compares 64 values; all must be identical, on High and
Low. The old Foggy Overcast Day became 10:00 Foggy, Dusk became 17:00
Foggy and Clear Day became 10:00 Clear; the old names are still accepted in
settings files and on the command line.

### Which lights are on

Street lights, porch lights and house lamps are on at 03:00, 06:00, 17:00
and 20:00 and off at 10:00 and 13:00. Each preset decides, with these fields:

| Field | Lights |
| --- | --- |
| `street_lights_on`, `street_energy_scale` | every light named `*sodium*` or `street_*`, and the lamp heads' glow |
| `porch_lights_on`, `porch_energy_scale` | every light named `*porch*` |
| `lamp_energy_scale` | the lamps inside the player's house (0 at 10:00 and 13:00) |
| `window_glow_scale` | the neighbours' lit windows and the lamps behind them |

When a look changes, lights do not snap: their energy fades with everything
else.

## Weather: Sunny, Normal, Hazy, Foggy

| Weather | Files | What it is |
| --- | --- | --- |
| Sunny | `<time>_clear.tres` | clear sky, a little haze, sharp sun shadows by day; at night a clear sky with the moon and stars |
| Normal | none: made at load | an ordinary autumn day: the sky half covered in cloud, some haze and a little fog in the distance, the sun a little softer and its disc veiled; shadows still on by day |
| Hazy | none: made at load | a white overcast: a flat sheet of light cloud, a milky pale haze that whitens the distance, a dim, very soft sun that still casts faint shadows, bright lifted shade and washed-out colour. `--preset=1300_hazy` (alias `hazy_day`) is the hazy autumn afternoon |
| Foggy | `<time>_foggy.tres` | the foggy town: thick fog, a flat sky, soft shadowless light by day |

Normal is `LightingPresets.normal_of(clear, foggy)`: every number and colour
30 % of the way from Sunny to Foggy (`NORMAL_MIX`), then more cloud
(`sky_clouds` + 0.25), a dimmer sun disc and fewer stars, and a softer sun.
The lights (street, porch, house lamps, lit windows) and the sun's angle are
Sunny's. Tuning Sunny or Foggy tunes Normal with them; `--look-selftest`
checks that every Normal look lies between the two.

Hazy is `LightingPresets.hazy_of(clear, foggy)`: every number and colour
45 % of the way to Foggy (`HAZY_MIX`; the fog densities only 20 %,
`HAZY_FOG`, so the far end of a street still shows), then the haze, horizon and fog colours
greyed and brightened by `HAZY_LIFT` (1.25) so the distance goes white
instead of grey, a near-full cloud cover (`sky_clouds` 0.95), the sun at
40 % of the way to Foggy's energy with five times Sunny's softness, ambient
a little above the brighter of the two, and saturation and contrast below
both. The lights and the sun's angle are Sunny's.

The menus show Sunny / Normal / Hazy / Foggy. Settings files and the command line
use `clear`, `normal`, `hazy` and `foggy` (`--weather=normal`, `--preset=1300_normal`).

## Changing the look

- **F4** opens the World menu: the six times, Sunny / Normal / Hazy / Foggy, brightness,
  graphics quality, and FREEZE TIME.
- **F2** steps to the next time.
- A change cross-fades over 4 seconds: sky, fog, ambient, exposure, the
  key light's colour, strength and direction, and every lamp.
- **The clock.** With FREEZE TIME off, one game hour takes two real minutes
  (a day in 48 minutes). Between two of the six times the look is a blend
  of them, so morning arrives gradually, and by day the sun follows its
  real path. The clock is frozen by default.
- **F6** is a free camera for screenshots and film framing: it starts from
  the current view and flies through anything. W A S D move, Q and E go down
  and up, Shift is fast, Ctrl slow, the mouse wheel changes speed, + and -
  change the lens. F6 again returns to the player, who has not moved.
- Time, weather, frozen and brightness are kept in the build's settings
  file under `[lighting]`; graphics quality stays under `[graphics]`.

Command line: `--preset=1000_clear`, or `--time=10 --weather=clear`;
`--clock` starts with time running; `--look-selftest` fades through all
twenty-four looks, checks that Normal lies between Sunny and Foggy, checks the sun (due south at 12:15, rising about 07:00 and
setting about 17:35), runs the clock and toggles the camera and the menu.

## Indoors and outdoors

Every preset has two sets of fog, key-light, ambient and exposure values.
The house world uses the plain ones. The town world (`world_town.tscn`)
uses the **Outdoors** group, because values that suit a room light the
whole street's fog at once. The 03:00 Foggy base still matches the
standalone house setup. The camera then adjusts to the room it is in.

[HouseDaylight](../game/scripts/world/house_daylight.gd) uses the clock's
solar elevation. A jump between looks fades the amount of daylight
alongside the key light. At midday an overcast room still receives
skylight. A jump across midnight stays dark. Each shadowed window
uses the angle between the sun and its own opening for the balance of
direct and diffuse light. A south-facing pane picks up more warmth
than a north-facing one. The shaded side of a street receives the
cooler sky. Changing weather at a fixed hour updates both immediately
as the sky blends.

In daylight the camera eases to a lower, warmer ambient and increases
exposure slightly indoors. At night the windows switch off and local
contrast eases to retain detail between pools of lamplight. On leaving,
the camera restores the street's current light. On the standalone
porch the night fog boost tapers away in daylight.

In the standalone house, looks with `sky_gradient` use the street’s cloud
plates. Below them, the [sky shader](../game/scripts/sky.gdshader) takes
the bare tree line and meadow from a [CC0 panorama](ASSET_CREDITS.md#visual-remaster).
The tree line stays fixed as the clouds move. The reflection shows the same
horizon. Dense fog keeps the original flat `background_color`. The town
has its own hills and woods and never loads the panorama. Colours in the
preset files are sRGB.

Outdoors every look, fog included, uses `scripts/sky.gdshader`.
The preset's **Sky (town world only)** group supplies the following values.

| Value | What it does |
| --- | --- |
| `sky_top_color`, `sky_horizon_color` | the gradient; the outdoor fog colour is the haze it fades into at the horizon |
| `sky_clouds` | how much is cloud (0 clear, 1 overcast); the cover varies across the sky, so there are gaps and banks |
| `sky_cloud_lit`, `sky_cloud_shade` | the clouds' side towards the sun or moon, and the side away |
| `sky_light_glow` | the brightness round the sun or moon, also as a bright patch through thick cloud |
| `sky_sun_disc`, `sky_moon_disc` | draw the key light as the sun or as the moon (with markings and a halo) |
| `sky_stars` | stars in the gaps, fainter low down and near the moon; they twinkle |
| `sky_town_glow` | the street lights on the haze and the cloud base, low all round (night) |
| `outdoor_sky_fog` | how much the fog covers the sky outdoors (`fog_sky_affect`, and the volumetric fog's) |

Two cloud plates drift at different speeds with `SKY_WIND` in
`scripts/lighting_presets.gd`. The blue sky behind the broken clouds lets
the shader find gaps for stars, sun and moon. A second, lower deck fills
those gaps as cloud cover rises. Each panorama overlaps at the wrap and
fades into the current haze. Both renderers draw the sky at full resolution
in a single pass. The reflection cubemap uses coarser mip levels, omits
the discs and stars, and updates incrementally. `tools/sky_views.gd`
renders each look from three places in the street.

## Lightmaps

The same dynamic light (`BAKE_DYNAMIC`) serves as sun and moon. The angle
and shadows change live. A bake holds one moment of indirect light. For
example, a house baked at 03:00 Foggy retains that bounce at 10:00 Clear.
The ambient colour, room probes and window lights follow the clock. The
standalone house also uses SDFGI on Forward+ High and Ultra. There are no
separate lightmaps to load when changing the time or weather.

## Frame rate

Low, Intel HD Graphics 620, 1600x900, town world (`--town-perf --preset=<id>`):

| Look | Front door | Junction | Mill Road |
| --- | --- | --- | --- |
| 03:00 Clear | 34 | 43 | 45 |
| 03:00 Foggy | 34 | 37 | 46 |
| 06:00 Clear | 34 | 43 | 50 |
| 06:00 Foggy | 38 | 46 | 51 |
| 10:00 Clear | 33 | 40 | 49 |
| 10:00 Foggy | 39 | 51 | 61 |
| 17:00 Clear | 33 | 38 | 46 |
| 17:00 Foggy | 33 | 41 | 49 |

All eight hold 30 FPS or more. Clear weather costs a few frames (the
whole street is visible and nothing fades into fog); 10:00 Foggy is the
cheapest because every lamp is off.

## The build

`Chernobyl Day` (feature tags `town,dayroam`) starts at 10:00 Clear on
Low, through `scripts/build_flavor.gd`. Builds are made locally and not
committed:

```bash
godot --headless --path game --export-release "Chernobyl Day" build_town/ChernobylDay.exe
game/build_town/ChernobylDay.exe --headless -- --selftest
game/build_town/ChernobylDay.exe --headless -- --town-selftest
game/build_town/ChernobylDay.exe --headless -- --world=house --preset-check
game/build_town/ChernobylDay.exe --headless -- --look-selftest
```

## Tuning a look

Open the `.tres` in the inspector, change a value, run the game with
`-- --world=town --preset=<id>`. To see all eight side by side:

```bash
godot --path game -- --world=town --preset-shots --quality=low --views=front_door,junction,living_room --out=res://screenshots/time_weather
```
