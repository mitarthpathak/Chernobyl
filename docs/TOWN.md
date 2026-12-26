# Chernobyl: the town

The front door of 14 Ashgrove faces the junction with Mill Road. The
West End connects the old road to the market, school, allotments and
garages. A footpath over the ridge and a freight siding provide a second
route to the mill. The [world audit](WORLD_AUDIT.md) lists the accessible
interiors and the checks made at each address.

![Walking routes and street names](bigger-world/walk.svg)

The [original plan](../projects/03-town/renders/01_town_plan.png) covers
the central blocks. The house and lot dimensions live in
[`plan.py`](../projects/03-town/plan.py). The
[West End builders](../projects/03-town/tk/west/) lay out the expansion.

## Coordinates

The house's own: metres, +X east, +Y north, +Z up, origin at the inside
south-west corner of the player's house at ground-floor level. In Godot that
is (x, z, -y), as for the house.

| Surface | Height (Blender z) | Where |
| --- | --- | --- |
| Lawns, yards | -0.45 | everywhere off the street |
| Sidewalks | -0.40 | 1.6 m wide on the original streets, 1.2 to 1.6 m in the West End |
| Road | -0.53 | 13 cm below the sidewalk, behind a curb |

Ashgrove Street keeps the exact positions the house was built with: road
y -18.1..-10.2, north sidewalk y -10.2..-8.6. The house's own exterior pieces
(`yard_ground`, `yard_paths`, `street_road`, `fence_picket`, `mailbox`,
`telephone_pole`, `street_sodium`) are removed by name in the town scene and
rebuilt by the town at the same heights; the house files are never edited.
Its porch, steps, gutters, trim and porch light stay.

## Streets

| Street | Runs | Width | Notes |
| --- | --- | --- | --- |
| Ashgrove Street | east-west, y = -14.15 | 7.9 m kerb to kerb | faded double yellow centre line, patched and potholed |
| Mill Road | south from Ashgrove, x = 3.5 | 7.0 m | stop line at the junction, descent past the checkpoint to the open mill gate |
| School Street | north to south, x = −41 | 5.2 m | joins Garden Lane and the school to the garage court |
| Orchard Road | north to south, x = −75 | 6.4 m | workshops on the west, market and allotments on the east |
| Garden Lane | east to west, y = 25.6 | 5.4 m | three more homes and a court beyond the garden gates |
| Garage row | east to west, y = −43 | 5.0 m | the pickup and repair bays at the foot of the ridge |

The [extension builder](../projects/03-town/tk/west/streets.py) uses
Godot's positive south axis. Negate the north coordinates above to get
the corresponding Godot Z positions.

The junction is the centre of the town: the first thing the player sees when
the front door opens, lit by the streetlight on pole P5.

## Lots

| Lot | Address | What it is |
| --- | --- | --- |
| L1 | 14 Ashgrove Street | **The player's house.** Original furnished house with an open entrance. Picket fence, path to the porch, mailbox, two trash cans at the curb. |
| L2 | 12 Ashgrove Street | Abandoned since the mill closed. Front-gable, faded blue. Ground floor boarded, one upstairs window smashed. Dead lawn. |
| L3 | 16 Ashgrove Street | Side-gable with a full-width porch, sage green. **One upstairs window glows dimly** behind a blind. |
| L4 | 15 Ashgrove Street | A one-storey cottage on the corner of Mill Road, putty, a hooded stoop. One window broken, a lamp burns in the front room (`tk/villa.py`, `build_cottage`). |
| L5 | 17 Ashgrove Street | **Chernobyl Community Hospital**, closed: two storeys of buff brick and ribbon windows, chained glass doors under a canopy, the emergency bay with its red EMERGENCY panel at the east end. One ward lamp still burns upstairs (`tk/hospital.py`). Its site extends east to the perimeter fence. An abandoned sedan with flat tyres sits at the curb in front. |
| L6 | 3 Mill Road | Faces Mill Road. Oxblood paint, side-gable, boarded throughout. |
| L7 | 4 Mill Road | Vacant lot behind chain-link: a dead station wagon on blocks, weeds, leaves, a bare tree. Its south half is the closed **Ridge Gas & Grocery**. |
| L8 | 10 Ashgrove Street | West end, north side. Narrow front-gable house, putty, every window boarded. |
| L9 | 18 Ashgrove Street | East end, north side, past the fallen tree. **Ridge Stationery & Books**: a false-fronted shop with a torn striped awning, books dim in the windows, a flat above with a stair at the back (`tk/shop.py`). |
| L10 | 13 Ashgrove Street | West end, south side. **The villa**: hip roof with a bracketed cornice, a portico of four columns carrying a balcony, a bay window, shutters hanging off. Double doors (`tk/villa.py`, `build_villa`). |
| L11 | 2 Garden Lane | First porch east of School Street. |
| L12 | 6 Garden Lane | Side-entry house opposite the back lanes. |
| L13 | 10 Garden Lane | Easternmost of the three Garden Lane houses. |

