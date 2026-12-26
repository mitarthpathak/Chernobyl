# World audit · Chernobyl

## Visual review after Bigger World

The review starts from `aa21e34`. The same 16 cameras cover the street,
a porch, the market and the mill at 03:00 Foggy, 06:00 Normal, 10:00 Clear
and 17:00 Clear. The earlier Bigger World survey starts below.

| What the camera showed | Change |
| --- | --- |
| Looking up from the junction, even a clear morning had a flat grey sky on Compatibility. | The [sky](TIME_WEATHER.md) now renders both cloud exposures in the full-resolution pass, with the same lighting in reflections. |
| The photo swap left a uniform roughness on asphalt. The repairs and pavements caught the same broad highlight. | [Paving](../game/scripts/world/shaders/paving.gdshader) now combines the photographed grain with a separate water mask in metres. The sun dries the exposed stones before the hollows. High and Ultra sample a second area of the mask for longer variations. The broken slab and five repairs keep their existing shapes. |
| In the porch views, a stripe crossed the middle of each wooden board. Flat metal and pale mortar both looked raised. | [SurfacePlates](../game/scripts/world/surface_plates.gd) matches the nine photographed courses to the two different sets of wall UVs. It preserves the paint tint for each lot. The offline bake uses clay colour to set mortar back into the wall. Casings and the original porch also get separate paint and timber finishes. |
| Fine porch railings had coloured fringes at the screen edge. Animated grain also obscured dim paintwork. | The [film pass](GRAPHICS.md) keeps colour channels aligned and reduces the peak grain from 0.045 to 0.014. The higher quality levels recover fine contrast. Compatibility filters diagonal edges under the HUD. |
| An oak board changed width between 14 Ashgrove and the other houses. Floor polish, grout and the paper print caught the same light as their surroundings. | [Interior materials](../game/scripts/world/surface_plates.gd) use the actual UV repeats measured in the Blender house and the metre projections in the other homes. They keep the original per-house choices and share the same textures. Matte paper has much less relief than the tile. The joints stay rough under a wet glaze. |
| In the [worker](../projects/03-character/README.md) views the jacket and trousers had the same weave and the fasteners shared the leather texture. | Separate material slots now give jeans a diagonal twill, the coat a canvas weave and the fasteners an enamel finish. The cap and collar use rib-knit wool. Both GLBs have the same positions, UVs, vertex dye, weights, bind matrices and 65 bones. |
| Sodium light filled the street between lamps and a hard horizontal band separated the distant trees from night fog. | [Street light and weather](GRAPHICS.md#exterior-light) now share a horizon colour. Haze varies with weather and eases out through the doors. The sun reaches farther than the moon, and shadows use more of the map near the player in dense mist. |
| Armchairs and trim met the wall with almost no darkening on Compatibility. | [Contact shading](GRAPHICS.md#contact-shading) uses the depth of nearby opaque surfaces on Compatibility High and Ultra. Forward+ keeps its own occlusion and indirect light with shorter contact shadows. |
| In the house a sharp arc of light crossed the ceiling. The sun-facing panes and the shaded panes gave every wall the same light. Clock changes could snap the lights on before the sky had faded. | [HouseDaylight](TIME_WEATHER.md#indoors-and-outdoors) now softens the edge, weights each opening by orientation and follows the blended daylight. Night adjustment preserves some detail on the stairs. The standalone porch shares the town’s cloud plates and its daytime fog no longer clips to white. |
| In the mill the ward floor and paint were nearly black under working fluorescent tubes. The foreman’s bulb sat in its post. Foggy daylight still produced moonbeams. | [Mill lighting](MILL_INTERIOR.md#window-and-lamp-light) now keeps those surfaces within reach of local lamps, seats the bulb under the shade, catches its light on a bevelled desktop and restores the chair frame. The window light and both kinds of roof beam follow the sky. |
| The tree on Ashgrove had a chalk-white band. The sedan, tyres, branches and wet street had different ideas of the weather. | [Cars and trees](../game/scripts/world/car_tree_detail.gd) use the road’s continuous moisture value. Lichen breaks at the oak furrows. Rust and mud dull the clear coat while water runs across intact paint. The exposed materials share two images in place of two textures previously generated at startup. |
| At the base of the Ashgrove tree a white mound sat on the brown lawn. Nearby tufts and roadside leaves showed parts of several plants on a single cutout. | [Yard surfaces](../game/scripts/world/yard_surfaces.gd) keep the original wear on paths, fit the sheet of sixteen plants to the old UVs, and carry the same fallen leaves over the banks and into hollows. Mud darkens with the weather. High and Ultra blend a second field of dry grass to reduce visible tiling. |
| The room probes drew the street and could also capture the player. With overlapping batch bounds some outside surfaces sampled interior reflections. The first trip outside also compiled a second family of fog shaders on GL. | [Room reflections](GRAPHICS.md#room-reflections) now capture the house and its furniture. The actor receives the reflection without entering the capture. Compatibility keeps the solar glow in the existing sky shader and uses one distance fog path across the threshold. |
| The old road markings and porch furnishings blurred at an angle even with 16× filtering selected. Creased leaves had backlight on one side of the kerb only. | [SurfacePlates](../game/scripts/world/surface_plates.gd) opts the original trilinear materials into the selected anisotropic filter. The import pass visits each shared material once and both sets of leaves transmit the same muted light. |
| On first load the mill and the streets decoded two versions of the same surfaces. The fence even kept the first image’s relief beneath the second photograph. | [Photo selection](../game/scripts/world/user_photos.gd) now happens before loading the mill, pavement and fence maps. The tests cover both photo libraries. The `--user-photos=off` switch still selects the built-in files. |
| In the standalone house build the lawn looked like a pale sheet and the clear preset still put a bank of haze over the steps. | The [porch](../game/scripts/world.gd) now uses the town’s soil, fallen leaves and worn paving. Its grass mesh lacks vertex paint, so an image mask marks the bare patches. Fog hugs the ground only as the air thickens. Tint on the clapboards keeps the paint visible in both builds. |
| Broad vertical stripes ran over the ward blankets because the curtain photograph was also assigned to the beds. The weave on the sofas was unrelated to the colour plate. | The [ward](../game/scripts/mill/mill_kit.gd) keeps the gathered fabric on the hanging screens. The bed covers and pillowcases use different densities of cotton, with folds supplied by the bed mesh. [Sofa upholstery](../game/scripts/homes/home_library.gd) uses the same set of maps with its original household dye. |
| In the low street view on Compatibility, light glinted across the entire road in fog. Standing water caught none of the opposite fence. | [Wet paving](GRAPHICS.md#reflections-on-wet-paving) now picks up nearby shapes on High and Ultra. The pooled areas use the same image as the underlying damp patches. A mist-veiled moon produces a softer highlight. |
| From the actual shoulder camera at night the coat was almost black on the front steps. Toggling the 14 Ashgrove porch lamp made no difference. Its emitter sat inside a shell that cast a shadow in every direction. | [HouseLights](../game/scripts/house_lights.gd) restores the [Blender fixture’s](../projects/01-house-interior/hb/exterior.py) shadow exclusion on the small metal and frosted-glass housing. The original light stays in place at the same power. Walls, railings and the player still cast shadows. |
| On a clear day the edge of the standalone lawn cut straight into empty sky. | The [house sky](TIME_WEATHER.md#indoors-and-outdoors) continues the grass into a distant meadow and bare woodland. This is a background for the house preview. The playable town keeps its own terrain. |
| Under the portrait key light the worker’s cheek and the bridge of his nose shone like hard plastic. The stubble broke up into bright specks in profile. | The [worker materials](../game/scripts/character_look.gd) soften the pore normals, keep skin reflectance near 2.8% at normal incidence and reserve the small, sharp highlight for the eyes. [Blender](../projects/03-character/worker_preview.py) uses the same tint and relief. |

## Bigger World survey

I walked and photographed the game at `481b68b` before changing it. The older sweeps under `game/screenshots` and
the house, soldier, civilian and town renders under `projects` are useful
for checking intent, but several show earlier builds. The art direction is
[the late-1990s northeastern mill town](ART_BIBLE.md). The porch setbacks,
painted clapboards, dead trees, wet road and warm sodium against cold sky are
worth keeping. In this audit, left and right on the map are west and east.
North is towards negative Z in Godot.

I used the house and town preset cameras at 03:00 in fog and 10:00 in
clear weather, the mill walk with the flashlight, fixed ground-level and
aerial views, and the actual third- and first-person controls. The camera
set includes places beyond the former fence so the same shots can be
repeated after construction. The Linux test host uses software rendering.
The house was photographed in Vulkan and the town in GL Compatibility.

| Baseline set | Views checked |
| --- | --- |
| House | Hall and living room, both times, 4 frames |
| Town | 15 cameras at both times, from the front door to dock 05, 30 frames |
| Player and free camera | 24 more frames including the west road, rear fences, four porches, hands, aim, running and an aerial survey |
| Mill | 12 flashlight views from the dock to the ward |
| Pose checks | 54 in-hand and 18 slung views of the playable rig |

The older reference sets comprised 308 game screenshots and 130 renders
from the four relevant Blender projects. I repeated the 142 views above
and added 20 close views of road repairs and water and 12 portraits on
each build. The camera positions and weather are matched in each pair.

In the first [road sweep](../game/tools/road_views.gd) a utility pole
hid one side of a repair. Another camera sat below the old forest floor
and inside the new school entrance. I moved both to points on the two
walkable grids and repeated the 20 road views in both builds. The
[freight gate](bigger-world/yard.jpg) now shows what changed at the
western edge of the old mill yard in daylight and fog.

## What the player sees

### W1 · The ends of Ashgrove

The view from 14 gives a good bearing. Through the doorway, the porch,
gate, overhead wire and T-junction line up with the next street. At the
east end a fallen tree actually occupies the lane. Keep the stump, crushed
pickets and the collision along the crown. At the other end a crashed car,
two temporary barriers and a continuous garden fence all say stop in the
same few metres. The west walk actually stops at x = −29.1 m.
From above, the street runs out in a flat dark rectangle cut into the
light woods. Looking straight on, the stripes and planks fill the frame. That
leaves almost no choice of route once the player has seen the mill. Keep the car as a landmark and continue the street.

### W2 · A second way home

The road downhill has a readable grade, a damaged pickup to move around
and the mill sign at the destination. The yard funnels everyone onto dock
04. There is no reason to look around the side or take a different way
back. West of the road the existing ground sits 4.58 m above road grade
and ends in an abrupt drop into the yard. A millworkers' path can use
that height and connect a rail siding to the new neighbourhood.
At night the broken lettering on the gate and the lit steps carry well
in silhouette. Keep the freight side dimmer than this main entrance.
The road's telegraph pole and the fallen tree both stop the player where
their geometry suggests they should. Several other stops are empty air,
including the road verge on the slope. Replace the collision-only boxes
at the perimeter with visible surfaces.

### W3 · What lies behind the houses

The yards already have bins, drums, tired lawns, fallen branches and
occasional toys. They have much the same depth and back fence, so looking
down the side of a house tells very little about where the player is.
A few usable gate openings should join the original gardens to a new lane.
Keep quiet stretches. Use the open square, a school, allotments and a
garage court to give each turn a different shape and a clear way back.

### H1 · Doors that only look usable

At 14 Ashgrove the steps, open door, hallway and room beyond form one
continuous space. The six other detached homes have casings and handles,
but their doors belong to the facade mesh. A porch is a dead end even
when there is light at a window. The hospital, service station and
bookseller have a different use and should be counted separately. Preserve
14's permanently open entrance and the working interior doors. Give the
other homes hinged leaves, real thresholds and furnishings scaled to the
player's 0.56 m wide capsule and 1.75 m height. Keep a door's swing and
the route back outside clear. On the blue porch at 12 the screen fills
the whole recess. At 13 the portico shelters two doors under a fanlight.
At 15 the narrow cottage has almost no space for a swing beyond the steps.
Number 3 faces east across Mill Road. Each opening needs its own
position and heading.

### H2 · Interior light and signs of use

At 03:00 in the house the hall lamp cuts a clean stair shadow. Living-room
light falls in two pools, warm over the side table and cool around the CRT.
At 10:00 the floral paper and dado come forward and the bottles, loose
sheets and cup stand out. Each home should have a recognisable use and wear pattern. Change the plan with the footprint and vary furniture,
wall treatments, cloth, clutter and which light is on. A lamp behind a solid
party wall should not light the street. Keep the existing house as a control.

### H3 · Objects within reach

A house visit needs the same feedback as the original doors and light
switches. The porch lights, chairs and small objects give no indication
of reach from the road. Keep the prompt quiet until a usable item is in
front of the player. Let a nearby object be examined and put back. A
target behind a wall must never steal the interaction.

### C1 · The person at camera distance

The playable civilian comes from a skinned mesh with a 65-bone rig. The
older soldier renders are useful for weapon scale only. The over-the-shoulder
view spends most of its time on the back of the head, shoulders and coat.
In the running view the jacket is a smooth green tube with a seam down
the back. In the closer shot it has a lapel but little thickness at the
neck or cuffs. The jeans read as two pale stripes. Sunlight flattens out
the cheeks and bare knuckles, and the dark hair looks almost solid.
The support hand wraps the grip as one block despite a measured grip
error of 0.0 cm at aim. In the slung side view the rifle seems to hover.
The measured walk, run and jump cycles are 1.30, 0.67 and 2.27 seconds. A short work coat over a shirt, rib-knit cap, heavier denim, worn leather and detailed fingers
should all read from the playing camera. Keep the same reach,
stance, sight picture and feet while giving the silhouette and fabric more
structure. Check raised and slung poses, first person, movement and landings.

### G1 · Surface and navigation cues

Lighting, gutter wear and loose objects do more for the older street than
uniformly scattered props. From the east kerb under sodium lights, the
road patches read as dark rectangles, and isolated puddles have a bright
ring. Thin wires and pickets break into dots in the GL Low shots. In
the 03:00 view across to 16, the neighbouring facade at 14 goes almost
white. This also happens in the clear daytime frame. Check both angles
again after changing the lighting. Carry the same material scale round
each corner.
Use poles, wires, worn paint, signs and a few lit windows to lead the eye
in poor visibility. A small bilingual grocer's sign and imported goods can
sit alongside the English street names. Use period domestic objects,
including Eastern European furniture, without changing the location or
introducing narrative.

### G2 · Entering the mill

The dock's yellow step edges and lit door read well in the fog. Just
inside, the `receiving` and `entry_left` views are almost black even with
`--flashlight`. A few bulbs are visible. Further in, the shaft in the
spinning hall, the loom silhouettes, the light in the weaving shed, the
exam sign and teal ward curtains all give good bearings. Check the beam,
shadow budget and black levels in the transition room. Preserve the
contrast and the player's reason to use the flashlight. A separate GL
probe also logged that dual-paraboloid street shadows are unsupported.

### P1 · The cost of going farther

The original scene already assembles the house, streets, mill halls,
overgrown plots and distant woods together. The first headless town test
reported 952 MultiMeshes, including 940 culled chunks, and 96 loose props.
A flood from the junction recorded 13,401 connected samples on a 0.5 m grid, approximately
3,350 m². The test probes for the player's headroom on solid surfaces and
checks for rails between adjacent samples. It ignores movable litter and
excludes the house interior, mill interior and isolated scenery. The
gate and yard are connected. None of the five proposed destinations are.
There is little benefit in drawing more empty back rooms from the street.
Share resources, limit detail by range, hide opaque sightlines, and build
nearby rooms on demand. Compare the same viewpoints and the same thermal
and cache conditions as closely as practical. Count connected outdoor
floor separately from bounding rectangles, scenery and indoor floors.

## Changes and checks

### W1–W3 · A street grid and two walks home

[Walking map with the two checked routes](bigger-world/walk.svg) ·
[The same three views looking west](bigger-world/expansion.jpg)

From the steps at 14, turn right on Ashgrove. Pass the red sedan at the
pole and continue along the new section of road. The old Mill Road pickup
is now beside the repair bays. At School Street, the clock tower
is on the left and the market is on the right. The square has fruit
stalls, shop windows and a grocer advertising in English and Cyrillic.
Orchard Road continues past the workshops to the greenhouse and allotments.
Garden Lane connects three more porches and the six openings behind the
original plots. The market, school and repair shop are public landmarks.
The garage work bay and greenhouse are open.

During an offline Blender rebuild the worn paths beside several porches
changed sides. The [street kit](../projects/03-town/tk/street_kit.py)
chose a side from Python's per-process string hash. The result differed
from the checked-in terrain at 524 vertices, all in the bare-earth mask.
The [lot plan](../projects/03-town/plan.py) now records the direction.
The path goes left at 10 and 18 Ashgrove when seen from the street.
Rebuilding reproduces the walk in the photographs, including the original
paths at 14. The shipped terrain did not need to change.

The longer loop leads past the playground and garage court, up the brick
stairs, over a wooded rise, then down to a boxcar, crane and timber stacks.
Return by the original gate and county road. Both flights have sloped
walking surfaces following the tread noses and rails on the exposed sides.
There is no map transition. Fences, the fallen tree, exposed rock, woods,
hills and the mill bound the walk. The old perimeter stops have been
removed. The rock faces use the same profile for display and collision.

The district test ran the player along 22 neighbourhood legs, up and
over to the yard in 13 legs, and back in 14. It went both ways through
all six original rear gates, tested 224 camera bearings and landed 14
jumps without a fall reset. A loose plank could previously give a runner
its own speed. Only solid architecture acts as a moving platform now.
The loose-object test covers 20 more pieces in the new streets. Kicking
one of the market tins sent another towards a stall before its own turn.
The test records settled positions before the first run. All 20 must have
a run-up and move by more than a centimetre during the sweep, including
movement from an earlier collision. The same three original props lack a
clear run-up or flat footing. A separate stability test checks all 116.

The stack of eight pallets by the freight sign gives the worker a
1.20 m ledge. A running jump sweep can pass if the player lands safely
beside the stack. I added two checks that require him to finish on top,
once from a standstill and once catching the edge after takeoff. Both
exercise the normal jump input and check the shoulder camera throughout
the climb.

### P1 · Outdoor floor and rendering cost

[Matched half-metre surveys](bigger-world/survey.svg)

The same survey after construction reached 57,566 samples, approximately
14,392 m² or 4.30 times the original connected outdoor floor. The growth
includes lawns, play spaces, yards, the wooded slope and terraces.
It does not measure street length. For reproducibility, see
[the survey](../game/tools/town_survey.gd) and the
[route tests](../game/scripts/world/district_test.gd).

I compared the two grids cell by cell. Of the old samples, 13,390 still
connect to the junction. The new routes add 44,176. I checked the 11
points the capsule can no longer occupy. Three touch the tall fence,
three the porch at 16, four the trunk beside it and one the mill gate.
The entry at 16 and the walk through the gate both passed. Repeating
the surveys on both versions produced identical maps for each version.
The map from the Windows release pack also matched the updated project
at every sample.

The town import keeps 6,149 repeated objects in 1,454 MultiMeshes. 1,442
of those use distance-limited chunks. Opaque parts of the buildings provide
occlusion geometry. The treeline changes to simple models at a distance,
and small ground details are culled by patch. The interior at 14 drops
distant furniture first. The windows and porch stay. Room lights have
their own render layers. Roughness, AO and metal masks use up to 1K in
the town, leaving street-level colour and normals intact. After the first
build, a local cache reuses just the indexed geometry of the fixed street
scatter. Changed inputs or a failed checksum cause regeneration. Start
with `--no-gen-cache` to profile without this cache.

### H1–H2 · A route through the front door

[Nine ground floors at one scale](bigger-world/floors.svg) ·
[The original house at both times](bigger-world/house.jpg) ·
[Day and night inside](bigger-world/interiors.jpg) ·
[Floor finishes](bigger-world/prints.jpg) ·
[The narrow kitchens](bigger-world/pantry.jpg)

All ten detached domestic buildings now have accessible interiors, counting
the original at 14. The six other houses off Ashgrove and Mill Road and the
three on Garden Lane have newly furnished ground floors. The flat over the
bookshop, upper floors of the new interiors and public buildings such as
the school are outside this count. No change of scene occurs at a door.

| Approach | What to look for |
| --- | --- |
| 10 and 12 Ashgrove | Go round the crashed car to the picket gate at 10. Both porches lead to a short hall which turns into a passage. The door screen turns on the same hinge as the leaf. |
| 16 Ashgrove | The full porch has a post to the side of the walking line. The vestibule and its two front rooms face the road. |
| 13 and 15 Ashgrove | A double door leads to a long hall at 13, with a deep three-sided kitchen window overlooking the side yard. The little cottage at 15 uses a shortened kitchen run and single bed. |
| 3 Mill Road | From the east, pass the mailbox and go up the steps. Return through the same opening. |
| 2, 6 and 10 Garden Lane | The middle house reverses the side-entry plan. The three gardens and public lane are connected to the older street. |

[HomePlan](../game/scripts/homes/home_plan.gd) reads the hinge, building
dimensions and window openings from the Blender export. Each address seeds
the plan, furniture, colour and finish choices. The floor plan determines
where a full wall unit, armchair, dresser or washer can fit. Books, the
printed rugs, curtain folds, enamel cookware, pinstriped paper and wood
panels carry the detail at eye level. The builder and material keys are in
[domestic](../projects/03-town/domestic/). Room-specific pendants and
window spots share HouseLights and HouseDaylight with 14. Their render
layers isolate neighbouring houses. Their shadow maps separate rooms
within one house.

I checked direct light on [both sides of solid partitions](bigger-world/walls.jpg)
using [three lamp settings](GRAPHICS.md#light-across-a-partition).
The first pass looked straight at a bookcase in the villa, so I repeated
the check above the shelves in every home. With clear daylight on High
and night fog on Low, all 120 comparisons passed in GL Compatibility.
There were 15 partitions, two sides, two camera heights and two times
of day. I independently read back the 360 saved PNGs. A lamp across the
partition changed the mean absolute channel value by at most 0.48 out
of 255. The lamp in the same room changed it by at least 15.97.

There was a sharp rectangle of warm light on the living room wall in
three of the night views. I switched off every lamp except the hall
light and covered the doorway with a temporary shadow caster. At
10 Garden Lane the result matched the lights-off image pixel for pixel.
At 16 Ashgrove and 3 Mill Road the mean absolute difference over the
frame fell below 0.024. The light was travelling through the opening.
I kept the original spill. The test blocker exists only in that capture.

On the sheet every front door faces the reader. I drew the walls from
the collision boxes below the sill, the windows from the Blender opening
list, and the furniture footprints from the meshes placed by the room
builder. The cottage at 15 measures 7 × 6.6 m and the villa at 13 has an
11 × 11 m main block. The three offset entrances make room for a cross
passage. The other six have a central hall. The bay at 13 projects an
extra 70 cm beyond the main wall.

The first furnished sweep showed a repeated red rug at 10 and 12 and
identical chequered floors in all nine kitchens. I drew a blue stepped
diamond rug, a pale vine rug and two more kitchen finishes. A worn
rosette print and a quieter marbled pattern share an embossed seam,
scuffs and roughness. Different parts of the address seed select living
room rugs and kitchen floors. The bedroom never repeats the living room
rug. The house test checks the materials assigned to the meshes and
compares every room after the floor has been released and built again.

From the kitchen door at 6 Garden Lane the cooker is almost out of sight.
The first views left a long stretch of bare tiles under the crockery.
I fitted a low painted cabinet with a brass samovar, tray and tea glasses.
The other long, narrow kitchen has a roll-top bread box and a set of
preserving jars. The address chooses the contents. The rack needs an
uninterrupted patch of wall clear of the fridge, table and radiator.
Both cabinets have solid bases. The pieces on top are fixed.

The first photograph at 10 Garden Lane showed the chair in front of the
bread box. The table and cabinet were 73 mm apart. The meshes cleared
each other, but the player failed a walk to the worktop. The shelf
position now determines how far along the window to put the table. The
gap measures 849 mm beside the table and 1,025 mm beside the chair.
Both counter walks pass, including the turn and return to the doorway.

The first approach used to convert three colour images to normals while
the player was walking. Mint tile now uses the original house normal and
roughness maps. The two [decal normals](../projects/03-town/domestic/relief.gd)
use opacity as well as colour to keep the surrounding paint smooth.
I ran the [approach profiler](../game/tools/home_load.gd) six times per
version at 60 fixed steps per second, headless with empty user directories.
I varied the first address and alternated run order. Preparing the three
finishes took a median 118.84 ms in total before baking and 3.02 ms after.
The median cost of the slowest finish fell from 53.82 to 2.22 ms.
One finish still took 18.90 ms in the slowest run. These are synchronous
calls across several frames, excluding rendering and the furniture model.

The [close views of the walls](bigger-world/finishes.jpg) showed the
same patch of flaking paint on glazed tile and varnished panelling at
several addresses. I kept it on paint and paper, moved it above the trim
and varied its size and position using the house seed. The old surface
failed a vertex check in every new home. The revised surfaces passed
that check in all nine. The furniture still receives the same random draws.

[TownHomes](../game/scripts/homes/town_homes.gd) starts reading the
furniture and seven texture files in the background within 8.6 m. It
instantiates the furniture library on the main thread. Within 6 m it
builds one room per frame. Coming within 1.85 m completes the floor
immediately, even on a teleport. The player and the active camera both
count. Beyond 8.6 m, or 11.6 m with an open door, the floor is freed and
the window backing returns. The door, threshold and outer walls stay.
The nine homes share one furniture library.

I compared the two loading methods with the finished maps held constant.
The [12 paired runs](bigger-world/approach.csv) each used an empty
user directory and a real-time 60 FPS cap so the loader could work
between frames. I timed the main thread inside the preparation calls
and two circuits of 48 rooms, excluding rendering. The median total
preparation time fell from 32.95 to 1.34 ms and the slowest call in a
typical run from 16.39 to 1.16 ms. Both took four calls at the median.
Building a room still takes time. The median of the slowest room per
first circuit went from 9.08 to 9.58 ms. The worst return visit with
background loading took 55.30 ms. These measurements cannot guarantee
a smooth frame on every doorstep.

At 7.35 m from 12 Ashgrove I moved the camera away after one frame.
All eight requests completed and no floor appeared. In separate runs
I moved straight to the steps and closed the scene during a pending
load. The first run had a complete floor on the next frame. The second
released the requests without any resource warnings.

I also left the player at 14 and sent the free camera to each entrance.
It turned back after two frames, while the floor was still under construction.
All nine incomplete floors were freed and the windows kept their backing.
On the second approach each room took one frame to assemble. The complete
interior appeared in place of the backing on the last frame. Returning
to 14 released the floors and restored the original window light count.

I repeated the [camera walk](../game/tools/home_load.gd) for 25 circuits
starting at 12 Ashgrove. Each floor was cancelled after two rooms and
then revisited, alternating between walking up to the door and moving
straight to the steps. All 225 cancellations and 225 completed visits
released their floors. After every circuit there were 2,442 resources
and ten original daylight windows. The first circuit had one extra
node. I traced it to an existing audio player finishing playback.
Circuits 2–25 ended with 10,505 nodes and 23,358 objects. Godot's static
memory counter varied by 1,728 bytes across those 24 readings. A second
run of 26 circuits starting at 6 Garden Lane covered another 234 visits
and 234 cancellations. The final counts matched the first run. These
headless checks cannot measure graphics memory.

I reviewed the porch, hall and four side rooms in clear daylight and
night fog at every new address. This exposed four stacks of timber
through the walls, a dark window backing protruding through the villa
tiles, trees growing into rooms and a screen left in the opening.
I adjusted the timber supports, cut the kitchen bay through the shell,
moved four trees and attached the screen to the moving leaf.
The [house walk](../game/scripts/homes/homes_test.gd) now runs from the
road through the gate and over the porch, uses the interaction action,
visits the five rooms and returns to the road. It covers 45 room visits,
720 camera bearings, paired door movement and cleanup after travelling away.

### H3 · Switches and shelf objects

[Light switch and inspection views](bigger-world/interactions.jpg) ·
[Keyboard and gamepad at 12 Ashgrove](bigger-world/controls.jpg)

Each of the nine new halls has an enamel mug alongside a radio, camera
or alarm clock. Face an object within 1.42 m. A small diamond marks which
one **E** will pick up. Drag or use the arrows to turn it. Use the wheel
or **+** and **−** to zoom, then **E** or **Esc** to put it back.
On a pad use **X**, the right stick, the bumpers and **X** or **B**.
These are visual inspections. The radio is silent and nothing leaves
the house. The view shares the original mesh and materials. It pauses
the world and keeps one frame behind the object while you turn it.

The [focus check](../game/scripts/homes/home_focus.gd) requires the player
to be in the same room with a clear path from both the body and camera.
The rocker moves with its light. A manual setting survives a walk round
the block until the session ends. I checked 48 circuits, including three
cross passages, and turned and returned all 18 objects. I also tested
blocked reaches through solid walls. These runs used simulated inputs.

The porch used to say **E** even after **X** opened the door at 12.
At the shelf, moving a stick after using the keyboard left the old
hint on screen. The [input handler](../game/scripts/feel/game_feel.gd)
now records the device before mouse look consumes the event. Inspection
updates the same setting while the world is paused. A stick movement
of 0.03 left the keyboard hint in place. A movement of 0.72 changed
it to **X** before the button press. I reproduced four stale hints at
12 and then checked 23 actions and labels at each of the nine homes.
All 207 passed. The regular house walk now opens each door with **E**,
returns through it with **X** and checks both sets of controls at the shelf.
I also switched devices at four doors in the original house and at the
mill fire door, radio and reading panel. Opening the fire door revealed
the spinning hall. Closing it with the keyboard hid the hall again.

At 15 Ashgrove the camera could slip out of the narrow hall and lose the
mug. A shorter shoulder offset and a low carry make the shelf visible.
Aiming restores the normal sight picture. The first low pose left the
support hand 164 mm off the grip. Both arms now share the change in reach.

The house-only `--feel-shots` sequence moved the camera to the street
outside its playable floor. This left the location card over empty space.
The house build now photographs the hallway at 14. The town still uses
the road. I checked [both interfaces](bigger-world/interface.jpg) in
two seven-shot sequences, including the existing
`created by mitarthpathak` credit in Settings. The change is confined
to the command-line photographer.

### C1 · The millworker

[The worker in play](bigger-world/player.jpg) ·
[Portrait and materials](bigger-world/worker.jpg) ·
[Movement and grip](bigger-world/pose.jpg)

I added twelve matched close-ups per build to the earlier walk and
animation sweeps. These use the same Godot camera, poses, light and
backdrop on the untouched baseline and the new model. The new silhouette
comes from a short canvas coat with a yoke, back pleats, elbow panels,
folded collar and cuffs. The watch cap leaves a line of hair over the
ears. I reshaped the jaw, cheeks, nose and brow, adjusted the shoulders
and gave the jeans a heavier cut with real folds. Fine ribs, hide,
flannel and canvas use separate tangent normals and roughness maps.
The [Blender build](../projects/03-character/README.md) packs a lit
preview and exports the playable mesh with the original rest skeleton.

The original support hand rolled so far that the little finger ended up
above the index finger. Measuring the centre of the palm missed this.
The new solver seats each finger, and both hands relax when the rifle
moves to the back. Two loops of skinned webbing meet the rifle there.
The [rig test](../game/scripts/worker_test.gd) matched the local rests
and parents of all 65 bones, sampled 977 poses and measured the engaged
hand in 398 of them. Maximum palm error rounded to 0.00 mm. Peak wrist
roll was 11.3° and the index knuckle stayed at least 59.6 mm above the
little finger along the grip. It also checked takeoff and landing,
firing, both camera modes, sprint release and sling attachments.

The closer silhouette costs 53,774 triangles on the body, up from 29,856,
plus 1,314 when the sling is visible. The game uses Godot mesh LODs and
shares the head, hair and boot maps with the FBX. The coat and strap are
skinned. Neither is a cloth simulation, so a tight bend can compress
the cuffs or a pocket flap. The hand measurements refer to the joints
and grip target. They cannot exclude every contact between glove and
stock during a transition.

Opening the six motion files on a fresh installation also loaded the
old body six times. The importer now skips the mesh in those six scenes.
I serialised each rest, parent and local pose, the animation settings
and the tracks, target paths, interpolation, times, values and transitions.
All six dumps matched byte for byte across 936 tracks and 6,511 keys.
A headless read and dump of the six sources fell from 1.48 s to 0.16 s
and from 255,752 to 64,112 KiB peak RSS in this isolated check. The
[worker test](../game/scripts/worker_test.gd) inspects the actual scene
nodes even when the fitted animations are already cached.

I also compared the 36 extracted clip textures with the six originals.
Each copy matched, and the updated clip scenes had no dependencies on
those copies. The [Town export preset](../game/export_presets.cfg) leaves
them out. The editor keeps the source files. I opened the Windows pack,
counted six original maps and zero copies, and loaded all six animations.

### G1 · Street surfaces, light and silhouettes

[Street comparisons](bigger-world/street.jpg) ·
[Market and school](bigger-world/west-end.jpg) ·
[Allotments and Garden Lane](bigger-world/gardens.jpg) ·
[Freight and workshop](bigger-world/freight.jpg)

The five straight road patches now have chipped edges, rubbed aggregate
and a narrow tar seal. [RoadRepair](../game/scripts/world/road_repair.gd)
reuses their footprints and surface height. Ground decals and the shallow
water meshes share one 512-pixel copy of the supplied puddle photograph.
Its pale concrete fringe fades into a darker wet edge. In the open garage
the tube points across the bench, with a broader pool of light on the
tools. The oil stain leaves the concrete grain visible.

An isolated camera cut could hide a problem at 14. I repeated a five-view
walk ending across the road at 03:00 and counted near-white samples over
the facade. The original lamp ranges produced 6,421 and resetting camera
interpolation alone produced 6,415. Keeping the porch shadow until the
lamp faded out produced zero. [HouseLights](../game/scripts/house_lights.gd)
now keeps each local shadow through its fade. The porch reaches the far
kerb and the indoor lamps retire sooner. A test checks the fading lamps
as well as the street materials.

On Compatibility, overhead lines thinner than one pixel now widen just
enough to sample, with lower opacity to retain the impression of a fine
wire. Forward+ keeps temporal filtering. Ground mist follows both sets of
stairs and the freight path when volumetric fog is enabled. The nine
occupied houses remove ground mist locally. The open work bay keeps some
of the outdoor haze.

The last leaves on the street trees were hanging from the transparent
corners of twig cards. I measured the distance between each attachment and
its nearest solid branch vertex before wind deformation. Of 4,192 anchors
on 62 trees, none were within a millimetre. After moving the anchors onto
the wood, all 4,192 were. The atlas now pivots each leaf about the stem.
A gradual change in the twig cutout threshold keeps finer sprays visible
on the smaller mip levels. Leaves, fungus and dropped branches switch
by stand so walking the length of the street keeps nearby detail visible.

### G2 · The receiving bay

[Matched mill views](bigger-world/mill.jpg)

The flashlight made no measurable difference in a frozen view of the bay.
With all the lights in the halls beyond the fire door, mean display luma
was 0.0064 with the beam both on and off. Temporarily hiding only the
deep hall lights brought it to 0.0727 on and 0.0629 off. That located the
problem in the competing lights behind the door.

[MillInterior](../game/scripts/mill/mill_interior.gd) now hides the deeper
rooms when the camera is in receiving and the fire door is physically
closed. A partly open or reversing leaf still reveals the rooms. The
east lobby and training floor use the wing's lighting. A camera held at
the threshold recorded 10,750 draw calls looking through the open door
and 1,394 after closure. I also reversed a closing door and checked both
states, the lobby and the upstairs approaches.

### P1 · Geometry and quality settings

[WoodFloor](../game/scripts/world/wood_floor.gd) used to build a new copy
of each fallen log, broken branch, stump and stone for every forest patch.
Ten shared shapes now supply 2,959 instances. This preserves 191,276
instanced triangles using 1,160 unique triangles. A bounding rectangle
skips expensive distance tests outside the planted strip. The same random
offsets are consumed so that the scatter keeps its positions.

Two launches with identical inputs produced nine different meshes in the
heaps of dumped furniture at the woodland edge. [FlyTipping](../game/scripts/world/fly_tipping.gd)
used the global shuffle to choose the pieces. Picking without replacement
from its own seeded generator keeps the scene repeatable. I loaded the
town and all nine floors twice and compared 1,797 mesh instances and
2,402 collision shapes. All paths and contents matched.

The east wing alone could take a second to build. The closed ends of
pipes, bottles and turned parts ran through the tangent generator as
quads with two corners in the same place. [MillKit](../game/scripts/mill/mill_kit.gd)
now emits only the surviving triangle. Each material has typed vertex
buffers. Cloth uses one pass to measure the folds for its texture coordinates.

In the headless comparison above, counting each distinct surface once,
this removed 44,749 collapsed triangles from 1,306,624. I expanded the
indices and compared the remaining triangles in order. Positions, normals,
UVs, colours and collision shapes matched. Tangent directions changed by
at most 0.013° with no reversal of handedness. The mill test checks both
kinds of end cap, including winding and the number of indexed triangles.

A sweep through all four settings exposed a resolution reversal on
Compatibility. High and Ultra inherited the town's 58% Low scale, below
Medium's 72%. [GraphicsQuality](../game/scripts/graphics/graphics_quality.gd)
now separates full resolution and foliage detail from the lighting features
that need Forward+. Colour separation at the corners stays under a pixel
per channel to protect thin rails and shop lettering. See the
[change log](CHANGELOG_BIGGER_WORLD.md) for the measurements and limits.

The seven room reflection probes shared an atlas with 64 slots. I kept
the same probe resolution and reserved eight slots. In a separate
seven-probe scene at 192 × 108 this freed 224 MiB in Compatibility and
420 MiB in Forward+ according to Godot. The full town has other costs.
The [Vulkan exit warning](GRAPHICS.md#room-reflections) still occurs
with either atlas size and with the unmodified house.

A short capture could exit while existing sound buffers were still in
use. A 12-frame hallway run left four audio objects in the engine log.
The four built-in capture modes now use the self-tests' shutdown helper
after saving the last frame. I repeated the 20 images from `--shots`,
`--preset-shots`, `--gfx-shots` and `--feel-shots`. The audio objects
were released in every case. This only affects command-line captures.

### P1 · Measured cost and remaining limits

[Six-run medians](CHANGELOG_BIGGER_WORLD.md#performance-on-the-same-machine) ·
[Camera ranges](bigger-world/frame-rate.svg) ·
[Measurements](bigger-world/performance.csv)

On the same Linux software renderer, median peak memory on repeat
town launches fell from 3,550 to 3,132 MiB. The time until the loading
screen cleared fell from 19.88 to 14.49 seconds. Fresh launches improved
too. A separate test with the same 509 MiB of old shader variants in
each game data directory reached 7,654.5 and 7,535.8 MiB respectively.
The amount of existing cache matters to the memory estimate.

The five-camera rate rose from 2.75 to 4.56 FPS. Most of the saving was
at 14 Ashgrove and on Mill Road. Three individual views were slower at
the median. The largest local drop was looking west, from 6.24 to 5.48
FPS. This sightline now reaches into the square and needs about 536
more draw calls per frame. It is the first place I would profile on a
dedicated GPU. These runs measured software GL on Low. They cannot
establish frame pacing, dedicated VRAM or Forward+ shadows on a gaming PC.

In the [second comparison](CHANGELOG_BIGGER_WORLD.md#recheck-after-the-controller-changes)
I reversed the launch order and checked the final input code on a
fresh cloud instance. Repeat launches still used less RAM and reached
the street sooner. Looking west remained the biggest local slowdown.

The original house keeps its upstairs rooms. The nine additional
interiors stop at the ground floor. The school, shops and bookshop flat
remain exterior landmarks. Three existing loose objects lack a clear
run-up. The [remaining hardware checks](CHANGELOG_BIGGER_WORLD.md#still-worth-checking-on-a-gaming-pc)
cover controller input, tight poses and the Vulkan exit warning.
