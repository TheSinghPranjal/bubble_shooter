import 'dart:convert';
import 'package:bubble_shooter/game_engine/board/grid.dart';
import 'package:bubble_shooter/game_engine/boosters/booster.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:bubble_shooter/game_engine/models/level.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_engine.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_state.dart';
import 'package:bubble_shooter/game_engine/rules/mode_rules.dart';
import 'package:bubble_shooter/game_engine/scoring/scoring.dart';
import 'package:bubble_shooter/game_engine/services/bubble_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

const clear = LevelObjective(ObjectiveType.clearBoard);

void main() {
  final trio = boardOf({(0, 5): 'r', (0, 6): 'r', (0, 0): 'b'});
  double at(b, int r, int c) => angleFor(b, r, c);

  group('scoring', () {
    test('pop, large pop, drop and combo', () {
      final small = ShooterEngine.shoot(stateOf(trio), at(trio, 1, 5))!;
      expect(small.score.total, 30);
      final wide = boardOf({(0, 0): 'b', for (var c = 3; c < 8; c++) (0, c): 'r'});
      expect(ShooterEngine.shoot(stateOf(wide), at(wide, 1, 5))!.score.pop, 60 + 5 + 10 + 15);
      final hang = boardOf({(0, 5): 'r', (0, 6): 'r', (1, 6): 'b', (0, 0): 'g'});
      expect(ShooterEngine.shoot(stateOf(hang), at(hang, 1, 4))!.score.drop, 20);
      final hot = ShooterEngine.shoot(stateOf(trio).copyWith(combo: 2), at(trio, 1, 5))!;
      expect(hot.after.combo, 3);
      expect(hot.score.total, 36);
    });
    test('combo resets on a miss and the multiplier is capped', () {
      final miss = ShooterEngine.shoot(stateOf(trio, current: BubbleColor.green).copyWith(combo: 4), at(trio, 1, 5))!;
      expect(miss.after.combo, 0);
      expect(const ScoreConfig().multiplier(50), 2);
    });
    test('stars', () {
      const t = StarTargets(twoStars: 100, threeStars: 200, minShotsLeft: 2);
      int s(int score, int left, [bool done = true]) => StarCalculator.stars(completed: done, score: score, shotsLeft: left, targets: t);
      expect([s(50, 5), s(150, 5), s(200, 1), s(200, 2), s(999, 9, false)], [1, 2, 2, 3, 0]);
    });
    test('remaining shots pay a bonus on completion', () {
      final b = boardOf({(0, 5): 'r', (0, 6): 'r'});
      final o = ShooterEngine.shoot(stateOf(b, objective: clear, shots: 5), at(b, 1, 5))!;
      expect(o.after.status, SessionStatus.won);
      expect(o.after.score, 30 + 4 * 50);
    });
  });

  group('boosters', () {
    test('seven popping shots in a row charge the fireball; a miss resets', () {
      var c = const BoosterCharge();
      BoosterCharge next(bool ok, [int d = 0]) => c.afterShot(success: ok, dropped: d, streakNeeded: 7, dropNeeded: 10);
      for (var i = 0; i < 6; i++) {
        c = next(true);
      }
      expect(c.ready(BoosterType.fireball), isFalse);
      expect(next(false).fireball, 0);
      c = next(true);
      expect(c.ready(BoosterType.fireball), isTrue);
      expect(next(false).ready(BoosterType.fireball), isTrue, reason: 'a full charge is kept until used');
      expect(next(true, 9).bomb, 0);
      expect(next(true, 10).ready(BoosterType.bomb), isTrue);
    });
    test('dropping ten bubbles in play charges the bomb', () {
      final b = boardOf({(0, 5): 'r', (0, 6): 'r', (0, 0): 'g', (1, 6): 'b', for (var c = 6; c < 11; c++) (2, c): 'b', for (var c = 6; c < 10; c++) (3, c): 'g'});
      final o = ShooterEngine.shoot(stateOf(b, inventory: {BoosterType.rainbow}), at(b, 1, 4))!;
      expect(o.result.detachedCount, greaterThanOrEqualTo(10));
      expect(o.bombReady, isTrue);
      expect(o.after.stats.bombCharges, 1);
    });
    test('a charged booster is spent, uses a shot and keeps the queued bubble', () {
      final s = stateOf(trio, charge: const BoosterCharge(fireball: 1));
      final o = ShooterEngine.shoot(s, 0, booster: BoosterType.fireball)!;
      expect(o.after.charge.fireball, 0);
      expect(o.after.shotsLeft, 19);
      expect(o.after.stats.fireballsUsed, 1);
      expect(o.after.queue.next, s.queue.next);
    });
    test('unavailable or non-projectile boosters are refused', () {
      expect(ShooterEngine.shoot(stateOf(trio), 0, booster: BoosterType.fireball), isNull);
      expect(ShooterEngine.shoot(stateOf(trio, inventory: {BoosterType.extraShots}), 0, booster: BoosterType.extraShots), isNull);
      expect(ShooterEngine.canUse(stateOf(trio, inventory: {BoosterType.bomb}), BoosterType.bomb, 0), isFalse);
      expect(ShooterEngine.canUse(stateOf(trio, inventory: {BoosterType.bomb}), BoosterType.bomb, 1), isTrue);
      expect(ShooterEngine.canUse(stateOf(trio), BoosterType.rainbow, 5), isFalse);
    });
    test('extra shots add five and revive only a game out of shots', () {
      expect(ShooterEngine.addShots(stateOf(trio)).shotsLeft, 25);
      final out = stateOf(trio).copyWith(shotsLeft: 0, status: SessionStatus.outOfShots);
      expect(ShooterEngine.addShots(out).status, SessionStatus.playing);
      expect(ShooterEngine.addShots(out.copyWith(status: SessionStatus.won)).status, SessionStatus.won);
    });
  });

  group('rules', () {
    test('running out of shots fails the level and blocks further shots', () {
      final o = ShooterEngine.shoot(stateOf(trio, current: BubbleColor.green, shots: 1, objective: clear), 0)!;
      expect(o.after.status, SessionStatus.outOfShots);
      expect(ShooterEngine.shoot(o.after, 0), isNull);
    });
    test('completing on the last shot wins', () {
      final b = boardOf({(0, 5): 'r', (0, 6): 'r'});
      expect(ShooterEngine.shoot(stateOf(b, shots: 1, objective: clear), at(b, 1, 5))!.after.status, SessionStatus.won);
    });
    test('an empty board wins whatever the objective', () {
      final b = boardOf({(0, 5): 'r', (0, 6): 'r'});
      for (final o in const [
        LevelObjective(ObjectiveType.dropCount, target: 6), LevelObjective(ObjectiveType.popCount, target: 9),
        LevelObjective(ObjectiveType.collectColor, target: 9, color: BubbleColor.blue),
        LevelObjective(ObjectiveType.clearSpecial, target: 1, special: BubbleType.glass),
      ]) {
        final after = ShooterEngine.shoot(stateOf(b, objective: o, shots: 5), at(b, 1, 5))!.after;
        expect(after.status, SessionStatus.won, reason: o.type.id);
        expect(after.score, 30 + 4 * 50, reason: o.type.id);
        expect(ShooterEngine.shoot(stateOf(b, objective: o, shots: 1), at(b, 1, 5))!.after.status, SessionStatus.won);
      }
    });
    test('an unmet objective keeps going while bubbles remain', () {
      final o = ShooterEngine.shoot(stateOf(trio, objective: const LevelObjective(ObjectiveType.dropCount, target: 6)), at(trio, 1, 5))!;
      expect(o.after.status, SessionStatus.playing);
    });
    test('a lock opened and popped by the same shot counts as cleared', () {
      final b = boardOf({(0, 5): 'Lr', (0, 6): 'r', (0, 0): 'b'});
      final o = ShooterEngine.shoot(stateOf(b, objective: const LevelObjective(ObjectiveType.clearSpecial, target: 1, special: BubbleType.locked)), 0)!;
      expect(o.after.progress!.current, 1);
      expect(o.after.status, SessionStatus.won);
    });
    test('crossing the danger line ends the run', () {
      final b = boardOf({for (var r = 0; r < Grid.dangerRow; r++) (r, 5): r.isEven ? 'b' : 'g'});
      expect(ShooterEngine.shoot(stateOf(b, shots: null), 0)!.after.status, SessionStatus.overflowed);
    });
    test('miss pressure adds a row only after the configured misses', () {
      final s = stateOf(trio, current: BubbleColor.green, shots: null, pressureMisses: 2);
      final one = ShooterEngine.shoot(s, 0)!;
      expect(one.rowAdded, isFalse);
      final two = ShooterEngine.shoot(one.after.copyWith(queue: s.queue), .3)!;
      expect(two.rowAdded, isTrue);
      expect(two.after.board.parity, 1);
      expect(two.after.pressure, 0);
    });
    test('each objective type measures its own progress', () {
      final b = boardOf({(0, 5): 'r', (0, 6): 'r', (1, 6): 'S', (0, 0): 'b', (0, 4): 'G'});
      final a = at(b, 1, 5);
      int current(LevelObjective o) => ShooterEngine.shoot(stateOf(b, objective: o), a)!.after.progress!.current;
      expect(current(const LevelObjective(ObjectiveType.popCount, target: 9)), 5);
      expect(current(const LevelObjective(ObjectiveType.dropCount, target: 9)), 1);
      expect(current(const LevelObjective(ObjectiveType.collectColor, target: 9, color: BubbleColor.red)), 3);
      expect(current(const LevelObjective(ObjectiveType.clearSpecial, target: 1, special: BubbleType.glass)), 1);
      expect(current(const LevelObjective(ObjectiveType.freeObstacles)), 1);
      expect(current(clear), 3);
    });
    test('arcade clears advance the stage with a harder rule set', () {
      final s = ShooterEngine.startArcade(5);
      final nearly = s.copyWith(board: boardOf({(0, 5): 'r', (0, 6): 'r'}), queue: const BubbleQueue(current: Bubble.normal(BubbleColor.red), next: Bubble.normal(BubbleColor.red), rngState: 3));
      final o = ShooterEngine.shoot(nearly, at(nearly.board, 1, 5))!;
      expect(o.stageCleared, isTrue);
      expect(o.after.stage, 2);
      expect(o.after.status, SessionStatus.playing);
      expect(o.after.board.count(), greaterThan(20));
    });
    test('classic presets get harder', () {
      final d = [for (final x in Difficulty.values) ShooterEngine.startClassic(x, 1)];
      expect(d[0].board.count(), lessThan(d[1].board.count()));
      expect(d[1].rules.palette.length, lessThan(d[2].rules.palette.length));
      expect(d[0].rules.pressureMisses, isNull);
    });
  });

  group('queue', () {
    test('only draws colours on the board, never three alike, and repeats for a seed', () {
      final b = boardOf({(0, 0): 'r', (0, 1): 'b', (0, 2): 'g'});
      List<BubbleColor> run() {
        var q = BubbleQueue.start(42, b, BubbleColor.values);
        return [for (var i = 0; i < 200; i++, q = q.advance(b, BubbleColor.values)) q.current.color!];
      }
      final x = run();
      expect(x.toSet(), {BubbleColor.red, BubbleColor.blue, BubbleColor.green});
      expect(run(), x);
      for (var i = 2; i < x.length; i++) {
        expect(x[i] == x[i - 1] && x[i] == x[i - 2], isFalse);
      }
    });
    test('extinct colours leave the queue', () {
      final b = boardOf({(0, 0): 'b'});
      const q = BubbleQueue(current: Bubble.normal(BubbleColor.red), next: Bubble.normal(BubbleColor.pink), rngState: 1);
      final f = q.refreshed(b, BubbleColor.values);
      expect([f.current.color, f.next.color], [BubbleColor.blue, BubbleColor.blue]);
    });
  });

  test('a saved game continues exactly where it left off', () {
    var s = ShooterEngine.startArcade(77);
    for (final a in [.1, -.3, .5]) {
      s = ShooterEngine.shoot(s, a)!.after;
    }
    final copy = ShooterState.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    for (final a in [.2, -.6, 0.0, .9]) {
      s = ShooterEngine.shoot(s, a)!.after;
    }
    var t = copy;
    for (final a in [.2, -.6, 0.0, .9]) {
      t = ShooterEngine.shoot(t, a)!.after;
    }
    expect(jsonEncode(t.toJson()), jsonEncode(s.toJson()));
  });
}
