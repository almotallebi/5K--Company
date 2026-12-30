# Tessera

> **The mobile game now lives in [`sixfold/`](sixfold/README.md)**, a Godot project with its own rules, tests and documents. Everything below is Tessera, the earlier browser game.

A turn-based strategy game for phones that blends Polytopia-style tile tactics with Civilization-style research, wonders and treaties. Plain HTML, CSS and JavaScript: no build step, no dependencies.

## Run it

Open `index.html` in a browser. To try it on a phone, host the folder anywhere static (GitHub Pages, Netlify, Cloudflare Pages).

Tests (Node 22): `node --test test/engine.test.js`. They check the rules, then play 48 full computer-against-computer games.

## Files

| File | What it holds |
|---|---|
| `engine.js` | All rules, map generation and computer opponents. No screen code. State is one plain JSON object. |
| `art.js` | Every drawing: tiles, buildings, meeples, boats, button pictures. No image files. |
| `game.js` | Camera, touch and keyboard input, animation, panels, saving. |
| `index.html`, `style.css` | Page structure and look. |
| `PRODUCT.md`, `DESIGN.md` | What the game is for, and the visual rules to keep. |

## Where to change things

- **Balance:** the tables at the top of `engine.js`: `TRIBES`, `TECH`, `UNITS`, `BOATS`, `WORKS`, `WONDERS`, `REWARDS`.
- **Game length:** `limit: 30` in `newGame`.
- **Difficulty:** the income multipliers in `income()`, plus `plan.skip` in `beginTurn()` for Gentle.
- **Computer strategy:** `aiUnit()` moves armies, `aiSpend()` handles building, training and research.
- **Add a unit:** a row in `UNITS`, a drawing under `U` in `art.js`, and the technology that unlocks it.
- **Add a building or wonder:** a row in `WORKS` or `WONDERS`, and a drawing under `B` in `art.js`.
- **Add a tribe:** a row in `TRIBES`, land colours in `BIO` in `art.js`, its starting tiles (`want` in `newGame`), and the tribe list `[0, 1, 2, 3]` there.

How a turn reaches the screen: `game.js` calls an engine function, the engine changes the state and records events, and `play()` animates those events. Keep rules out of `game.js`.

## Known limits

- One player against the computer. No online play or pass-and-play.
- The save lives in one browser. It does not follow the player to another device.
- Fonts load from Google Fonts, so offline play falls back to a system font.
- Balance has been checked by simulation, not by human playtesters.

## Ideas for next

1. Playtest and tune costs, combat and the three difficulty levels.
2. Pass-and-play for two people on one phone.
3. Install to the home screen and play offline, with bundled fonts.
4. A unique unit for each tribe.
5. App Store and Google Play builds using a wrapper such as Capacitor.
6. Online turns, which needs accounts and a server.

## Prompt to continue in another Claude project

> I'm building Tessera, a mobile strategy game that blends Polytopia and Civilization. The code is attached. Read README.md, PRODUCT.md and DESIGN.md first. Keep all rules in engine.js, drawings in art.js and interface in game.js, with no build step. Keep the painted wooden board game look and original names. Run the tests after any rules change. Next I want to: [describe the change].
