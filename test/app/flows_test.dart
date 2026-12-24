import 'package:bubble_shooter/app/app_router.dart';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/features/gameplay/board_view.dart';
import 'package:bubble_shooter/shared/theme/theme.dart';
import 'package:bubble_shooter/shared/widgets/components.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
import 'package:bubble_shooter/features/gameplay/result_dialogs.dart';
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
    GameColors shown() => tester.element(find.byType(GamePanel).first).colors;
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

