import '../board/bubble_board.dart';
import '../board/grid.dart';
import 'trajectory.dart';

/// Chooses the cell a stopped projectile snaps to.
abstract final class LandingResolver {
  static int? resolve(BubbleBoard board, Trajectory path) {
    final hit = path.hitIndex;
    final near = hit != null
        ? Grid.neighbours(hit, board.parity)
        : [for (var c = 0; c < Grid.columnsIn(0, board.parity); c++) c];
    return _nearest(board, path.end, near) ??
        _nearest(board, path.end, [for (var i = 0; i < Grid.cellCount; i++) i]);
  }

  static int? _nearest(BubbleBoard board, WorldPosition p, List<int> candidates) {
    int? best;
    var bestD = double.infinity;
    for (final i in candidates) {
      if (board[i] != null || !_attached(board, i)) continue;
      final d = Grid.center(i, board.parity).distanceTo(p);
      // Equal distances resolve to the lowest index, i.e. lowest row, then column.
      if (d < bestD - 1e-9 || (d < bestD + 1e-9 && best != null && i < best)) {
        best = i;
        bestD = d;
      }
    }
    return best;
  }

  static bool _attached(BubbleBoard board, int i) {
    if (!Grid.isValid(Grid.rowOf(i), Grid.colOf(i), board.parity)) return false;
    return Grid.rowOf(i) == 0 || Grid.neighbours(i, board.parity).any((n) => board[n] != null);
  }
}
