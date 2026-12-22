# People and traffic

Chernobyl has neighbours. The code is in `game/scripts/life/`; the models come
from [projects/06-townsfolk](../projects/06-townsfolk/README.md) and
[projects/07-traffic](../projects/07-traffic/README.md).

![Ruth and Carol on the corner of Mill Road, Marcus coming up the pavement](../game/screenshots/life/corner_day.png)

![Paul's pickup on Orchard Road, past the market square](../game/screenshots/life/pickup_day.png)

![The sedan on Ashgrove at three in the morning](../game/screenshots/life/sedan_night.png)

| File | What it does |
| --- | --- |
| `townsfolk.gd` | Who is out, where, and at what hours (`CAST`) |
| `townsperson.gd` | One person: walking, talking, looking, taking cover |
| `street_traffic.gd` | The route, the right of way, who drives, what is parked (`CARS`, `PARKED`) |
| `street_car.gd` | One car: paint, plates, driver, wheels, lamps, engine |
| `life_test.gd` | The self-test |

`town.gd` calls `Townsfolk.come_out()` once, after the world pass.

## People

- **Day (6:00 to 19:00):** all nine. Ruth and Carol talk on the corner of Mill
  Road, Danny stands near them, Walter walks past number 14, Marcus walks the
  south pavement of Ashgrove, Diane and Ray talk in the market square, Frank
  strolls beside it, and Hank waits by his pickup on Garden Lane.
- **Night:** Danny, Walter, Marcus, Frank and Hank.
- Somebody whose hours change goes or comes only when the player cannot see it.
- Within 5.5 m their head and eyes turn to the player. They blink, and the jaw
  moves while they talk.
- A walker stops for the player. After six seconds they turn back.
- At a gunshot within 45 m walkers run and the others get down. Shots pass
  through people: nobody can be hurt.

## Cars

The fallen tree closes Ashgrove to the east and cones close Mill Road, so all
traffic drives one round: School Street, Ashgrove, nose into Mill Road, back out,
west past the square, Orchard Road, Garden Lane. It passes number 14's corner
twice each time. Three cars drive by day and two at night. Three more are parked
on Garden Lane, at the pumps and by the school.

- Drivers slow for bends, stop at the end of School Street, and take turns past
  the car abandoned on Ashgrove and in the mouth of Mill Road.
- They brake for the player, for people and for each other, and honk at anyone
  who stays in the road.
- Lamps come on from 17:30 to 7:00 and in haze and fog.

## Checking

```bash
scripts/game-selftests.sh life
godot --path game --script res://tools/life_studio.gd -- --out=/tmp --people=ruth:talk:1.5 --close
godot --path game --script res://tools/life_views.gd -- --world=town --no-title --out=/tmp --view=@walter/face:0.2,1.65,1:0,1.6,0:34
```

The self-test walks every path and drives the route against the town's
collision, runs ten minutes of traffic, and tries the player in the road and on
the pavement, a gunshot, and the night.

Other self-tests run without people and cars, because they walk fixed lines
through the streets. `--no-life` does the same for a normal run.
