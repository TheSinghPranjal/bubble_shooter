import 'dart:convert';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/application/shooter_notifier.dart';
import 'package:bubble_shooter/core/config/app_config.dart';
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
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
  test('event tiers and achievements pay once', () {
    save().finishShooter(won(1).copyWith(stats: const SessionStats(popped: 5000, dropped: 5000, bestCombo: 9)));
    final a = c.read(contentProvider).achievements.firstWhere((a) => a.id == 'streak_7'), before = data().coins;
    expect(save().claimAchievement(a), isTrue);
    expect(save().claimAchievement(a), isFalse);
    expect(data().coins, before + a.coins);
    final e = c.read(contentProvider).events.firstWhere((e) => e.metric == 'dropped');
    expect(save().claimTier(e, 0), isTrue);
    expect(save().claimTier(e, 0), isFalse);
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
