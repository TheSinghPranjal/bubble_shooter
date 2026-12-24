# Domain models

| Model | File (under `lib/game_engine` unless noted) |
|---|---|
| Bubble, BubbleColor, BubbleType | models/bubble.dart |
| GridPosition, WorldPosition, GridGeometry | board/grid.dart |
| BubbleBoard | board/bubble_board.dart |
| Trajectory, CollisionResult | physics/trajectory.dart |
| LandingResult | physics/landing_resolver.dart |
| BubbleCluster, DetachedBubbleGroup | matching/ |
| Projectile, ShotResult (= BubbleRemovalResult) | rules/shot_resolver.dart |
| BubbleQueue | services/bubble_queue.dart |
| LevelDefinition, LevelObjective, StarTargets | models/level.dart |
| ShooterState (= GameSession, ShooterState, ComboState, BoosterCharge) | modes/shooter_state.dart |
| ModeRules, GameMode | rules/mode_rules.dart |
| ScoreBreakdown, StarResult | scoring/ |
| GameSave, PlayerProfile, LevelProgress, BoosterInventory, GameSettings, LeaderboardEntry | lib/data/models/game_save.dart |
| WorldDefinition, Achievement, DailyReward, Mission, GameEvent | lib/data/models/content.dart |

All are immutable. Persistent and content models have `toJson`/`fromJson`; parsing rejects bad data.
