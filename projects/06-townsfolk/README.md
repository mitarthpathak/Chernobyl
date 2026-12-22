# 06 · Townsfolk

The people of Chernobyl: nine in the streets, three behind the wheel. They are
[Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) avatars
(MIT, see [the licence](../../game/assets/people/LICENSE-Rocketbox.md)), made by
artists from photographs of people and clothes, with motion for the same skeleton.

```bash
projects/06-townsfolk/fetch.sh                                   # the sources, into assets/cache/rocketbox
python3 projects/06-townsfolk/textures.py                        # skin, clothes, hair
blender -b --python projects/06-townsfolk/build.py               # everybody, and the motion
blender -b --python projects/06-townsfolk/build.py -- ruth hank  # only these
```

`cast.json` says which avatar plays whom and which clips are used. To add
somebody: a line there, the three commands, and a place or a path in
`game/scripts/life/townsfolk.gd`.

What the build changes:

- Heads get one more point on every edge, on the arc between the artist's
  normals, so the skull is round against the sky. The original points stay put.
- Hair cards take the normal of the head they lie on. With their own, crossing
  cards turned black.
- Clips are stored as the turn of each bone against its parent, in place, 15
  keys a second, with the walking speed in `motion.json` so feet do not slide.
  Face bones get no keys: the game moves the eyes, lids and jaw.
