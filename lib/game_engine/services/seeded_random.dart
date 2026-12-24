/// Mulberry32. The whole state is one int, so it can be saved with a game.
class SeededRandom {
  SeededRandom(int seed) : state = seed & 0xFFFFFFFF;
  int state;

  static int _mul(int a, int b) {
    // 32-bit multiply without exceeding 53 bits, so web builds agree with native ones.
    final hi = ((a >>> 16) * b) & 0xFFFF;
    return ((hi << 16) + (a & 0xFFFF) * b) & 0xFFFFFFFF;
  }

  double nextDouble() {
    state = (state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = state;
    t = _mul(t ^ (t >>> 15), t | 1);
    t ^= (t + _mul(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF;
    return ((t ^ (t >>> 14)) & 0xFFFFFFFF) / 4294967296;
  }

  int nextInt(int max) => (nextDouble() * max).floor();
  bool chance(double p) => nextDouble() < p;
  T pick<T>(List<T> items) => items[nextInt(items.length)];

  /// Index chosen in proportion to [weights], or -1 if they are all zero.
  int weighted(List<double> weights) {
    final total = weights.fold(0.0, (a, b) => a + b);
    if (total <= 0) return -1;
    var x = nextDouble() * total;
    var last = -1;
    for (var i = 0; i < weights.length; i++) {
      if (weights[i] <= 0) continue;
      last = i;
      x -= weights[i];
      if (x < 0) return i;
    }
    return last;
  }

  void shuffle<T>(List<T> items) {
    for (var i = items.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final t = items[i];
      items[i] = items[j];
      items[j] = t;
    }
  }
}
