# Screen specifications

Shared metrics: margin 16, top bar 56, icon button 48, main button 56, card radius 22, dialog max width 420, content max width 560
(centred on tablets), page transition 250 ms, dialog 220 ms. Type: Baloo 2, display 34, title 24, body 16, label 13.

```
GAMEPLAY                          HOME                              LEVEL SELECT
[Level][goal][stars/score][pause] [coins +][stars]      [settings]  [back] World name  stars
+----------------------+          logo                              level grid, 50 levels
| bubbles              |          Pip | cannon | sign -> world map  each: number, 0-3 stars / lock
| aim path, ghost      |          [ Continue ] if a game is saved
|---- danger line -----|          [ Campaign: world, level ]        WORLD MAP
| shots (cannon) next  |          Classic | Arcade | Color Rush     winding path of 100 islands  
+----------------------+          challenge rewards                 locked until the world below is finished
[bomb][rainbow][fire][+5]         achievements map       
```

Every popup is a `DialogPanel` (`lib/shared/widgets/popup.dart`): ribbon title, optional mascot, gold-edged panel with corner flowers. The Daily Challenge passes `emblem`, which adds a crown and sprigs above the ribbon and a calendar below it.
Level select: leafy plank title; tiles are cream (open), gold and glowing (next) or slate (locked).

Achievements and daily rewards: `RibbonBanner` title (`GameScaffold.banner`). Daily cards are violet ahead, golden when claimable, green once claimed; day 7 is crowned. Goal cards, shared with missions, are cream with a golden edge.

Settings: `_Section` panels with slanted tabs; `WoodenSign` title, shared with the shop. Numbers beside coins and stars use `MidText`, which centres digits.

Shop: a market stall. Awning, window and shelf are laid out by `_Stall` in `shop_screen.dart`; the wall is `background_shop`.

Classic, Arcade and Color Rush entry: `ModeLobby` (`mode_lobby.dart`) with a `stage` laid out in mockup pixels, standing on the `horizon` of its background: `background_campaign_home`, `background_arcade_entry` or `background_rush_entry`. Classic passes `actions`, a button for each difficulty. Play itself keeps `background_classic`, `background_arcade` and `background_color_rush`.

App icon: every size is made by `gen_sprites.py` from `tool/assets/reference/app_icon.png`.

Missions open from Rewards; leaderboards from each mode's entry screen.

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
| Progression | daily rewards, daily challenge, missions, achievements, leaderboard (4 modes) | pages |
| Settings | sound, music, vibration, aim style, colour-blind, motion, language | one page |
| Settings | privacy, about | dialogs |

A parent gate is not built because the app has no external links. It is required before adding any.
