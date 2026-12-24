import '../board/grid.dart';
import '../models/bubble.dart';

abstract final class ClusterDetector {
  static const int minimumMatch = 3;

  /// Connected bubbles accepting any one colour the bubble at [start] can be, for every such colour whose group is
  /// big enough. Breadth-first, so the list is ordered by distance from [start].
  static List<int> matchFrom(List<Bubble?> cells, int parity, int start) {
    final mask = cells[start]?.matchMask ?? 0;
    final result = <int>{};
    for (final color in BubbleColor.values) {
      if (mask & color.bit == 0) continue;
      final group = connected(cells, parity, start, color);
      if (group.length >= minimumMatch) result.addAll(group);
    }
    return result.toList();
  }

  static List<int> connected(List<Bubble?> cells, int parity, int start, BubbleColor color) {
    final seen = {start};
    final queue = [start];
    for (var head = 0; head < queue.length; head++) {
      for (final n in Grid.neighbours(queue[head], parity)) {
        final b = cells[n];
        if (b != null && b.matchMask & color.bit != 0 && seen.add(n)) queue.add(n);
      }
    }
    return queue;
  }
}

abstract final class FloatingBubbleDetector {
  /// Every bubble with no path to the ceiling, whatever its colour or type.
  static List<int> find(List<Bubble?> cells, int parity) {
    final supported = List.filled(cells.length, false);
    final queue = <int>[];
    for (var c = 0; c < Grid.columns; c++) {
      if (cells[c] != null) {
        supported[c] = true;
        queue.add(c);
      }
    }
    for (var head = 0; head < queue.length; head++) {
      for (final n in Grid.neighbours(queue[head], parity)) {
        if (cells[n] != null && !supported[n]) {
          supported[n] = true;
          queue.add(n);
        }
      }
    }
    return [
      for (var i = 0; i < cells.length; i++)
        if (cells[i] != null && !supported[i]) i,
    ];
  }

  /// Splits floating cells into connected groups.
  static List<List<int>> groups(List<int> floating, int parity) {
    final left = floating.toSet();
    final result = <List<int>>[];
    while (left.isNotEmpty) {
      final group = [left.first];
      left.remove(group.first);
      for (var head = 0; head < group.length; head++) {
        for (final n in Grid.neighbours(group[head], parity)) {
          if (left.remove(n)) group.add(n);
        }
      }
      result.add(group);
    }
    return result;
  }
}
