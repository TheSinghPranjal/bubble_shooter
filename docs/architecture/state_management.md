# State management (Riverpod)

- `saveProvider`: the authoritative `GameSave`. Currency, inventory, settings, progress, achievements and
  leaderboards are `select`ed from it, never copied.
- `shooterProvider` (auto-dispose): the authoritative `ShooterState` plus the last `ShotOutcome` for animation.
- The aim angle and its `Trajectory` are ephemeral view state in `BoardAnimator`, computed by the engine.
- There is no Color Rush provider: its screen owns an engine driven by its ticker, and reports a result once.
- `contentProvider`: parsed content.
- `audioProvider`, `stringsProvider`: follow settings.

The board exists only inside `ShooterState`. While a shot animates, the view holds the outcome and draws from
it; the logical state is already final, so interrupting an animation can never corrupt a game.

## Theme
`GameSettings.theme` is system, light or dark. `BubblePopApp` turns it into `GameColors` and provides it through `GameTheme`, above the navigator,
so screens and dialogs switch together. Panels read `context.colors` and `context.bodyStyle`; artwork, bubbles and buttons do not change with the theme.