L8 to L10 and the hospital's east end mark the corners of the original
residential stretch of Ashgrove. The street now continues west past L8
and L10. The hospital, the villa, the cottage and the shop have builders of
their own (`plan.KitHouse.kind`, `house_kit.BUILDERS`); the other houses come
from the kit. Each new builder has a preview in `projects/03-town/previews/`
that renders it alone.

All ten detached houses can be entered. For each of the nine neighbours,
[`Dwelling`](../projects/03-town/tk/entry.py) cuts the opening, builds
the leaf and records the dimensions in the glTF. The runtime uses those
measurements for five furnished ground-floor rooms per house. The shop,
hospital and upper windows remain exterior scenery.

## Two places beyond the houses

**Ridge Gas & Grocery** stands where Mill Road ends, on the south half of the
vacant lot: a flat-roofed block store with its window boarded and a notice
in the door ("Closed. Thank you, Chernobyl. 1964 - 1995"), a canopy over
two dead pumps, a price sign with digits missing, an ice chest, a pay phone
with the handset hanging, oil drums and a dumpster. One fluorescent tube
under the canopy still buzzes. The forecourt is open to the road and can be
walked on. The brand and the prices are our own.

**The Chernobyl mill** is why the town exists and why it is emptying. It
stands 70 to 110 m past the end of Mill Road: a long brick weaving shed
under a sawtooth roof, a four-storey spinning block with a stair tower, a
water tank and a 46 m stack. Its middle loading dock is open and the whole
mill can be walked inside (docs/MILL_INTERIOR.md). In fog it is a shape at
the end of the street; in clear weather it is a building with rows of dark
windows. The flyer on the poles ("What happens to the Chernobyl mill?") is
about it.

## Street furniture

- **Telephone poles** P1 to P7 with sagging wires between them (true
  catenary curves) and service drops to the houses.
- **Sodium streetlights** on P1, P2, P3, P5 and P7. **P4 is broken** (dark, its
  glass gone); **P6 on Mill Road flickers**.
- Manhole covers, a hydrant, mailboxes, trash cans (one knocked over),
  leaf piles, puddles on the road and sidewalks, potholes and patches.
- Bare trees in the yards.
- Storm drains, wet leaves banked in the gutters, weeds and moss in every
  joint, no-parking signs, a bus stop and bench on Ashgrove, uncollected
  trash, a shopping cart at the junction, a bicycle by the player's fence,
  tyre marks towards each wreck.
- Flyers on the poles, all our own: a missing cat (Toby), a town meeting
  about what happens to the Chernobyl mill, a yard sale at 12 Ashgrove Street.

## Close up

The town is also used for film, so the hero areas (the player's lot, the
junction, the first 30 m of Mill Road) are built to be looked at from a
metre away, in daylight as well as fog:

- Every window has see-through, dirty glass and something behind it:
  curtains with folds, a venetian blind half down with a few slats askew, a
  sheet pinned up, or a bare dark room.
