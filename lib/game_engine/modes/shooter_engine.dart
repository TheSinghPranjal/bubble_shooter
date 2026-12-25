import 'dart:math' as math;
import '../board/bubble_board.dart';
import '../board/grid.dart';
import '../boosters/booster.dart';
import '../levels/board_factory.dart';
import '../models/bubble.dart';
import '../models/level.dart';
import '../physics/trajectory.dart';
import '../rules/mode_rules.dart';
import '../rules/shot_resolver.dart';
import '../scoring/scoring.dart';
import '../services/bubble_queue.dart';
import '../services/seeded_random.dart';
import 'shooter_state.dart';

/// What a shot did, for the view to animate. [after] is already final.
class ShotOutcome {
  const ShotOutcome({
    required this.before, required this.after, required this.result, required this.score,
    this.rowAdded = false, this.stageCleared = false, this.bombReady = false, this.fireballReady = false,
  });
  final ShooterState before, after;
  final ShotResult result;
  final ScoreBreakdown score;
  final bool rowAdded, stageCleared, bombReady, fireballReady;
}

/// The one shooter engine. Every function is pure; modes differ only by [ModeRules].
abstract final class ShooterEngine {
  static const scoring = ScoreConfig();

  static ShooterState startLevel(LevelDefinition level) {
    final rules = ModeRules(
      mode: level.mode == 'daily' ? GameMode.daily : GameMode.campaign, palette: level.colors, shots: level.shots,
      inventoryBoosters: level.allowedBoosters,
      chargedBoosters: level.allowedBoosters.intersection(const {BoosterType.bomb, BoosterType.fireball}),
    );
    return _start(rules, level.board, level.seed, objective: level.objective, levelId: level.id);
  }

  static ShooterState startClassic(Difficulty difficulty, int seed) {
    final (rows, colors, misses) = switch (difficulty) {
      Difficulty.easy => (5, 4, null),
      Difficulty.normal => (7, 5, 8),
      Difficulty.hard => (9, 6, 5),
    };
    final rules = ModeRules(
      mode: GameMode.classic, difficulty: difficulty, palette: BubbleColor.values.sublist(0, colors), pressureMisses: misses,
      chargedBoosters: const {BoosterType.bomb, BoosterType.fireball},
    );
    final board = BoardFactory.build(SeededRandom(seed), pattern: BoardPattern.full, rows: rows, palette: rules.palette, clumping: .62 - difficulty.index * .1);
    return _start(rules, board, seed ^ 0x5bd1e995);
  }

  static ModeRules arcadeRules(int stage) => ModeRules(
        mode: GameMode.arcade, endlessStages: true, palette: BubbleColor.values.sublist(0, math.min(7, 4 + (stage - 1) ~/ 2)),
        pressureShots: math.max(6, 11 - stage ~/ 2), twoColorChance: stage >= 4 ? .05 : 0, allowSwap: false,
        chargedBoosters: const {BoosterType.bomb, BoosterType.fireball},
      );

  static BubbleBoard arcadeBoard(int stage, SeededRandom rng, List<BubbleColor> palette) => BoardFactory.build(rng,
      pattern: BoardPattern.values[(stage - 1) % BoardPattern.values.length], rows: math.min(9, 4 + (stage + 1) ~/ 2), palette: palette, clumping: math.max(.3, .6 - stage * .03));

  static ShooterState startArcade(int seed) {
    final rules = arcadeRules(1);
    return _start(rules, arcadeBoard(1, SeededRandom(seed), rules.palette), seed ^ 0x2545f491);
  }

  static ShooterState _start(ModeRules rules, BubbleBoard board, int seed, {LevelObjective? objective, String? levelId}) => ShooterState(
        rules: rules, board: board, queue: BubbleQueue.start(seed, board, rules.palette, twoColorChance: rules.twoColorChance),
        initial: BoardCensus.of(board), objective: objective, levelId: levelId, shotsLeft: rules.shots,
      );

  static Projectile projectileFor(ShooterState s, BoosterType? booster) => booster?.projectile ?? Projectile.bubble(s.queue.current);

