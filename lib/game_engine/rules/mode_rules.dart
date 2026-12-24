import '../boosters/booster.dart';
import '../models/bubble.dart';

enum GameMode { campaign, daily, classic, arcade, colorRush }

enum Difficulty { easy, normal, hard }

/// Everything that differs between shooter modes.
class ModeRules {
  const ModeRules({
    required this.mode, required this.palette, this.shots, this.inventoryBoosters = const {}, this.chargedBoosters = const {},
    this.pressureShots, this.pressureMisses, this.endlessStages = false, this.twoColorChance = 0, this.allowSwap = true,
    this.fireballStreak = 7, this.bombDrop = 10, this.difficulty = Difficulty.normal,
  });

  final GameMode mode;
  final Difficulty difficulty;
  final List<BubbleColor> palette;

  /// Null means unlimited.
  final int? shots;
  final Set<BoosterType> inventoryBoosters, chargedBoosters;

  /// A new ceiling row after this many shots / misses.
  final int? pressureShots, pressureMisses;
  final bool endlessStages, allowSwap;
  final double twoColorChance;
  final int fireballStreak, bombDrop;

  Map<String, dynamic> toJson() => {
        'mode': mode.name, 'difficulty': difficulty.name, 'palette': [for (final c in palette) c.name], 'shots': shots,
        'inventory': [for (final b in inventoryBoosters) b.name], 'charged': [for (final b in chargedBoosters) b.name],
        'pressureShots': pressureShots, 'pressureMisses': pressureMisses, 'endless': endlessStages, 'swap': allowSwap,
        'twoColor': twoColorChance, 'fireballStreak': fireballStreak, 'bombDrop': bombDrop,
      };
  factory ModeRules.fromJson(Map<String, dynamic> j) => ModeRules(
        mode: GameMode.values.byName(j['mode'] as String), difficulty: Difficulty.values.byName(j['difficulty'] as String),
        palette: [for (final c in j['palette'] as List) BubbleColor.values.byName(c as String)], shots: j['shots'] as int?,
        inventoryBoosters: {for (final b in j['inventory'] as List) BoosterType.values.byName(b as String)},
        chargedBoosters: {for (final b in j['charged'] as List) BoosterType.values.byName(b as String)},
        pressureShots: j['pressureShots'] as int?, pressureMisses: j['pressureMisses'] as int?,
        endlessStages: j['endless'] as bool, allowSwap: j['swap'] as bool, twoColorChance: (j['twoColor'] as num).toDouble(),
        fireballStreak: j['fireballStreak'] as int, bombDrop: j['bombDrop'] as int,
      );
}