- The upstairs light at 16 is part of the facade. On approach, ground-floor
  windows give onto the same rooms the player can enter. The curtains and
  boards stay in place. [Room layouts](bigger-world/floors.svg) mark the
  original openings.
- The houses beside the player's and on the junction have louvred shutters
  (one hanging), brackets under the eaves and at the porch posts, a gable
  vent, a number plaque, a lantern by the door (lit at 16), a kick plate and
  a letter slot.
- Porches have a rocking chair, a side table with a mug and a paperback, a
  doormat and a hanging basket of something long dead.
- Mailboxes have a flag, a door with a latch and a tube for the paper;
  pickets are pointed and posts capped; the player's gate hangs open.
- Leaf litter is layered: flat wet leaves, then about 3,500 single curled
  leaves banked where the wind leaves them (gutters, fence lines, steps,
  porch corners), then the piles.
- The cars have interiors behind see-through glass.

## Street furniture added in the detail pass

Tar snakes over both roads, a worn crosswalk over Ashgrove by the junction,
four hydrants with yellow kerbs, litter in the gutters, a newspaper box,
cable-TV pedestals, cones at both road closures, TV aerials and dishes on
the roofs, window air conditioners, and dead plants on the porches. The
cars have trim strips, antennas, exhausts, steel wheels with lug nuts, a
roof rack on the wagon and a ticket and tow notice on the sedan.

## What each lot says

| Lot | Story |
| --- | --- |
| 14 Ashgrove (player) | A hose by the porch, the paper still on the path. |
| 12 Ashgrove | The yard sale from the flyer was never cleared away: a collapsed table, boxes, a lamp. |
| 16 Ashgrove | Lived in: a porch swing, pumpkins on the steps going soft, a sheet ghost left in the tree since Halloween. |
| 15 Ashgrove | A child lived here: a ball, a wagon, a tricycle and a sandbox lost in the long grass. |
| 17 Ashgrove | For sale, and nobody is buying; the sedan at the curb has sat on flat tyres for a long time. |
| 3 Mill Road | An empty dog house, a chain, a bowl, and a BEWARE OF DOG sign on the fence. |
| 4 Mill Road | The vacant lot: a station wagon on blocks, tyres, pallets, a mattress. |
| 10 Ashgrove | The boarding-up was never finished: spare plywood leaning on the front wall, a sawhorse still out, a ladder in the grass, a paint can on its side. |

## What the neighbours know

It is Friday 13 November 1998, three years after the last shift. The people in
the streets ([TOWNSFOLK.md](TOWNSFOLK.md)) each have a piece of it, and some
want to hear what the player finds:

- **Toby**, the grey tabby with white paws on the posters, lives round the market
  square on the baker's rolls. Stroke him, then tell Carol Dunn on the corner of
  Mill Road. From then on she sits on a bench there by day, and he comes.
- **Biscuit**, the stray that sniffs along Ashgrove, was Hank Lowery's; the chain
  and the bowl are still at 3 Mill Road.
- **The foreman's log** lies in the mill office. Erin Vale wants to know what it
  says about her sister Elian, the woman on the county's two notices. Lloyd
  Kessler, who waits for the bus, is in it too, and so is his knock.
- **The horn** sounds at ten past ten, the hour at which the mill's time clock
  stopped. Several people have an opinion about it.
- **The pumpkins** at number 16 are Emma Lang's. Her mother notices when one is
  shot.

## Where the player walks

Walk from the hall at 14, through the open entrance and down the
steps. Turn right for School Street. The market and garage court are
on opposite sides of Ashgrove. The lane through the gardens returns
you to the original residential street. **E** opens doors and operates
switches. In the nine new halls, **E** also picks up and replaces a
marked object on the shelf.

At the garage court take the stairs to the high path. A second flight
descends to the railway and a covered work area. Cross the freight
yard to reach the dock and go back up Mill Road for the shorter return.

## Edges

