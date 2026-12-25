import 'dart:convert';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/application/shooter_notifier.dart';
import 'package:bubble_shooter/core/config/app_config.dart';
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
import 'package:bubble_shooter/game_engine/board/bubble_board.dart';
import 'package:bubble_shooter/game_engine/boosters/booster.dart';
import 'package:bubble_shooter/game_engine/color_rush/color_rush_engine.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_engine.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'harness.dart';

void main() {
  late MemorySaveStore store;
  late TestClock clock;
  late ProviderContainer c;
  SaveNotifier save() => c.read(saveProvider.notifier);
  GameSave data() => c.read(saveProvider);
  Future<void> open() async {
    c = containerWith(store, clock);
    await c.read(bootProvider.future);
  }

  setUp(() async {
    store = MemorySaveStore();
    clock = TestClock();
    await open();
  });
  tearDown(() => c.dispose());

  ShooterState won(int n, {int score = 5000}) =>
      ShooterEngine.startLevel(c.read(contentProvider).worlds[(n - 1) ~/ AppConfig.levelsPerWorld].levels[(n - 1) % AppConfig.levelsPerWorld]).copyWith(status: SessionStatus.won, score: score);

  group('repository', () {
    test('new players get defaults; saves round trip', () async {
      final r = SaveRepository(store);
      expect(r.load().coins, 200);
      await r.save(const GameSave(coins: 7, levels: {'a': LevelProgress(2, 90)}));
      expect(r.load().coins, 7);
      expect(r.load().levels['a']!.best, 90);
    });
    test('a corrupt primary falls back to the backup and is kept', () async {
      final r = SaveRepository(store);
      await r.save(const GameSave(coins: 1));
      await r.save(const GameSave(coins: 2));
      store.data['primary'] = store.data['primary']!.replaceFirst(r'\"coins\":2', r'\"coins\":9');
      expect(r.load().coins, 1);
      expect(store.data['rejected_primary'], isNotNull);
      await r.save(const GameSave(coins: 3));
      expect(r.load().coins, 3);
      store.data['primary'] = 'junk';
      expect(r.load().coins, 1, reason: 'a corrupt primary must never overwrite the good backup');
    });
    test('both copies unreadable gives a new player, not a crash', () {
      store.data.addAll({'primary': '{', 'backup': '[]'});
      expect(SaveRepository(store).load().coins, 200);
    });
    test('impossible values are rejected', () async {
      await SaveRepository(store).save(const GameSave(coins: -5));
      expect(SaveRepository(store).load().coins, 200);
    });
    test('a save made while weekly events existed still loads', () {
      final old = {...const GameSave(coins: 77).toJson(), 'event': {'period': 3, 'counters': {'popped': 5}, 'claimed': ['pop_festival_0']}};
      expect(GameSave.fromJson(jsonDecode(jsonEncode(old)) as Map<String, dynamic>).coins, 77);
    });
    test('older versions migrate step by step', () async {
      await SaveRepository(store).save(const GameSave(coins: 10));
      final v3 = SaveRepository(store, version: 3, migrations: {1: (d) => {...d, 'coins': (d['coins'] as int) + 1}, 2: (d) => {...d, 'coins': (d['coins'] as int) * 2}});
      expect(v3.load().coins, 22);
    });
    test('a save from a newer app is kept aside', () async {
      await SaveRepository(store, version: 2).save(const GameSave(coins: 50));
      expect(SaveRepository(store).load().coins, 200);
      expect(jsonDecode(store.data['rejected_primary']!)['v'], 2);
    });
  });

  group('campaign', () {
    test('winning unlocks the next level, pays once per star and persists', () async {
      final levels = c.read(contentProvider).worlds.first.levels;
      expect(save().isLevelUnlocked(levels[1]), isFalse);
      final first = save().finishShooter(won(1, score: 0));
      expect([first.stars, first.coins], [1, levels[0].rewardCoins + 10]);
      expect(save().isLevelUnlocked(levels[1]), isTrue);
      final better = save().finishShooter(won(1, score: 99999));
      expect([better.stars, better.coins], [3, 5 + 20]);
      final worse = save().finishShooter(won(1, score: 0));
      expect(worse.coins, 5);
      expect([data().levels[levels[0].id]!.stars, data().levels[levels[0].id]!.best], [3, 99999]);
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      await open();
      expect(data().levels[levels[0].id]!.stars, 3);
      expect(save().currentLevel.id, levels[1].id);
    });
    test('failing pays nothing and unlocks nothing', () {
      final s = won(1).copyWith(status: SessionStatus.outOfShots);
      expect(save().finishShooter(s).coins, 0);
      expect(data().levels, isEmpty);
    });
    test('the last level of a world opens the next world', () {
      for (var n = 1; n < 50; n++) {
        expect(save().finishShooter(won(n)).unlockedWorld, isNull);
      }
      expect(save().isWorldUnlocked(2), isFalse);
      expect(save().finishShooter(won(50)).unlockedWorld, 2);
      expect(save().isWorldUnlocked(2), isTrue);
      expect(save().metric('worlds'), 1);
      expect(save().finishShooter(won(50)).unlockedWorld, isNull);
    });
    test('a player who has finished everything: totals, last world, and saving stay right and quick', () {
      final content = c.read(contentProvider);
      c.dispose();
      final all = {for (final w in content.worlds) for (var n = 1; n <= 50; n++) w.levelId(n): const LevelProgress(3, 98765)};
      final text = jsonEncode(GameSave(levels: {...all}..remove('world_100_level_050')).toJson());
      final clock = Stopwatch()..start();
      final back = GameSave.fromJson(jsonDecode(jsonEncode(jsonDecode(text))) as Map<String, dynamic>);
      SaveRepository.checksum(text);
      expect(clock.elapsedMilliseconds, lessThan(400));
      expect([back.levels.length, back.totalStars, back.starsIn(10), back.starsIn(100)], [4999, 14997, 150, 147]);
    });
    test('the hundredth world opens after the ninety-ninth and ends the campaign', () async {
      c.dispose();
      final ids = [for (var w = 1; w <= 99; w++) for (var n = 1; n <= 50; n++) 'world_${'$w'.padLeft(2, '0')}_level_${'$n'.padLeft(3, '0')}'];
      await SaveRepository(store).save(GameSave(levels: {for (final id in ids.take(ids.length - 1)) id: const LevelProgress(1, 1)}));
      await open();
      final content = c.read(contentProvider);
      ShooterState win(String id) => ShooterEngine.startLevel(content.level(id)!).copyWith(status: SessionStatus.won, score: 1);
      expect([save().isWorldUnlocked(100), save().currentLevel.id], [false, 'world_99_level_050']);
      expect(save().finishShooter(win('world_99_level_050')).unlockedWorld, 100);
      expect([save().isWorldUnlocked(100), save().currentLevel.id, save().metric('worlds')], [true, 'world_100_level_001', 99]);
      for (var n = 1; n <= 50; n++) {
        expect(save().finishShooter(win(content.worlds.last.levelId(n))).unlockedWorld, isNull);
      }
      expect([save().metric('worlds'), save().metric('levels'), save().currentLevel.id], [100, 5000, 'world_100_level_050']);
    });
    test('a world already played in stays open when an earlier one gains levels', () {
      final content = c.read(contentProvider), second = content.worlds[1].levels;
      final s = won(1);
      save().finishShooter(ShooterEngine.startLevel(second.first).copyWith(status: SessionStatus.won, score: s.score));
      expect(save().isWorldUnlocked(2), isTrue);
      expect(save().isLevelUnlocked(second[1]), isTrue);
      expect(save().isWorldUnlocked(3), isFalse);
    });
  });

  group('session', () {
    test('locked and unknown levels cannot start', () {
      final sub = c.listen(shooterProvider, (_, _) {});
      final g = c.read(shooterProvider.notifier);
      expect(g.start(const PlayRequest.level('world_05_level_001')), isFalse);
      expect(g.start(const PlayRequest.level('nope')), isFalse);
      expect(g.start(const PlayRequest.level('world_01_level_001')), isTrue);
      sub.close();
    });
    test('a game resumes after a restart, and a broken one is dropped', () async {
      var sub = c.listen(shooterProvider, (_, _) {});
      c.read(shooterProvider.notifier).start(const PlayRequest.arcade());
      c.read(shooterProvider.notifier).shoot(.2);
      final before = jsonEncode(c.read(shooterProvider)!.toJson());
      sub.close();
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      await open();
      sub = c.listen(shooterProvider, (_, _) {});
      expect(c.read(shooterProvider.notifier).start(const PlayRequest.resume()), isTrue);
      expect(jsonEncode(c.read(shooterProvider)!.toJson()), before);
      SaveRepository(store).save(GameSave(session: const {'bad': 1}));
      await Future<void>.delayed(Duration.zero);
      sub.close();
      c.dispose();
      await open();
      sub = c.listen(shooterProvider, (_, _) {});
      expect(c.read(shooterProvider.notifier).start(const PlayRequest.resume()), isFalse);
      expect(data().session, isNull);
      sub.close();
    });
    test('a stored level stuck on an empty board resumes as a win', () {
      final sub = c.listen(shooterProvider, (_, _) {});
      final level = c.read(contentProvider).level('world_01_level_004')!;
      save().storeSession(ShooterEngine.startLevel(level).copyWith(board: BubbleBoard.empty(), score: 1090, shotsLeft: 11));
      expect(c.read(shooterProvider.notifier).start(const PlayRequest.resume()), isTrue);
      expect(c.read(shooterProvider)!.status, SessionStatus.won);
      expect(c.read(shooterProvider)!.score, 1090 + 11 * 50);
      sub.close();
    });
    test('starting another game keeps a stored level that was already won', () {
      final sub = c.listen(shooterProvider, (_, _) {});
      final level = c.read(contentProvider).level('world_01_level_004')!;
      save().storeSession(ShooterEngine.startLevel(level).copyWith(board: BubbleBoard.empty(), score: 1090, shotsLeft: 11));
      save().closeStoredSession();
      expect(data().levels[level.id]!.best, 1090 + 11 * 50);
      expect(data().session, isNull);
      sub.close();
    });
    test('starting another game banks an unfinished arcade score once', () {
      final sub = c.listen(shooterProvider, (_, _) {});
      save().storeSession(ShooterEngine.startArcade(3).copyWith(score: 4000));
      final g = c.read(shooterProvider.notifier)..start(const PlayRequest.level('world_01_level_001'));
      expect(data().boards['arcade'], isNull, reason: 'only opening a level keeps the stored game');
      g.shoot(0);
      expect(data().best('arcade'), 4000);
      g.shoot(.1);
      expect(data().boards['arcade']!.length, 1);
      expect(data().session!['levelId'], 'world_01_level_001');
      sub.close();
    });
    test('an inventory booster is spent on firing; extra shots cost only when chosen', () {
      final sub = c.listen(shooterProvider, (_, _) {});
      for (var n = 1; n < 10; n++) {
        save().finishShooter(won(n));
      }
      final g = c.read(shooterProvider.notifier)..start(const PlayRequest.level('world_01_level_010'));
      expect(data().boosters[BoosterType.bomb], 2);
      g.shoot(0, booster: BoosterType.bomb);
      expect(data().boosters[BoosterType.bomb], 1);
      final shots = c.read(shooterProvider)!.shotsLeft!;
      expect(g.buyExtraShots(), isFalse, reason: 'only offered when out of shots');
      expect(g.useExtraShots(), isTrue);
      expect(c.read(shooterProvider)!.shotsLeft, shots + 5);
      expect(data().boosters[BoosterType.extraShots], 1);
      sub.close();
    });
  });

  group('daily reward', () {
    test('claims once a day, grows a streak, resets after a gap', () {
      expect(save().claimDaily()!.coins, 50);
      expect(save().claimDaily(), isNull);
      clock.now = clock.now.add(const Duration(days: 1));
      expect(save().claimDaily()!.coins, 75);
      expect(data().dailyStreak, 2);
      clock.now = clock.now.add(const Duration(days: 3));
      save().claimDaily();
      expect(data().dailyStreak, 1);
    });
    test('moving the clock back gives nothing and breaks nothing', () {
      save().claimDaily();
      final coins = data().coins;
      clock.now = clock.now.subtract(const Duration(days: 5));
      expect(save().claimDaily(), isNull);
      expect(data().coins, coins);
      clock.now = clock.now.add(const Duration(days: 6));
      expect(save().claimDaily(), isNotNull);
      expect(data().dailyStreak, 2);
    });
  });

  test('missions count today only and pay once', () {
    final s = won(1).copyWith(stats: const SessionStats(popped: 5000, dropped: 5000));
    save().finishShooter(s);
    final m = c.read(contentProvider).missions.firstWhere((m) => m.metric == 'popped');
    expect(save().claimMission(m), isTrue);
    expect(save().claimMission(m), isFalse);
    clock.now = clock.now.add(const Duration(days: 1));
    expect(save().missions.counters, isEmpty);
    expect(save().canClaimMission(m), isFalse);
  });
  test('only new stars count towards star goals', () {
    int counted() => save().missions.counters['stars_won'] ?? 0;
    save().finishShooter(won(1, score: 0));
    expect(counted(), 1);
    save().finishShooter(won(1, score: 99999));
    expect(counted(), 3);
    save().finishShooter(won(1, score: 99999));
    expect(counted(), 3, reason: 'replaying a three-star level earns nothing new');
    expect([data().totalStars, data().stats['stars_won']], [3, 3]);
  });
  test('the daily challenge pays once a day, and a win after midnight counts for its own day', () {
    ShooterState daily(int day) => ShooterEngine.startLevel(c.read(contentProvider).dailyLevel(day)).copyWith(status: SessionStatus.won, score: 99999);
    final first = save().today;
    expect(save().finishShooter(daily(first)).coins, 100);
    expect(save().finishShooter(daily(first)).coins, 0);
    expect(save().missions.counters['stars_won'], 3);
    clock.now = clock.now.add(const Duration(days: 2));
    expect(save().finishShooter(daily(first + 1)).coins, 100, reason: 'started before midnight');
    expect(save().finishShooter(daily(first + 1)).coins, 0);
    expect(save().challengeAvailable, isTrue);
    expect(save().finishShooter(daily(first + 2)).coins, 100);
    expect(save().challengeAvailable, isFalse);
    expect(data().totalStars, 0, reason: 'the star total is for campaign levels');
  });
  test('achievements pay once', () {
    save().finishShooter(won(1).copyWith(stats: const SessionStats(popped: 5000, dropped: 5000, bestCombo: 9)));
    final a = c.read(contentProvider).achievements.firstWhere((a) => a.id == 'streak_7'), before = data().coins;
    expect(save().claimAchievement(a), isTrue);
    expect(save().claimAchievement(a), isFalse);
    expect(data().coins, before + a.coins);
  });
  test('the shop never overdraws', () {
    expect(save().buyBooster(BoosterType.fireball), isTrue);
    expect(data().coins, 50);
    expect(save().buyBooster(BoosterType.fireball), isFalse);
    expect(data().coins, 50);
  });
  test('Color Rush records a ranked score without touching a saved shooter game', () {
    save().storeSession(ShooterEngine.startArcade(1));
    final r = save().finishColorRush(ColorRushEngine(1)..score = 900..bestCombo = 12);
    expect([r.isNewBest, r.coins, data().best('colorRush')], [true, 15, 900]);
    expect(data().session, isNotNull);
    for (var i = 0; i < 15; i++) {
      save().finishColorRush(ColorRushEngine(1)..score = 100 * i);
    }
    expect(data().boards['colorRush']!.length, 10);
    expect(data().best('colorRush'), 1400);
  });
}
