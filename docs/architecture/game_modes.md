# Game modes

| | Campaign / Daily | Classic | Arcade |
|---|---|---|---|
| Engine | shooter | shooter | shooter |
| Shots | limited | unlimited | unlimited |
| Win | objective met or board cleared | board cleared | endless stages |
| Lose | out of shots, danger line | danger line | danger line |
| Pressure | none | Easy none, Normal every 8 misses, Hard every 5 | new row every N shots, N shrinks per stage |
| Boosters | per level | charged only | charged only |

Objectives: `clear_board`, `pop_count`, `collect_color`, `clear_special`, `drop_count`, `free_obstacles`.
Each is one evaluator returning `current/target`; shot limits apply to all of them.
Clearing the whole board always wins, whatever the objective, as nothing is left to make progress on.

Stars: completing gives one; two and three need the configured score, with an optional minimum of shots left.
