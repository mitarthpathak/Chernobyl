# 11 · Street things

What the people of the town carry and what stands about them: a paper cup, an
umbrella, the Ridge Courier, a clipboard, a camera, a cigarette, a rake and a
broom, a shopping bag, a telephone handset, a torch, a bread tray, a parcel;
Lloyd's suitcase, Lou's cones, lamp, toolbox and junction box, the drum with the
fire, a crate, a heap of leaves.

```bash
projects/11-street-things/fetch.sh                       # recordings, into assets/cache/people
python3 projects/11-street-things/textures.py            # things.jpg: one picture for all of them
blender -b --python projects/11-street-things/build.py   # things.blend and things.glb
python3 -I projects/11-street-things/sounds.py           # coughs, broom, rake, pages, the fire
```

- What is held has its origin in the fist, what stands has it on the ground.
  Where a thing sits in the hand comes from `gestures.py` in
  [06-townsfolk](../06-townsfolk/README.md).
- Every material name says what the game makes of it (`things.gd`): `matt`,
  `gloss`, `metal`, `sheet`, `canopy` (tinted per umbrella), `glow`.
- Everything is made here. The recordings are by Joseph Sardin
  ([BigSoundBank](https://bigsoundbank.com), CC0).
