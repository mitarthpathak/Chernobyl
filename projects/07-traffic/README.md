# 07 · Traffic

Three mid-nineties cars with cabins, modelled by script: a sedan, a wagon and a
pickup. They resemble the period, not any real make.

```bash
blender -b --python projects/07-traffic/build.py                 # all three, about 15 seconds
blender -b --python projects/07-traffic/build.py -- pickup       # only this one
blender -b --python projects/07-traffic/preview.py               # Cycles pictures
python3 projects/07-traffic/make_audio.py                        # engine, tyres, horn
```

Each .glb has a `body`, four wheels on their hubs, and two markers, `at_seat` and
`at_hands`, for the driver. (No node may end in "wheel": Godot imports that as a
VehicleWheel3D.) +x is forward. Vertex colours carry road dirt in red and baked
occlusion in green. `game/scripts/life/car_body.gdshader` reads both, so one
model can be painted any colour.
