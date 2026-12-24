import 'dart:math' as math;
import '../board/bubble_board.dart';
import '../models/bubble.dart';
import 'seeded_random.dart';

/// Current and next bubble. Draws are fair (weighted by what is on the board) and reproducible.
class BubbleQueue {
  const BubbleQueue({required this.current, required this.next, required this.rngState});

  factory BubbleQueue.start(int seed, BubbleBoard board, List<BubbleColor> palette, {double twoColorChance = 0}) {
    final rng = SeededRandom(seed);
    final first = _draw(rng, board, palette, const [], twoColorChance);
    final second = _draw(rng, board, palette, [first], twoColorChance);
    return BubbleQueue(current: first, next: second, rngState: rng.state);
  }

  final Bubble current, next;
  final int rngState;

  BubbleQueue advance(BubbleBoard board, List<BubbleColor> palette, {double twoColorChance = 0}) {
    final rng = SeededRandom(rngState);
    final following = _draw(rng, board, palette, [current, next], twoColorChance);
    return BubbleQueue(current: next, next: following, rngState: rng.state).refreshed(board, palette);
  }

  /// Re-rolls bubbles whose colour has left the board.
  BubbleQueue refreshed(BubbleBoard board, List<BubbleColor> palette) {
    final counts = board.colorCounts;
    if (counts.every((c) => c == 0)) return this;
    bool dead(Bubble b) => ![for (final c in BubbleColor.values) if (b.matchMask & c.bit != 0) counts[c.index]].any((n) => n > 0);
    if (!dead(current) && !dead(next)) return this;
    final rng = SeededRandom(rngState);
    final c = dead(current) ? _draw(rng, board, palette, const [], 0) : current;
    final n = dead(next) ? _draw(rng, board, palette, [c], 0) : next;
    return BubbleQueue(current: c, next: n, rngState: rng.state);
  }

  BubbleQueue swapped() => BubbleQueue(current: next, next: current, rngState: rngState);

  static Bubble _draw(SeededRandom rng, BubbleBoard board, List<BubbleColor> palette, List<Bubble> recent, double twoColorChance) {
    final counts = board.colorCounts;
    final weights = [for (final n in counts) math.sqrt(n)];
    if (weights.every((w) => w == 0)) {
      for (final c in palette) {
        weights[c.index] = 1;
      }
    }
    final alive = weights.where((w) => w > 0).length;
    // Never a third identical bubble in a row while there is a choice.
    if (alive > 1 && recent.length == 2 && recent[0].color == recent[1].color && recent[0].color != null) {
      weights[recent[0].color!.index] = 0;
    }
    final a = BubbleColor.values[rng.weighted(weights)];
    if (alive > 1 && twoColorChance > 0 && rng.chance(twoColorChance)) {
      weights[a.index] = 0;
      final b = rng.weighted(weights);
      if (b >= 0) return Bubble(BubbleType.twoColor, color: a, secondColor: BubbleColor.values[b]);
    }
    return Bubble.normal(a);
  }

  Map<String, dynamic> toJson() => {'current': current.token, 'next': next.token, 'rng': rngState};
  factory BubbleQueue.fromJson(Map<String, dynamic> j) => BubbleQueue(
      current: Bubble.fromToken(j['current'] as String), next: Bubble.fromToken(j['next'] as String), rngState: j['rng'] as int);
}
