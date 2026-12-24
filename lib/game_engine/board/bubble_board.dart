import '../models/bubble.dart';
import 'grid.dart';

/// Immutable occupancy of the hex grid.
class BubbleBoard {
  BubbleBoard._(this._cells, this.parity);
  factory BubbleBoard.empty({int parity = 0}) => BubbleBoard._(List.filled(Grid.cellCount, null), parity);

  factory BubbleBoard.fromCells(List<Bubble?> cells, {int parity = 0}) {
    if (cells.length != Grid.cellCount) throw ArgumentError('Expected ${Grid.cellCount} cells');
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != null && !Grid.isValid(Grid.rowOf(i), Grid.colOf(i), parity)) {
        throw FormatException('Bubble outside the grid at ${Grid.position(i)}');
      }
    }
    return BubbleBoard._(List.of(cells, growable: false), parity);
  }

  /// Parses space-separated rows (see docs/architecture/level_format.md).
  factory BubbleBoard.parse(List<String> rows, {int parity = 0}) {
    if (rows.length > Grid.rows) throw FormatException('Too many rows: ${rows.length}');
    final cells = List<Bubble?>.filled(Grid.cellCount, null);
    var id = 1;
    for (var r = 0; r < rows.length; r++) {
      final tokens = rows[r].trim().split(RegExp(r'\s+'));
      if (tokens.length != Grid.columnsIn(r, parity)) {
        throw FormatException('Row $r has ${tokens.length} cells, expected ${Grid.columnsIn(r, parity)}');
      }
      for (var c = 0; c < tokens.length; c++) {
        if (tokens[c] != '.') cells[Grid.index(r, c)] = Bubble.fromToken(tokens[c], id: id++);
      }
    }
    return BubbleBoard._(cells, parity);
  }

  final List<Bubble?> _cells;
  final int parity;

  Bubble? operator [](int index) => _cells[index];
  Bubble? at(int row, int col) => Grid.isValid(row, col, parity) ? _cells[Grid.index(row, col)] : null;
  List<Bubble?> toCells() => List.of(_cells, growable: false);

  Iterable<int> get occupied sync* {
    for (var i = 0; i < _cells.length; i++) {
      if (_cells[i] != null) yield i;
    }
  }

  int count([bool Function(Bubble b)? test]) {
    var n = 0;
    for (final b in _cells) {
      if (b != null && (test == null || test(b))) n++;
    }
    return n;
  }

  /// Bubbles that must be removed for the board to count as clear.
  int get clearableCount => count((b) => b.behavior.clearable);
  int get nextId => _cells.fold(0, (m, b) => b != null && b.id > m ? b.id : m) + 1;

  int get lowestRow {
    for (var i = _cells.length - 1; i >= 0; i--) {
      if (_cells[i] != null) return Grid.rowOf(i);
    }
    return -1;
  }

  /// Number of bubbles showing each colour.
  List<int> get colorCounts {
    final counts = List.filled(BubbleColor.values.length, 0);
    for (final b in _cells) {
      if (b?.color != null) counts[b!.color!.index]++;
      if (b?.secondColor != null) counts[b!.secondColor!.index]++;
    }
    return counts;
  }

  BubbleBoard place(int index, Bubble bubble) {
    if (!Grid.isValid(Grid.rowOf(index), Grid.colOf(index), parity)) throw ArgumentError('Invalid cell $index');
    if (_cells[index] != null) throw StateError('Cell ${Grid.position(index)} is occupied');
    return BubbleBoard._(toCells()..[index] = bubble, parity);
  }

  /// Pushes everything down one row. Anything leaving the storage area is reported by [overflow].
  ({BubbleBoard board, bool overflow}) insertTopRow(List<Bubble?> row) {
    final p = 1 - parity;
    if (row.length != Grid.columnsIn(0, p)) throw ArgumentError('Row needs ${Grid.columnsIn(0, p)} cells');
    final cells = List<Bubble?>.filled(Grid.cellCount, null);
    for (var c = 0; c < row.length; c++) {
      cells[c] = row[c];
    }
    var overflow = false;
    for (final i in occupied) {
      if (i + Grid.columns < Grid.cellCount) {
        cells[i + Grid.columns] = _cells[i];
      } else {
        overflow = true;
      }
    }
    return (board: BubbleBoard._(cells, p), overflow: overflow);
  }

  List<String> toRows() => [
        for (var r = 0; r <= lowestRow; r++)
          [for (var c = 0; c < Grid.columnsIn(r, parity); c++) _cells[Grid.index(r, c)]?.token ?? '.'].join(' '),
      ];
}
