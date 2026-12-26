# Climate

What falls on the town, how it blows, how cold it is, and how that changes by
itself. [Time of day and weather](TIME_WEATHER.md) is about the light; this is
about everything a light cannot show. [Trees and animals](NATURE.md),
[people and cars](TOWNSFOLK.md) go by it.

![Snow on Ashgrove, with the tracks of a car and of whoever has walked there](../game/screenshots/climate/snow_tracks.png)

## The nine kinds

| | Falls | Wind | What it brings |
| --- | --- | --- | --- |
| Sunny, Normal, Hazy, Foggy | nothing | a light air | the four looks of old |
| Windy | nothing | strong, in gusts | trees bend, leaves run down the street, wires swing |
| Drizzle | a little | light | wet roads, slow drips |
| Rain | steadily | fresh | puddles, rings on them, water off the eaves |
| Storm | in sheets | a gale | lightning over the hills, thunder as late as it is far off |
| Snow | flakes | light | frost; snow that lies, takes tracks and melts |

Left alone the weather turns every two to four minutes into something that can
follow it: fog thins or begins to drizzle, drizzle grows into rain, rain into a
storm, a storm blows itself out. The first change comes 70 seconds into a game.

**F5** is the next kind. The World menu (**F4**) has them all, a box *Changes by
itself*, and a line on how it is outside. Whoever picks a kind keeps it until the
box is ticked again. Both are saved. `-- --climate=storm` starts with one.

![A storm on the market square](../game/screenshots/climate/storm_square.png)

![Whoever has crossed the square since it began to snow](../game/screenshots/climate/snow_square.png)

## What it does

- **Rain** stops at the roofs. A map of the topmost surface over every 40 cm of the
  town tells the drops where to end, so the porch is dry a step behind the edge
  where the gutter runs over. Splashes and rings are where the drops land.
- **Streets** are dark and shine after 20 seconds of rain and are dry again two and
  a half minutes after it. Steps splash on them.
- **Snow** lies after a good minute on everything that has no roof, thin at first,
  and melts in under two, sooner in rain. It crunches underfoot.
- **Tracks.** Everything that treads or rolls on lying snow leaves its mark: the
  player's boots, the neighbours' shoes, hooves, paws, the rabbit's four feet at a
  time, tyres, four of them where a car has turned. Snow that goes on falling fills
  them. A trail through a garden means that somebody has been there.
- **Wind** comes in gusts, and one gust goes through the trees, the grass, the
  leaves in the air, the wires, the rain and the sound of it.
- **Lightning** is seen first and heard later, at 343 metres a second.
- **Temperature** follows the hour and the weather. Below nine degrees breath and
  exhausts show. `feels_like()` takes wind and rain off it, and by that the
  neighbours put on caps, scarves and gloves.
- **People, animals, cars** mind it: umbrellas, doorways, wipers, lamps, longer
  braking distances, a dog that shakes itself ([more](TOWNSFOLK.md)). Snow settles
  on caps and shoulders and melts on hands, laps, shoes and fur.

![Ashgrove on a wet night](../game/screenshots/climate/storm_night.png)

![A pickup coming home through the snow](../game/screenshots/climate/snow_night.png)

## How it fits together

| Script in `game/scripts/climate/` | What it does |
| --- | --- |
| `climate.gd` | the kinds, how one turns into another, wind, wetness, temperature, keys and menu |
| `climate_looks.gd` | light and sky for the five new kinds at the six hours, made from Sunny and Foggy |
| `sky_heights.gd` | the map of the topmost surfaces: what is under a roof |
| `precipitation.gd` | drops, sheets of rain, splashes, flakes, dripping eaves, the lying snow; all of it moves in shaders |
| `snow_tracks.gd` | the tracks: a map of trodden snow, 2 cm to the pixel, which `snow_cover.gdshader` reads |
| `lightning.gd` | the stroke, its light and its thunder |
| `climate_sound.gd` | rain in the open and on the roof, eaves, wind, blowing leaves; duller indoors |

Others ask `Climate.current` (there is none in the house world):

```gdscript
Climate.current.rained_on(at)          # would somebody standing here get wet?
Climate.current.sheltered(at)          # 0 in the open .. 1 indoors
Climate.current.underfoot(at)          # "snow", "wet" or ""
Climate.current.strength               # the wind now, gusts and all: 1 a still day, 3 a storm
Climate.current.tracks.mark("boot", Vector2(x, z), yaw)
```

Shaders have the same as global values: `climate_wind`, `climate_drift`,
`climate_rain`, `climate_wet`, `climate_snowing`, `climate_snow`.

- **A new kind** is a line in `KINDS` (`climate.gd`): how much falls, how it blows,
  how long it lasts and what it can turn into. If its light is new as well, add it
  to `climate_looks.gd`.
- **A new material that gets wet** goes into `WETTABLE` by its name.
- **Something new that walks** gets a line in `GAITS` (`snow_tracks.gd`).
- The number of drops and flakes goes by the graphics quality (`DROPS`, `FLAKES` in
  `precipitation.gd`).
- The other self-tests and the picture tools get still, dry air, so that they show
  the same thing every time.

The sounds are made by [projects/08-climate](../projects/08-climate/README.md).

## Checks

```bash
scripts/game-selftests.sh climate
```

It turns the clock through a storm, a dry spell, a snowfall and a thaw: every kind
has a look for every hour, the streets go back to exactly what they were, tracks
come and go, and lightning leaves the light as it found it.
