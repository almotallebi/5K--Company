# Technical architecture

Built in Godot 4.5, with rules that run without a screen so every one can be tested.

## Godot rather than Unity

Both can ship this game. Godot fits a small team making a 2D, turn-based game.

| Question | Godot 4.5 | Unity 6 |
| --- | --- | --- |
| Phone performance | Light 2D renderer and small builds. More than enough for a turn-based map. | Stronger 3D and profiling tools that this game wouldn’t use. |
| Hex maps | Hex tile maps built in. We draw our own for full control. | Hex tile maps built in. |
| Turn-based rules | Plain script classes run without a window. | Same approach works in plain C#. |
| Interface | Containers and themes suit data-heavy screens. | Two interface systems to choose between. |
| Rival thinking | GDScript is slower. Heavy search can move to C# or C++. | C# with Burst is faster for deep search. |
| Saves | Plain data to JSON, no plug-ins. | Same. |
| Future multiplayer | Command log fits an asynchronous server written in anything. | More ready-made services. |
| Android and iOS | Exports to both. iOS needs a Mac to sign and submit. | Exports to both, more mature store plug-ins. iOS also needs a Mac. |
| Cost and control | Free, open source (MIT). | Licence terms and fees depend on revenue. |

The risk we accept is slower scripting and fewer store plug-ins. The core has no engine nodes, so the rival search can be rewritten in C# without touching the rest.

## How the parts fit

Players and rivals use the same commands, so a rival can’t do anything you can’t.

```
 Interface (ui/)          Rival players (core/ai.gd)
     | commands  ^ events        | commands
     v           |               v
 Game rules: core/game.gd  apply(command) -> events
     |
     +-- world_gen  economy  technology  movement  combat  diplomacy  victory
     |
 Balance data: data/rules.json        Saves: core/save_store.gd
```

| File | Job |
| --- | --- |
| `core/game.gd` | The state, and the only way to change it |
| `core/hex.gd`, `core/rng.gd`, `core/rules.gd` | Hex maths, repeatable random numbers, balance data |
| `core/world_gen.gd` | Seed and settings to map, with fair starts |
| `core/economy.gd` | Yields, growth, borders, building, upkeep |
| `core/technology.gd` | Prerequisites, costs, research |
| `core/movement.gd` | Reach, zones, borders, routes |
| `core/combat.gd` | Exact preview and result |
| `core/diplomacy.gd` | War, peace, truces |
| `core/victory.gd` | Progress and endings |
| `core/ai.gd` | Rival planning, three skill levels, five temperaments |
| `core/save_store.gd` | Slots, checksum, validation, backup |
| `ui/main.gd` | Joins map, controls and screens to the rules |
| `ui/map_view.gd` | Drawing, panning, pinch, taps |
| `ui/screens.gd`, `ui/kit.gd` | Full screens and shared controls |

## Rules we hold to

### Same seed, same game

The core uses its own random generator, stored in the state. Seed plus commands replays any game exactly.

### State is plain data

Dictionaries, arrays, numbers and text. Saving is writing it down.

### Events, not polling

The interface animates the events a command returns. It never works out rules.

### Numbers live in data

Costs and strengths sit in JSON, so balance changes need no code.

### Fog is enforced

Rivals plan only from tiles they have seen.

### Ready for online play

A server can check a command by applying it to the same state.

## Saves that survive

Phones close apps without warning, so the game saves after every turn and when it goes to the background.

### Write safely

Write to a temporary file, read it back, then swap it in. The previous save becomes the backup.

### Check on load

A checksum catches damage. Structure and ranges are then validated.

### Recover

If a save fails, the backup opens and the player is told.

### Upgrade

Each save carries a version number, with a step to bring old ones forward.

## Performance targets

These are targets. They need measuring on real phones.

| Measure | Target |
| --- | --- |
| Frame rate | 60 frames a second while panning, on a mid-range phone from the last four years |
| All rival turns | Under 2 seconds with 5 rivals on a Large map |
| Cold start to map | Under 4 seconds |
| Save | Under 100 milliseconds |
| Battery | Redraw only when something changes |

## Testing

### Unit tests

Economy, combat, movement, prerequisites, diplomacy, victory and saves.

### Whole games

Rivals play each other from many seeds, checking after every turn that the state is legal.

### Replay

The same seed and commands must give an identical state.

### Balance runs

Win rate by civilization, start and victory type across hundreds of games.
