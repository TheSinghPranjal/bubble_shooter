# Game engine

`ShooterEngine` is a set of pure functions: `(ShooterState, action) -> ShotOutcome / ShooterState`.

- `ShotResolver`: board + projectile + angle -> `ShotResult` (trajectory, landing, removals, detached, changes, board).
- `ShooterEngine.shoot`: resolves, scores, charges, advances the queue, applies pressure, evaluates the objective.
- `ShooterState`: single immutable snapshot, JSON-serialisable for resume.
- `SeededRandom`: 32-bit generator whose state is part of the snapshot. Same state + same angles = same game.

## Queue
Colours come from what is still on the board, weighted by the square root of their count, with a guard against
more than two repeats. When a colour leaves the board, queued bubbles of that colour are re-rolled. Swap is a rule flag.

## Scoring (`ScoreConfig`)
- pop: 10 each, each bubble past the third worth 5 more than the last (up to +30); drop: 20 each; special bubbles: +10 or +25.
- combo: consecutive popping shots; multiplier `1 + 0.1*(combo-1)`, max 2.0. A miss resets it.
- completion: 50 per shot left.

## Boosters
| Booster | Effect | Source |
|---|---|---|
| Bomb | lands, clears hex radius 2 | inventory, or full charge: one shot dropping >= 10 |
| Rainbow | wildcard projectile | inventory |
| Fireball | pierces everything on its path | inventory, or full charge: 7 consecutive popping shots |
| +5 shots | shots +5 | inventory or coin offer on failure |

A booster shot uses a shot but keeps the queued bubble. Selecting is free and cancellable; it is consumed on firing.
Charge is spent before inventory. Adding a booster means a `BoosterType` value, plus a projectile kind and one resolver branch.

## Solver
Beam search over the real engine with the level's own seed. The found angles are saved and replayed in tests.
