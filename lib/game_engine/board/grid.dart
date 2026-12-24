import 'dart:math' as math;

class WorldPosition {
  const WorldPosition(this.x, this.y);
  final double x, y;
  double distanceTo(WorldPosition o) => math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));
  @override
  String toString() => '(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}

class GridPosition {
  const GridPosition(this.row, this.col);
  final int row, col;
  @override
  bool operator ==(Object other) => other is GridPosition && other.row == row && other.col == col;
  @override
  int get hashCode => Object.hash(row, col);
  @override
  String toString() => '[$row,$col]';
}

/// Fixed geometry of the staggered grid in world units (bubble radius = 1).
abstract final class Grid {
  static const double radius = 1;
  static const int columns = 11;
  static const int rows = 16;
  static const int cellCount = rows * columns;

  /// A bubble resting on this row or lower ends the run.
  static const int dangerRow = 14;
  static const double width = columns * 2 * radius;
  static const double height = 32;
  static final double rowHeight = math.sqrt(3) * radius;
  static const WorldPosition shooter = WorldPosition(width / 2, 29.4);
  static double get dangerY => radius + (dangerRow - .5) * rowHeight;

  static int index(int row, int col) => row * columns + col;
  static int rowOf(int index) => index ~/ columns;
  static int colOf(int index) => index % columns;
  static GridPosition position(int index) => GridPosition(rowOf(index), colOf(index));

  static bool isShifted(int row, int parity) => (row + parity).isOdd;
  static int columnsIn(int row, int parity) => isShifted(row, parity) ? columns - 1 : columns;
  static bool isValid(int row, int col, int parity) =>
      row >= 0 && row < rows && col >= 0 && col < columnsIn(row, parity);

  static final List<List<WorldPosition>> _centers = List.generate(
      2,
      (p) => List.generate(cellCount, (i) {
            final r = rowOf(i);
            return WorldPosition(radius + colOf(i) * 2 * radius + (isShifted(r, p) ? radius : 0), radius + r * rowHeight);
          }));
  static WorldPosition center(int index, int parity) => _centers[parity][index];

  /// Nearest valid cell to a world point, or null when the point is off the grid.
  static int? cellAt(WorldPosition p, int parity) {
    int? best;
    var bestD = radius * radius * 1.35;
    final guess = ((p.y - radius) / rowHeight).round();
    for (var r = guess - 1; r <= guess + 1; r++) {
      for (var c = 0; c < columns; c++) {
        if (!isValid(r, c, parity)) continue;
        final q = center(index(r, c), parity);
        final d = (q.x - p.x) * (q.x - p.x) + (q.y - p.y) * (q.y - p.y);
        if (d < bestD) {
          bestD = d;
          best = index(r, c);
        }
      }
    }
    return best;
  }

  static const _flush = [(0, -1), (0, 1), (-1, -1), (-1, 0), (1, -1), (1, 0)];
  static const _shifted = [(0, -1), (0, 1), (-1, 0), (-1, 1), (1, 0), (1, 1)];
  static final List<List<List<int>>> _neighbours = List.generate(
      2,
      (p) => List.generate(cellCount, (i) {
            final r = rowOf(i), c = colOf(i);
            if (!isValid(r, c, p)) return const <int>[];
            return [
              for (final (dr, dc) in isShifted(r, p) ? _shifted : _flush)
                if (isValid(r + dr, c + dc, p)) index(r + dr, c + dc),
            ];
          }));

  /// Logical neighbours (left, right, upper pair, lower pair) from the lookup table.
  static List<int> neighbours(int index, int parity) => _neighbours[parity][index];

  /// All valid cells within [distance] grid steps, including the centre.
  static Set<int> within(int index, int parity, int distance) {
    final seen = {index};
    var frontier = [index];
    for (var step = 0; step < distance; step++) {
      final next = <int>[];
      for (final i in frontier) {
        for (final n in neighbours(i, parity)) {
          if (seen.add(n)) next.add(n);
        }
      }
      frontier = next;
    }
    return seen;
  }
}
