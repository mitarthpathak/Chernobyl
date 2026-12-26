# 06 · Townsfolk

The people of Chernobyl: twenty-three in the streets, three behind the wheel. They are
[Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) avatars
(MIT, see [the licence](../../game/assets/people/LICENSE-Rocketbox.md)), made by
artists from photographs of people and clothes, with motion for the same skeleton.

```bash
projects/06-townsfolk/fetch.sh                                   # the sources, into assets/cache/rocketbox
python3 projects/06-townsfolk/textures.py                        # skin, clothes, hair
blender -b --python projects/06-townsfolk/build.py               # everybody, and the motion
blender -b --python projects/06-townsfolk/build.py -- ruth hank  # only these
python3 projects/06-townsfolk/knit.py                            # wool and tweed
blender -b --python projects/06-townsfolk/winter.py              # caps, scarves, gloves
```

`cast.json` says which avatar plays whom and which clips are used. To add
somebody: a line there, the three commands, and a day in
`game/scripts/life/town_cast.gd`.

What the build changes:

- Heads get one more point on every edge, on the arc between the artist's
  normals, so the skull is round against the sky. The original points stay put.
- Hair cards take the normal of the head they lie on. With their own, crossing
  cards turned black.
- Clips are stored as the turn of each bone against its parent, in place, 15
  keys a second, with the walking speed in `motion.json` so feet do not slide,
  and for sitting down, getting up and turning how far the body has moved at
  every key.
  Face bones get no keys: the game moves the eyes, lids and jaw.

Eleven things nobody was filmed doing are made in `gestures.py` on top of a
filmed clip: raking, sweeping, warming the hands at a fire, carrying a tray or a
parcel, holding a torch, smoking, reading a newspaper, hands in the pockets,
hands up, a shopping bag. The arms are solved so that both hands stay on the
handle; where the thing sits in the fist goes into `grips.json` for the game.

## Winter things

`winter.py` makes a cap, a scarf and gloves to measure for whoever has a `winter`
entry in `cast.json`, and writes them to `winter_m.glb` and `winter_f.glb`: one
mesh a person, on the same skeleton, one or two materials for everybody, the
dye in the vertex colours.

- **Caps** are built outwards from the skull and the hair, row by row. `cuff` is
  the fold, `slack` the loose end, `nape` how low it sits behind (so that a bun
  comes out below), `band` only covers the ears; `kind: flat` is the tweed one.
- **Scarves** are a strip of cloth laid round the neck and left to fall in
  Blender's cloth simulation: `drape` over the shoulders, `round` once round,
  `ring` closed. `ends` says how far down they hang. The result is kept in
  `assets/cache/winter`; `-- again` makes it anew. All seventeen take five
  minutes, everything else under one.
- **Gloves** are the hand itself, a little larger. The cuff goes into the sleeve,
  or over it where hand and sleeve are one piece.

`knit.py` draws the two cloths: V-stitches in a two by two rib, and herringbone.
`textures.py` also gives Grace and Beth tights.
