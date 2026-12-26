# Chernobyl

a game. it's a town. go walk around.

![town at night](game/screenshots/town/front_door_night_high.png)

## get it

```bash
git clone https://github.com/mitarthpathak/Chernobyl.git
cd Chernobyl
git lfs install --local
git lfs pull
```

## walk the town

```bash
godot --headless --path game --import
godot --path game -- --world=town
```

Start at 14 Ashgrove. Turn right at the gate for the market and the
school. Press **E** at a neighbour's door, a light switch or a marked
object on a hall shelf. Or at a neighbour: they talk.

The red car at the gate is yours. **E** gets in, WASD drives, **V** changes
the view. **F5** changes the weather.

[Walking map](docs/bigger-world/walk.svg) · [Controls](game/README.md) ·
[Bigger World changes and screenshots](docs/CHANGELOG_BIGGER_WORLD.md)

## update it

```bash
git pull origin main
git lfs pull
```

then open `game/` in Godot 4.7.2, whatever.
