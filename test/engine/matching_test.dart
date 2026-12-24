import 'package:bubble_shooter/game_engine/board/grid.dart';
import 'package:bubble_shooter/game_engine/matching/detectors.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:bubble_shooter/game_engine/rules/shot_resolver.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

/// Shoots so the bubble lands on (row, col).
ShotResult shootAt(Map<(int, int), String> cells, int row, int col, [Projectile p = red]) {
  final b = boardOf(cells);
  return ShotResolver.resolve(b, p, angleFor(b, row, col))!;
}

void main() {
  test('two matching neighbours plus the projectile pop', () {
    final r = shootAt({(0, 5): 'r', (0, 6): 'r'}, 1, 5);
    expect(r.removed.length, 3);
    expect(r.board.count(), 0);
  });
  test('a pair does not pop and the bubble attaches', () {
    final r = shootAt({(0, 5): 'r', (0, 6): 'b'}, 1, 5);
    expect(r.isSuccess, isFalse);
    expect(r.board.count(), 3);
    expect(r.board.at(1, 5)!.color, BubbleColor.red);
  });
  test('four and large clusters pop entirely; other colours stay', () {
    expect(shootAt({(0, 4): 'r', (0, 5): 'r', (0, 6): 'r', (0, 7): 'b'}, 1, 5).removed.length, 4);
    final row = shootAt({for (var c = 0; c < 11; c++) (0, c): 'r'}, 1, 5);
    expect(row.removed.length, 12);
  });
  test('two-colour bubble joins either colour', () {
    expect(shootAt({(0, 5): 'r/b', (0, 6): 'r'}, 1, 5).removed.length, 3);
    expect(shootAt({(0, 5): 'r/b', (0, 6): 'b'}, 1, 5, blue).removed.length, 3);
    expect(shootAt({(0, 5): 'g/b', (0, 6): 'r'}, 1, 5).isSuccess, isFalse);
  });
  test('a two-colour bubble does not bridge two different colours', () {
    expect(shootAt({(0, 5): 'r/b', (0, 4): 'b'}, 1, 5).isSuccess, isFalse);
  });
  test('rainbow on the board is a wildcard; rainbow shot pops every pair it touches', () {
    expect(shootAt({(0, 5): '*', (0, 6): 'r'}, 1, 5).removed.length, 3);
    final r = shootAt({(0, 4): 'b', (0, 5): 'b', (0, 6): 'g', (0, 7): 'g', (0, 0): 'y'}, 1, 5, const Projectile.rainbow());
    expect(r.removed.length, 5);
    expect(r.board.count(), 1);
    expect(shootAt({(0, 5): 'b', (0, 6): 'g'}, 1, 5, const Projectile.rainbow()).isSuccess, isFalse);
  });
  test('stone blocks matching and survives an adjacent pop', () {
    final r = shootAt({(0, 5): 'r', (0, 6): 'r', (0, 4): 'S'}, 1, 5);
    expect(r.removed.length, 3);
    expect(r.board.at(0, 4)!.type, BubbleType.stone);
  });
  test('glass shatters and ice thaws next to a pop', () {
    final r = shootAt({(0, 5): 'r', (0, 6): 'r', (0, 4): 'G', (0, 7): 'Fr'}, 1, 5);
    expect(r.removed.map((x) => x.reason), contains(RemovalReason.shattered));
    expect(r.board.at(0, 7), isA<Bubble>().having((b) => b.type, 'type', BubbleType.normal));
    expect(r.transformed.length, 1);
  });
  test('ice does not match before thawing', () {
    expect(shootAt({(0, 5): 'Fr', (0, 6): 'r'}, 1, 5).isSuccess, isFalse);
  });
  test('a direct hit opens a lock, and the freed bubble can match at once', () {
    final b = boardOf({(0, 5): 'Lr', (0, 6): 'r'});
    final r = ShotResolver.resolve(b, red, 0)!;
    expect(r.trajectory.hitIndex, 5);
    expect(r.removed.length, 3);
    final miss = ShotResolver.resolve(boardOf({(0, 5): 'Lb'}), red, 0)!;
    expect(miss.board.at(0, 5)!.type, BubbleType.normal);
  });
  test('bomb bubble detonates on impact and chains', () {
    final r = ShotResolver.resolve(boardOf({(0, 5): 'B', (0, 6): 'B', (0, 7): 'S', (0, 9): 'g'}), red, 0)!;
    expect(r.board.count(), 1);
    expect(r.board.at(0, 9), isNotNull);
  });
  test('bomb booster clears radius two, stone included', () {
    final r = shootAt({for (var c = 0; c < 11; c++) (0, c): c == 5 ? 'S' : 'g'}, 1, 5, const Projectile.bomb());
    expect(r.landing, Grid.index(1, 5));
    expect({for (final x in r.removed) x.index}, Grid.within(Grid.index(1, 5), 0, 2).where((i) => i < 11).toSet());
  });
  test('unsupported groups fall regardless of colour; supported ones stay', () {
    final r = shootAt({(0, 5): 'r', (0, 6): 'r', (1, 6): 'b', (2, 7): 'S', (0, 0): 'g', (1, 0): 'y'}, 1, 4);
    expect(r.removed.length, 3);
    expect(r.detached.length, 1);
    expect(r.detachedCount, 2);
    expect(r.board.count(), 2);
  });
  test('separate falling pieces are separate groups', () {
    expect(FloatingBubbleDetector.groups([Grid.index(3, 1), Grid.index(3, 2), Grid.index(5, 8)], 0).length, 2);
  });
}
