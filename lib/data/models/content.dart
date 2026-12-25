import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/level.dart';

class WorldDefinition {
  WorldDefinition({required this.id, required this.key, required this.accent, required List<LevelDefinition> Function() levels, String? art, this.recolor})
      : art = art ?? key, _load = levels;
  final int id, accent;

  /// [art] names the pictures; later worlds share those of the first sixteen.
  final String key, art;

  /// 3x3 colour matrix, row by row, laid over shared art. Null shows it as drawn.
  final List<double>? recolor;
  final List<LevelDefinition> Function() _load;

  /// Read on first use: a hundred worlds are too many to parse while the app starts.
  late final List<LevelDefinition> levels = _load();
  String levelId(int number) => 'world_${'$id'.padLeft(2, '0')}_level_${'$number'.padLeft(3, '0')}';
  String get background => 'assets/images/backgrounds/background_world_$art.webp';
  String get island => 'assets/images/worlds/island_$art.webp';
  String get medallion => 'assets/images/worlds/world_$art.webp';
}

class BoosterInfo {
  const BoosterInfo(this.type, this.price, this.art);
  final BoosterType type;
  final int price;
  final String art;
  String get image => 'assets/images/boosters/$art.png';
}

/// A goal measured by a named counter: used by achievements and missions.
class Goal {
  const Goal({required this.id, required this.metric, required this.target, required this.coins});
  factory Goal.fromJson(Map<String, dynamic> j) =>
      Goal(id: j['id'] as String, metric: j['metric'] as String, target: j['target'] as int, coins: j['coins'] as int);
  final String id, metric;
  final int target, coins;
}

class DailyReward {
  const DailyReward({this.coins = 0, this.booster, this.count = 0});
  factory DailyReward.fromJson(Map<String, dynamic> j) => DailyReward(
      coins: j['coins'] as int? ?? 0, booster: j['booster'] == null ? null : BoosterType.values.byName(j['booster'] as String), count: j['count'] as int? ?? 0);
  final int coins, count;
  final BoosterType? booster;
}

class GameContent {
  GameContent({
    required this.worlds, required this.daily, required this.boosters, required this.continuePrice, required this.achievements,
    required this.dailyRewards, required this.missions, required this.missionsPerDay, required this.strings,
  });

  final List<WorldDefinition> worlds;
  final List<LevelDefinition> daily;
  final Map<BoosterType, BoosterInfo> boosters;
  final int continuePrice, missionsPerDay;
  final List<Goal> achievements, missions;
  final List<DailyReward> dailyRewards;
  final Map<String, Map<String, String>> strings;

  static final _campaignId = RegExp(r'^world_(\d+)_level_(\d+)$');

  /// Finds a level by id, reading only its own world.
  LevelDefinition? level(String id) {
    final m = _campaignId.firstMatch(id);
    if (m == null) return daily.where((l) => l.id == id).firstOrNull;
    final world = int.parse(m[1]!), number = int.parse(m[2]!);
    if (world < 1 || world > worlds.length) return null;
    return worlds[world - 1].levels.where((l) => l.levelNumber == number).firstOrNull;
  }

  LevelDefinition dailyLevel(int day) => daily[day % daily.length];
  List<Goal> missionsFor(int day) => [for (var i = 0; i < missionsPerDay; i++) missions[(day * missionsPerDay + i) % missions.length]];

  /// The level after [l], or null at the end of the campaign.
  LevelDefinition? next(LevelDefinition l) {
    if (l.worldId == 0) return null;
    final levels = worlds[l.worldId - 1].levels;
    if (l.levelNumber < levels.length) return levels[l.levelNumber];
    return l.worldId < worlds.length ? worlds[l.worldId].levels.first : null;
  }
}
