# Sixfold

A turn-based 4X strategy game for phones, built in Godot 4.5. "Sixfold" is a working title; nobody has checked it as a trademark.

**This is milestone 1, the playable foundation.** You can play a whole game as the Ashari against two to four rivals and win, lose, save and resume. [docs/ROADMAP.md](docs/ROADMAP.md) lists what isn't built.

## Play it

1. Install [Godot 4.5](https://godotengine.org/download) (free).
2. Import this folder's `project.godot`.
3. Press F5. Drag to pan, scroll or pinch to zoom, tap to act.

To run it on an Android phone, set up Godot's Android export once, then use Project > Export > Android. Change `com.example.sixfold` in the preset before any store release. iOS needs a Mac with Xcode.

## Documents

- [Game design](docs/DESIGN.md)
- [Technical architecture](docs/ARCHITECTURE.md)
- [Roadmap and honest status](docs/ROADMAP.md)

## Tests

Set `GODOT` if the program isn't called `godot`.

| Command | Checks |
| --- | --- |
| `tests/check.sh` | Every script compiles |
| `godot --headless -s tests/run.gd` | The rules: world, economy, technology, movement, combat, diplomacy, AI, victory, replay, saves |
| `tests/balance.sh` | Four rivals play whole games; the state is checked after every turn |
| `tests/pair.sh 0,2` | One skill level against another |
| `tests/play.sh out` | Taps through the real app in both orientations and saves pictures (Linux, needs xvfb) |

Costs and strengths are in `data/rules.json`. Fonts are Figtree and Reem Kufi, under the Open Font License.
