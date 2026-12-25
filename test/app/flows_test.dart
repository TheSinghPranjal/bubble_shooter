import 'package:bubble_shooter/app/app_router.dart';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/application/shooter_notifier.dart';
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/features/gameplay/board_view.dart';
import 'package:bubble_shooter/game_engine/models/level.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_state.dart';
import 'package:bubble_shooter/shared/theme/theme.dart';
import 'package:bubble_shooter/shared/widgets/components.dart';
import 'package:flutter/widgets.dart';
import 'package:bubble_shooter/game_engine/rules/mode_rules.dart';
import 'package:bubble_shooter/game_engine/boosters/booster.dart';
import 'package:bubble_shooter/features/settings/settings_screen.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
import 'package:bubble_shooter/features/gameplay/result_dialogs.dart';
import '../engine/helpers.dart';
import 'playthrough.dart';
import 'screen_support.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('first run: welcome, tutorial level, aim, shoot, pause, quit, continue', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave());
    await shot(tester, 'flow_1_welcome');
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text("Let's play!"));
    await settle(tester);
    expect(find.text('Drag to aim, then let go to shoot'), findsOneWidget);
    final box = tester.getRect(find.byType(BoardView)), v = BoardViewport(box.size);
    final g = await tester.startGesture(box.topLeft + v.offset + Offset(11 * v.scale, 20 * v.scale));
    await g.moveTo(box.topLeft + v.offset + Offset(4 * v.scale, 17 * v.scale));
    await tester.pump(const Duration(milliseconds: 100));
    await shot(tester, 'flow_2_aim');
    await g.up();
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (i == 44) await shot(tester, 'flow_3_impact');
    }
    expect(find.text('Match 3 or more of one colour to pop them'), findsOneWidget);
    expect(c.read(saveProvider).session!['stats']['shots'], 1);
    await tester.tap(find.bySemanticsLabel('Pause').first);
    await settle(tester);
    await shot(tester, 'flow_4_pause');
    await tester.tap(find.text('Quit'));
    await settle(tester);
    c.read(routerProvider).go('/home');
    await settle(tester);
    await tester.tap(find.text('Continue game'));
    await settle(tester);
    expect(find.byType(BoardView), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home: the last button opens the map; weekly event and statistics are gone', (tester) async {
    await launch(tester, const Size(393, 852), const GameSave(onboarded: true));
    expect(find.text('Weekly Event'), findsNothing);
    expect(find.text('Statistics'), findsNothing);
    await tester.tap(find.text('Map'));
    await settle(tester);
    expect(find.text('World Map'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('achievements: claiming pays the shown coins once and moves on', (tester) async {
    final c = await launch(tester, const Size(393, 852), richSave('en'));
    c.read(routerProvider).go('/achievements');
    await settle(tester);
    expect(find.text('4,200 / 10,000'), findsOneWidget);
    expect(find.text('1,840'), findsOneWidget);
    final ready = find.text('Claim').evaluate().length;
    await tester.tap(find.text('Claim').first);
    await settle(tester);
    expect(c.read(saveProvider).coins, 1860);
    expect(find.text('1,860'), findsOneWidget);
    expect(find.text('Claim').evaluate().length, ready - 1);
    await shot(tester, 'achievements_claimed');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('daily rewards: claiming pays, marks the day and waits for tomorrow; the seventh day can be claimed', (tester) async {
    for (final (streak, name, coins) in [(3, 'day4', 100), (6, 'day7', 250)]) {
      final save = richSave('en').copyWith(dailyStreak: streak);
      final c = await launch(tester, const Size(393, 852), save);
      c.read(routerProvider).go('/daily');
      await settle(tester);
      await shot(tester, 'daily_${name}_ready');
      expect(find.text('Day streak: $streak'), findsOneWidget);
      await tester.tap(find.text('Claim'));
      await settle(tester);
      await shot(tester, 'daily_${name}_popup');
      expect(c.read(saveProvider).coins, 1840 + coins);
      await tester.tap(find.text('Collect'));
      await settle(tester);
      expect(find.text('Day streak: ${streak + 1}'), findsOneWidget);
      await shot(tester, 'daily_${name}_claimed');
      await tester.tap(find.text('Come back tomorrow'));
      await settle(tester);
      expect(c.read(saveProvider).coins, 1840 + coins);
      await tester.tap(find.text('Daily Missions'));
      await settle(tester);
      expect(find.text('New missions every day'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('daily challenge: opens from home, loads the chosen booster and starts today\'s board', (tester) async {
    final c = await launch(tester, const Size(393, 852), richSave('en'));
    final level = c.read(contentProvider).dailyLevel(c.read(saveProvider.notifier).today);
    await tester.tap(find.bySemanticsLabel('Daily Challenge').first);
    await settle(tester);
    await shot(tester, 'challenge_open');
    expect(find.text(grouped(level.starTargets.threeStars)), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Bomb')));
    await settle(tester);
    await shot(tester, 'challenge_armed');
    await tester.tap(find.text('Play'));
    await settle(tester);
    expect(c.read(shooterProvider)!.levelId, level.id);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, size, locale) in [('phone', const Size(393, 852), 'en'), ('small', const Size(320, 568), 'hi'), ('tablet', const Size(820, 1180), 'en')]) {
    testWidgets('shop: buying takes the shown price until coins run short; the coins tab leads to rewards: $name', (tester) async {
      final c = await launch(tester, size, richSave(locale).copyWith(coins: 250)), t = c.read(stringsProvider);
      c.read(routerProvider).go('/shop');
      await settle(tester);
      expect(find.text(t('owned', {'n': 2})), findsWidgets);
      await tester.tap(find.text('120'));
      await settle(tester);
      expect([c.read(saveProvider).coins, c.read(saveProvider).boosters[BoosterType.bomb]], [130, 3]);
      await tester.tap(find.text('120'));
      await settle(tester);
      await tester.tap(find.text('120'));
      await settle(tester);
      expect([c.read(saveProvider).coins, c.read(saveProvider).boosters[BoosterType.bomb]], [10, 4], reason: 'the third tap cannot be paid');
      await shot(tester, 'shop_${name}_poor');
      await tester.tap(find.text(t('coins')).first);
      await settle(tester);
      await shot(tester, 'shop_${name}_coins');
      await tester.tap(find.text(t('daily_rewards')));
      await settle(tester);
      expect(find.text(t('day', {'n': 1})), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('home: the sign opens the map, rewards lead to missions', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true));
    await tester.tap(find.bySemanticsLabel('World Map'));
    await settle(tester);
    expect(find.text('World Map'), findsOneWidget);
    c.read(routerProvider).go('/home');
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Rewards'));
    await settle(tester);
    await tester.tap(find.text('Daily Missions'));
    await settle(tester);
    expect(find.text('New missions every day'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, size, locale) in [('phone', const Size(393, 852), 'en'), ('small', const Size(320, 568), 'hi'), ('tablet', const Size(820, 1180), 'en')]) {
    testWidgets('continue names the stored game and reopens it: $name', (tester) async {
      final c = await launch(tester, size, richSave(locale)), n = c.read(saveProvider.notifier), t = c.read(stringsProvider), content = c.read(contentProvider);
      final title = t('continue_game');
      for (final (game, place) in [
        (ShooterEngine.startLevel(content.level('world_02_level_007')!), '${t('world_candy_valley')} · 7'),
        (ShooterEngine.startLevel(content.dailyLevel(n.today)), t('daily_challenge')),
        (ShooterEngine.startArcade(1), '${t('arcade')} · ${t('stage')} 1'),
        (ShooterEngine.startClassic(Difficulty.easy, 1), '${t('classic')} · ${t('difficulty_easy')}'),
      ]) {
        n.storeSession(ShooterEngine.shoot(game, 0)!.after);
        await settle(tester);
        expect(find.bySemanticsLabel('$title, $place'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await shot(tester, 'continue_${name}_${game.rules.mode.name}');
        await tester.tap(find.text(title));
        await settle(tester);
        final sub = c.listen(shooterProvider, (_, _) {});
        expect([sub.read()!.levelId, sub.read()!.rules.mode, sub.read()!.stats.shots], [game.levelId, game.rules.mode, 1]);
        sub.close();
        c.read(routerProvider).go('/home');
        await settle(tester);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('world map: an open island leads to its levels, a locked one does not', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true));
    c.read(routerProvider).go('/worlds');
    await settle(tester);
    await shot(tester, 'flow_11_map');
    await tester.tap(find.text('2. Candy Valley'));
    await settle(tester);
    expect(find.text('2. Candy Valley'), findsOneWidget);
    await tester.tap(find.text('1. Bubble Garden'));
    await settle(tester);
    expect(find.text('0/150'), findsOneWidget);
    expect(find.text('World Map'), findsNothing);
    // The far end of the path.
    c.read(routerProvider).go('/home');
    await settle(tester);
    c.read(routerProvider).go('/worlds');
    await settle(tester);
    for (var i = 1; i <= 4; i++) {
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 760));
      await settle(tester);
      await shot(tester, 'flow_12_map_$i');
    }
    expect(find.text('16. Cosmic Adventure').hitTestable(), findsOneWidget);
    expect(find.text('1. Bubble Garden'), findsNothing, reason: 'islands far from the screen are not built');
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, size, locale, theme) in [('phone', const Size(393, 852), 'en', AppThemeMode.light), ('small', const Size(320, 568), 'hi', AppThemeMode.dark), ('tablet', const Size(820, 1180), 'en', AppThemeMode.light)]) {
    testWidgets('late worlds: map, level list, play and world popup in their own colours: $name', (tester) async {
      final done = {for (var w = 1; w <= 98; w++) for (var n = 1; n <= 50; n++) 'world_${'$w'.padLeft(2, '0')}_level_${'$n'.padLeft(3, '0')}': LevelProgress(1 + n % 3, 1000)};
      final c = await launch(tester, size, GameSave(onboarded: true, tutorialDone: true, settings: GameSettings(locale: locale, theme: theme), levels: done));
      final worlds = c.read(contentProvider).worlds, t = c.read(stringsProvider), router = c.read(routerProvider);
      await shot(tester, 'late_${name}_home');
      expect(find.text(t('levels_count', {'n': '5,000'})), findsOneWidget);
      router.go('/worlds');
      await settle(tester);
      await shot(tester, 'late_${name}_map');
      expect(find.text('99. ${t('world_${worlds[98].key}')}').hitTestable(), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d+\. ')).evaluate().length, lessThan(12));
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 3000));
      await settle(tester);
      expect(find.text('100. ${t('world_${worlds[99].key}')}').hitTestable(), findsOneWidget);
      await shot(tester, 'late_${name}_top');
      for (final w in [17, 29, 42, 58, 76, 99]) {
        router.go('/worlds/$w');
        await settle(tester);
        expect(tester.takeException(), isNull);
        await shot(tester, 'late_${name}_levels_$w');
        router.go('/play?mode=level&id=${worlds[w - 1].levelId(1)}');
        await settle(tester);
        expect(c.read(shooterProvider)!.levelId, worlds[w - 1].levelId(1));
        await shot(tester, 'late_${name}_play_$w');
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('full campaign loop by touch: win, next level, relaunch', (tester) async {
    final store = MemorySaveStore();
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true), store: store);
    await playCampaignLoop(tester, c, shot: (n) => shot(tester, n));
    await tester.pumpWidget(const SizedBox());
    final again = await launch(tester, const Size(393, 852), null, store: store);
    expect(again.read(saveProvider).levels.keys, ['world_01_level_001']);
    expect(find.textContaining('· 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('popping the last bubbles shows victory even when the objective is not met', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true, tutorialDone: true));
    final level = c.read(contentProvider).worlds.first.levels.first;
    final board = boardOf({(0, 5): 'r', (0, 6): 'r'});
    final stuck = stateOf(board, objective: const LevelObjective(ObjectiveType.dropCount, target: 6));
    c.read(saveProvider.notifier).storeSession(ShooterState(
        rules: stuck.rules, board: board, queue: stuck.queue, initial: stuck.initial, objective: stuck.objective, levelId: level.id, shotsLeft: 20));
    c.read(routerProvider).go('/play?mode=resume');
    await settle(tester);
    final sub = c.listen(shooterProvider, (_, _) {});
    await fire(tester, 0);
    expect(c.read(shooterProvider)!.board.clearableCount, 0);
    expect(c.read(shooterProvider)!.progress!.isComplete, isFalse);
    await tester.pump(const Duration(milliseconds: 700));
    await settle(tester);
    expect(find.byType(VictoryDialog), findsOneWidget);
    expect(c.read(saveProvider).levels, contains(level.id));
    sub.close();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('running out of shots offers a paid continue and never charges by itself', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true, tutorialDone: true, boosters: {}));
    c.read(routerProvider).go('/play?mode=level&id=world_01_level_001');
    await settle(tester);
    for (var i = 0; i < 40 && find.byType(FailedDialog).evaluate().isEmpty; i++) {
      await fire(tester, i.isEven ? 1.38 : -1.38);
      await tester.pump(const Duration(milliseconds: 700));
    }
    await settle(tester);
    expect(find.byType(FailedDialog), findsOneWidget);
    await shot(tester, 'flow_7_failed');
    expect(c.read(coinsProvider), 200);
    expect(find.text('Out of shots'), findsOneWidget);
    await tester.tap(find.text('+5 shots'));
    await settle(tester);
    expect(c.read(coinsProvider), 100);
    expect(find.byType(FailedDialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Color Rush runs from count-in to a recorded result', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true));
    c.read(routerProvider).go('/rush/play');
    await settle(tester);
    final area = tester.getRect(find.bySemanticsLabel('Color Rush').first);
    // Sweeps blind taps over the lanes: right and wrong hits both happen, so the run scores and ends.
    for (var i = 0; i < 1500 && find.text('Play again').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 33));
      if (i == 200) await shot(tester, 'flow_8_rush');
      if (i > 210 && i % 12 == 0) await tester.tapAt(area.topLeft + Offset(area.width * (.1 + .2 * (i ~/ 12 % 5)), area.height * .45));
    }
    await settle(tester);
    expect(find.text('Game over'), findsOneWidget);
    await shot(tester, 'flow_9_rush_result');
    expect(c.read(saveProvider).stats['games'], 1);
    await tester.tap(find.text('Play again'));
    await settle(tester);
    expect(find.text('Game over'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('colour-blind symbols switched on while paused appear in Color Rush at once', (tester) async {
    final c = await launch(tester, const Size(393, 852), const GameSave(onboarded: true));
    c.read(routerProvider).go('/rush/play');
    await settle(tester);
    bool marks() => (tester.widget<CustomPaint>(find.byKey(const ValueKey('rush_board'))).painter as dynamic).sprites.marks as bool;
    expect(marks(), isFalse);
    await tester.tap(find.bySemanticsLabel('Pause').first);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Colour-blind symbols').first);
    await settle(tester);
    expect(marks(), isTrue);
    await tester.tap(find.text('Resume'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the level list opens at the level to play next', (tester) async {
    final c = await launch(tester, const Size(393, 852), GameSave(onboarded: true, levels: {for (var n = 1; n <= 40; n++) 'world_01_level_${'$n'.padLeft(3, '0')}': const LevelProgress(2, 900)}));
    c.read(routerProvider).go('/worlds/1');
    await settle(tester);
    expect(find.text('41').hitTestable(), findsOneWidget);
    await shot(tester, 'flow_10_levels');
    await tester.tap(find.text('41'));
    await settle(tester);
    expect(find.text('Play'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('dragging below the cannon cancels the shot', (tester) async {
    final c = await launch(tester, const Size(393, 852), richSave('en'));
    c.read(routerProvider).go('/play?mode=classic&difficulty=easy');
    await settle(tester);
    final box = tester.getRect(find.byType(BoardView)), v = BoardViewport(box.size);
    final g = await tester.startGesture(box.topLeft + v.offset + Offset(16 * v.scale, 20 * v.scale));
    await g.moveTo(box.topLeft + v.offset + Offset(16 * v.scale, 31 * v.scale));
    await g.up();
    await settle(tester);
    expect(c.read(saveProvider).session, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('theme: follows the system, switches at once, reaches dialogs and survives a relaunch', (tester) async {
    final store = MemorySaveStore();
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final c = await launch(tester, const Size(393, 852), richSave('en', AppThemeMode.system), store: store);
    GameColors shown() => tester.element(find.byType(SettingsScreen)).colors;
    c.read(routerProvider).go('/settings');
    await settle(tester);
    expect(shown(), GameColors.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    expect(shown(), GameColors.dark);
    await tester.scrollUntilVisible(find.text('Light'), 100, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('Light'));
    await tester.pump();
    await tester.tap(find.text('Light'));
    await tester.pump();
    expect(shown(), GameColors.light);
    await tester.tap(find.text('Dark'));
    await tester.pump();
    expect(shown(), GameColors.dark);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    expect(shown(), GameColors.dark, reason: 'an explicit choice beats the system');
    c.read(routerProvider).go('/play?mode=classic&difficulty=easy');
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Pause').first);
    await settle(tester);
    expect(tester.element(find.text('Paused')).colors, GameColors.dark);
    await tester.pumpWidget(const SizedBox());
    final again = await launch(tester, const Size(393, 852), null, store: store);
    expect(again.read(settingsProvider).theme, AppThemeMode.dark);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('coin and star numbers sit level with their pictures on the home screen', (tester) async {
    await launch(tester, const Size(393, 852), richSave('en'));
    for (final (art, text) in [('ui/coin', '1,840'), ('ui/star_full', '54')]) {
      final number = find.text(text).first, style = tester.widget<Text>(number).style!;
      final line = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
      // Digits of this typeface are about .62 em tall and stand on the baseline.
      final middle = tester.getTopLeft(number).dy + line.computeDistanceToActualBaseline(TextBaseline.alphabetic) - style.fontSize! * .31;
      final picture = tester.getCenter(find.image(AssetImage('assets/images/$art.png')).first).dy;
      expect(middle, closeTo(picture, .75), reason: text);
      line.dispose();
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('settings change and persist', (tester) async {
    final c = await launch(tester, const Size(393, 852), richSave('en'));
    c.read(routerProvider).go('/settings');
    await settle(tester);
    await tester.tap(find.text('Colour-blind symbols'));
    await tester.tap(find.text('Laser'));
    await settle(tester);
    expect(c.read(settingsProvider).colorblind, isTrue);
    expect(c.read(settingsProvider).aimStyle, AimStyle.laser);
    await tester.scrollUntilVisible(find.text('हिन्दी'), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('हिन्दी'));
    await tester.pump();
    await tester.tap(find.text('हिन्दी'));
    await settle(tester);
    expect(find.text('सेटिंग्स'), findsOneWidget);
    expect(find.byType(GameIconButton), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });
}

