import 'dart:math' as math;
import 'package:bubble_shooter/game_engine/board/bubble_board.dart';
import 'package:bubble_shooter/game_engine/board/grid.dart';
import 'package:bubble_shooter/game_engine/levels/board_factory.dart';
import 'package:bubble_shooter/game_engine/matching/detectors.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_engine.dart';
import 'package:bubble_shooter/game_engine/physics/landing_resolver.dart';
import 'package:bubble_shooter/game_engine/physics/trajectory.dart';
import 'package:bubble_shooter/game_engine/rules/shot_resolver.dart';
import 'package:bubble_shooter/game_engine/services/seeded_random.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  final empty = BubbleBoard.empty();
  test('straight shot reaches the ceiling and snaps to row 0', () {
    final t = TrajectorySimulator.simulate(empty, 0);
    expect(t.bounces, 0);
    expect(t.hitIndex, isNull);
    expect(t.end.y, closeTo(Grid.radius, 1e-9));
    expect(LandingResolver.resolve(empty, t), Grid.index(0, 5));
  });
  test('wall bounces mirror the direction on both sides', () {
    for (final s in [-1, 1]) {
      final t = TrajectorySimulator.simulate(empty, s * .6);
      final a = t.points[0], b = t.points[1], c = t.points[2];
      expect(b.x, closeTo(s < 0 ? Grid.radius : Grid.width - Grid.radius, 1e-9));
      expect((b.x - a.x) / (b.y - a.y), closeTo(-(c.x - b.x) / (c.y - b.y), 1e-9));
    }
  });
  test('steep angles bounce several times and still finish at the ceiling', () {
    final t = TrajectorySimulator.simulate(empty, 1.3);
    expect(t.bounces, greaterThan(2));
    expect(t.end.y, closeTo(Grid.radius, 1e-9));
    for (final p in t.points) {
      expect(p.x, inInclusiveRange(Grid.radius - 1e-9, Grid.width - Grid.radius + 1e-9));
    }
  });
  test('bubble collision stops at contact distance, below the bubble', () {
    final b = boardOf({(0, 5): 'r'});
    final t = TrajectorySimulator.simulate(b, 0);
    expect(t.hitIndex, 5);
    expect(t.end.distanceTo(Grid.center(5, 0)), closeTo(TrajectorySimulator.contactDistance, 1e-9));
    expect(Grid.rowOf(LandingResolver.resolve(b, t)!), 1);
  });
  test('a bank shot reaches a cell hidden from direct fire', () {
    // Bubble in the left corner, shielded from below by a shelf reaching the right.
    final b = boardOf({(0, 0): 'r', for (var c = 3; c < 11; c++) (0, c): 'b', for (var c = 3; c < 10; c++) (1, c): 'b'});
    final banked = [for (var a = -1.4; a < 1.4; a += .005) TrajectorySimulator.simulate(b, a)]
        .where((t) => t.bounces > 0 && (LandingResolver.resolve(b, t) ?? 99) <= 2);
    expect(banked, isNotEmpty);
  });
  test('no tunnelling: a sealed row can never be passed', () {
    final b = boardOf({for (var c = 0; c < 11; c++) (0, c): 'S', for (var c = 0; c < 10; c++) (1, c): 'S', for (var c = 0; c < 11; c++) (2, c): 'S'});
    for (var a = -maxAngle; a <= maxAngle; a += .003) {
      expect(TrajectorySimulator.simulate(b, a).end.y, greaterThan(Grid.center(Grid.index(2, 0), 0).y));
    }
  });
  test('aiming below the shooter is rejected and angles are clamped', () {
    expect(TrajectorySimulator.angleTo(const WorldPosition(5, 31)), isNull);
    expect(TrajectorySimulator.angleTo(const WorldPosition(0, 28.9)), -maxAngle);
  });
  test('positionAt follows the path', () {
    final t = TrajectorySimulator.simulate(empty, .6);
    expect(t.positionAt(0).x, Grid.shooter.x);
    expect(t.positionAt(t.length + 5).y, t.end.y);
    expect(t.positionAt(t.points[0].distanceTo(t.points[1])).x, closeTo(t.points[1].x, 1e-9));
  });
  test('prediction equals the fired shot on 400 random boards, and boards stay legal', () {
    final rng = SeededRandom(99);
    for (var n = 0; n < 400; n++) {
      final board = BoardFactory.build(rng, pattern: rng.pick(BoardPattern.values), rows: 3 + rng.nextInt(8), palette: BubbleColor.values.sublist(0, 5),
          specials: {BubbleType.stone: rng.nextInt(4), BubbleType.bomb: rng.nextInt(3), BubbleType.frozen: rng.nextInt(4), BubbleType.locked: rng.nextInt(3), BubbleType.glass: rng.nextInt(3)});
      final state = stateOf(board, shots: null);
      final angle = (rng.nextDouble() * 2 - 1) * maxAngle;
      final guide = ShooterEngine.predict(state, angle);
      final shot = ShooterEngine.shoot(state, angle)!;
      final flown = shot.result.trajectory;
      expect([for (final p in flown.points) '$p'], [for (final p in guide.points) '$p']);
      final landing = shot.result.landing!;
      expect(board[landing], isNull);
      expect(Grid.center(landing, board.parity).distanceTo(flown.end), lessThan(2 * Grid.radius));
      expect(FloatingBubbleDetector.find(shot.result.board.toCells(), board.parity), isEmpty);
      // Conservation: nothing vanishes without a recorded reason.
      expect(shot.result.board.count() + shot.result.removed.length + shot.result.detachedCount, board.count() + 1);
    }
  });
  test('fireball crosses everything on its way to the ceiling', () {
    final b = boardOf({(0, 5): 'r', (1, 5): 'S', (2, 5): 'b', (0, 0): 'g'});
    final r = ShotResolver.resolve(b, const Projectile.fireball(), math.pi / 90)!;
    expect(r.board.count(), 1);
    expect(r.landing, isNull);
  });
}
