import 'dart:math' as math;
import '../models/level.dart';
import '../rules/shot_resolver.dart';

class ScoreConfig {
  const ScoreConfig({
    this.pop = 10, this.popGrowth = 5, this.popGrowthCap = 30, this.drop = 20,
    this.comboStep = .1, this.comboCap = 2, this.shotLeft = 50, this.stageClear = 500,
  });
  final int pop, popGrowth, popGrowthCap, drop, shotLeft, stageClear;
  final double comboStep, comboCap;

  double multiplier(int combo) => combo <= 1 ? 1 : math.min(comboCap, 1 + comboStep * (combo - 1));
}

class ScoreBreakdown {
  const ScoreBreakdown({required this.pop, required this.drop, required this.special, required this.multiplier});
  final int pop, drop, special;
  final double multiplier;
  int get total => ((pop + drop + special) * multiplier).round();
}

abstract final class ScoreCalculator {
  static ScoreBreakdown forShot(ShotResult r, int combo, [ScoreConfig config = const ScoreConfig()]) {
    var pop = 0, special = 0;
    for (var i = 1; i <= r.removed.length; i++) {
      pop += config.pop + math.min(config.popGrowthCap, config.popGrowth * math.max(0, i - 3));
      special += r.removed[i - 1].bubble.behavior.scoreBonus;
    }
    for (final g in r.detached) {
      for (final d in g) {
        special += d.bubble.behavior.scoreBonus;
      }
    }
    return ScoreBreakdown(pop: pop, drop: r.detachedCount * config.drop, special: special, multiplier: config.multiplier(combo));
  }
}

abstract final class StarCalculator {
  static int stars({required bool completed, required int score, required int shotsLeft, required StarTargets targets}) {
    if (!completed) return 0;
    if (score >= targets.threeStars && shotsLeft >= targets.minShotsLeft) return 3;
    return score >= targets.twoStars ? 2 : 1;
  }
}
