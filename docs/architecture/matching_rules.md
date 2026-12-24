# Matching rules

Each type has a `BubbleBehavior` in one registry; the detectors only read those flags.

| Type | Joins a colour match | Direct hit | Adjacent pop | Explosion / fireball | Can fall |
|---|---|---|---|---|---|
| normal | own colour | - | - | removed | yes |
| twoColor | either colour | - | - | removed | yes |
| rainbow | any colour | - | - | removed | yes |
| stone | no | - | - | removed | yes |
| glass | no | - | shatters | removed | yes |
| locked | no, until opened | opens to its colour | - | removed | yes |
| frozen | no, until thawed | - | thaws to its colour | removed | yes |
| bomb | no | detonates (radius 1) | detonates | detonates | yes |

## Cluster
For every colour the new bubble can represent, breadth-first search from it over bubbles accepting that colour.
Every group of 3 or more pops (union). One rule therefore covers all projectiles:
- colour: one search;
- two-colour: up to two;
- Rainbow **booster**: all colours, so it pops every pair-or-larger it touches;
- a rainbow **bubble on the board** is passive: it joins whichever colour reaches it.

## Order within one shot
attach -> direct-hit reaction -> cluster (or explosion / fireball) -> adjacent reactions, chained explosions ->
detach everything not connected to the ceiling, regardless of colour.
Thawed and opened bubbles do not pop in the same reaction pass (an opened lock can, as it opens before matching).
