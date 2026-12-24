import '../board/grid.dart';
import '../models/bubble.dart';
import '../models/level.dart';
import '../modes/shooter_engine.dart';
import '../modes/shooter_state.dart';
import '../physics/landing_resolver.dart';
import '../physics/trajectory.dart';

class LevelSolution {
  const LevelSolution(this.angles, this.end);

  /// Winning shots in order, without boosters or swaps.
  final List<double> angles;
  final ShooterState end;
}

/// Beam search that plays the real engine, so a solution is a real win.
abstract final class LevelSolver {
  static final List<double> _angles = [
    for (var i = -44; i <= 44; i++) double.parse((i * 1.8 * 3.141592653589793 / 180).toStringAsFixed(4)),
  ];

  static LevelSolution? solve(LevelDefinition level, {int beam = 6}) {
    var frontier = [(state: ShooterEngine.startLevel(level), angles: const <double>[])];
    while (frontier.isNotEmpty) {
      final next = <({ShooterState state, List<double> angles, double value})>[];
      LevelSolution? win;
      for (final node in frontier) {
        final tried = <int>{};
        for (final a in _angles) {
          final path = TrajectorySimulator.simulate(node.state.board, a);
          final landing = LandingResolver.resolve(node.state.board, path);
          final hit = path.hitIndex;
          final special = hit != null && node.state.board[hit]!.type != BubbleType.normal;
          if (landing == null || !tried.add(landing * 1000 + (special ? hit : 999))) continue;
          final after = ShooterEngine.shoot(node.state, a, path: path)!.after;
          if (after.status == SessionStatus.won) {
            if (win == null || after.score > win.end.score) win = LevelSolution([...node.angles, a], after);
          } else if (after.status == SessionStatus.playing) {
            next.add((state: after, angles: [...node.angles, a], value: _value(after)));
          }
        }
      }
      if (win != null) return win;
      next.sort((a, b) => b.value.compareTo(a.value));
      final kept = <String>{};
      frontier = [
        for (final n in next)
          if (kept.length < beam && kept.add('${n.value}')) (state: n.state, angles: n.angles),
      ];
    }
    return null;
  }

  static double _value(ShooterState s) {
    final board = s.board;
    var singles = 0, depth = 0;
    for (final i in board.occupied) {
      final b = board[i]!;
      depth += Grid.rowOf(i);
      if (b.color != null && !Grid.neighbours(i, board.parity).any((n) => (board[n]?.colorMask ?? 0) & b.colorMask != 0)) singles++;
    }
    return s.progress!.fraction * 120 - board.clearableCount - singles * .7 - depth * .02 + s.score * .0005;
  }
}