The former west fence and the collision-only perimeter boxes are gone.
Six gaps in the rear fences connect to Garden Lane. Walk round the red
sedan at the pole and keep heading west. The pickup that used to block
Mill Road now stands beside the repair bays. To the east, the fallen
tree still blocks the road at the crushed pickets. Wooded banks, fences,
retaining walls and mill buildings close the outer roads. The two hill
stairs have sloped walkable collision and solid rails.

## Beyond the edges

Past these boundaries the land carries on (`game/scripts/world/world_surround.gd`).
Before this the town and the mill were two islands in an empty grey void, and
flat tree cards stood in for the woods. From the mill road those cards read as
black walls.

At load the game now builds:

- **The land.** It is a 6 m height grid, 330 m round the map.
  - Under the map's own ground it sits just below.
  - Elsewhere it carries on from the nearest edge at that edge's height,
    smoothed where two edges of different height meet.
  - It then rises into low hills, and a ring of higher ridges goes out to 2 km.
- **The lawn shader on the land and on the mill road's plains.** Those plains
  were one flat beige colour.
- **A dead wood, about 4,000 trees.**
  - Every tree stands at least 8 m from anywhere the player can walk, and out
    to 240 m.
  - Up close each one is the mill road's own alder model. Past 85 m on High
    (55 m on Low) it becomes a 55-triangle stand-in.
  - Trees go in 48 m squares, so the wood costs a few dozen draw calls.
