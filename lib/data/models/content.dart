import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/level.dart';

class WorldDefinition {
  const WorldDefinition({required this.id, required this.key, required this.accent, required this.levels});
  final int id, accent;
  final String key;
  final List<LevelDefinition> levels;
  String get background => 'assets/images/backgrounds/background_world_$key.webp';
  String get medallion => 'assets/images/worlds/world_$key.webp';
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

class GameEvent {
  const GameEvent({required this.id, required this.metric, required this.tiers});
  final String id, metric;
  final List<({int target, int coins})> tiers;
}

class GameContent {
  GameContent({
    required this.worlds, required this.daily, required this.boosters, required this.continuePrice, required this.achievements,
    required this.dailyRewards, required this.missions, required this.missionsPerDay, required this.events, required this.strings,
  }) : _byId = {for (final w in worlds) for (final l in w.levels) l.id: l, for (final l in daily) l.id: l};

  final List<WorldDefinition> worlds;
  final List<LevelDefinition> daily;
  final Map<BoosterType, BoosterInfo> boosters;
  final int continuePrice, missionsPerDay;
  final List<Goal> achievements, missions;
  final List<DailyReward> dailyRewards;
  final List<GameEvent> events;
  final Map<String, Map<String, String>> strings;
  final Map<String, LevelDefinition> _byId;

  LevelDefinition? level(String id) => _byId[id];
  LevelDefinition dailyLevel(int day) => daily[day % daily.length];
  GameEvent eventFor(int week) => events[week % events.length];
  List<Goal> missionsFor(int day) => [for (var i = 0; i < missionsPerDay; i++) missions[(day * missionsPerDay + i) % missions.length]];

  /// The level after [l], or null at the end of the campaign.
  LevelDefinition? next(LevelDefinition l) {
    if (l.worldId == 0) return null;
    final levels = worlds[l.worldId - 1].levels;
    if (l.levelNumber < levels.length) return levels[l.levelNumber];
    return l.worldId < worlds.length ? worlds[l.worldId].levels.first : null;
  }
}
