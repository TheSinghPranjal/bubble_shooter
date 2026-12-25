import 'dart:io';
import 'dart:ui' as ui;
import 'package:bubble_shooter/app/app.dart';
import 'package:bubble_shooter/app/app_router.dart';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/core/audio/audio_service.dart';
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';
import 'playthrough.dart';

export 'playthrough.dart' show settle;

/// Set SHOTS=/some/folder to write a PNG of every screen.
final _shots = Platform.environment['SHOTS'];
final _root = GlobalKey();

GameSave richSave(String locale, [AppThemeMode theme = AppThemeMode.light]) => GameSave(
      coins: 1840, onboarded: true, tutorialDone: true, settings: GameSettings(locale: locale, theme: theme),
      levels: {for (var i = 1; i <= 27; i++) 'world_0${(i - 1) ~/ 20 + 1}_level_0${'${(i - 1) % 20 + 1}'.padLeft(2, '0')}': LevelProgress(1 + i % 3, 1000 + i)},
      stats: const {'popped': 4200, 'dropped': 900, 'best_combo': 9, 'games': 41}, boards: const {'classic': [LeaderboardEntry(8450, 20800), LeaderboardEntry(5210, 20790)]},
      dailyDay: 20809, dailyStreak: 3,
    );

Future<void> loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await (FontLoader('Baloo2')..addFont(rootBundle.load('assets/fonts/Baloo2.ttf'))).load();
}

Future<ProviderContainer> launch(WidgetTester tester, Size size, GameSave? save, {MemorySaveStore? store}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2
    ..padding = const FakeViewPadding(top: 60, bottom: 40);
  addTearDown(tester.view.reset);
  store ??= MemorySaveStore();
  final opened = store;
  if (save != null) await SaveRepository(store).save(save);
  final c = ProviderContainer(overrides: [
    saveStoreProvider.overrideWithValue(() async => opened), clockProvider.overrideWithValue(() => TestClock().now),
    audioProvider.overrideWithValue(AudioService(enabled: false)),
  ]);
  addTearDown(c.dispose);
  await tester.runAsync(() => c.read(bootProvider.future));
  await tester.pumpWidget(UncontrolledProviderScope(container: c, child: RepaintBoundary(key: _root, child: const BubblePopApp())));
  await settle(tester);
  return c;
}

Future<void> shot(WidgetTester tester, String name) async {
  if (_shots == null) return;
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    for (final e in find.byType(DecoratedBox).evaluate()) {
      final d = (e.widget as DecoratedBox).decoration;
      if (d is BoxDecoration && d.image != null) await precacheImage(d.image!.image, e);
    }
  });
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(() async {
    final image = await (_root.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
    File('$_shots/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}


const _routes = ['/home', '/worlds', '/worlds/2', '/play?mode=level&id=world_02_level_007', '/classic', '/arcade', '/rush', '/rush/play', '/shop', '/daily', '/missions', '/achievements', '/leaderboard', '/settings', '/play?mode=arcade', '/play?mode=level&id=daily_05'];

/// Opens every route at one size and fails on any layout error.
void screenTests(String device, Size size) {
  setUpAll(loadFonts);
  for (final (locale, theme) in [('en', AppThemeMode.light), ('hi', AppThemeMode.light), ('en', AppThemeMode.dark)]) {
    final dark = theme == AppThemeMode.dark ? '_dark' : '';
    testWidgets('every screen lays out: $device $locale$dark', (tester) async {
      final c = await launch(tester, size, richSave(locale, theme));
      for (final r in _routes) {
        c.read(routerProvider).go(r);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$device $locale $r');
        await shot(tester, '${device}_$locale${dark}_${r.replaceAll(RegExp(r'\W+'), '_')}');
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
