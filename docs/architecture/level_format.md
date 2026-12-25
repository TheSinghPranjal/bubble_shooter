# Level format (schema 1)

`assets/data/levels/world_XX.json`: `{ "schema": 1, "worldId": 1, "levels": [...] }`

```json
{ "id": "world_01_level_001", "worldId": 1, "levelNumber": 1, "mode": "campaign", "difficulty": "easy",
  "shots": 25, "colors": ["red","blue","yellow"], "seed": 1234,
  "objective": { "type": "clear_board" },
  "starTargets": { "oneStar": 0, "twoStars": 400, "threeStars": 700 },
  "board": ["r r b b . . y y r r b", "r b . . . . . y y b"],
  "allowedBoosters": [], "reward": { "coins": 20 } }
```

Board rows are space-separated cells: 11 in even rows, 10 in odd.

| Token | Bubble |
|---|---|
| `.` | empty |
| `r b g y p c o k` | red blue green yellow purple cyan orange pink |
| `r/b` | two-colour |
| `*` `S` `G` `B` | rainbow, stone, glass, bomb |
| `Lr` `Fr` | locked red, frozen red |

`tool/generate_levels.dart` creates layouts and keeps a level only after the solver finishes it. Witness shots go to
`tool/solutions/world_XX.json`, outside the app bundle. Tests validate each level and replay its witness.
New worlds are new files plus an entry in `worlds.json`; the engine does not change. A world's levels are parsed on first use.

Worlds 17-100 share the art of the first sixteen: `art` names the pictures and `recolor` is a 3x3 colour matrix applied while
drawing (`WorldArt`). `tool/make_worlds.py` writes their entries, names and colours. Do not regenerate worlds 1-16.
