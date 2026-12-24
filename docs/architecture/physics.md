# Projectile physics

`TrajectorySimulator.simulate(board, angle, piercing)` is the only path code. The aim guide, the flying
projectile, the resolver and the level solver all consume the same `Trajectory`, so they cannot disagree.

- Analytic swept circle, not time steps. For each straight leg we solve for the first contact among the side
  walls, the ceiling and every bubble. Speed never enters the maths, so tunnelling is impossible.
- Contact distance to a bubble is `2r * 0.88`, letting a shot slip through a one-cell gap.
- Walls reflect the x direction at `x = r` and `x = width - r`. Limit: 12 reflections.
- Aim is clamped to at least 8 degrees above horizontal, so every shot goes up and ends.
- Fireball uses `piercing`: bubbles touched are recorded and the leg continues to the ceiling.

## Landing
1. Ceiling hit: nearest empty cell in row 0.
2. Bubble hit: nearest empty neighbour cell of the struck bubble.
3. Deterministic fallback: nearest empty cell on the board that touches a bubble or the ceiling.
Ties break on lowest row, then column. A cell must be empty and attached to be chosen.
If no cell exists the shot is rejected and nothing is consumed.
