import 'package:bubble_shooter/game_engine/board/bubble_board.dart';
import 'package:bubble_shooter/game_engine/board/grid.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  test('every cell centre converts back to its cell, both parities', () {
    for (final p in [0, 1]) {
      for (var i = 0; i < Grid.cellCount; i++) {
        if (Grid.isValid(Grid.rowOf(i), Grid.colOf(i), p)) expect(Grid.cellAt(Grid.center(i, p), p), i);
      }
    }
  });
  test('shifted rows move by one radius and hold one bubble fewer', () {
    expect(Grid.center(Grid.index(1, 0), 0).x - Grid.center(0, 0).x, Grid.radius);
    expect(Grid.columnsIn(0, 0), 11);
    expect(Grid.columnsIn(1, 0), 10);
    expect(Grid.columnsIn(0, 1), 10);
  });
  test('neighbours are symmetric, at most six, and exactly one diameter away', () {
    for (final p in [0, 1]) {
      for (var i = 0; i < Grid.cellCount; i++) {
        final n = Grid.neighbours(i, p);
        expect(n.length, lessThanOrEqualTo(6));
        for (final j in n) {
          expect(Grid.neighbours(j, p), contains(i));
          expect(Grid.center(i, p).distanceTo(Grid.center(j, p)), closeTo(2 * Grid.radius, 1e-9));
        }
      }
    }
    expect(Grid.neighbours(Grid.index(2, 5), 0).toSet(),
        {for (final (r, c) in [(2, 4), (2, 6), (1, 4), (1, 5), (3, 4), (3, 5)]) Grid.index(r, c)});
    expect(Grid.neighbours(Grid.index(1, 5), 0).toSet(),
        {for (final (r, c) in [(1, 4), (1, 6), (0, 5), (0, 6), (2, 5), (2, 6)]) Grid.index(r, c)});
  });
  test('bounds and occupancy', () {
    expect(Grid.isValid(1, 10, 0), isFalse);
    expect(Grid.isValid(-1, 0, 0), isFalse);
    expect(Grid.cellAt(const WorldPosition(-5, -5), 0), isNull);
    final b = boardOf({(0, 0): 'r'});
    expect(b.at(0, 0)!.color, BubbleColor.red);
    expect(b.at(0, 1), isNull);
    expect(() => b.place(0, const Bubble.normal(BubbleColor.blue)), throwsStateError);
    expect(() => b.place(Grid.index(1, 10), const Bubble.normal(BubbleColor.blue)), throwsArgumentError);
  });
  test('inserting a row keeps every bubble in its column position', () {
    final b = boardOf({(0, 3): 'r', (1, 3): 'b'});
    final after = b.insertTopRow(List.filled(10, const Bubble.normal(BubbleColor.green))).board;
    expect(after.at(1, 3)!.color, BubbleColor.red);
    expect(Grid.center(Grid.index(1, 3), after.parity).x, Grid.center(Grid.index(0, 3), 0).x);
    expect(Grid.center(Grid.index(2, 3), after.parity).x, Grid.center(Grid.index(1, 3), 0).x);
  });
  test('text round trip and bad input', () {
    final rows = ['r b/g * S G B Lr Fp . . k', 'r . . . . . . . . y'];
    expect(BubbleBoard.parse(rows).toRows(), rows);
    expect(() => BubbleBoard.parse(['r r']), throwsFormatException);
    expect(() => BubbleBoard.parse(['x r r r r r r r r r r']), throwsFormatException);
  });
}
