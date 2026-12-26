# People and traffic

Chernobyl has neighbours: twenty-three people in the streets and three behind
the wheel. The code is in `game/scripts/life/`; the models come from
[projects/06-townsfolk](../projects/06-townsfolk/README.md),
[projects/07-traffic](../projects/07-traffic/README.md) and, for what people
carry, [projects/11-street-things](../projects/11-street-things/README.md).

![Earl and Andre at the fire in the garage court](../game/screenshots/life/fire_night.png)

![Lloyd Kessler waiting for the number four](../game/screenshots/life/bus_stop_night.png)

![Ruth and Carol on the corner of Mill Road, Marcus coming up the pavement](../game/screenshots/life/corner_day.png)

| File | What it does |
| --- | --- |
| `town_cast.gd` | Who lives here and what a day of theirs looks like (`PEOPLE`), what stands about because of them (`THINGS`) |
| `townsfolk.gd` | Keeps their clock, answers what they ask of the town, tells them about shots and guns |
| `townsperson.gd` | One person: where they go, what they do there, the weather, fright |
| `person_body.gd` | The body: clips, what the hands hold, eyes, lids, jaw, breath |
| `talk.gd` | What is said, and what they have been told; the lines are in `assets/life/talk.json` |
| `things.gd`, `drum_fire.gd` | Cups, umbrellas, a rake, a suitcase; the drum with the fire |
| `walk_map.gd` | Where feet can go: a quarter-metre map made from the town's collision |
| `usable.gd` | What E works on: people, the dog, cats |
| `street_traffic.gd` | The route, the right of way, who drives, what is parked (`CARS`, `PARKED`) |
| `street_car.gd` | One car: paint, plates, driver, wheels, lamps, engine |
| `life_test.gd` | The self-test |

`town.gd` calls `Townsfolk.come_out()` once, after the world pass.

## Who is out, and when

| Who | By day | By night |
| --- | --- | --- |
| Walter Hale | walks past number 14, reads faces from a bench on the square | cannot sleep: to the bus stop and back |
| Danny Pruitt | the corner of Mill Road, from noon | the same corner |
| Lloyd Kessler | a bench on the square, with the Courier | the bus stop, with a suitcase |
| Marcus Bell | coffee on the square | walks Ashgrove with a torch |
| Officer Novak | the square, now and then | outside number 16; tries the door of number 12 |
| Beth and Peter Lang | sweep and rake the yard of number 16 | |
| Ruth Amsel, Carol Dunn | talk on the corner of Mill Road | |
| Lou Marchetti | the junction box on Mill Road | again from half past six |
| Erin | up and down Ashgrove | the pay phone at the station |
| Tony Russo | his car, which will not start | the same |
| Grace Adeyemi | the hospital, the pavement, the market | |
| Nora Whitcomb | writes the empty houses down, takes pictures | |
| Sam Ortega | runs, seven to eleven | |
| Diane and Ray Kemper | talk on the square | |
| Frank Doyle | the square, with a clipboard | the square, with a cigarette |
| Dot Marsh | the bakery, from two in the morning | |
| Earl Tibbs, Andre Baptiste | the repair bay, the square | the fire in the garage court |
| Hank Lowery | | the fence on Garden Lane |
| Gus Petrov | the allotments | |

Somebody whose hours end walks home, and is gone once nobody is looking.

## What they do

- **They talk.** `E` in front of somebody: they stop, turn and say who they are;
  the next time what they make of the night or the weather, and a little more of
  their story. `E` again goes on, walking away ends it. Four pairs can be
  overheard from about eight metres.
- **They want to know things.** The hint changes when the player has found
  something out: the grey cat, the stray dog, the foreman's log, the horn. What
  they are told changes what they say, and for Carol where she goes.
- **Weather.** Umbrellas go up in the rain. Who has none goes under the nearest
  roof, unless they do not mind. Below eight degrees hands go into pockets and
  breath shows.
- **Manners.** They wait at the kerb for a car, keep to the right, and step
  round a player who stands in the way after a moment.
- **A gun** held up to somebody puts their hands up. At a shot within 45 m some
  run and the others get down; it passes. Officer Novak comes to his feet, and
  Lloyd does not look round. Shots pass through people: nobody can be hurt.
- **Ten past ten at night**, when the clock runs, the mill's shift horn sounds
  twice. There has been no steam for three years. Everybody stops and looks.

## Adding somebody

1. A line in `projects/06-townsfolk/cast.json`, then the three commands in its
   README.
2. A line in `TownCast.PEOPLE`: where they are from which hour on. The comment
   at the top explains every word.
3. A block in `assets/life/talk.json`: `first`, `night`, `day`, `story`, `bye`
   and the greetings; `|` splits a line into two breaths.
4. `scripts/game-selftests.sh life`: it takes everybody round the clock and says
   which place has no room and which way cannot be walked.

After moving a wall, a fence or a house, make the walk map again:

```bash
godot --headless --path game --script res://tools/bake_walk_map.gd -- --world=town --no-title --no-life
```

## Cars

The fallen tree closes Ashgrove to the east and cones close Mill Road, so all
traffic drives one round: School Street, Ashgrove, nose into Mill Road, back out,
west past the square, Orchard Road, Garden Lane. It passes number 14's corner
twice each time. Three cars drive by day and two at night. Three more are parked
on Garden Lane, at the pumps and by the school.

![Paul's pickup on Orchard Road, past the market square](../game/screenshots/life/pickup_day.png)

![The sedan on Ashgrove at three in the morning](../game/screenshots/life/sedan_night.png)

- Drivers slow for bends, stop at the end of School Street, and take turns past
  the car abandoned on Ashgrove and in the mouth of Mill Road.
- They brake for the player, for people and for each other, and honk at anyone
  who stays in the road.
- Lamps come on from 17:30 to 7:00 and in haze and fog.

## Checking

```bash
scripts/game-selftests.sh life
godot --path game --script res://tools/people_views.gd -- --world=town --no-title --out=/tmp --shot=lloyd:rain:3:lloyd:0:30:3.2:1.1:46
godot --path game --script res://tools/life_studio.gd -- --out=/tmp --people=ruth:talk:1.5 --close
```

The self-test tries every place, seat and way against the town's collision,
drives the route, runs ten minutes of traffic and two and a half of everybody's
day, talks, sits down and gets up, points a gun, fires a shot, goes through the
hours and lets it rain.

Other self-tests run without people and cars, because they walk fixed lines
through the streets. `--no-life` does the same for a normal run.
