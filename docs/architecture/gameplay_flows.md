# Gameplay flows

**Shot:** drag -> the view asks the engine for the trajectory -> release -> `ShooterEngine.shoot` -> state is final ->
view animates launch, bounce, snap, pops, falls -> score popups -> result dialog if finished. Input is locked while animating.
Dragging below the shooter cancels.

**Campaign:** world -> level -> preview (objective, stars, boosters) -> play -> victory (stars, coins, next) or failure
(retry, map, optional +5 by inventory or coins, only on tap).

**First run:** splash -> welcome -> home -> first level with tutorial overlay.

**Leaving:** pause -> quit. Shooter games can be continued; scores already earned in Classic and Arcade are recorded when a run ends.

**Rewards:** coins are granted once per result. Replays pay only for newly earned stars plus a small amount.
