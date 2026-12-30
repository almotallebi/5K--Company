# Development roadmap

Six milestones. Each one ends with something you can play and a test it has to pass.

## Milestones

| Milestone | What it adds | Done when |
| --- | --- | --- |
| 1. Playable foundation | One civilization, several rivals, a complete game from first tile to victory screen. | You can win, lose, quit and resume without help. |
| 2. Prove it is fun | Ten playtesters, onboarding, combat and economy tuning, first real-phone builds. | Most testers finish a Quick game and start another. |
| 3. Six peoples, full diplomacy | All civilizations, trade, alliances, trust, three rival skill levels proven by win rate. | No civilization wins more than 25% of six-way games. |
| 4. Seven eras, five victories | Medieval to Future, civics, districts, science, culture and economic victories. | Each victory type wins at least 10% of test games. |
| 5. Reasons to return | Campaign, challenges, scenarios, achievements, records, sound and music. | Content complete, no known crash. |
| 6. Release | Store builds, accessibility, translation, device testing, soft launch. | Performance targets met on real phones. |

## Milestone 1 in detail

Status of the build in the repository today. “Working, tested” means automated tests cover it. It does not mean polished: no person has playtested it yet.

| Feature | Scope | Status |
| --- | --- | --- |
| Generated map | Seeded, fair starts, fog, rivers, ruins | **Working, tested** |
| One playable civilization | Ashari with river terraces | **Working, tested** |
| Several AI civilizations | Two to four rivals, five temperaments, three skill levels | **Working, tested** |
| Basic exploration | Scouts, sight, ruins | **Working, tested** |
| City founding | Settlers, borders, growth | **Working, tested** |
| Resource collection | Five resources, upkeep, improvements | **Working, tested** |
| Technology research | Ancient and Classical eras | **Working, tested** |
| Military movement | Terrain cost, zones, boats | **Working, tested** |
| Combat | Preview, matchups, flanking, sieges | **Working, tested** |
| Turn progression | You, then each rival | **Working, tested** |
| Win and loss conditions | Conquest, territory, score, defeat | **Working, tested** |
| Saving and loading | Several slots, autosave, damage recovery | **Working, tested** |

## Not built yet

Shown on the screens or in the design document, but not in the game.

### Civilizations

Playing as anyone but the Ashari, every unique unit, and Thalen altogether. As rivals, Drask, Veyra, Korrum and Illun use one simple land or cost bonus in place of their full ability.

### Diplomacy

Trade, alliances, trust reasons and joint wars. The game has war, peace, truces and peace offers.

### Eras and victories

Medieval onward, civics, districts, and the science, culture and economic victories. For now culture only widens borders and adds to the score.

### Replay content

Campaign, challenges, scenarios, achievements and records.

### Sound and naval AI

Music and effects. Rivals cross coasts but never build warships.

### Phones and stores

A test Android package builds, but nobody has run it on a phone. There is no iOS build or store release.

### Known balance gap

In Standard games the best player learns all 14 topics around turn 70 of 120, so late research has no choices left. The Medieval era, or higher costs, has to fix that in milestone 2 or 4.

## Biggest risks

### Rivals that feel dull

Prove two temperaments play differently before drawing six.

### Too much to manage late

Cap city count softly through upkeep, and measure turn length in every playtest.

### Scope

Seven eras are worthless if two aren’t fun. Milestone 2 can stop the project.

### iOS

Needs a Mac and a developer account from you.
