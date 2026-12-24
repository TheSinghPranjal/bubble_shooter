# Screen specifications

Shared metrics: margin 16, top bar 56, icon button 48, main button 56, card radius 22, dialog max width 420, content max width 560
(centred on tablets), page transition 250 ms, dialog 220 ms. Type: Baloo 2, display 34, title 24, body 16, label 13.

```
GAMEPLAY                      HOME                     LEVEL SELECT
[pause] Level 12   score      [profile]      [coins]   [back] World name  stars
[objective ====--] combo      title + Pip              level grid, 50 levels    
+----------------------+      [ Continue ]              each: number, 0-3 stars / lock
| bubbles              |      [ Play campaign ]
| aim path, ghost      |      Classic | Arcade         WORLD MAP
|---- danger line -----|      Rush    | Daily          winding path of 16 medallions
| next (cannon) shots  |      shop goals ranks etc      locked ones greyed with star need
+----------------------+
[bomb][rainbow][fire][+5]
```

| Group | Screens | Form |
|---|---|---|
| Initial | splash/loading, welcome/onboarding, home with mode selection | pages |
| Initial | tutorial | overlay in level 1 |
| Campaign | world map/selection, level selection, gameplay | pages |
| Campaign | level preview + booster choice, pause, victory + stars + reward, failure + extra shots, world completion | dialogs |
| Classic, Arcade | entry with difficulty and best score, gameplay | pages |
| Classic, Arcade | pause, results, game over | dialogs |
| Color Rush | entry, gameplay | pages |
| Color Rush | pause, results | dialogs |
| Shop | boosters, inventory, coins (free ways to earn) | tabs on one page |
| Progression | daily rewards, daily challenge, missions, achievements, leaderboard (4 modes), profile + statistics, event | pages |
| Settings | sound, music, vibration, aim style, colour-blind, motion, language | one page |
| Settings | privacy, about | dialogs |

A parent gate is not built because the app has no external links. It is required before adding any.
