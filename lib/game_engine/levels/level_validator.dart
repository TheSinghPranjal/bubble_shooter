import '../board/grid.dart';
import '../matching/detectors.dart';
import '../models/bubble.dart';
import '../models/level.dart';

/// Structural checks. Whether a level can be won is the solver's job.
abstract final class LevelValidator {
  static List<String> validate(LevelDefinition l) {
    final problems = <String>[];
    void check(bool ok, String message) {
      if (!ok) problems.add('${l.id}: $message');
    }

    final board = l.board, o = l.objective;
    final palette = l.colors.fold(0, (m, c) => m | c.bit);
    final types = [for (final t in BubbleType.values) board.count((b) => b.type == t)];
    check(l.colors.length >= 2 && l.colors.toSet().length == l.colors.length, 'needs at least two distinct colors');
    check(l.shots >= 5 && l.shots <= 80, 'shot count ${l.shots} is not sensible');
    check(l.rewardCoins >= 0, 'negative reward');
    check(board.clearableCount > 0, 'empty board');
    check(board.lowestRow <= Grid.dangerRow - 3, 'board starts too close to the danger line');
    check(board.occupied.every((i) => board[i]!.colorMask & ~palette == 0), 'uses a color outside its palette');
    check(FloatingBubbleDetector.find(board.toCells(), board.parity).isEmpty, 'has floating bubbles');
    check(board.occupied.every((i) => board[i]!.type != BubbleType.stone || Grid.rowOf(i) > 0), 'stone fixed to the ceiling');
    check(l.starTargets.twoStars <= l.starTargets.threeStars && l.starTargets.oneStar <= l.starTargets.twoStars, 'star targets out of order');
    switch (o.type) {
      case ObjectiveType.clearBoard:
        break;
      case ObjectiveType.popCount || ObjectiveType.dropCount:
        check(o.target > 0, 'objective needs a target');
      case ObjectiveType.collectColor:
        check(o.color != null && l.colors.contains(o.color) && o.target > 0, 'invalid color objective');
      case ObjectiveType.clearSpecial:
        check(o.special != null && o.target > 0 && types[o.special!.index] >= o.target, 'not enough special bubbles');
      case ObjectiveType.freeObstacles:
        check(types[BubbleType.stone.index] > 0, 'no obstacles to free');
    }
    return problems;
  }
}