- **The wood floor** (`game/scripts/world/wood_floor.gd`). It is thickest by the
  edge walls, where the player sees it up close, and thins out to 90 m.
  - Grass clumps, tufts and weeds (the town's own kit meshes) grow in patches.
  - Branches the trees have dropped lie round their feet.
  - Fallen trunks 3 to 8 m long lie along the slope, beside broken stumps.
  - Stones sit half sunk, with loose branches and low dead shrubs.
  - Small things are drawn to 52 m (34 m on Low) and big ones to 95 m (60 m).
    Only High draws their shadows.

The cards `backdrop_valley` and `backdrop_ends` are hidden. The land has no
collision; the edge walls keep the player in. `-- --no-surround` leaves all of
this out, for comparing.

On the county road `game/scripts/world/mill_road_ground.gd` sets the trees,
their red ribbons and the tall grass clumps on the ground mesh itself. Blender
placed them on the curve the mesh was built from, and the mesh cuts straight
between its columns. As a result:

- some trees on the west bank stood up to a metre in the air;
- some in the east hollow were sunk two metres;
- the clumps had their uphill side cut off by the slope.

## Fungus on the dead wood

What grows on the dead wood (`wood_fungi.gd`). Bracket fungus grows in tiers
up the sides of the stumps and in runs along the flanks of the fallen logs:
level brown and ochre shelves, banded, with a paler growing rim. Clumps of
small capped mushrooms grow on top of the logs, in the moss at the stumps'
feet, and in tufts at about one tree foot in seventeen. WoodFloor records
where it laid each log and stump (`WorldSurround.fallen_logs` and `stumps`),
so the fungus sits on the real bark. About 1,000 brackets and 2,300
mushrooms in two colour-tinted MultiMeshes, gone past 45 m.

## Ruin in the wood

`game/scripts/world/wood_snags.gd` breaks up the rows of whole alders, out to
110 m from the play area:

- snags, trunks snapped off at 2 to 6 m with splintered tops and dead stubs;
- dead trees leant over onto their neighbours;
- trees blown over and lying along the ground, the root plate stood on end;
- crows' nests in the forks of the trees nearest the walls.

They are batched per 48 m square with the bark's wind turned off (the wind
works from each node's origin, and would swing a batched trunk metres).

## Wrecks

`game/scripts/world/wood_wrecks.gd` leaves three of the town's cars to rot
7 m or more past the edge walls (by the county road's west bank, east of the
town and in the hollow by the mill yard): the same meshes and materials, with
the car paint shader's age at full, sunk on flat tyres, tipped on the
uneven ground, and grass grown up round them. No collision.

## Hunters' things

`game/scripts/world/hunting_stands.gd` puts two wooden stands at the wood's
edge looking out over the county road and the north end of the town (four
splayed posts, a platform at 3.4 m with rails, a ladder with a rung gone, a
tin roof half slid off, a rusted folding chair), and nails old boards to
some of the trees nearest the walls: PRIVATE LAND, NO HUNTING, KEEP OUT,
painted on in Label3D.

## The wood's fence

`game/scripts/world/wire_fence.gd` runs an old stock fence round the edge of
the wood, 3.2 m out from the edge walls: split wooden posts leaning every
which way, three strands of barbed wire sagging between them (barbs every
25 cm), snapped strands hanging, and a post down here and there with its wire
trailing. It stops on tarmac, paving and buildings. Drawn to 70 m.

## Mist in the wood

Low mist lies in the dead wood (`wood_mist.gd`): soft sheets a little above
the ground, from 6 m past the edge walls out to 75 m, thickest and widest in
the hollows (ground lower than its surroundings 8 m round). Each sheet is a
flat quad laid on the slope, its edge broken by a slowly drifting noise and
faded where it meets the ground and the trunks, and close to the eye, so it
never shows a hard line. It is lit like the rest of the scene, grey by day
and dark at night. 900 sheets in one MultiMesh, no shadows, about 30 ms at
load.

## Dumped at the wood's edge

`game/scripts/world/fly_tipping.gd` leaves heaps of what people dumped where the
road and the streets meet the trees, 4.5 m past the edge walls: a stained
mattress (flat or leant up), a fridge on its back with its door open, a sofa
with its cushions slumped, a television with a cracked screen, tyres stacked
or rolled apart, split bin bags, and boxes, planks and litter round them.
Built from SmallProps and TownDetail's tyres and bags; drawn to 60 m.

## On the far hills

`game/scripts/world/landmarks.gd` stands things on the hills above the wood,
so the land reads as a valley in a real county:

- a guyed radio mast on the north-west hill, 70 m of lattice, with red
  warning lights blinking slowly, out of step with each other;
- the county water tower on the hill south-east of the town;
- a line of nine power pylons along the east hills, the wires sagging
  between them.

They stand on WorldSurround's terrain and are drawn at any distance; the
haze and fog take them as they take the hills.

## Overgrown yards

Nobody has mown in a long time (`overgrown_yards.gd`, called from
`WorldPass.build`). Long grass and weeds come up along the foot of every
house's walls and along both sides of the picket, board and chain-link
fences, with a wild shrub in some yard corners. Only on lawn
(`ground_lawns`/`ground_beyond`), never on paths, paving or the road, and
never in the player's own yard (`TownDetail.HOME`). Built from the town kit's
own grass and weed meshes as one MultiMesh per mesh, gone past 55 m. About
1,300 pieces, 70 ms at load.

## Crows

Crows sit on the power lines (`crows.gd`): bunches of two to seven along a
span, facing either side of the wire, and one or two on the pole tops. Their
perches are found on the wire meshes themselves, the top of each wire walked
along its edges. Now and then one turns its head or turns round. Loose flocks
circle high over the wood to the north-west, over the mill and to the
south-east, wheeling on wandering circles, beating and then gliding. The beat
is three wing poses as three MultiMeshes, not a vertex shader: a custom
shader on them ran the software renderer out of memory.

## Notices on the poles

Years of notices stapled to the utility poles (`pole_flyers.gd`). A few
sheets are still whole: a heading in faded marker (a yard sale, a room to
let, firewood), smudged lines under it and a fringe of tear-off tabs with
some taken. Most are torn to a top half, a strip or a rain-pasted wad. Each
pole has 25 to 45 rusted staples at hand height, many with a scrap of paper
still under them. Sheets wrap the real shaft, measured from the ring at the
mesh's foot. On 11 poles: about 25 notices and 360 staples, with no
collision.

## Left in the mill yard

Two things the mill left in its receiving yard (`mill_yard_plant.gd`).

- **A forklift** that died out in the yard. Its yellow paint is chalky and
  rusted through at the sills. Its forks are down on a split pallet, the
  front left tyre is flat so it sits down on that corner, the seat is torn,
  a rag hangs on the overhead guard, and there is an oil stain under it.
- **A builder's skip** along the facade west of the dock, its paint scabbed
  with rust. It is filled with brick heaped to the rim at one end, boards
  sticking up, a roll of carpet and bin bags, with a kitchen chair upside
  down on top.

Both have collision. Their spots keep clear of the truck, the bales, the
physics crates and the path from the gate to the dock steps.

## Cobwebs on the porches

Cobwebs and drifted leaves sit in the sheltered corners of the neighbours'
houses (`porch_webs.gd`), under the porch roofs and the eaves where nobody
has swept for years. The corners are found by ray on each house's own mesh,
because the porch roofs have no collision. A corner is a point round the
house with:

- a ceiling 1.6 to 3.4 m above the deck or the ground;
- open air to at least one side, so it is not inside a room;
- a wall within reach just under the ceiling.

Where two walls meet, the web spans the angle; sometimes a smaller web hangs
lower. Leaf litter drifts against the foot of the wall below. The player's
own house is left as it is. In all: 49 webs and 36 leaf drifts on 9 houses.

## Paper on the wind

Sheets of old newspaper and flyers blow along the streets in gusts
(`wind_litter.gd`): east along Ashgrove Street and south down Mill Road, as
each street funnels the wind. They skip and flip when a gust is up and lie
flat when it drops. Each sheet follows the road, pavement and paths by a ray
every frame. Where the ground under it is anything else, or once it has gone
34 m, it starts again upwind. Two plastic bags caught on the edge fences flap
with the same gusts. In all: 11 sheets and 2 bags, moved only while the town
is shown.

## Worn fences

`scripts/world/fence_wear.gd` wears the tall board fences (`fence_tall`).

The runs are read from the faces of the fence's bottom rail: 48 runs, one per side, 924 m in all. Every 3 to 5 m along a run:
- a damp, mossy band at the foot (`moss_strip.png`), where the boards stand in the wet grass;
- on some boards, grime run down from the top (`grime_streaks.png`);
- now and then a board hanging loose from its top nail, swung 7 to 17° off the line;
- now and then a board fallen and lying in the grass at the foot.

The boards use the fence's own wood and have no collision: they hang against the fence or lie flat. Two close views for screenshots, `fence_a` and `fence_b`, are in `town.gd`'s `VIEWS`.

## Roofs

`game/scripts/world/roof_detail.gd` finds each house's ridge from its roof
surfaces (roof_shingle, roof_slate, roof_tin) and puts on it:

- an old TV aerial near one end, with a mast, a boom with crossed elements and
  three guy wires; some are bent over and some have lost elements;
- on most, a satellite dish on a short arm;
- on flat roofs, a dish on a weighted stand, vent boxes and pipe runs.

Everything is one mesh drawn to 160 m. The player's own house is left alone.

## Detail budget

Detail goes where the player looks: the junction, the street in front of
the house, and the porches. Far ends of the streets get fewer props, and
anything small fades out with distance (Godot visibility ranges); the fog
closes the view well before the edges.

## The road to the mill

Follow Mill Road past Ridge Gas & Grocery. The pickup has moved to the
repair bays on the other side of town. Beyond the pavement the road
drops into the valley.
The checkpoint clock has stopped, the bus timetable ends in October 1995,
and the county has put up two notices for Elian Vale with different dates.
A failing lamp stands before the bend in the guardrail.

The north gate opens into the receiving yard. One leaf is still chained.
A fleet truck stands at the loading dock, and one upper pane catches light
at night. The gatehouse is a closed shell; the middle dock door of the mill
stands open, its shutter jammed halfway (docs/MILL_INTERIOR.md). The nearby dock facade
is separate from the distant mass used for the Low fog silhouette.
