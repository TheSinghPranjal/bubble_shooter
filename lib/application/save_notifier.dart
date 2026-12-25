import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config/app_config.dart';
import '../data/models/content.dart';
import '../data/models/game_save.dart';
import '../game_engine/boosters/booster.dart';
import '../game_engine/color_rush/color_rush_engine.dart';
import '../game_engine/models/level.dart';
import '../game_engine/modes/shooter_engine.dart';
import '../game_engine/modes/shooter_state.dart';
import '../game_engine/rules/mode_rules.dart';
import '../game_engine/scoring/scoring.dart';
import 'providers.dart';

/// What a finished run earned, for the result screens.
class RunResult {
  const RunResult({required this.score, required this.best, required this.isNewBest, required this.coins, this.stars = 0, this.unlockedWorld});
  final int score, best, coins, stars;
  final bool isNewBest;

  /// Set when this result opened a new world.
  final int? unlockedWorld;
}

/// The single writer of [GameSave]. Each method is one atomic change and one write.
class SaveNotifier extends Notifier<GameSave> {
  @override
  GameSave build() => ref.watch(bootProvider).requireValue.repository.load();

  GameContent get _content => ref.read(contentProvider);
  void _set(GameSave s) {
    state = s;
    ref.read(bootProvider).requireValue.repository.save(s);
  }

  /// Local calendar day number, unaffected by daylight saving.
  int get today {
    final n = ref.read(clockProvider)();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/ 86400000;
  }

  void updateSettings(GameSettings Function(GameSettings s) change) => _set(state.copyWith(settings: change(state.settings)));
  void finishOnboarding() => _set(state.copyWith(onboarded: true));
  void finishTutorial() => _set(state.copyWith(tutorialDone: true));

  // ---- Campaign progress ----
  /// A world already played in stays open, so adding levels to earlier worlds never locks a player out.
  bool isWorldUnlocked(int world) =>
      world == 1 || _done(world - 1, AppConfig.levelsPerWorld) || Iterable<int>.generate(AppConfig.levelsPerWorld, (i) => i + 1).any((n) => _done(world, n));

  /// Asks by id, so no world's levels are read just to look at progress.
  bool _done(int world, int number) => state.levels.containsKey(_content.worlds[world - 1].levelId(number));
  bool isLevelUnlocked(LevelDefinition l) =>
      isWorldUnlocked(l.worldId) && (l.levelNumber == 1 || _done(l.worldId, l.levelNumber - 1));

  /// First unlocked level not completed yet, or the last one.
  LevelDefinition get currentLevel {
    for (final w in _content.worlds) {
      for (var n = 1; n <= AppConfig.levelsPerWorld; n++) {
        if (!_done(w.id, n)) return w.levels[n - 1];
      }
    }
    return _content.worlds.last.levels.last;
  }

  // ---- Active game ----
  /// Stores the game after a shot. A booster taken from the inventory is paid for in the same write.
  void storeSession(ShooterState s, {BoosterType? spend}) {
    var boosters = state.boosters;
    if (spend != null) boosters = {...boosters, spend: math.max(0, (boosters[spend] ?? 0) - 1)};
    _set(state.copyWith(session: s.toJson(), boosters: boosters));
  }

  /// The stored game, or null. A game that cannot be read is dropped.
  ShooterState? restoreSession() {
    final j = state.session;
    if (j == null) return null;
    try {
      final s = ShooterEngine.settle(ShooterState.fromJson(j));
      if (s.levelId != null && _content.level(s.levelId!) == null) throw const FormatException('Unknown level');
      return s;
    } catch (_) {
      _set(state.copyWith(clearSession: true));
      return null;
    }
  }

  /// Ends the stored game before another replaces it. An unfinished Classic or Arcade score still counts, and so does
  /// a level that was won but closed before its result was shown.
  void closeStoredSession() {
    final s = restoreSession();
    if (s == null) return;
    s.levelId == null || s.status == SessionStatus.won ? finishShooter(s) : discardSession();
  }

  void discardSession() => _set(state.copyWith(clearSession: true));

  /// Closes a shooter run: records, rewards and removal of the stored game happen together, so it cannot pay twice.
  RunResult finishShooter(ShooterState s) {
    final won = s.status == SessionStatus.won, st = s.stats;
    final level = s.levelId == null ? null : _content.level(s.levelId!);
    final key = s.rules.mode.name;
    var coins = 0, stars = 0, newStars = 0;
    var levels = state.levels;
    final oldBest = level?.worldId == 0 || level == null ? state.best(key) : levels[level.id]?.best ?? 0;
    var firstClear = false;
    // Yesterday's board won after midnight counts for yesterday, leaving today's still to play.
    final challenge = level?.worldId == 0 && level!.id != _content.dailyLevel(today).id ? today - 1 : today;

    if (level != null && won) {
      stars = StarCalculator.stars(completed: true, score: s.score, shotsLeft: s.shotsLeft ?? 0, targets: level.starTargets);
      if (level.worldId == 0) {
        if (state.challengeDay < challenge) {
          coins = level.rewardCoins;
          newStars = stars;
        }
      } else {
        final old = levels[level.id];
        firstClear = old == null;
        newStars = math.max(0, stars - (old?.stars ?? 0));
        coins = (firstClear ? level.rewardCoins : 5) + newStars * 10;
        levels = {...levels, level.id: LevelProgress(math.max(stars, old?.stars ?? 0), math.max(s.score, old?.best ?? 0))};
      }
    } else if (level == null) {
      coins = math.min(150, s.score ~/ 200);
    }
    final gains = {
      'popped': st.popped, 'dropped': st.dropped, if (won && level != null) 'levels_won': 1, 'stars_won': newStars, if (level == null) 'arcade_games': 1,
    };
    _record(
      gains: gains,
      lifetime: {'shots': st.shots, 'fireballs': st.fireballsUsed, 'bomb_charges': st.bombCharges, 'games': 1},
      records: {'best_combo': st.bestCombo, 'biggest_drop': st.biggestDrop, 'best_score': s.score},
      coins: coins,
      levels: levels,
      board: level == null || (won && level.worldId == 0) ? (key, s.score) : null,
      challengeDone: won && level?.worldId == 0 ? challenge : null,
    );
    final unlocked = firstClear && level!.levelNumber == AppConfig.levelsPerWorld && level.worldId < _content.worlds.length ? level.worldId + 1 : null;
    return RunResult(score: s.score, best: math.max(oldBest, s.score), isNewBest: s.score > oldBest && (won || level == null), coins: coins, stars: stars, unlockedWorld: unlocked);
  }

