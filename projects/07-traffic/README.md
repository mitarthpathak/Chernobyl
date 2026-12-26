# 07 · Traffic

The cars of the town, modelled by script. They resemble the seventies to
nineties, not any real make.

| Kind | What it is | Triangles |
| --- | --- | --- |
| `sedan`, `wagon`, `pickup` | family cars and a work truck | 51,000, 52,000, 49,000 |
| `hatch` | the small hatchback the player drives | 50,000 |
| `van` | a panel van; `opt_electric` and `opt_bakery` are two trades | 53,000 |
| `cruiser` | the police car: light bar, spotlight, push bar, cage | 54,000 |
| `tow` | the tow truck of Orchard Motor: boom, cable, hook | 52,000 |
| `bus` | a school bus one can walk through; `opt_school` and `opt_mill` make the yellow and the green one | 56,000 |

```bash
python3 projects/07-traffic/liveries.py                          # lettering -> game/assets/cars/liveries.png
blender -b --python projects/07-traffic/build.py                 # all eight, about a minute
blender -b --python projects/07-traffic/build.py -- pickup       # only this one
blender -b projects/07-traffic/van.blend --python projects/07-traffic/preview.py -- /tmp front rear   # Cycles pictures
projects/07-traffic/fetch.sh                                     # recordings -> assets/cache/cars (not committed)
python3 -I projects/07-traffic/sounds.py                         # -> game/assets/cars/audio
python3 projects/07-traffic/make_audio.py                        # tyres.wav
```

`build.py` makes the bodies, `dress.py` what a working car carries, `bus.py` the
bus with the tools of `build.py`.

## What is in a .glb

| Node | |
| --- | --- |
| `body` | everything that does not move |
| `wheel_fl`, `wheel_fr`, `wheel_rl`, `wheel_rr` | on their hubs |
| `helm`, `needle`, `wiper_l`, `wiper_r` | each turns about its own upright axis |
| `leaf_a`, `leaf_b` | the bus's folding door |
| `at_seat`, `at_hands`, `at_lamp`, `at_exhaust` | places for the game |
| `opt_*` | only one of them is shown |

No node may end in "wheel": Godot imports that as a VehicleWheel3D. +x is
forward. Vertex colours carry road dirt in red and baked occlusion in green;
`game/scripts/life/car_body.gdshader` reads both, so one model can be painted
any colour. Lamps on the left and right have materials of their own (`tail_l`,
`amber_r` and so on), so that a car can signal, and the glass is lit and rained
on by `car_glass.gdshader`.