  /// The guide's path. It is the same simulation [shoot] uses.
  static Trajectory predict(ShooterState s, double angle, {BoosterType? booster}) =>
      TrajectorySimulator.simulate(s.board, angle, piercing: projectileFor(s, booster).piercing);

  /// Fires. Returns null, with nothing consumed, when the shot is not allowed.
  static ShotOutcome? shoot(ShooterState s, double angle, {BoosterType? booster, Trajectory? path}) {
    if (s.status != SessionStatus.playing || s.shotsLeft == 0) return null;
    if (booster != null && (booster.projectile == null || !_allowed(s, booster))) return null;
    final result = ShotResolver.resolve(s.board, projectileFor(s, booster), angle, path: path);
    if (result == null) return null;

    final combo = result.isSuccess ? s.combo + 1 : 0;
    final score = ScoreCalculator.forShot(result, combo, scoring);
    final charged = booster != null && s.charge.ready(booster);
    final base = charged ? s.charge.spend(booster) : s.charge;
    // Booster shots do not feed the meters, otherwise a bomb could recharge itself.
    var charge = booster != null
        ? base
        : base.afterShot(success: result.isSuccess, dropped: result.detachedCount, streakNeeded: s.rules.fireballStreak, dropNeeded: s.rules.bombDrop);
    charge = BoosterCharge(
      fireball: s.rules.chargedBoosters.contains(BoosterType.fireball) ? charge.fireball : 0,
      bomb: s.rules.chargedBoosters.contains(BoosterType.bomb) ? charge.bomb : 0,
    );
    final bombReady = charge.ready(BoosterType.bomb) && !s.charge.ready(BoosterType.bomb);
    final fireReady = charge.ready(BoosterType.fireball) && !s.charge.ready(BoosterType.fireball);

    var next = s.copyWith(
      board: result.board, score: s.score + score.total, combo: combo, charge: charge,
      shotsLeft: s.shotsLeft == null ? null : s.shotsLeft! - 1,
      stats: _tally(s.stats, result, combo, booster, bombReady),
    );
    var rowAdded = false, stageCleared = false;

    if (_isComplete(next)) {
      if (s.rules.endlessStages) {
        next = _nextStage(next);
        stageCleared = true;
      } else {
        next = _win(next);
      }
    } else {
      final counts = s.rules.pressureShots != null || (s.rules.pressureMisses != null && !result.isSuccess);
      final pressure = next.pressure + (counts ? 1 : 0);
      if (next.pressureLimit != null && pressure >= next.pressureLimit!) {
        next = _addRow(next);
        rowAdded = true;
      } else {
        next = next.copyWith(pressure: pressure);
      }
      if (next.status == SessionStatus.playing) {
        if (next.board.lowestRow >= Grid.dangerRow) {
          next = next.copyWith(status: SessionStatus.overflowed);
        } else if (next.shotsLeft == 0) {
          next = next.copyWith(status: SessionStatus.outOfShots);
        }
      }
    }
    if (!stageCleared) {
      next = next.copyWith(
          queue: booster == null
              ? next.queue.advance(next.board, s.rules.palette, twoColorChance: s.rules.twoColorChance)
              : next.queue.refreshed(next.board, s.rules.palette));
    }
    return ShotOutcome(before: s, after: next, result: result, score: score, rowAdded: rowAdded, stageCleared: stageCleared, bombReady: bombReady, fireballReady: fireReady);
  }

  /// An empty board always completes: with nothing left to hit, no other objective could progress.
  static bool _isComplete(ShooterState s) => s.board.clearableCount == 0 || (s.progress?.isComplete ?? false);

  static ShooterState _win(ShooterState s) {
    final bonus = s.shotsLeft != null ? s.shotsLeft! * scoring.shotLeft : scoring.stageClear * (1 + s.rules.difficulty.index);
    return s.copyWith(status: SessionStatus.won, score: s.score + bonus);
  }

  /// Finishes a stored game that is already complete. Older versions could save one still marked as playing.
  static ShooterState settle(ShooterState s) {
    final open = s.status == SessionStatus.playing || s.status == SessionStatus.outOfShots;
    return open && !s.rules.endlessStages && _isComplete(s) ? _win(s) : s;
  }

