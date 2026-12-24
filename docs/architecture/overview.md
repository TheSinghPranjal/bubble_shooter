# Architecture overview

```
game_engine (pure Dart) -> application (Riverpod notifiers) -> features (Flutter widgets/painters)
        ^                          |
   content JSON               data (repositories, Hive)
```

Hard rules, enforced by `test/architecture_test.dart`:
- `lib/game_engine/**` imports only `dart:` libraries and other engine files. No Flutter, no Riverpod, no IO.
- Painters and widgets never decide a match, a landing cell, a score or an objective. They render results.
- There is one shooter engine. Campaign, Classic, Arcade and Daily Challenge differ only in `ModeRules`.
- Color Rush is a separate engine, sharing only RNG, colours and UI components.

| Layer | Folder | Responsibility |
|---|---|---|
| Engine | `lib/game_engine` | board, physics, matching, scoring, boosters, objectives, modes, level solver |
| Content | `assets/data` | levels, worlds, achievements, rewards, missions, events, strings |
| Data | `lib/data` | save model, repository, content loading |
| Application | `lib/application` | providers and notifiers |
| Core | `lib/core` | config, audio, haptics, localisation, monetisation interface |
| Shared UI | `lib/shared` | theme, reusable widgets, painters |
| Features | `lib/features` | screens |
| Tools | `tool` | level generator/validator, art and audio generators |

## Dependencies
| Package | Why |
|---|---|
| flutter_riverpod | state management |
| go_router | central routes |
| hive_ce + path_provider | small, pure-Dart local store |
| audioplayers | music and effects |

Flame is not used: the board is a few hundred sprites and a `CustomPainter` is enough.
Notifications, ads, IAP and cloud sync are interfaces or deferred items, not dependencies.
The title lives in `lib/core/config/app_config.dart` (plus the native display names).
