import 'dart:math' as math;
import '../board/bubble_board.dart';
import '../board/grid.dart';
import '../matching/detectors.dart';
import '../models/bubble.dart';
import '../services/seeded_random.dart';

enum BoardPattern { full, pyramid, diamond, tunnel, zigzag, hanging, arches, central, hourglass, waves, cross, stairs, ring, twinPeaks, checker, funnel }

/// Original layouts built from masks, coloured in clumps so they are never pure noise.
abstract final class BoardFactory {
  static BubbleBoard build(SeededRandom rng, {
    required BoardPattern pattern, required int rows, required List<BubbleColor> palette,
    double clumping = .55, bool mirror = false, Map<BubbleType, int> specials = const {},
  }) {
    final flip = rng.chance(.5);
    final phase = rng.nextDouble() * math.pi * 2;
    final mask = List.filled(Grid.cellCount, false);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < Grid.columnsIn(r, 0); c++) {
        final x = (Grid.center(Grid.index(r, c), 0).x - Grid.width / 2) / (Grid.width / 2 - 1);
        mask[Grid.index(r, c)] = inPattern(pattern, flip ? -x : x, rows == 1 ? 0 : r / (rows - 1), r, phase);
      }
    }
    _hang(mask);
    final cells = List<Bubble?>.filled(Grid.cellCount, null);
    var id = 1;
    for (var i = 0; i < mask.length; i++) {
      if (!mask[i]) continue;
      final r = Grid.rowOf(i), twin = Grid.index(r, Grid.columnsIn(r, 0) - 1 - Grid.colOf(i));
      BubbleColor? color;
      if (mirror && twin < i && cells[twin] != null) {
        color = cells[twin]!.color;
      } else {
        final near = [for (final n in Grid.neighbours(i, 0)) if (n < i && cells[n] != null) cells[n]!.color!];
        color = near.isNotEmpty && rng.chance(clumping) ? rng.pick(near) : rng.pick(palette);
      }
      cells[i] = Bubble.normal(color!, id: id++);
    }
    _addSpecials(rng, cells, palette, specials);
    return BubbleBoard.fromCells(cells);
  }

  /// [x] is -1..1 across the board, [t] is 0..1 from ceiling to lowest row.
  static bool inPattern(BoardPattern p, double x, double t, int row, double phase) {
    final a = x.abs();
    return switch (p) {
      BoardPattern.full => true,
      BoardPattern.pyramid => a <= 1.05 - t * .9,
      BoardPattern.diamond => a <= 1.05 - (t - .45).abs() * 1.7,
      BoardPattern.tunnel => a > .28 || t < .2,
      BoardPattern.zigzag => t < .12 || ((x + (row ~/ 2).isEven.toDouble * .28) * 2.2).round().isEven,
      BoardPattern.hanging => t < .15 || (math.sin(x * 7.5 + phase) > .1 && t < .55 + .45 * math.sin(x * 3 + phase).abs()),
      BoardPattern.arches => t < .3 || math.cos(x * math.pi * 2).abs() > .35 + (1 - t) * .3,
      BoardPattern.central => a < .62 || t < .1,
      BoardPattern.hourglass => a <= .28 + (t - .5).abs() * 1.55,
      BoardPattern.waves => t <= .62 + .38 * math.sin(x * 4 + phase),
      BoardPattern.cross => (a - t).abs() < .3 || (a - (1 - t)).abs() < .3,
      BoardPattern.stairs => t <= .15 + (x + 1) * .45,
      BoardPattern.ring => (x * x + (t * 2 - 1) * (t * 2 - 1) - .72).abs() < .42,
      BoardPattern.twinPeaks => t <= 1.05 - ((a - .5).abs() * 1.9),
      BoardPattern.checker => t < .12 || !((x * 2.4).round().isOdd && (t * 4).round().isOdd),
      BoardPattern.funnel => a > t * .75 - .1 && (t < .5 || a > .2),
    };
  }

  /// Extends a thread of cells upward from any part that would float.
  static void _hang(List<bool> mask) {
    const any = Bubble.rainbow;
    while (true) {
      final floating = FloatingBubbleDetector.find([for (final m in mask) m ? any : null], 0);
      if (floating.isEmpty) return;
      final top = floating.first;
      final up = Grid.neighbours(top, 0).where((n) => Grid.rowOf(n) < Grid.rowOf(top)).toList();
      up.sort((a, b) => (Grid.center(a, 0).x - Grid.width / 2).abs().compareTo((Grid.center(b, 0).x - Grid.width / 2).abs()));
      mask[up.first] = true;
    }
  }

  static void _addSpecials(SeededRandom rng, List<Bubble?> cells, List<BubbleColor> palette, Map<BubbleType, int> specials) {
    // Never on the ceiling row: a stone there could not be dropped.
    final free = [for (var i = Grid.columns; i < cells.length; i++) if (cells[i] != null) i];
    rng.shuffle(free);
    for (final e in specials.entries) {
      for (var n = 0; n < e.value && free.isNotEmpty; n++) {
        final i = free.removeLast(), old = cells[i]!;
        cells[i] = switch (e.key) {
          BubbleType.twoColor => Bubble(BubbleType.twoColor, color: old.color, secondColor: rng.pick([for (final c in palette) if (c != old.color) c]), id: old.id),
          BubbleType.locked || BubbleType.frozen => Bubble(e.key, color: old.color, id: old.id),
          BubbleType.normal => old,
          _ => Bubble(e.key, id: old.id),
        };
      }
    }
  }
}

extension on bool {
  double get toDouble => this ? 1 : 0;
}