  static bool _allowed(ShooterState s, BoosterType b) =>
      s.rules.inventoryBoosters.contains(b) || (s.rules.chargedBoosters.contains(b) && s.charge.ready(b));

  /// Whether a booster can be used now, given how many the player owns.
  static bool canUse(ShooterState s, BoosterType b, int owned) {
    if (s.rules.chargedBoosters.contains(b) && s.charge.ready(b)) return s.status == SessionStatus.playing;
    if (owned <= 0 || !s.rules.inventoryBoosters.contains(b)) return false;
    if (b == BoosterType.extraShots) return s.shotsLeft != null && (s.status == SessionStatus.playing || s.status == SessionStatus.outOfShots);
    return s.status == SessionStatus.playing;
  }

  static ShooterState swap(ShooterState s) =>
      s.rules.allowSwap && s.status == SessionStatus.playing ? s.copyWith(queue: s.queue.swapped()) : s;

  /// Adds shots, reviving a game that ran out of them. Unlimited and finished games are unchanged.
  static ShooterState addShots(ShooterState s, [int count = BoosterType.extraShotCount]) {
    if (s.shotsLeft == null || s.status == SessionStatus.won || s.status == SessionStatus.overflowed) return s;
    return s.copyWith(shotsLeft: s.shotsLeft! + count, status: SessionStatus.playing);
  }

  static SessionStats _tally(SessionStats t, ShotResult r, int combo, BoosterType? booster, bool bombReady) {
    final colors = List.of(t.byColor), types = List.of(t.byType);
    void count(Bubble b) {
      types[b.type.index]++;
      if (b.color != null) colors[b.color!.index]++;
      if (b.secondColor != null) colors[b.secondColor!.index]++;
    }

    for (final x in r.removed) {
      count(x.bubble);
    }
    for (final g in r.detached) {
      for (final d in g) {
        count(d.bubble);
      }
    }
    for (final b in r.transformed.values) {
      types[b.type.index]++;
    }
    return SessionStats(
      popped: t.popped + r.removed.length, dropped: t.dropped + r.detachedCount, shots: t.shots + 1,
      bestCombo: math.max(t.bestCombo, combo), biggestDrop: math.max(t.biggestDrop, r.detachedCount),
      boostersUsed: t.boostersUsed + (booster == null ? 0 : 1), fireballsUsed: t.fireballsUsed + (booster == BoosterType.fireball ? 1 : 0),
      bombCharges: t.bombCharges + (bombReady ? 1 : 0), byColor: colors, byType: types,
    );
  }

  static ShooterState _nextStage(ShooterState s) {
    final stage = s.stage + 1;
    final rules = arcadeRules(stage);
    final rng = SeededRandom(s.queue.rngState);
    final board = arcadeBoard(stage, rng, rules.palette);
    return s.copyWith(
      rules: rules, stage: stage, board: board, initial: BoardCensus.of(board), pressure: 0, score: s.score + scoring.stageClear * s.stage,
      queue: BubbleQueue.start(rng.state, board, rules.palette, twoColorChance: rules.twoColorChance),
    );
  }

  static ShooterState _addRow(ShooterState s) {
    final rng = SeededRandom(s.queue.rngState);
    final id = s.board.nextId;
    // Prefer colours still in play so pressure never resurrects an extinct one.
    final alive = [for (final c in s.rules.palette) if (s.board.colorCounts[c.index] > 0) c];
    final palette = alive.length >= 2 ? alive : s.rules.palette;
    final row = <Bubble?>[];
    for (var c = 0; c < Grid.columnsIn(0, 1 - s.board.parity); c++) {
      final color = c > 0 && rng.chance(.45) ? row[c - 1]!.color! : rng.pick(palette);
      row.add(Bubble.normal(color, id: id + c));
    }
    final pushed = s.board.insertTopRow(row);
    return s.copyWith(
      board: pushed.board, pressure: 0, status: pushed.overflow ? SessionStatus.overflowed : null,
      queue: BubbleQueue(current: s.queue.current, next: s.queue.next, rngState: rng.state),
    );
  }
}