  RunResult finishColorRush(ColorRushEngine e) {
    final key = GameMode.colorRush.name, old = state.best(key), coins = math.min(150, e.score ~/ 60);
    _record(
      gains: {'rush_correct': e.correct, 'arcade_games': 1}, lifetime: {'games': 1},
      records: {'rush_combo': e.bestCombo, 'best_score': e.score}, coins: coins, board: (key, e.score), keepSession: true,
    );
    return RunResult(score: e.score, best: math.max(old, e.score), isNewBest: e.score > old, coins: coins);
  }

  void _record({
    required Map<String, int> gains, required Map<String, int> lifetime, required Map<String, int> records, required int coins,
    Map<String, LevelProgress>? levels, (String, int)? board, int? challengeDone, bool keepSession = false,
  }) {
    final stats = {...state.stats};
    for (final e in [...gains.entries, ...lifetime.entries]) {
      stats[e.key] = (stats[e.key] ?? 0) + e.value;
    }
    records.forEach((k, v) => stats[k] = math.max(stats[k] ?? 0, v));
    var boards = state.boards;
    if (board != null && board.$2 > 0) {
      final list = [...?boards[board.$1], LeaderboardEntry(board.$2, today)]..sort((a, b) => b.score.compareTo(a.score));
      boards = {...boards, board.$1: list.take(10).toList()};
    }
    _set(state.copyWith(
      coins: state.coins + coins, stats: stats, boards: boards, levels: levels, clearSession: !keepSession,
      challengeDay: challengeDone == null ? null : math.max(state.challengeDay, challengeDone),
      missions: missions.add(gains),
    ));
  }

  // ---- Shop ----
  bool buyBooster(BoosterType t) {
    final price = _content.boosters[t]!.price;
    if (state.coins < price) return false;
    _set(state.copyWith(coins: state.coins - price, boosters: {...state.boosters, t: (state.boosters[t] ?? 0) + 1}));
    return true;
  }

  /// Pays for extra shots and stores the revived game together.
  bool buyContinue(ShooterState revived) {
    if (state.coins < _content.continuePrice) return false;
    _set(state.copyWith(coins: state.coins - _content.continuePrice, session: revived.toJson()));
    return true;
  }

  // ---- Daily reward ----
  /// False if already claimed today, or if the clock was moved back before the last claim.
  bool get canClaimDaily => today > state.dailyDay;

  /// Streak the next claim would reach. Missing a day starts again.
  int get nextStreak => today == state.dailyDay + 1 ? state.dailyStreak + 1 : 1;
  int dailyIndex(int streak) => (streak - 1) % _content.dailyRewards.length;

  DailyReward? claimDaily() {
    if (!canClaimDaily) return null;
    final streak = nextStreak, r = _content.dailyRewards[dailyIndex(streak)];
    _set(state.copyWith(
      dailyDay: today, dailyStreak: streak, coins: state.coins + r.coins,
      boosters: r.booster == null ? null : {...state.boosters, r.booster!: (state.boosters[r.booster!] ?? 0) + r.count},
    ));
    return r;
  }

  bool get challengeAvailable => today > state.challengeDay;

  // ---- Goals ----
  PeriodProgress get missions => state.missions.forPeriod(today);

  int metric(String name) => switch (name) {
        'levels' => state.levels.length,
        'three_stars' => state.levels.values.where((l) => l.stars == 3).length,
        'worlds' => _content.worlds.where((w) => Iterable<int>.generate(AppConfig.levelsPerWorld, (i) => i + 1).every((n) => _done(w.id, n))).length,
        _ => state.stats[name] ?? 0,
      };

  bool canClaimAchievement(Goal g) => !state.achievements.contains(g.id) && metric(g.metric) >= g.target;
  bool claimAchievement(Goal g) {
    if (!canClaimAchievement(g)) return false;
    _set(state.copyWith(achievements: {...state.achievements, g.id}, coins: state.coins + g.coins));
    return true;
  }

  bool canClaimMission(Goal g) => !missions.claimed.contains(g.id) && (missions.counters[g.metric] ?? 0) >= g.target;
  bool claimMission(Goal g) {
    if (!canClaimMission(g)) return false;
    _set(state.copyWith(missions: missions.claim(g.id), coins: state.coins + g.coins));
    return true;
  }
}
