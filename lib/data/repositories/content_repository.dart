import 'dart:convert';
import '../../game_engine/boosters/booster.dart';
import '../../game_engine/models/level.dart';
import '../models/content.dart';

/// Parses the JSON content. [read] maps a path under `assets/data` to its text.
class ContentRepository {
  const ContentRepository(this.read);
  final Future<String> Function(String path) read;
  static const schema = 1;

  Future<Map<String, dynamic>> _json(String path) async => _parse(path, await read(path));

  static Map<String, dynamic> _parse(String path, String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j['schema'] != schema) throw FormatException('Unsupported schema in $path');
    return j;
  }

  static List<LevelDefinition> _levels(String file, String text) =>
      [for (final l in _parse(file, text)['levels'] as List) LevelDefinition.fromJson(l as Map<String, dynamic>)];

  Future<GameContent> load(Iterable<String> locales) async {
    final worldList = ((await _json('worlds/worlds.json'))['worlds'] as List).cast<Map<String, dynamic>>();
    final levels = await Future.wait([for (final w in worldList) read('levels/${w['file']}')]);
    final boosters = await _json('boosters/boosters.json');
    final missions = await _json('rewards/missions.json');
    List<Goal> goals(Object? list) => [for (final g in list! as List) Goal.fromJson(g as Map<String, dynamic>)];
    return GameContent(
      worlds: [
        for (final (i, w) in worldList.indexed)
          WorldDefinition(id: w['id'] as int, key: w['key'] as String, accent: int.parse('FF${(w['accent'] as String).substring(1)}', radix: 16), art: w['art'] as String?,
              recolor: (w['recolor'] as List?)?.map((v) => (v as num).toDouble()).toList(), levels: () => _levels(w['file'] as String, levels[i])),
      ],
      daily: _levels('daily.json', await read('levels/daily.json')),
      boosters: {
        for (final b in (boosters['boosters'] as List).cast<Map<String, dynamic>>())
          BoosterType.values.byName(b['id'] as String): BoosterInfo(BoosterType.values.byName(b['id'] as String), b['price'] as int, b['art'] as String),
      },
      continuePrice: boosters['continuePrice'] as int,
      achievements: goals((await _json('achievements/achievements.json'))['achievements']),
      dailyRewards: [for (final d in (await _json('rewards/daily_rewards.json'))['days'] as List) DailyReward.fromJson(d as Map<String, dynamic>)],
      missions: goals(missions['missions']),
      missionsPerDay: missions['perDay'] as int,
      strings: {for (final l in locales) l: (jsonDecode(await read('l10n/$l.json')) as Map).cast<String, String>()},
    );
  }
}
