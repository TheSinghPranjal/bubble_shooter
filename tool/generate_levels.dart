// Creates campaign worlds and the daily pool, keeping only levels the solver wins.
// Usage: dart run tool/generate_levels.dart <world 1-100 | daily> [...]
// Worlds 1-16 were made with an earlier engine. Leave them as they are: players have progress in them.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:bubble_shooter/core/config/app_config.dart';
import 'package:bubble_shooter/game_engine/boosters/booster.dart';
import 'package:bubble_shooter/game_engine/levels/board_factory.dart';
import 'package:bubble_shooter/game_engine/levels/level_solver.dart';
import 'package:bubble_shooter/game_engine/levels/level_validator.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:bubble_shooter/game_engine/models/level.dart';
import 'package:bubble_shooter/game_engine/services/seeded_random.dart';

void main(List<String> args) {
  for (final a in args) {
    final daily = a == 'daily';
    final world = daily ? 0 : int.parse(a);
    final levels = <LevelDefinition>[];
    final solutions = <String, List<double>>{};
    for (var n = 1; n <= (daily ? 31 : AppConfig.levelsPerWorld); n++) {
      final (level, solution) = _make(world, n);
      levels.add(level);
      solutions[level.id] = solution.angles;
    }
    final name = daily ? 'daily' : 'world_${'$world'.padLeft(2, '0')}';
    const pretty = JsonEncoder.withIndent(' ');
    File('assets/data/levels/$name.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(pretty.convert({'schema': 1, 'worldId': world, 'levels': [for (final l in levels) l.toJson()]}));
    File('tool/solutions/$name.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(solutions));
    stdout.writeln('$name: ${levels.length} solved, shots ${levels.map((l) => l.shots).join(',')}');
  }
}

(LevelDefinition, LevelSolution) _make(int world, int n) {
  final daily = world == 0;
  // Rises through the world, eases off at the start of the next one; every fifth level is a breather.
  // Levels 1-20 climb quickly; 21 onwards climb slowly from there, so a world ends just above the next one's start.
  // From world 17 the climb starts again a little easier, and every world is slightly harder than the last.
  final step = daily ? 90.0 + (n % 7) * 12 : (world - 1) * 14 + (n <= 20 ? n * .8 : 11 + (n - 20) * .35) - (n % 5 == 1 && n > 1 ? 5 : 0);
  final late = .56 + (world - 17) / 83 * .26 + n / AppConfig.levelsPerWorld * .18 - (n % 5 == 1 && n > 1 ? .07 : 0);
  final t = (world > 16 ? late : step / 226).clamp(0.0, 1.0);
  final rng = SeededRandom(world * 7919 + n * 104729 + 13);
  final id = daily ? 'daily_${'$n'.padLeft(2, '0')}' : 'world_${'$world'.padLeft(2, '0')}_level_${'$n'.padLeft(3, '0')}';
  final colorCount = daily ? 4 + n % 2 : (world == 1 ? (n <= 10 ? 3 : 4) : math.min(6, 4 + (t * 2.4).floor()));

  for (var attempt = 0; attempt < 60; attempt++) {
    final wheel = List.of(BubbleColor.values);
    rng.shuffle(wheel);
    final colors = wheel.sublist(0, colorCount);
    final pattern = BoardPattern.values[(world * 5 + n * 3 + attempt) % BoardPattern.values.length];
    final rows = (4 + t * 5.5 + rng.nextDouble()).floor().clamp(4, 10);
    final specials = _specials(daily ? 9 : world, n, rng);
    final board = BoardFactory.build(rng, pattern: pattern, rows: rows, palette: colors, clumping: .7 - t * .3, mirror: rng.chance(.4), specials: specials);
    if (board.count() < 22 || board.count() > 78) continue;
    if (specials.keys.any((k) => board.count((b) => b.type == k) != specials[k])) continue;
    LevelDefinition build(int shots, StarTargets stars) => LevelDefinition(
          id: id, worldId: world, levelNumber: n, mode: daily ? 'daily' : 'campaign', shots: shots, colors: colors, seed: world * 100003 + n * 977 + attempt,
          difficulty: t < .25 ? 'easy' : t < .6 ? 'normal' : 'hard', objective: _objective(n, board.count(), board.colorCounts, colors, specials, rng),
          starTargets: stars, board: board, allowedBoosters: _boosters(daily ? 9 : world, n), rewardCoins: daily ? 100 : 20 + math.min(world, 16) * 2 + (n == 20 || n == AppConfig.levelsPerWorld ? 50 : 0));
    // The objective is drawn once, so probe and final level agree.
    final probe = build(60, const StarTargets(twoStars: 0, threeStars: 0));
    final first = LevelSolver.solve(probe);
    if (first == null) continue;
    final used = first.angles.length;
    if (used < 4 || used > 42) continue;
    final shots = (used * (2.4 - t * .7)).ceil() + 4;
    final replayScore = first.end.score - (60 - shots) * 50;
    LevelDefinition withStars(double two, double three) => LevelDefinition(
        id: id, worldId: world, levelNumber: n, mode: probe.mode, shots: shots, colors: colors, seed: probe.seed, difficulty: probe.difficulty,
        objective: probe.objective, starTargets: StarTargets(twoStars: _round(replayScore * two), threeStars: _round(replayScore * three)),
        board: board, allowedBoosters: probe.allowedBoosters, rewardCoins: probe.rewardCoins);
    final level = withStars(.4, .65);
    final problems = LevelValidator.validate(level);
    if (problems.isNotEmpty) {
      stderr.writeln(problems.join('\n'));
      continue;
    }
    return (level, first);
  }
  throw StateError('No solvable layout for $id');
}

int _round(double v) => (v / 50).floor() * 50;

Map<BubbleType, int> _specials(int world, int n, SeededRandom rng) {
  // Each type is introduced by its own world, then returns in rotation.
  const intro = {
    2: BubbleType.twoColor, 3: BubbleType.stone, 4: BubbleType.glass, 5: BubbleType.rainbow, 6: BubbleType.bomb, 8: BubbleType.frozen, 10: BubbleType.locked,
  };
  if (world == 1) return const {};
  final own = intro[world];
  if (own != null && n <= 20) return n < 3 ? {own: 2} : {own: 2 + rng.nextInt(3) + n ~/ 8};
  if (own != null) {
    // The second half of an introducing world mixes its own type with one met earlier.
    final earlier = [for (final e in intro.entries) if (e.key < world) e.value];
    return {own: 3 + rng.nextInt(3), if (earlier.isNotEmpty && n.isEven) rng.pick(earlier): 2 + rng.nextInt(2)};
  }
  final known = [for (final e in intro.entries) if (e.key < world) e.value];
  rng.shuffle(known);
  return {for (final k in known.take(n % 5 == 1 ? 1 : world > 40 && n % 4 == 0 ? 3 : 2)) k: 2 + rng.nextInt(3)};
}

LevelObjective _objective(int n, int count, List<int> counts, List<BubbleColor> colors, Map<BubbleType, int> specials, SeededRandom rng) {
  final special = specials.keys.where((t) => t != BubbleType.normal && t != BubbleType.stone).firstOrNull;
  switch (n % 5) {
    case 2:
      return LevelObjective(ObjectiveType.popCount, target: (count * .8).round());
    case 3:
      final c = colors.reduce((a, b) => counts[a.index] >= counts[b.index] ? a : b);
      return LevelObjective(ObjectiveType.collectColor, color: c, target: math.max(6, counts[c.index]));
    case 4:
      if (specials.containsKey(BubbleType.stone)) return const LevelObjective(ObjectiveType.freeObstacles);
      if (special != null) return LevelObjective(ObjectiveType.clearSpecial, special: special, target: specials[special]!);
      return LevelObjective(ObjectiveType.dropCount, target: math.max(6, (count * .2).round()));
    case 0 when n % 10 == 5:
      return LevelObjective(ObjectiveType.dropCount, target: math.max(6, (count * .25).round()));
  }
  return const LevelObjective(ObjectiveType.clearBoard);
}

Set<BoosterType> _boosters(int world, int n) {
  final step = (world - 1) * 20 + n;
  final all = {if (step >= 4) BoosterType.bomb, if (step >= 6) BoosterType.fireball, if (step >= 8) BoosterType.extraShots, if (step >= 10) BoosterType.rainbow};
  // Limited-booster challenge levels later on.
  if (world >= 4 && n % 10 == 9) return {BoosterType.fireball};
  return all;
}
