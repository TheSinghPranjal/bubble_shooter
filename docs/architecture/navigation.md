# Navigation

Routes are defined only in `lib/app/app_router.dart`.

| Route | Screen |
|---|---|
| `/` | splash + loading |
| `/welcome` | welcome and onboarding |
| `/home` | home |
| `/worlds`, `/worlds/:id` | world map, level selection |
| `/play` | shooter gameplay (campaign, daily, classic, arcade) |
| `/classic`, `/arcade` | mode entries |
| `/shop`, `/daily`, `/missions`, `/achievements`, `/leaderboard` | progression |
| `/settings` | settings |

Dialogs and sheets: level preview and booster choice, tutorial, pause, victory, failure with extra shots, reward,
world completion, difficulty, privacy, about. The system back button pauses an active game first.
