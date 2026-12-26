# 09 · Nature

Trees, undergrowth and animals for the town. [What they do in the game](../../docs/NATURE.md).

```bash
projects/09-nature/fetch.sh                                # the animals' source models and sounds
blender -b --python projects/09-nature/trees.py            # trees      -> game/assets/nature/
blender -b --python projects/09-nature/plants.py           # undergrowth
blender -b --python projects/09-nature/animals.py          # animals    -> game/assets/animals/
blender -b --python projects/09-nature/animals.py -- cat   # only this one
python3 -I projects/09-nature/sounds.py                    # voices     -> game/assets/animals/audio/
```

| File | |
| --- | --- |
| `bark.py`, `foliage.py` | the pictures of bark and leaves |
| `trees.py`, `trees.blend` | grown by script, each kind in its own habit; the leaves are cards |
| `plants.py` | fern, bramble, sedge, saplings |
| `beast.py` | a skeleton for a four-legged body, painting, and clips written as functions of time: a foot stays on the ground for as long as the body passes over it |
| `animals.py` | deer, dog, cats, rabbit, squirrel, owls and small birds |

The bodies of the animals are other people's models under CC-BY 4.0
([credits](../../game/assets/animals/CREDITS.md)). `animals.json` keeps the speed
at which the feet of each walk do not slide; the game plays the clip faster or
slower to match.
