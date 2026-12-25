# Game modes

| | Campaign / Daily | Classic | Arcade | Color Rush |
|---|---|---|---|---|
| Engine | shooter | shooter | shooter | color rush |
| Shots | limited | unlimited | unlimited | - |
| Win | objective met or board cleared | board cleared | endless stages | - |
| Lose | out of shots, danger line | danger line | danger line | no lives |
| Pressure | none | Easy none, Normal every 8 misses, Hard every 5 | new row every N shots, N shrinks per stage | speed |
| Boosters | per level | charged only | charged only | none |

Objectives: `clear_board`, `pop_count`, `collect_color`, `clear_special`, `drop_count`, `free_obstacles`.
Each is one evaluator returning `current/target`; shot limits apply to all of them.
Clearing the whole board always wins, whatever the objective, as nothing is left to make progress on.

Stars: completing gives one; two and three need the configured score, with an optional minimum of shots left.

## Color Rush
Bubbles fall in lanes. Tap those matching the cannon. Wrong colour or spike: lose a life, combo resets. A matching
bubble reaching the danger zone also costs a life, unless its colour became the target under 1.5 s before (grace).
Target changes after a set number of hits. Every 25 combo restores a life. Speed and spawn rate ramp with time.
