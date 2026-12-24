import 'dart:math' as math;
import '../board/bubble_board.dart';
import '../board/grid.dart';
import '../models/bubble.dart';
import '../models/level.dart';
import '../modes/shooter_state.dart';

class ObjectiveProgress {
  const ObjectiveProgress(this.current, this.target);
  final int current, target;
  bool get isComplete => current >= target;
  double get fraction => target == 0 ? 1 : (current / target).clamp(0, 1).toDouble();
}

typedef _Rule = (int current, int target) Function(LevelObjective o, BoardCensus start, BubbleBoard board, SessionStats stats);

/// One small rule per objective type; adding a type means adding an entry.
abstract final class ObjectiveEvaluator {
  static final Map<ObjectiveType, _Rule> _rules = {
    ObjectiveType.clearBoard: (o, start, board, s) => (start.clearable - board.clearableCount, start.clearable),
    ObjectiveType.popCount: (o, start, board, s) => (s.removed, o.target),
    ObjectiveType.dropCount: (o, start, board, s) => (s.dropped, o.target),
    ObjectiveType.collectColor: (o, start, board, s) => (s.byColor[o.color!.index], o.target),
    ObjectiveType.clearSpecial: (o, start, board, s) => (s.byType[o.special!.index], o.target),
    ObjectiveType.freeObstacles: (o, start, board, s) {
      final stones = start.byType[BubbleType.stone.index];
      final trapped = board.occupied.where((i) =>
          board[i]!.type == BubbleType.stone && Grid.neighbours(i, board.parity).any((n) => board[n] != null));
      return (stones - trapped.length, stones);
    },
  };

  static ObjectiveProgress evaluate(LevelObjective o, BoardCensus start, BubbleBoard board, SessionStats stats) {
    final (current, target) = _rules[o.type]!(o, start, board, stats);
    return ObjectiveProgress(math.max(0, math.min(current, target)), target);
  }
}
