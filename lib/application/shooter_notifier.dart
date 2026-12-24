import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../game_engine/boosters/booster.dart';
import '../game_engine/modes/shooter_engine.dart';
import '../game_engine/modes/shooter_state.dart';
import '../game_engine/physics/trajectory.dart';
import '../game_engine/rules/mode_rules.dart';
import 'providers.dart';

/// Which game the play screen should run.
class PlayRequest {
  const PlayRequest.level(String this.levelId, {this.arm}) : mode = GameMode.campaign, difficulty = null, resume = false;
  const PlayRequest.classic(Difficulty this.difficulty) : arm = null, mode = GameMode.classic, levelId = null, resume = false;
  const PlayRequest.arcade() : arm = null, mode = GameMode.arcade, levelId = null, difficulty = null, resume = false;
  const PlayRequest.resume() : arm = null, mode = GameMode.campaign, levelId = null, difficulty = null, resume = true;

  factory PlayRequest.fromQuery(Map<String, String> q) => switch (q['mode']) {
        'level' => PlayRequest.level(q['id'] ?? '', arm: BoosterType.values.asNameMap()[q['arm']]),
        'classic' => PlayRequest.classic(Difficulty.values.asNameMap()[q['difficulty']] ?? Difficulty.normal),
        'arcade' => const PlayRequest.arcade(),
        _ => const PlayRequest.resume(),
      };
  final GameMode mode;
  final String? levelId;
  final Difficulty? difficulty;
  final bool resume;

  /// Booster chosen on the preview, loaded for the first shot.
  final BoosterType? arm;

  String get location => resume
      ? '/play?mode=resume'
      : levelId != null ? '/play?mode=level&id=$levelId${arm == null ? '' : '&arm=${arm!.name}'}' : mode == GameMode.classic ? '/play?mode=classic&difficulty=${difficulty!.name}' : '/play?mode=arcade';
}

/// The active shooter game. Null until started.
class ShooterNotifier extends Notifier<ShooterState?> {
  @override
  ShooterState? build() => null;

  SaveNotifier get _save => ref.read(saveProvider.notifier);

  /// Returns false if the requested game does not exist.
  bool start(PlayRequest r) {
    final seed = ref.read(clockProvider)().microsecondsSinceEpoch & 0x7FFFFFFF;
    if (r.resume) {
      state = _save.restoreSession();
    } else if (r.levelId != null) {
      final level = ref.read(contentProvider).level(r.levelId!);
      final open = level != null && (level.worldId == 0 || _save.isLevelUnlocked(level));
      state = open ? ShooterEngine.startLevel(level) : null;
    } else {
      state = r.mode == GameMode.classic ? ShooterEngine.startClassic(r.difficulty!, seed) : ShooterEngine.startArcade(seed);
    }
    return state != null;
  }

  ShotOutcome? shoot(double angle, {BoosterType? booster, Trajectory? path}) {
    final s = state;
    if (s == null || (booster != null && !canUse(booster))) return null;
    final outcome = ShooterEngine.shoot(s, angle, booster: booster, path: path);
    if (outcome == null) return null;
    // The first shot of a new game replaces whatever was stored.
    if (s.stats.shots == 0) _save.closeStoredSession();
    state = outcome.after;
    _save.storeSession(outcome.after, spend: booster != null && !s.charge.ready(booster) ? booster : null);
    return outcome;
  }

  bool canUse(BoosterType b) => state != null && ShooterEngine.canUse(state!, b, ref.read(inventoryProvider)[b] ?? 0);
  void swap() => state = state == null ? null : ShooterEngine.swap(state!);

  /// Uses one +5 from the inventory.
  bool useExtraShots() {
    if (!canUse(BoosterType.extraShots)) return false;
    state = ShooterEngine.addShots(state!);
    _save.storeSession(state!, spend: BoosterType.extraShots);
    return true;
  }

  /// Buys +5 after running out. Only called from an explicit button.
  bool buyExtraShots() {
    if (state?.status != SessionStatus.outOfShots) return false;
    final revived = ShooterEngine.addShots(state!);
    if (!_save.buyContinue(revived)) return false;
    state = revived;
    return true;
  }
}

final shooterProvider = NotifierProvider.autoDispose<ShooterNotifier, ShooterState?>(ShooterNotifier.new);
