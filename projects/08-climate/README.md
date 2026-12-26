# 08 · Climate

The sounds of the weather. [What the weather does in the game](../../docs/CLIMATE.md).

```bash
python3 projects/08-climate/make_audio.py            # all of them -> game/assets/climate/
python3 projects/08-climate/make_audio.py thunder    # only names that contain this
```

Everything is synthesised with NumPy, nothing is a recording: rain is thousands of
single drops, a gust is noise through filters that open and close, thunder is a
crack and its echoes off the hills, a step in the snow is the crystals that break
under the heel and then under the ball of the foot. The loops join without a seam.
It needs `ffmpeg` to write the .ogg files.

| Sound | |
| --- | --- |
| `rain_light`, `rain_heavy`, `rain_roof`, `drips` | loops: in the open, indoors, off the eaves |
| `wind_low`, `wind_high`, `leaves_blow` | loops |
| `thunder_near_0..2`, `thunder_far_0..2` | |
| `step_snow_0..3`, `step_wet_0..3` | a foot in snow, and on streaming tarmac |
