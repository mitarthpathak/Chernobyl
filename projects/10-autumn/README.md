# 10 · Autumn

Pumpkins, jack-o'-lanterns, dry corn, a hay bale, a straw man, a wreath and pots
of chrysanthemums, modelled and painted by script. No outside models or pictures.

```bash
python3 projects/10-autumn/textures.py                # the one picture they share
blender -b --python projects/10-autumn/build.py       # -> game/assets/autumn/autumn.glb and autumn.blend
projects/10-autumn/fetch.sh                           # four CC0 recordings
python3 -I projects/10-autumn/sounds.py               # a pumpkin that bursts
```

- The skins are painted with twelve ribs and laid on the twelve ribs of the
  mesh, which are not all equally wide.
- A lantern is a real hollow shell: its lid is cut in a zigzag, its face with a
  boolean. The cut and the inside have the material `glow`, which the game lights
  from where the candle stands (`game/scripts/world/candle_glow.gdshader`).
- `jack_old` is `jack_b` a month later. `shard_0`..`5` are what a shot leaves.
- Where things stand is in `game/scripts/world/autumn.gd`.
