# Trees, animals and the harvest

What grows, lives and lies about in the town. Built on [the climate](CLIMATE.md):
all of it moves with the same wind and gets wet in the same rain.

## Trees and grass

| Script | What it does |
| --- | --- |
| `game/scripts/nature/nature_kit.gd` | the trees and plants built in Blender ([projects/09-nature](../projects/09-nature/README.md)) and their materials |
| `town_trees.gd` | takes the place of the old cones in the gardens and the wood |
| `undergrowth.gd` | fern, bramble, sedge, saplings and seedlings in the wood and along fences |
| `grass_field.gd` | blades of grass round the player, by what the ground is |

## Animals (`wildlife.gd`)

| Who | Where | What they do |
| --- | --- | --- |
| Four white-tailed deer | A front lawn on Ashgrove, the lots behind it, the allotments, the wood | Graze, look up, step away. Come too close, run or shoot and they bound over the fences and out of the map; the herd turns up somewhere else a few minutes later. |
| A stray dog | Its own round of bins, posts and doorsteps | Smells, sits, barks at cars and cats. Walk up slowly and pat it (**E**) and it comes along for a few minutes. Runs from shots, finds a roof in the rain and shakes itself after it. |
| Three cats | Number 14's porch, 16's porch, the market square | Sit, wash, doze, stalk along the fences; can be stroked (**E**). |
| Rabbits, grey squirrels | Lawns, allotments; six of the garden trees | A squirrel goes up its tree and round the back of the trunk from you. |
| A screech owl, a barn owl | The oak at 16, the shed at the allotments | Only at night; heads turn after you. |
| Pigeons, sparrows, crows | The square, the lawns, the wires | Go up together from the player, the dog, a car or a shot, wheel round and come down again. At night the small ones sleep on the roof ridges. |
| Geese | High over the town, by day | In a V, going south. |
| Coyotes, a fox, a horned owl, a raven | Far off | Only heard. |

Their eyes shine back in the torch. Cars brake for them, and after a moment use
the horn, which gets whoever dreams in the road out of it. None of them can be
shot: a shot only frightens them.

How it fits together:

- `walk_map.gd` is a map of the ground at 0.25 m: what is grass, pavement, road,
  boards, a fence low enough to jump, or closed. It is baked from the town's own
  collision by `game/tools/bake_walk_map.gd`; **bake it again when something solid
  in the town moves**, or `--wildlife-selftest` says that it no longer fits.
  Things put down while the game loads mark themselves with `WalkMap.block()`.

  ```bash
  godot --headless --path game --script res://tools/bake_walk_map.gd -- --world=town --no-title --no-life
  ```

- `animal.gd` is what they share: walking a path at the speed its clip was made
  for, leaning with the ground, looking at things, ears, the jump over a fence.
  `deer.gd`, `stray_dog.gd`, `cat.gd`, `rabbit.gd`, `squirrel.gd` and `owl.gd` are
  what goes on in each head.
- `birds.gd` draws every flock with one MultiMesh to a kind and pose; the wings
  beat in `bird.gdshader`.
- `usable.gd` is what **E** does when no door is near: anything in the group
  `usable` with `use()`.

`-- --no-wildlife` leaves the animals out.

## The harvest (`game/scripts/world/autumn.gd`)

Pumpkins on the steps, jack-o'-lanterns lit from dusk to dawn, corn tied to the
porch posts, hay, a farm stand on the market square, a frosted pumpkin patch at
the allotments with a straw man in it. There is another one in the wood.

Pumpkins are loose: they roll when they are kicked and break when they are shot
or dropped (`pumpkin.gd`). A lantern that has been knocked over goes out, and so
does one in the open when it rains hard. Built by
[projects/10-autumn](../projects/10-autumn/README.md); to put something
somewhere, add a line to `PLACES`.

## Checks

```bash
scripts/game-selftests.sh wildlife autumn
```
